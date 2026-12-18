$out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\software-config.txt"
function Write-Sec($t) { "`r`n==================== $t ====================" | Out-File -FilePath $out -Append -Encoding utf8 }
function Write-Out($o) { $o | Out-String -Width 400 | Out-File -FilePath $out -Append -Encoding utf8 }
function Get-RegVal($k, $n) { try { (Get-ItemProperty -Path $k -Name $n -ErrorAction Stop).$n } catch { '<not set>' } }

Write-Sec "FOLLOW-UP: CPU sample via Get-Process delta (10 s), top 20"
$a = @{}; Get-Process | ForEach-Object { if ($_.CPU -ne $null) { $a["$($_.Id)"] = $_.CPU } }
Start-Sleep -Seconds 10
$rows = Get-Process | ForEach-Object { if ($_.CPU -ne $null -and $a.ContainsKey("$($_.Id)")) { [pscustomobject]@{ Name=$_.ProcessName; Id=$_.Id; CPU_pct_total=[math]::Round((($_.CPU - $a["$($_.Id)"]) / 10 / 20) * 100, 2); CPUsec_10s=[math]::Round($_.CPU - $a["$($_.Id)"],2) } } }
Write-Out ($rows | Sort-Object CPUsec_10s -Descending | Select-Object -First 20 | Format-Table -AutoSize)
Write-Out "Note: elevated/system processes have CPU=null for non-admin and are excluded from this sample."

