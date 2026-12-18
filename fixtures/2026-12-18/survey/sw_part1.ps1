$out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\software-config.txt"
function Write-Sec($t) { "`r`n==================== $t ====================" | Out-File -FilePath $out -Append -Encoding utf8 }
function Write-Out($o) { $o | Out-String -Width 400 | Out-File -FilePath $out -Append -Encoding utf8 }

"Software-config survey run at $(Get-Date -Format o) as $env:USERNAME (elevated: $(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)))" | Out-File -FilePath $out -Encoding utf8

Write-Sec "STARTUP: Win32_StartupCommand"
try { Write-Out (Get-CimInstance Win32_StartupCommand -ErrorAction Stop | Select-Object Name, Location, User, Command | Format-Table -AutoSize -Wrap) } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "STARTUP: Run / RunOnce registry keys"
$runKeys = @(
 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce',
 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
 'HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce',
 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run',
 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce'
)
foreach ($k in $runKeys) {
  Write-Out "--- $k"
  try {
    $p = Get-ItemProperty -Path $k -ErrorAction Stop
    $p.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { Write-Out ("  {0} = {1}" -f $_.Name, $_.Value) }
  } catch { Write-Out "  (not present or failed: $($_.Exception.Message))" }
}

Write-Sec "STARTUP: StartupApproved (enabled/disabled state; first byte 02/06=enabled, 03/07=disabled)"
$saKeys = @(
 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run',
 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32',
 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder',
 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run',
 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32',
 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
)
foreach ($k in $saKeys) {
  Write-Out "--- $k"
  try {
    $p = Get-ItemProperty -Path $k -ErrorAction Stop
    $p.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object {
      $b = [byte[]]$_.Value
      $state = 'unknown'
      if ($b.Length -gt 0) { if (($b[0] -band 1) -eq 0) { $state = 'ENABLED' } else { $state = 'DISABLED' } }
      $when = ''
      if ($b.Length -ge 12 -and $state -eq 'DISABLED') { try { $ft = [BitConverter]::ToInt64($b,4); if ($ft -gt 0) { $when = [DateTime]::FromFileTime($ft).ToString('yyyy-MM-dd') } } catch {} }
      Write-Out ("  [{0}] {1} {2}" -f $state, $_.Name, $when)
    }
  } catch { Write-Out "  (not present or failed: $($_.Exception.Message))" }
}

Write-Sec "STARTUP: shell:startup folders"
$folders = @([Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('CommonStartup'))
foreach ($f in $folders) { Write-Out "--- $f"; try { Write-Out (Get-ChildItem -LiteralPath $f -Force -ErrorAction Stop | Select-Object Name, LastWriteTime, Length | Format-Table -AutoSize) } catch { Write-Out "  failed: $($_.Exception.Message)" } }

Write-Sec "SERVICES: running, non-Windows path"
try {
  $svc = Get-CimInstance Win32_Service -ErrorAction Stop
  Write-Out ("Total services: {0}; Running: {1}; Auto start: {2}" -f $svc.Count, ($svc | Where-Object State -eq 'Running').Count, ($svc | Where-Object StartMode -eq 'Auto').Count)
  $nonMs = $svc | Where-Object { $_.State -eq 'Running' -and $_.PathName -and ($_.PathName -notmatch '(?i)^"?C:\\WINDOWS\\') }
  Write-Out ("Running non-C:\Windows services: {0}" -f @($nonMs).Count)
  Write-Out ($nonMs | Sort-Object Name | Select-Object Name, DisplayName, StartMode, ProcessId, PathName | Format-Table -AutoSize -Wrap)
  Write-Sec "SERVICES: auto-start non-Windows services that are NOT running (stopped/failed)"
  Write-Out ($svc | Where-Object { $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' -and $_.PathName -and ($_.PathName -notmatch '(?i)^"?C:\\WINDOWS\\') } | Select-Object Name, DisplayName, State, ExitCode, PathName | Format-Table -AutoSize -Wrap)
  Write-Sec "SERVICES: auto-start services (any path) stopped with nonzero exit code"
  Write-Out ($svc | Where-Object { $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' -and $_.ExitCode -ne 0 } | Select-Object Name, DisplayName, State, ExitCode, DelayedAutoStart | Format-Table -AutoSize -Wrap)
} catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "SCHEDULED TASKS: non-Microsoft, enabled"
try {
  $tasks = Get-ScheduledTask -ErrorAction Stop
  Write-Out ("Total tasks: {0}; non-\Microsoft\: {1}" -f $tasks.Count, @($tasks | Where-Object { $_.TaskPath -notlike '\Microsoft\*' }).Count)
  $nm = $tasks | Where-Object { $_.TaskPath -notlike '\Microsoft\*' -and $_.State -ne 'Disabled' }
  $rows = foreach ($t in $nm) {
    $info = $null; try { $info = $t | Get-ScheduledTaskInfo -ErrorAction Stop } catch {}
    $act = ($t.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join ' | '
    $trg = ($t.Triggers | ForEach-Object { $_.CimClass.CimClassName -replace 'MSFT_Task','' -replace 'Trigger','' }) -join ','
    [pscustomobject]@{ Path=$t.TaskPath; Name=$t.TaskName; State=$t.State; Triggers=$trg; LastRun=$(if($info){$info.LastRunTime}); LastResult=$(if($info){'0x{0:X}' -f $info.LastTaskResult}); Action=$act }
  }
  Write-Out ($rows | Sort-Object Path,Name | Format-Table -AutoSize -Wrap)
} catch { Write-Out "FAILED: $($_.Exception.Message)" }
