$out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\software-config.txt"
function Write-Sec($t) { "`r`n==================== $t ====================" | Out-File -FilePath $out -Append -Encoding utf8 }
function Write-Out($o) { $o | Out-String -Width 400 | Out-File -FilePath $out -Append -Encoding utf8 }

Write-Sec "INSTALLED PROGRAMS (uninstall keys HKLM, WOW6432Node, HKCU)"
$paths = @(
 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
)
$apps = foreach ($p in $paths) {
  try { Get-ItemProperty -Path $p -ErrorAction Stop | Where-Object { $_.DisplayName -and -not $_.SystemComponent -and -not $_.ParentKeyName } | ForEach-Object {
    [pscustomobject]@{ Hive=($p -split ':')[0] + $(if($p -match 'WOW6432'){'-WOW'}else{''}); Name=$_.DisplayName; Version=$_.DisplayVersion; Publisher=$_.Publisher; InstallDate=$_.InstallDate; SizeMB=$(if($_.EstimatedSize){[math]::Round($_.EstimatedSize/1024,0)}) } } } catch { Write-Out "failed $p : $($_.Exception.Message)" }
}
$apps = $apps | Sort-Object Name, Version -Unique
Write-Out ("Installed program entries (visible, deduped): {0}" -f @($apps).Count)
Write-Out ($apps | Sort-Object Name | Format-Table Hive, Name, Version, Publisher, InstallDate, SizeMB -AutoSize)

Write-Sec "INSTALLED PROGRAMS: heavy/background/known-problem pattern matches"
$pattern = '(?i)MSI Center|Dragon Center|Mystic Light|MSI SDK|Nahimic|SteelSeries|iCUE|Corsair|Armoury|ASUS|Aura|Razer|Synapse|NZXT|CAM|Logitech|G HUB|LGHUB|Alienware|Lighting|RGB|SignalRGB|OpenRGB|Wallpaper Engine|Overwolf|Discord|Steam|Epic Games|EA app|Origin|Ubisoft|Battle\.net|GOG|Xbox|GeForce Experience|NVIDIA App|ShadowPlay|Radeon|AMD Software|Afterburner|RivaTuner|RTSS|Norton|McAfee|Avast|AVG|Kaspersky|Bitdefender|ESET|Malwarebytes|Webroot|Trend Micro|Sophos|Avira|Panda|Comodo|Total ?AV|360 Total|CCleaner|IObit|Advanced SystemCare|Driver Booster|Driver Easy|DriverPack|Driver ?Updater|Registry|Optimizer|PC Cleaner|Reimage|Restoro|Wise Care|Glary|Auslogics|Ashampoo|Speed ?Up|Booster|WinZip|Dropbox|OneDrive|Google Drive|iCloud|Box|pCloud|Backblaze|Acronis|Macrium|Intel.*(Driver|Support|Optane|Rapid)|Killer|Realtek|Dolby|Sonic|DTS|Waves|Seagate|DiscWizard|Toolkit|VirtualBox|VMware|Hyper-V|Docker|WSL|BlueStacks|Nox|LDPlayer|TeamViewer|AnyDesk|Parsec|Spotify|Teams|Zoom|Slack|Adobe|Creative Cloud|HWiNFO|HWMonitor|CPU-Z|GPU-Z|AIDA|Ryzen Master|XTU|ThrottleStop'
Write-Out ($apps | Where-Object { $_.Name -match $pattern -or $_.Publisher -match '(?i)Micro-Star|MSI|Corsair|Razer|NZXT|ASUSTeK|IObit|Piriform|Overwolf' } | Sort-Object Name | Format-Table Name, Version, Publisher, InstallDate -AutoSize)

