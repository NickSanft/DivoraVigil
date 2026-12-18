$ErrorActionPreference = 'Continue'
$d = 'C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey'
$out = Join-Path $d 'cpu-memory-live_follow2.txt'
function Sec($t) { "`n==================== $t ====================" | Out-File $out -Append -Encoding utf8 }
function W($o) { $o | Out-String -Width 320 | Out-File $out -Append -Encoding utf8 }
"follow-up 2 started $(Get-Date -Format o)" | Out-File $out -Encoding utf8

Sec 'Kernel-Processor-Power ID 55 history: distinct capability strings per boot (processor number stripped)'
try {
  $ev = Get-WinEvent -FilterHashtable @{ LogName='System'; ProviderName='Microsoft-Windows-Kernel-Processor-Power'; Id=55 } -ErrorAction Stop
  $norm = $ev | ForEach-Object { [pscustomobject]@{ Boot=$_.TimeCreated.ToString('yyyy-MM-dd HH:mm'); Caps=(($_.Message -replace 'Processor \d+ in group \d+','Processor N') -replace '\s+',' ') } }
  W ($norm | Group-Object Caps | ForEach-Object { [pscustomobject]@{ Events=$_.Count; FirstSeen=($_.Group | Sort-Object Boot | Select-Object -First 1).Boot; LastSeen=($_.Group | Sort-Object Boot | Select-Object -Last 1).Boot; Caps=$_.Name } } | Format-List)
  W ("Boots with ID 55: " + (($norm | Select-Object -ExpandProperty Boot -Unique) -join ', '))
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Processes of interest: updater, vmmem*, vmwp, wsl*, docker, vshelper (Get-Process + Win32_Process)'
try { $wp = Get-CimInstance Win32_Process -ErrorAction Stop
  $ids = @{}; foreach ($p in $wp) { $ids[[int]$p.ProcessId] = $p }
  W ($wp | Where-Object { $_.Name -match '^updater|vmmem|vmwp|vmcompute|wsl|docker|vshelper|GoogleUpdater|^Secure System|LsaIso|Registry' } | Select-Object Name, ProcessId, ParentProcessId, @{n='Parent';e={ $pp=$ids[[int]$_.ParentProcessId]; if ($pp) { $pp.Name } else { '?' } }}, @{n='Created';e={$_.CreationDate}}, @{n='KernelSec';e={[math]::Round($_.KernelModeTime/1e7,1)}}, @{n='UserSec';e={[math]::Round($_.UserModeTime/1e7,1)}}, @{n='Path';e={$_.ExecutablePath}}, @{n='Cmd';e={ if ($_.CommandLine) { $_.CommandLine.Substring(0,[math]::Min(140,$_.CommandLine.Length)) } else { '<null>' } }} | Format-Table -AutoSize -Wrap)
} catch { W "ERROR: $($_.Exception.Message)" }
try { W (Get-Process -Name updater -ErrorAction Stop | Select-Object Id, ProcessName, CPU, StartTime, Path, Company, Description | Format-List) } catch { W "Get-Process updater: $($_.Exception.Message)" }
Sec 'Services matching updater (Get-CimInstance Win32_Service)'
try { W (Get-CimInstance Win32_Service -ErrorAction Stop | Where-Object { $_.PathName -match 'updater\.exe' -or $_.Name -match 'GoogleUpdater|vmcompute|LxssManager|WSLService|docker|vmms|HvHost' } | Select-Object Name, State, StartMode, ProcessId, PathName | Format-Table -AutoSize -Wrap) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Hyper-V hypervisor counters (non-admin test)'
try { $ls = Get-Counter -ListSet 'Hyper-V Hypervisor*' -ErrorAction Stop; W ($ls | Select-Object CounterSetName | Format-Table -AutoSize) } catch { W "ListSet Hyper-V Hypervisor*: $($_.Exception.Message)" }
try { $h = Get-Counter '\Hyper-V Hypervisor Logical Processor(_Total)\% Total Run Time','\Hyper-V Hypervisor Logical Processor(_Total)\% Hypervisor Run Time','\Hyper-V Hypervisor Logical Processor(_Total)\% Guest Run Time','\Hyper-V Hypervisor Logical Processor(_Total)\% Idle Time','\Hyper-V Hypervisor Root Virtual Processor(_Total)\% Total Run Time','\Hyper-V Hypervisor Root Virtual Processor(_Total)\% Guest Run Time','\Hyper-V Hypervisor\Virtual Processors','\Hyper-V Hypervisor\Partitions' -SampleInterval 2 -MaxSamples 3 -ErrorAction SilentlyContinue -ErrorVariable hverr
  if ($h) { W ($h | ForEach-Object { $_.CounterSamples } | Group-Object Path | ForEach-Object { [pscustomobject]@{ Path=$_.Name; Avg=[math]::Round(($_.Group | Measure-Object CookedValue -Average).Average,2) } } | Format-Table -AutoSize) }
  foreach ($e in $hverr) { W "  err: $($e.Exception.Message)" }
} catch { W "Hyper-V counters ERROR: $($_.Exception.Message)" }

Sec 'Device Guard / VBS status (Win32_DeviceGuard, root\Microsoft\Windows\DeviceGuard)'
try { W (Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop | Select-Object VirtualizationBasedSecurityStatus, SecurityServicesConfigured, SecurityServicesRunning, VirtualMachineIsolation, RequiredSecurityProperties | Format-List) } catch { W "ERROR: $($_.Exception.Message)" }
Sec 'Optional features (Hyper-V / VMP / WSL) - read-only (may need admin)'
try { W (Get-WindowsOptionalFeature -Online -ErrorAction Stop | Where-Object { $_.FeatureName -match 'Hyper-V|VirtualMachinePlatform|Subsystem-Linux|HypervisorPlatform|Containers' } | Select-Object FeatureName, State | Format-Table -AutoSize) } catch { W "Get-WindowsOptionalFeature ERROR: $($_.Exception.Message)" }
try { W (Get-CimInstance Win32_OptionalFeature -ErrorAction Stop | Where-Object { $_.Name -match 'Hyper-V|VirtualMachinePlatform|Subsystem-Linux|HypervisorPlatform|Containers' } | Select-Object Name, InstallState | Format-Table -AutoSize) ; W "(InstallState 1=Enabled 2=Disabled)" } catch { W "Win32_OptionalFeature ERROR: $($_.Exception.Message)" }

Sec 'HWiNFO shared memory (Global\HWiNFO_SENS_SM2) read-only open test'
try {
  Add-Type -AssemblyName System.Core
  $mmf = [System.IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting('Global\HWiNFO_SENS_SM2', [System.IO.MemoryMappedFiles.MemoryMappedFileRights]::Read)
  W "Opened HWiNFO_SENS_SM2 OK"
  $mmf.Dispose()
} catch { W "HWiNFO_SENS_SM2 not available: $($_.Exception.Message)" }

Sec 'Short re-check: % Processor Performance per core while idle-ish, 5 x 1 s (min/avg/max), plus total Processor Frequency'
try { $s = Get-Counter '\Processor Information(*)\% Processor Performance','\Processor Information(_Total)\Processor Frequency','\Processor Information(_Total)\% Processor Time' -SampleInterval 1 -MaxSamples 5 -ErrorAction SilentlyContinue
  $rows = foreach ($x in $s) { foreach ($c in $x.CounterSamples) { [pscustomobject]@{ P=($c.Path -replace '^\\\\[^\\]+',''); V=$c.CookedValue } } }
  $agg = $rows | Group-Object P | ForEach-Object { $m = $_.Group | Measure-Object V -Minimum -Maximum -Average; [pscustomobject]@{ Path=$_.Name; Min=[math]::Round($m.Minimum,1); Avg=[math]::Round($m.Average,1); Max=[math]::Round($m.Maximum,1) } }
  W ($agg | Format-Table -AutoSize)
  $perf = $rows | Where-Object { $_.P -match '% processor performance' -and $_.P -notmatch '_total' }
  W ("Across all logical CPUs x samples: max % Processor Performance = " + [math]::Round(($perf | Measure-Object V -Maximum).Maximum,1) + " (=> ~" + [math]::Round(3701*($perf | Measure-Object V -Maximum).Maximum/100,0) + " MHz)")
} catch { W "ERROR: $($_.Exception.Message)" }

"`nfollow-up 2 done $(Get-Date -Format o)" | Out-File $out -Append -Encoding utf8
