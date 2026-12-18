$ErrorActionPreference = 'Continue'
$d = 'C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey'
$out = Join-Path $d 'cpu-memory-live_follow3.txt'
function Sec($t) { "`n==================== $t ====================" | Out-File $out -Append -Encoding utf8 }
function W($o) { $o | Out-String -Width 320 | Out-File $out -Append -Encoding utf8 }
"follow-up 3 started $(Get-Date -Format o)" | Out-File $out -Encoding utf8

Sec 'updater.exe PID 18092 - CPU time growth (Win32_Process user/kernel time, two reads 5 s apart)'
try {
  $a = Get-CimInstance Win32_Process -Filter 'ProcessId=18092' -ErrorAction Stop
  Start-Sleep -Seconds 5
  $b = Get-CimInstance Win32_Process -Filter 'ProcessId=18092' -ErrorAction Stop
  if ($a -and $b) {
    $du = ($b.UserModeTime - $a.UserModeTime)/1e7; $dk = ($b.KernelModeTime - $a.KernelModeTime)/1e7
    $age = ((Get-Date) - $b.CreationDate).TotalSeconds
    W ("Created " + $b.CreationDate + "; age " + [math]::Round($age,0) + " s; total user " + [math]::Round($b.UserModeTime/1e7,1) + " s, kernel " + [math]::Round($b.KernelModeTime/1e7,1) + " s => lifetime avg " + [math]::Round(100*($b.UserModeTime+$b.KernelModeTime)/1e7/$age,1) + " % of one core")
    W ("Last 5 s: user +" + [math]::Round($du,2) + " s, kernel +" + [math]::Round($dk,2) + " s => " + [math]::Round(100*($du+$dk)/5,1) + " % of one core; WorkingSet MB " + [math]::Round($b.WorkingSetSize/1MB,1) + "; threads " + $b.ThreadCount + "; handles " + $b.HandleCount)
  } else { W "updater PID 18092 not found (exited?)" }
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Scheduled tasks whose action runs updater.exe (Get-ScheduledTask / Get-ScheduledTaskInfo, read-only)'
try {
  $tasks = Get-ScheduledTask -ErrorAction Stop | Where-Object { ($_.Actions | ForEach-Object { $_.Execute }) -match 'updater\.exe' }
  W ("matching tasks: " + @($tasks).Count)
  foreach ($t in $tasks) {
    $i = $null; try { $i = Get-ScheduledTaskInfo -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction Stop } catch {}
    W ([pscustomobject]@{ Task=($t.TaskPath + $t.TaskName); State=$t.State; Exec=(($t.Actions | ForEach-Object { $_.Execute + ' ' + $_.Arguments }) -join ' | '); Triggers=(($t.Triggers | ForEach-Object { $_.CimClass.CimClassName -replace 'MSFT_Task','' }) -join ','); RunAs=$t.Principal.UserId; LastRun=$(if($i){$i.LastRunTime}); LastResult=$(if($i){'0x{0:X}' -f $i.LastTaskResult}); NextRun=$(if($i){$i.NextRunTime}) } | Format-List)
  }
} catch { W "ERROR: $($_.Exception.Message)" }
try { W (tasklist /v /fi "PID eq 18092" 2>&1) } catch { W "tasklist ERROR: $($_.Exception.Message)" }

Sec 'Timer resolution (NtQueryTimerResolution via P/Invoke, read-only; units 100 ns)'
try {
  Add-Type -Namespace Survey -Name Ntdll -MemberDefinition '[DllImport("ntdll.dll")] public static extern int NtQueryTimerResolution(out uint MinimumResolution, out uint MaximumResolution, out uint CurrentResolution);' -ErrorAction Stop
  $mn=0;$mx=0;$cur=0; $st=[Survey.Ntdll]::NtQueryTimerResolution([ref]$mn,[ref]$mx,[ref]$cur)
  W ("NTSTATUS=$st  coarsest(min)=" + ($mn/10000) + " ms  finest(max)=" + ($mx/10000) + " ms  CURRENT=" + ($cur/10000) + " ms")
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'C: NVMe vs D: HDD latency split, 15 x 2 s'
try { $s = Get-Counter '\PhysicalDisk(*)\Avg. Disk sec/Read','\PhysicalDisk(*)\Avg. Disk sec/Write','\PhysicalDisk(*)\Disk Reads/sec','\PhysicalDisk(*)\Disk Writes/sec','\PhysicalDisk(*)\Avg. Disk Queue Length','\PhysicalDisk(*)\% Idle Time' -SampleInterval 2 -MaxSamples 15 -ErrorAction SilentlyContinue
  $rows = foreach ($x in $s) { foreach ($c in $x.CounterSamples) { [pscustomobject]@{ P=($c.Path -replace '^\\\\[^\\]+',''); V=$c.CookedValue } } }
  W ($rows | Group-Object P | ForEach-Object { $m = $_.Group | Measure-Object V -Minimum -Maximum -Average; [pscustomobject]@{ Path=$_.Name; Min=[math]::Round($m.Minimum,4); Avg=[math]::Round($m.Average,4); Max=[math]::Round($m.Maximum,4) } } | Sort-Object Path | Format-Table -AutoSize)
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Startup/sign-in context: earliest user-session process start times today (explorer/dwm/winlogon/csrss)'
try { W (Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object { $_.Name -in 'explorer.exe','dwm.exe','winlogon.exe','csrss.exe','userinit.exe','sihost.exe','fontdrvhost.exe' } | Select-Object Name, ProcessId, SessionId, CreationDate | Sort-Object CreationDate | Format-Table -AutoSize) } catch { W "ERROR: $($_.Exception.Message)" }

"`nfollow-up 3 done $(Get-Date -Format o)" | Out-File $out -Append -Encoding utf8
