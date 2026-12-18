$out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\software-config.txt"
function Write-Sec($t) { "`r`n==================== $t ====================" | Out-File -FilePath $out -Append -Encoding utf8 }
function Write-Out($o) { $o | Out-String -Width 400 | Out-File -FilePath $out -Append -Encoding utf8 }
function Get-RegVal($k, $n) { try { (Get-ItemProperty -Path $k -Name $n -ErrorAction Stop).$n } catch { '<not set>' } }

Write-Sec "GAMING / UX SETTINGS"
Write-Out ("Game Mode AutoGameModeEnabled (HKCU\Software\Microsoft\GameBar): {0}  (not set => default ON)" -f (Get-RegVal 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled'))
Write-Out ("Game Mode AllowAutoGameMode: {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode'))
Write-Out ("Game Bar UseNexusForGameBarEnabled: {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled'))
Write-Out ("Game DVR AppCaptureEnabled (HKCU GameDVR): {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled'))
Write-Out ("GameDVR_Enabled (HKCU System\GameConfigStore): {0}" -f (Get-RegVal 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled'))
Write-Out ("HwSchMode (HAGS, 2=on 1=off): {0}" -f (Get-RegVal 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'))
Write-Out ("Fast Startup HiberbootEnabled: {0}" -f (Get-RegVal 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled'))
Write-Out ("HibernateEnabled: {0}" -f (Get-RegVal 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled'))
Write-Out ("Visual effects VisualFXSetting (0=let Windows choose,1=appearance,2=performance,3=custom): {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting'))
Write-Out ("Transparency EnableTransparency: {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency'))
Write-Out ("MenuShowDelay: {0}" -f (Get-RegVal 'HKCU:\Control Panel\Desktop' 'MenuShowDelay'))
Write-Out ("Background apps GlobalUserDisabled: {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled'))
Write-Out ("Storage Sense (01): {0}" -f (Get-RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy' '01'))
Write-Out ("Memory compression / paging: PagingFiles = {0}" -f ((Get-RegVal 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'PagingFiles') -join ';'))
Write-Out ("SysMain service: {0}" -f ((Get-Service SysMain -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Status)/$($_.StartType)" })))
Write-Out ("WSearch service: {0}" -f ((Get-Service WSearch -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Status)/$($_.StartType)" })))
Write-Sec "POWER PLAN (read-only: powercfg /getactivescheme, /list)"
Write-Out (powercfg /getactivescheme 2>&1)
Write-Out (powercfg /list 2>&1)
Write-Sec "Power throttling / core parking indicators (read-only)"
Write-Out ("PowerThrottlingOff: {0}" -f (Get-RegVal 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff'))

Write-Sec "PROCESSES: totals"
$procs = Get-Process
Write-Out ("Total processes: {0}; total threads: {1}; total handles: {2}" -f $procs.Count, ($procs | ForEach-Object { $_.Threads.Count } | Measure-Object -Sum).Sum, ($procs | Measure-Object Handles -Sum).Sum)
$cim = Get-CimInstance Win32_Process
$os = Get-CimInstance Win32_OperatingSystem
Write-Out ("RAM total {0:N1} GB, free {1:N1} GB, commit used {2:N1} GB of {3:N1} GB" -f ($os.TotalVisibleMemorySize/1MB), ($os.FreePhysicalMemory/1MB), (($os.TotalVirtualMemorySize-$os.FreeVirtualMemory)/1MB), ($os.TotalVirtualMemorySize/1MB))
$withPath = $cim | Where-Object { $_.ExecutablePath }
Write-Out ("Processes with readable ExecutablePath (non-admin): {0} of {1}" -f @($withPath).Count, $cim.Count)
$user3p = $withPath | Where-Object { $_.ExecutablePath -notmatch '(?i)^C:\\Windows\\' }
Write-Out ("Processes running from outside C:\Windows (user-installed / 3rd party): {0}" -f @($user3p).Count)

Write-Sec "PROCESSES: grouped by name (top 40 by total working set)"
Write-Out ($procs | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ Name=$_.Name; Count=$_.Count; WS_MB=[math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum)/1MB,0); Private_MB=[math]::Round((($_.Group | Measure-Object PrivateMemorySize64 -Sum).Sum)/1MB,0); CPUsec=[math]::Round((($_.Group | Measure-Object CPU -Sum).Sum),0) } } | Sort-Object WS_MB -Descending | Select-Object -First 40 | Format-Table -AutoSize)

Write-Sec "PROCESSES: browsers (count and memory)"
$br = $procs | Where-Object { $_.ProcessName -match '^(chrome|msedge|firefox|brave|opera|vivaldi|msedgewebview2|arc)$' }
Write-Out ($br | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ Browser=$_.Name; Processes=$_.Count; WS_MB=[math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum)/1MB,0); Private_MB=[math]::Round((($_.Group | Measure-Object PrivateMemorySize64 -Sum).Sum)/1MB,0) } } | Format-Table -AutoSize)
# renderer count from command line (tabs-ish)
$brc = $cim | Where-Object { $_.Name -match '^(chrome|msedge|brave|firefox)\.exe$' }
Write-Out ($brc | Group-Object Name | ForEach-Object { $g=$_.Group; [pscustomobject]@{ Exe=$_.Name; Total=$g.Count; Renderers=@($g | Where-Object { $_.CommandLine -match '--type=renderer' -and $_.CommandLine -notmatch 'extension-process' }).Count; Extensions=@($g | Where-Object { $_.CommandLine -match 'extension-process' }).Count; GPU=@($g | Where-Object { $_.CommandLine -match '--type=gpu-process' }).Count; FirefoxContent=@($g | Where-Object { $_.CommandLine -match '-contentproc' -and $_.CommandLine -match 'tab' }).Count; CmdLineReadable=@($g | Where-Object { $_.CommandLine }).Count } } | Format-Table -AutoSize)

Write-Sec "PROCESSES: 3rd-party (outside C:\Windows), grouped by exe path, sorted by working set"
Write-Out ($user3p | Group-Object ExecutablePath | ForEach-Object { [pscustomobject]@{ Count=$_.Count; WS_MB=[math]::Round((($_.Group | Measure-Object WorkingSetSize -Sum).Sum)/1MB,0); Path=$_.Name } } | Sort-Object WS_MB -Descending | Format-Table -AutoSize -Wrap)

Write-Sec "PROCESSES: CPU sample (5 s, Get-Counter Process % Processor Time top 15)"
try { $c = Get-Counter '\Process(*)\% Processor Time' -SampleInterval 5 -MaxSamples 1 -ErrorAction Stop; Write-Out ($c.CounterSamples | Where-Object { $_.InstanceName -notin '_total','idle' } | Sort-Object CookedValue -Descending | Select-Object -First 15 InstanceName, @{n='CPU%_of_one_core';e={[math]::Round($_.CookedValue,1)}} | Format-Table -AutoSize) } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "PROCESSES: elevated/other-session processes without readable path (names only)"
Write-Out (($cim | Where-Object { -not $_.ExecutablePath } | Select-Object -ExpandProperty Name | Sort-Object -Unique) -join ', ')
