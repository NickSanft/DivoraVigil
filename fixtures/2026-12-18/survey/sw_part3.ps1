$out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\software-config.txt"
function Write-Sec($t) { "`r`n==================== $t ====================" | Out-File -FilePath $out -Append -Encoding utf8 }
function Write-Out($o) { $o | Out-String -Width 400 | Out-File -FilePath $out -Append -Encoding utf8 }

Write-Sec "WINDOWS UPDATE: Get-HotFix (sorted, latest 20)"
try { $hf = Get-HotFix -ErrorAction Stop; Write-Out ("Hotfix count: {0}" -f $hf.Count); Write-Out ($hf | Sort-Object { try { [datetime]$_.InstalledOn } catch { [datetime]::MinValue } } -Descending | Select-Object -First 20 HotFixID, Description, InstalledOn, InstalledBy | Format-Table -AutoSize) } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "WINDOWS UPDATE: Microsoft.Update.Session history (COM, last 25)"
try {
  $s = New-Object -ComObject Microsoft.Update.Session
  $se = $s.CreateUpdateSearcher()
  $n = $se.GetTotalHistoryCount()
  Write-Out "History count: $n"
  $hist = $se.QueryHistory(0, [Math]::Min(40,$n))
  Write-Out ($hist | Select-Object Date, @{n='Result';e={ switch($_.ResultCode){0{'NotStarted'}1{'InProgress'}2{'Succeeded'}3{'SucceededWithErrors'}4{'Failed'}5{'Aborted'}default{$_}} }}, @{n='HResult';e={'0x{0:X8}' -f $_.HResult}}, Title | Format-Table -AutoSize -Wrap)
} catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "WINDOWS UPDATE: OS build info"
try { $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop; Write-Out ("ProductName={0}; DisplayVersion={1}; CurrentBuild={2}.{3}; EditionID={4}; InstallDate={5}" -f $cv.ProductName, $cv.DisplayVersion, $cv.CurrentBuild, $cv.UBR, $cv.EditionID, ([DateTimeOffset]::FromUnixTimeSeconds($cv.InstallDate).LocalDateTime)) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { Write-Out (Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber, InstallDate, LastBootUpTime, @{n='UptimeHours';e={[math]::Round(((Get-Date)-$_.LastBootUpTime).TotalHours,1)}} | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "PENDING REBOOT indicators (read-only)"
$checks = @(
 @{n='CBS RebootPending'; k='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'},
 @{n='CBS RebootInProgress'; k='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootInProgress'},
 @{n='CBS PackagesPending'; k='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\PackagesPending'},
 @{n='WU RebootRequired'; k='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'},
 @{n='WU PostRebootReporting'; k='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\PostRebootReporting'},
 @{n='WU Orchestrator RebootRequired'; k='HKLM:\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\RebootRequired'},
 @{n='ServerManager CurrentRebootAttempts'; k='HKLM:\SOFTWARE\Microsoft\ServerManager\CurrentRebootAttempts'}
)
foreach ($c in $checks) { Write-Out ("{0}: {1}" -f $c.n, (Test-Path $c.k)) }
try { $pfro = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction Stop).PendingFileRenameOperations; Write-Out ("PendingFileRenameOperations entries: {0}" -f @($pfro | Where-Object { $_ }).Count); Write-Out (($pfro | Where-Object { $_ } | Select-Object -First 20) -join "`r`n") } catch { Write-Out "PendingFileRenameOperations: not present ($($_.Exception.Message))" }
try { $rn = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' -ErrorAction Stop; Write-Out "HKLM RunOnce present (see startup section)" } catch {}
try { $ucn = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ActiveComputerName' -ErrorAction Stop; $pcn = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\ComputerName\ComputerName' -ErrorAction Stop; Write-Out ("ComputerName rename pending: {0}" -f ($ucn.ComputerName -ne $pcn.ComputerName)) } catch { Write-Out "ComputerName check failed: $($_.Exception.Message)" }
try { $ux = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' -ErrorAction Stop; Write-Out ("WU UX Settings: ActiveHoursStart={0} ActiveHoursEnd={1} PauseUpdatesExpiryTime={2} PauseFeatureUpdatesEndTime={3}" -f $ux.ActiveHoursStart, $ux.ActiveHoursEnd, $ux.PauseUpdatesExpiryTime, $ux.PauseFeatureUpdatesEndTime) } catch { Write-Out "WU UX Settings failed: $($_.Exception.Message)" }

Write-Sec "PROBLEM DEVICES: Win32_PnPEntity ConfigManagerErrorCode != 0"
try { $pd = Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.ConfigManagerErrorCode -ne 0 }; Write-Out ("Problem devices: {0}" -f @($pd).Count); Write-Out ($pd | Select-Object Name, PNPClass, ConfigManagerErrorCode, Status, Present, DeviceID | Format-Table -AutoSize -Wrap) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
Write-Sec "PROBLEM DEVICES: Get-PnpDevice -PresentOnly Status != OK"
try { Write-Out (Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { $_.Status -ne 'OK' } | Select-Object Status, Class, FriendlyName, Problem, InstanceId | Format-Table -AutoSize -Wrap) } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "DRIVERS: Win32_PnPSignedDriver non-Microsoft"
try {
  $drv = Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object { $_.DriverProviderName -and $_.DriverProviderName -notmatch '^Microsoft' -and $_.DeviceName }
  $cut = (Get-Date).AddYears(-3)
  Write-Out ("Non-Microsoft driver entries: {0}; older than 3y ({1:yyyy-MM-dd}): {2}" -f @($drv).Count, $cut, @($drv | Where-Object { $_.DriverDate -and $_.DriverDate -lt $cut }).Count)
  Write-Out "--- Non-Microsoft drivers older than 3 years"
  Write-Out ($drv | Where-Object { $_.DriverDate -and $_.DriverDate -lt $cut } | Sort-Object DriverDate | Select-Object @{n='Date';e={$_.DriverDate.ToString('yyyy-MM-dd')}}, DriverVersion, DriverProviderName, DeviceClass, DeviceName, InfName | Format-Table -AutoSize -Wrap)
  Write-Out "--- Key class drivers (Display, Net, Media, SCSIAdapter, HDC, System(Intel), USB, Bluetooth) - all dates"
  Write-Out ($drv | Where-Object { $_.DeviceClass -match 'DISPLAY|NET|MEDIA|SCSIADAPTER|HDC|BLUETOOTH|USB' -or ($_.DeviceClass -eq 'SYSTEM' -and $_.DriverProviderName -match 'Intel') } | Sort-Object DeviceClass, DeviceName | Select-Object DeviceClass, @{n='Date';e={if($_.DriverDate){$_.DriverDate.ToString('yyyy-MM-dd')}}}, DriverVersion, DriverProviderName, DeviceName | Format-Table -AutoSize -Wrap)
} catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "BIOS / BOARD"
try { Write-Out (Get-CimInstance Win32_BIOS | Select-Object Manufacturer, SMBIOSBIOSVersion, Version, ReleaseDate, SerialNumber | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { Write-Out (Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer, Product, Version | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { Write-Out (Get-CimInstance Win32_Processor | Select-Object Name, Revision, Stepping, Caption, MaxClockSpeed, CurrentClockSpeed, NumberOfCores, NumberOfLogicalProcessors | Format-List) } catch { Write-Out "FAILED: $($_.Exception.Message)" }
try { $cpuK = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -ErrorAction Stop; $u = $cpuK.'Update Revision'; Write-Out ("Microcode Update Revision bytes: {0}" -f (($u | ForEach-Object { '{0:X2}' -f $_ }) -join ' ')) } catch { Write-Out "Microcode revision read failed: $($_.Exception.Message)" }