Write-Sec "FOLLOW-UP: Get-Counter Process % Processor Time with invalid samples tolerated (5 s)"
try { $c = Get-Counter '\Process(*)\% Processor Time' -SampleInterval 5 -MaxSamples 1 -ErrorAction SilentlyContinue; Write-Out ($c.CounterSamples | Where-Object { $_.Status -eq 0 -and $_.InstanceName -notin '_total','idle' } | Sort-Object CookedValue -Descending | Select-Object -First 20 InstanceName, @{n='CPU%_of_one_core';e={[math]::Round($_.CookedValue,1)}} | Format-Table -AutoSize) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { $t = Get-Counter '\Processor(_Total)\% Processor Time','\System\Processor Queue Length','\Processor(_Total)\% DPC Time','\Processor(_Total)\% Interrupt Time' -SampleInterval 2 -MaxSamples 3 -ErrorAction Stop; Write-Out ($t.CounterSamples | Select-Object Path, @{n='Value';e={[math]::Round($_.CookedValue,2)}} | Format-Table -AutoSize) } catch { Write-Out "Total counters FAILED: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP: vendor process groups (by name pattern) - count and working set"
$procs = Get-Process
$groups = [ordered]@{ 'Razer'='^(Rz|Razer|CefSharp|GameManagerService)'; 'NVIDIA'='^(nv|NV)'; 'Thermaltake/TT RGB/LibHWInfo'='^(TT RGB|LibHWInfo|Tt)'; 'Creative'='^(CT|Creative|CtxSvc)'; 'Focusrite'='^(Focusrite|ControlServer)'; 'Logitech'='^(logi|LGHUB)'; 'Chrome'='^chrome$'; 'Edge+WebView2'='^msedge'; 'Steam'='^steam'; 'Dropbox'='^(Dropbox|DbxSvc)'; 'OneDrive'='^OneDrive'; 'JetBrains'='^(jetbrains|pycharm)'; 'Claude'='^(claude|cowork)'; 'Office'='^(OfficeClickToRun|AppVShNotify)'; 'Defender'='^(MsMpEng|NisSrv|MpDefender|DefenderAi|SecurityHealth)'; 'WSL/HyperV'='^(vmcompute|wslservice|vmmem|vmwp)' }
$g = foreach ($k in $groups.Keys) { $m = $procs | Where-Object { $_.ProcessName -match $groups[$k] }; [pscustomobject]@{ Vendor=$k; Procs=@($m).Count; WS_MB=[math]::Round((($m | Measure-Object WorkingSet64 -Sum).Sum)/1MB,0); Names=(($m.ProcessName | Sort-Object -Unique) -join ', ') } }
Write-Out ($g | Format-Table -AutoSize -Wrap)

Write-Sec "FOLLOW-UP: parent process of LibHWInfo / TT RGB Plus / Rz* (Win32_Process)"
$cim = Get-CimInstance Win32_Process
$byId = @{}; $cim | ForEach-Object { $byId[[int]$_.ProcessId] = $_ }
Write-Out ($cim | Where-Object { $_.Name -match 'LibHWInfo|TT RGB|Thermaltake|GLOW|Rz|logi_|SBCommand|Creative|Steam|Discord|Dropbox|Epic' } | Select-Object Name, ProcessId, ParentProcessId, @{n='Parent';e={ $p = $byId[[int]$_.ParentProcessId]; if ($p) { $p.Name } }}, CreationDate | Format-Table -AutoSize)

Write-Sec "FOLLOW-UP: TT RGB Plus scheduled task + files"
try { $tt = Get-ScheduledTask -TaskName 'TT RGB Plus' -ErrorAction Stop; Write-Out ("RunLevel={0}; UserId={1}; Action={2} {3}; WorkingDir={4}" -f $tt.Principal.RunLevel, $tt.Principal.UserId, $tt.Actions[0].Execute, $tt.Actions[0].Arguments, $tt.Actions[0].WorkingDirectory) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
Write-Out ("Start_TTRGBPlus.bat exists: {0}" -f (Test-Path 'C:\Program Files\Tt\TT RGB Plus\Start_TTRGBPlus.bat'))
try { Write-Out (Get-ChildItem 'C:\Program Files\Tt\TT RGB Plus' -ErrorAction Stop | Where-Object { $_.Extension -in '.exe','.bat','.sys' } | Select-Object Name, Length, LastWriteTime | Format-Table -AutoSize) } catch { Write-Out "dir failed: $($_.Exception.Message)" }
try { $lh = Get-ChildItem -Path 'C:\Program Files\Tt','C:\Program Files (x86)\Thermaltake','C:\Program Files (x86)\InWin','C:\Program Files (x86)\Razer' -Recurse -Filter 'LibHWInfo*' -ErrorAction SilentlyContinue | Select-Object -First 5 FullName, Length, LastWriteTime; Write-Out $lh } catch {}
try { Write-Out (Get-ScheduledTask -TaskName 'AdobeAAMUpdater*' -ErrorAction Stop | ForEach-Object { "Adobe task action exists: " + (Test-Path $_.Actions[0].Execute) + " -> " + $_.Actions[0].Execute }) } catch { Write-Out "Adobe task check failed: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP: kernel drivers from 3rd parties loaded (Win32_SystemDriver running, path not \Windows\System32\drivers MS-signed is unknown; list non-Microsoft by name heuristics)"
try {
  $sd = Get-CimInstance Win32_SystemDriver -ErrorAction Stop | Where-Object { $_.State -eq 'Running' }
  Write-Out ("Running kernel drivers: {0}" -f @($sd).Count)
  $susp = $sd | Where-Object { $_.Name -match '(?i)^(rz|razer|tt|thermal|glow|inwin|winring|winio|cpuz|hwinfo|libhwinfo|aida|gdrv|asus|msi|nt(io|IOLib)|rtcore|wdcsam|ene|mslo|corsair|cam|nzxt|ctaud|ctx|creative|focusrite|fcb|ftdi|nahimic|vgk|easyanticheat|BEDaisy|faceit|vmx|vbox|hyperv|wintun|tap|npcap|equalizer|apo|wacom|steam|xvdd|logi)' -or $_.PathName -notmatch '(?i)\\Windows\\System32\\(drivers|DriverStore)' }
  Write-Out ($susp | Select-Object Name, DisplayName, StartMode, PathName | Sort-Object Name | Format-Table -AutoSize -Wrap)
} catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP: Windows optional features (Win32_OptionalFeature, hypervisor-related)"
try { Write-Out (Get-CimInstance Win32_OptionalFeature -ErrorAction Stop | Where-Object { $_.Name -match 'Hyper-V|VirtualMachinePlatform|HypervisorPlatform|Containers|Subsystem-Linux|Sandbox|Windows-Defender-ApplicationGuard' } | Select-Object Name, @{n='State';e={ switch($_.InstallState){1{'Enabled'}2{'Disabled'}3{'Absent'}default{$_}} }} | Format-Table -AutoSize) } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP: microcode revision (current and previous/BIOS)"
try { $k = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -ErrorAction Stop; foreach ($n in 'Update Revision','Previous Update Revision') { $b = [byte[]]$k.$n; Write-Out ("{0}: len={1} bytes={2}" -f $n, $b.Length, (($b | ForEach-Object { '{0:X2}' -f $_ }) -join ' ')) } ; Write-Out ("ProcessorNameString={0}; Identifier={1}; ~MHz={2}" -f $k.ProcessorNameString, $k.Identifier, $k.'~MHz') } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP: Game DVR / Game Bar / HAGS / power"
Write-Out ("HistoricalCaptureEnabled (background recording): {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled'))
Write-Out ("AudioCaptureEnabled: {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AudioCaptureEnabled'))
Write-Out ("Policy AllowGameDVR: {0}" -f (Get-RegVal 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'))
try { $gb = Get-AppxPackage Microsoft.XboxGamingOverlay -ErrorAction Stop; Write-Out ("Xbox Game Bar installed: {0}" -f $gb.Version) } catch {}
Write-Out "--- powercfg /a"
Write-Out (powercfg /a 2>&1)
Write-Out "--- powercfg /query active scheme processor min/max state (SUB_PROCESSOR PROCTHROTTLEMIN/MAX)"
Write-Out (powercfg /query SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 2>&1)
Write-Out (powercfg /query SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMAX 2>&1)
Write-Out "--- PCIe link state power management"
Write-Out (powercfg /query SCHEME_CURRENT SUB_PCIEXPRESS ASPM 2>&1)

Write-Sec "FOLLOW-UP: Windows Update policy keys (read-only)"
foreach ($k in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate','HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU','HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings') { Write-Out "--- $k"; try { $p = Get-ItemProperty $k -ErrorAction Stop; $p.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { Write-Out ("  {0} = {1}" -f $_.Name, $_.Value) } } catch { Write-Out "  (not present)" } }

Write-Sec "FOLLOW-UP: PendingFileRenameOperations grouped by top folder"
try { $pfro = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction Stop).PendingFileRenameOperations | Where-Object { $_ }; Write-Out ($pfro | ForEach-Object { ($_ -replace '^\*\d\\\?\?\\','' -replace '^\\\?\?\\','') } | ForEach-Object { ($_ -split '\\')[0..[Math]::Min(3, ($_ -split '\\').Count-1)] -join '\' } | Group-Object | Sort-Object Count -Descending | Select-Object Count, Name | Format-Table -AutoSize -Wrap) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { $smk = Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'; Write-Out "Session Manager key read ok" } catch {}

Write-Sec "FOLLOW-UP: Service Control Manager crash/fail events last 14 days (System log 7000,7009,7011,7022,7023,7024,7031,7034,7043)"
try { $ev = Get-WinEvent -FilterHashtable @{ LogName='System'; ProviderName='Service Control Manager'; Id=7000,7009,7011,7022,7023,7024,7031,7034,7043; StartTime=(Get-Date).AddDays(-14) } -ErrorAction Stop; Write-Out ("Events: {0}" -f @($ev).Count); Write-Out ($ev | Group-Object Id, { ($_.Properties[0].Value) } | Sort-Object Count -Descending | Select-Object -First 25 Count, Name | Format-Table -AutoSize -Wrap) } catch { Write-Out "FAILED/none: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP: Application Error / Hang (1000/1002) last 30 days grouped by app (light, for 3rd-party software attribution)"
try { $ae = Get-WinEvent -FilterHashtable @{ LogName='Application'; Id=1000,1002; StartTime=(Get-Date).AddDays(-30) } -ErrorAction Stop; Write-Out ("Events: {0}" -f @($ae).Count); Write-Out ($ae | Group-Object Id, { $_.Properties[0].Value } | Sort-Object Count -Descending | Select-Object -First 20 Count, Name | Format-Table -AutoSize -Wrap) } catch { Write-Out "FAILED/none: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP: old/EOL runtimes and dev tools on disk (versions from uninstall keys - see list above); file versions of a few binaries"
foreach ($f in 'C:\Program Files\7-Zip\7z.exe','C:\Program Files\PuTTY\putty.exe','C:\Program Files (x86)\WinSCP\WinSCP.exe','C:\Program Files\VideoLAN\VLC\vlc.exe','C:\Program Files (x86)\Notepad++\notepad++.exe','C:\Program Files\Microsoft VS Code\Code.exe','C:\Users\USER\AppData\Local\Programs\Microsoft VS Code\Code.exe') { if (Test-Path $f) { $v = (Get-Item $f).VersionInfo; Write-Out ("{0}: FileVersion={1} ProductVersion={2}" -f $f, $v.FileVersion, $v.ProductVersion) } else { Write-Out ("{0}: not found" -f $f) } }

Write-Sec "FOLLOW-UP: Startup impact hints - Explorer StartupApproved leftovers (approved entries with no matching Run value)"
$runNames = @()
foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') { try { $runNames += (Get-ItemProperty $k -ErrorAction Stop).PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object Name } catch {} }
foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run','HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run','HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32') { try { (Get-ItemProperty $k -ErrorAction Stop).PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' -and $_.Name -notin $runNames } | ForEach-Object { Write-Out ("Orphan approval entry: {0} in {1}" -f $_.Name, $k) } } catch {} }
