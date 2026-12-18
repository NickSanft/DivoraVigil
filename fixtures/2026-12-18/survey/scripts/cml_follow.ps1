$ErrorActionPreference = 'Continue'
$d = 'C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey'
$out = Join-Path $d 'cpu-memory-live_follow.txt'
function Sec($t) { "`n==================== $t ====================" | Out-File $out -Append -Encoding utf8 }
function W($o) { $o | Out-String -Width 320 | Out-File $out -Append -Encoding utf8 }
"follow-up started $(Get-Date -Format o)" | Out-File $out -Encoding utf8
$cores = [Environment]::ProcessorCount

Sec 'Per-core Processor Information: 8 samples x 1 s (% Processor Time, % Processor Performance, % Processor Utility, Processor Frequency)'
try {
  $s = Get-Counter '\Processor Information(*)\% Processor Time','\Processor Information(*)\% Processor Performance','\Processor Information(*)\% Processor Utility','\Processor Information(*)\Processor Frequency','\Processor Information(*)\% Privileged Time','\Processor Information(*)\Interrupts/sec','\Processor Information(*)\% DPC Time' -SampleInterval 1 -MaxSamples 8 -ErrorAction SilentlyContinue
  $rows = foreach ($x in $s) { foreach ($c in $x.CounterSamples) { [pscustomobject]@{ Inst=$c.InstanceName; Ctr=(($c.Path -split '\\')[-1]); V=$c.CookedValue } } }
  $tab = $rows | Group-Object Inst | ForEach-Object {
    $g = $_.Group
    $f = { param($n) [math]::Round((($g | Where-Object { $_.Ctr -eq $n } | Measure-Object V -Average).Average),1) }
    [pscustomobject]@{ Inst=$_.Name; Time=(& $f '% processor time'); Perf=(& $f '% processor performance'); Util=(& $f '% processor utility'); FreqMHz=(& $f 'processor frequency'); Priv=(& $f '% privileged time'); IntPerSec=(& $f 'interrupts/sec'); DPC=(& $f '% dpc time'); PerfMax=[math]::Round((($g | Where-Object { $_.Ctr -eq '% processor performance' } | Measure-Object V -Maximum).Maximum),1) }
  } | Sort-Object { if ($_.Inst -match '^(\d+),(\d+)$') { [int]$matches[2] } else { 999 } }
  W ($tab | Format-Table -AutoSize)
  W "Effective MHz while busy ~= Perf% x 3696 nominal / 100"
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Process(*) % Processor Time: 5 samples x 2 s averaged (SilentlyContinue; includes protected/service processes)'
try {
  $ps = Get-Counter '\Process(*)\% Processor Time' -SampleInterval 2 -MaxSamples 5 -ErrorAction SilentlyContinue
  $pr = foreach ($x in $ps) { foreach ($c in $x.CounterSamples) { if ($c.Status -eq 0) { [pscustomobject]@{ Inst=$c.InstanceName; V=$c.CookedValue } } } }
  W ("samples: " + @($ps).Count)
  W ($pr | Group-Object Inst | ForEach-Object { [pscustomobject]@{ Instance=$_.Name; AvgPctOneCore=[math]::Round(($_.Group | Measure-Object V -Average).Average,1); AvgPctAllCores=[math]::Round(($_.Group | Measure-Object V -Average).Average/$cores,2) } } | Sort-Object AvgPctOneCore -Descending | Select-Object -First 25 | Format-Table -AutoSize)
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Kernel-Processor-Power events (System log): IDs 37 (firmware-limited speed), 55 (capabilities), 26/35/34'
try {
  $ev = Get-WinEvent -FilterHashtable @{ LogName='System'; ProviderName='Microsoft-Windows-Kernel-Processor-Power' } -MaxEvents 400 -ErrorAction Stop
  W ("total events returned: " + @($ev).Count + "; oldest: " + ($ev | Select-Object -Last 1).TimeCreated + "; newest: " + ($ev | Select-Object -First 1).TimeCreated)
  W ($ev | Group-Object Id | Select-Object Name, Count | Format-Table -AutoSize)
  $e37 = $ev | Where-Object Id -eq 37
  W ("ID 37 count: " + @($e37).Count)
  W ($e37 | Select-Object -First 10 TimeCreated, @{n='Msg';e={ $_.Message -replace '\s+',' ' }} | Format-Table -Wrap -AutoSize)
  if ($e37) { W ($e37 | Group-Object { $_.TimeCreated.Date.ToString('yyyy-MM-dd') } | Select-Object Name, Count | Sort-Object Name -Descending | Format-Table -AutoSize) }
  W ($ev | Where-Object Id -eq 55 | Select-Object -First 2 TimeCreated, @{n='Msg';e={ $_.Message -replace '\s+',' ' }} | Format-List)
  W ($ev | Where-Object { $_.Id -notin 37,55 } | Select-Object -First 6 TimeCreated, Id, @{n='Msg';e={ ($_.Message -replace '\s+',' ').Substring(0,[math]::Min(250,($_.Message -replace '\s+',' ').Length)) }} | Format-Table -Wrap -AutoSize)
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Thermal events: Kernel-Power 86/125 / ACPI thermal (System log, last 400)'
try { $tz = Get-WinEvent -FilterHashtable @{ LogName='System'; ProviderName='Microsoft-Windows-Kernel-Power'; Id=86,125 } -MaxEvents 50 -ErrorAction Stop; W ($tz | Select-Object -First 10 TimeCreated, Id, @{n='Msg';e={ $_.Message -replace '\s+',' ' }} | Format-Table -Wrap -AutoSize) } catch { W "Kernel-Power 86/125: $($_.Exception.Message)" }

Sec 'Disk to drive letter mapping (Get-PhysicalDisk / Get-Disk / Get-Partition, read-only)'
try { W (Get-PhysicalDisk -ErrorAction Stop | Select-Object DeviceId, FriendlyName, MediaType, BusType, @{n='SizeGB';e={[math]::Round($_.Size/1GB,0)}}, HealthStatus, OperationalStatus | Format-Table -AutoSize) } catch { W "Get-PhysicalDisk ERROR: $($_.Exception.Message)" }
try { W (Get-Partition -ErrorAction Stop | Where-Object DriveLetter | Select-Object DiskNumber, PartitionNumber, DriveLetter, @{n='SizeGB';e={[math]::Round($_.Size/1GB,0)}} | Format-Table -AutoSize) } catch { W "Get-Partition ERROR: $($_.Exception.Message)" }
try { W (Get-Volume -ErrorAction Stop | Where-Object DriveLetter | Select-Object DriveLetter, FileSystemLabel, FileSystem, @{n='SizeGB';e={[math]::Round($_.Size/1GB,0)}}, @{n='FreeGB';e={[math]::Round($_.SizeRemaining/1GB,0)}}, @{n='FreePct';e={ if ($_.Size) { [math]::Round(100*$_.SizeRemaining/$_.Size,1) } }} | Format-Table -AutoSize) } catch { W "Get-Volume ERROR: $($_.Exception.Message)" }

Sec 'Parent process of CefSharp / LibHWInfo / TT RGB Plus (Win32_Process)'
try { $wp = Get-CimInstance Win32_Process -ErrorAction Stop
  $ids = @{}; foreach ($p in $wp) { $ids[[int]$p.ProcessId] = $p }
  W ($wp | Where-Object { $_.Name -match 'CefSharp|LibHWInfo|TT RGB|Razer|GameManager|MSI|Dragon|Mystic|Nahimic|Armoury|iCUE|Corsair|SignalRgb|Wallpaper' } | Select-Object Name, ProcessId, ParentProcessId, @{n='Parent';e={ $pp=$ids[[int]$_.ParentProcessId]; if ($pp) { $pp.Name } else { '?' } }}, @{n='Path';e={$_.ExecutablePath}} | Format-Table -AutoSize)
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Memory: Win32_PerfFormattedData_PerfOS_Memory snapshot (CIM, non-admin check)'
try { W (Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop | Select-Object AvailableMBytes, CommittedBytes, CommitLimit, PercentCommittedBytesInUse, PoolNonpagedBytes, PoolPagedBytes, PoolNonpagedAllocs, PagesPersec, PageFaultsPersec, CacheBytes, SystemCodeTotalBytes, SystemDriverTotalBytes | Format-List) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Memory compression process + system info'
try { $mc = Get-Process -Name 'Memory Compression' -ErrorAction Stop; W ($mc | Select-Object Id, @{n='WS_MB';e={[math]::Round($_.WorkingSet64/1MB,0)}} | Format-Table -AutoSize) } catch { W "Memory Compression: $($_.Exception.Message)" }
try { W (Get-MMAgent -ErrorAction Stop | Format-List) } catch { W "Get-MMAgent ERROR (expected non-admin?): $($_.Exception.Message)" }

"`nfollow-up done $(Get-Date -Format o)" | Out-File $out -Append -Encoding utf8
