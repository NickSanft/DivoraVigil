# Read-only evidence capture for Divora Vigil fixtures. Not elevated. Changes nothing.
param([string]$Out)
$ErrorActionPreference = 'Continue'

function Save-Json($obj, $name) { $obj | ConvertTo-Json -Depth 5 | Out-File (Join-Path $Out $name) -Encoding utf8 }

# --- Inventory ---
Save-Json (Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed,CurrentClockSpeed,L2CacheSize,L3CacheSize,ProcessorId) 'inv-cpu.json'
Save-Json (Get-CimInstance Win32_BIOS | Select-Object Manufacturer,SMBIOSBIOSVersion,ReleaseDate,Version) 'inv-bios.json'
Save-Json (Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer,Product,Version) 'inv-board.json'
Save-Json (Get-CimInstance Win32_PhysicalMemory | Select-Object BankLabel,DeviceLocator,Capacity,Speed,ConfiguredClockSpeed,ConfiguredVoltage,Manufacturer,PartNumber) 'inv-memory.json'
Save-Json (Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,DriverDate,CurrentRefreshRate,MaxRefreshRate,CurrentHorizontalResolution,CurrentVerticalResolution,PNPDeviceID) 'inv-video.json'
Save-Json (Get-PhysicalDisk | Select-Object FriendlyName,MediaType,BusType,HealthStatus,OperationalStatus,FirmwareVersion,Size) 'inv-disks.json'
Save-Json (Get-Volume | Where-Object DriveLetter | Select-Object DriveLetter,FileSystem,Size,SizeRemaining,HealthStatus) 'inv-volumes.json'
Save-Json (Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber,LastBootUpTime,TotalVisibleMemorySize,FreePhysicalMemory) 'inv-os.json'
Save-Json (Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard Win32_DeviceGuard | Select-Object VirtualizationBasedSecurityStatus,SecurityServicesRunning,SecurityServicesConfigured) 'inv-deviceguard.json'
Save-Json (Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DriverProviderName -and $_.DriverProviderName -ne 'Microsoft' } | Select-Object DeviceName,DriverProviderName,DriverVersion,DriverDate,InfName) 'inv-drivers-nonms.json'
Save-Json (Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 } | Select-Object Name,PNPDeviceID,ConfigManagerErrorCode) 'inv-problem-devices.json'
Save-Json (Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object HotFixID,Description,InstalledOn) 'inv-hotfixes.json'
powercfg /getactivescheme | Out-File (Join-Path $Out 'inv-powerplan.txt') -Encoding utf8

# PCIe link width for display adapters and their siblings
$pcie = foreach ($dev in Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'PCI\*' }) {
  $p = Get-PnpDeviceProperty -InstanceId $dev.InstanceId -KeyName 'DEVPKEY_PciDevice_CurrentLinkWidth','DEVPKEY_PciDevice_MaxLinkWidth','DEVPKEY_PciDevice_CurrentLinkSpeed','DEVPKEY_PciDevice_MaxLinkSpeed','DEVPKEY_Device_Parent' -ErrorAction SilentlyContinue
  [pscustomobject]@{ Name=$dev.FriendlyName; InstanceId=$dev.InstanceId
    CurWidth=($p | Where-Object KeyName -eq 'DEVPKEY_PciDevice_CurrentLinkWidth').Data
    MaxWidth=($p | Where-Object KeyName -eq 'DEVPKEY_PciDevice_MaxLinkWidth').Data
    CurSpeed=($p | Where-Object KeyName -eq 'DEVPKEY_PciDevice_CurrentLinkSpeed').Data
    MaxSpeed=($p | Where-Object KeyName -eq 'DEVPKEY_PciDevice_MaxLinkSpeed').Data
    Parent=($p | Where-Object KeyName -eq 'DEVPKEY_Device_Parent').Data }
}
Save-Json ($pcie | Where-Object { $_.MaxWidth }) 'inv-pcie-links.json'

# Windows Update history (COM, read-only)
try {
  $s = New-Object -ComObject Microsoft.Update.Session; $q = $s.CreateUpdateSearcher(); $n = $q.GetTotalHistoryCount()
  Save-Json ($q.QueryHistory(0, [Math]::Min($n, 300)) | Select-Object Date,Title,ResultCode,HResult,Operation) 'inv-update-history.json'
} catch { "update history failed: $_" | Out-File (Join-Path $Out 'capture-log.txt') -Append -Encoding utf8 }

# Top processes by CPU over 10 s (Win32_Process sees SYSTEM processes' times without admin)
$a = Get-CimInstance Win32_Process | Select-Object ProcessId,Name,KernelModeTime,UserModeTime,WorkingSetSize,PrivatePageCount,HandleCount
Start-Sleep -Seconds 10
$b = Get-CimInstance Win32_Process | Select-Object ProcessId,Name,KernelModeTime,UserModeTime,WorkingSetSize,PrivatePageCount,HandleCount
$ha = @{}; foreach ($x in $a) { $ha[$x.ProcessId] = $x }
$top = foreach ($y in $b) { $x = $ha[$y.ProcessId]; if ($x) {
  $d = (($y.KernelModeTime + $y.UserModeTime) - ($x.KernelModeTime + $x.UserModeTime)) / 1e7
  [pscustomobject]@{ Pid=$y.ProcessId; Name=$y.Name; PctOfOneThread=[math]::Round($d/10*100,1); WorkingSetMB=[math]::Round($y.WorkingSetSize/1MB); PrivateMB=[math]::Round($y.PrivatePageCount/1MB); Handles=$y.HandleCount } } }
Save-Json ($top | Sort-Object PctOfOneThread -Descending | Select-Object -First 40) 'proc-top-cpu-10s.json'

# --- Effective clock probe: dependent multiply-add chain, compiled C# (about 4 cycles per iteration on Comet Lake) ---
Add-Type -TypeDefinition @"
public static class ClockProbe {
  public static double Run(int ms) {
    var sw = System.Diagnostics.Stopwatch.StartNew(); long x = 1, iters = 0;
    while (sw.ElapsedMilliseconds < ms) { for (int i = 0; i < 1000000; i++) { x = x * 3 + 1; } iters += 1000000; }
    double secs = sw.Elapsed.TotalSeconds; if (x == 42) iters++; return iters * 4.0 / secs / 1e6;
  }
}
"@
$probe = foreach ($i in 1..5) { [pscustomobject]@{ Run=$i; EstimatedMHz=[math]::Round([ClockProbe]::Run(1000)) } }
Save-Json $probe 'probe-effective-clock.json'