Write-Sec "APPX: count of installed packages for current user (non-framework)"
try { $ax = Get-AppxPackage -ErrorAction Stop; Write-Out ("Appx packages (current user): {0}; non-Microsoft publisher: {1}" -f $ax.Count, @($ax | Where-Object { $_.Publisher -notmatch 'Microsoft' -and -not $_.IsFramework }).Count); Write-Out ($ax | Where-Object { $_.Publisher -notmatch 'Microsoft' -and -not $_.IsFramework } | Select-Object Name, Version | Sort-Object Name | Format-Table -AutoSize) } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "SECURITY: Get-MpComputerStatus"
try { Write-Out (Get-MpComputerStatus -ErrorAction Stop | Select-Object AMRunningMode, AMServiceEnabled, AntivirusEnabled, RealTimeProtectionEnabled, BehaviorMonitorEnabled, IoavProtectionEnabled, OnAccessProtectionEnabled, IsTamperProtected, AntivirusSignatureLastUpdated, AntivirusSignatureAge, AntivirusSignatureVersion, AMProductVersion, AMEngineVersion, QuickScanEndTime, QuickScanAge, FullScanEndTime, FullScanAge, NISEnabled, ComputerState | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
Write-Sec "SECURITY: Get-MpPreference (selected, exclusions count)"
try { $mp = Get-MpPreference -ErrorAction Stop; Write-Out ("ExclusionPath count: {0}; ExclusionProcess count: {1}; ExclusionExtension count: {2}; ScanScheduleDay: {3}; ScanScheduleTime: {4}; ScanAvgCPULoadFactor: {5}; DisableRealtimeMonitoring: {6}; EnableControlledFolderAccess: {7}" -f @($mp.ExclusionPath).Count, @($mp.ExclusionProcess).Count, @($mp.ExclusionExtension).Count, $mp.ScanScheduleDay, $mp.ScanScheduleTime, $mp.ScanAvgCPULoadFactor, $mp.DisableRealtimeMonitoring, $mp.EnableControlledFolderAccess); Write-Out ("ExclusionPath values: {0}" -f (($mp.ExclusionPath) -join '; ')) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
Write-Sec "SECURITY: Get-MpThreatDetection (recent)"
try { Write-Out (Get-MpThreatDetection -ErrorAction Stop | Sort-Object InitialDetectionTime -Descending | Select-Object -First 10 InitialDetectionTime, ThreatID, ActionSuccess, Resources | Format-Table -AutoSize -Wrap) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { Write-Out (Get-MpThreat -ErrorAction Stop | Select-Object -First 10 ThreatName, SeverityID, IsActive, DidThreatExecute | Format-Table -AutoSize) } catch { Write-Out "Get-MpThreat FAILED: $($_.Exception.Message)" }

Write-Sec "SECURITY: SecurityCenter2 AntiVirusProduct / FirewallProduct / AntiSpywareProduct"
foreach ($cls in 'AntiVirusProduct','AntiSpywareProduct','FirewallProduct') {
  try { $r = Get-CimInstance -Namespace root\SecurityCenter2 -ClassName $cls -ErrorAction Stop; Write-Out "--- $cls"; Write-Out ($r | ForEach-Object { $s = [int]$_.productState; [pscustomobject]@{ Name=$_.displayName; productState=('0x{0:X6}' -f $s); Exe=$_.pathToSignedProductExe; Timestamp=$_.timestamp } } | Format-Table -AutoSize -Wrap) } catch { Write-Out "$cls FAILED: $($_.Exception.Message)" }
}

Write-Sec "SECURITY: VBS / HVCI (Win32_DeviceGuard)"
try { $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop; Write-Out ($dg | Select-Object VirtualizationBasedSecurityStatus, @{n='SecurityServicesRunning';e={$_.SecurityServicesRunning -join ','}}, @{n='SecurityServicesConfigured';e={$_.SecurityServicesConfigured -join ','}}, @{n='AvailableSecurityProperties';e={$_.AvailableSecurityProperties -join ','}}, @{n='RequiredSecurityProperties';e={$_.RequiredSecurityProperties -join ','}}, CodeIntegrityPolicyEnforcementStatus, UsermodeCodeIntegrityPolicyEnforcementStatus, VirtualMachineIsolation, SmmIsolationLevel | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
Write-Sec "SECURITY: HVCI registry (read-only)"
foreach ($k in 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard','HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity','HKLM:\SYSTEM\CurrentControlSet\Control\Lsa') {
  Write-Out "--- $k"; try { $p = Get-ItemProperty $k -ErrorAction Stop; $p.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' -and $_.Name -match '(?i)Enable|VBS|Lsa|RunAsPPL|Require|Locked|WasEnabled' } | ForEach-Object { Write-Out ("  {0} = {1}" -f $_.Name, ($_.Value -join ',')) } } catch { Write-Out "  failed: $($_.Exception.Message)" }
}
Write-Sec "HYPERVISOR: Win32_ComputerSystem HypervisorPresent, bcdedit unavailable without admin"
try { Write-Out (Get-CimInstance Win32_ComputerSystem | Select-Object HypervisorPresent, Manufacturer, Model, TotalPhysicalMemory | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { Write-Out (Get-CimInstance Win32_Processor | Select-Object Name, VirtualizationFirmwareEnabled, VMMonitorModeExtensions, SecondLevelAddressTranslationExtensions | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
