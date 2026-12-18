# Collects this PC's identifiers (user, computer name, SID, serials, MACs, IPs) into a JSON file
# for scrub-fixtures.py. The output identifies the machine: keep it under fixtures/raw/ (gitignored).
#   .\scripts\collect-scrub-ids.ps1 -Out fixtures\raw\scrub-ids.json
param([Parameter(Mandatory)][string]$Out)

$ids = [ordered]@{}
$ids.user             = $env:USERNAME
$ids.computer         = $env:COMPUTERNAME
$ids.sid              = ([Security.Principal.WindowsIdentity]::GetCurrent()).User.Value
$ids.bios_serial      = (Get-CimInstance Win32_BIOS).SerialNumber
$ids.board_serial     = (Get-CimInstance Win32_BaseBoard).SerialNumber
$ids.system_uuid      = (Get-CimInstance Win32_ComputerSystemProduct).UUID
$ids.disk_serials     = @(Get-CimInstance Win32_DiskDrive | ForEach-Object { "$($_.SerialNumber)".Trim() } | Where-Object { $_ })
$ids.mem_serials      = @(Get-CimInstance Win32_PhysicalMemory | ForEach-Object { "$($_.SerialNumber)".Trim() } | Where-Object { $_ -and $_ -ne '00000000' })
$ids.macs             = @(Get-CimInstance Win32_NetworkAdapter | Where-Object MACAddress | ForEach-Object MACAddress | Sort-Object -Unique)
$ids.ips              = @(Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object IPEnabled | ForEach-Object { $_.IPAddress } | Where-Object { $_ })
$ids.vol_serials      = @(Get-CimInstance Win32_LogicalDisk | ForEach-Object VolumeSerialNumber | Where-Object { $_ })
$ids.product_id       = (Get-CimInstance Win32_OperatingSystem).SerialNumber
$ids.registered_owner = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').RegisteredOwner
try { $ids.gpu = @(& nvidia-smi --query-gpu=uuid,serial --format=csv,noheader) } catch { $ids.gpu = @() }

$ids | ConvertTo-Json -Depth 4 | Set-Content -Encoding utf8 $Out
$ids.GetEnumerator() | ForEach-Object { '{0,-16} {1} value(s)' -f $_.Key, @($_.Value).Count }
