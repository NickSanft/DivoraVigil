$ErrorActionPreference = 'Continue'
$d = 'C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey'
$out = Join-Path $d 'cpu-memory-live_follow4.txt'
function Sec($t) { "`n==================== $t ====================" | Out-File $out -Append -Encoding utf8 }
function W($o) { $o | Out-String -Width 320 | Out-File $out -Append -Encoding utf8 }
"follow-up 4 started $(Get-Date -Format o)" | Out-File $out -Encoding utf8

Sec 'Services hosted in svchost PID 3096 (parent of updater.exe)'
try { W (Get-CimInstance Win32_Service -Filter 'ProcessId=3096' -ErrorAction Stop | Select-Object Name, DisplayName, State | Format-Table -AutoSize) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'QueryFullProcessImageName(PID 18092) with PROCESS_QUERY_LIMITED_INFORMATION (read-only)'
try {
  Add-Type -Namespace Survey -Name K32 -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true)] public static extern System.IntPtr OpenProcess(uint access, bool inherit, int pid);
[DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] public static extern bool QueryFullProcessImageName(System.IntPtr h, int flags, System.Text.StringBuilder sb, ref int size);
[DllImport("kernel32.dll")] public static extern bool CloseHandle(System.IntPtr h);
'@ -ErrorAction Stop
  $h = [Survey.K32]::OpenProcess(0x1000, $false, 18092)
  if ($h -eq [IntPtr]::Zero) { W ("OpenProcess failed, Win32 error " + [Runtime.InteropServices.Marshal]::GetLastWin32Error()) }
  else { $sb = New-Object System.Text.StringBuilder 1024; $sz = 1024; $ok = [Survey.K32]::QueryFullProcessImageName($h, 0, $sb, [ref]$sz); W ("ok=$ok path=" + $sb.ToString()); [void][Survey.K32]::CloseHandle($h) }
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Scheduled tasks matching Google|Dropbox|Updater (names/paths visible to this user)'
try { W (Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.TaskName -match 'Google|Dropbox|Updater' -or $_.TaskPath -match 'Google|Dropbox' } | Select-Object TaskPath, TaskName, State, @{n='Exec';e={ ($_.Actions | ForEach-Object { $_.Execute + ' ' + $_.Arguments }) -join ' | ' }} | Format-Table -AutoSize -Wrap) } catch { W "ERROR: $($_.Exception.Message)" }
try { W ("Total scheduled tasks visible: " + @(Get-ScheduledTask -ErrorAction Stop).Count) } catch {}

Sec 'Updater install folders present (file listing only)'
foreach ($p in 'C:\Program Files (x86)\Google\GoogleUpdater','C:\Program Files\Dropbox\DropboxUpdater','C:\Program Files (x86)\Microsoft\EdgeUpdater') {
  if (Test-Path $p) { W ("$p :"); W (Get-ChildItem $p -ErrorAction SilentlyContinue | Select-Object Name, LastWriteTime | Format-Table -AutoSize) } else { W "$p : not present" }
}

"`nfollow-up 4 done $(Get-Date -Format o)" | Out-File $out -Append -Encoding utf8
