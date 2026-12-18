$out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\software-config.txt"
function Write-Sec($t) { "`r`n==================== $t ====================" | Out-File -FilePath $out -Append -Encoding utf8 }
function Write-Out($o) { $o | Out-String -Width 400 | Out-File -FilePath $out -Append -Encoding utf8 }

Write-Sec "FOLLOW-UP 2: nvcontainer.exe Application Error 1000 details (last 30 days)"
try {
  $ae = Get-WinEvent -FilterHashtable @{ LogName='Application'; Id=1000; StartTime=(Get-Date).AddDays(-30) } -ErrorAction Stop | Where-Object { $_.Properties[0].Value -match 'nvcontainer|LibHWInfo' }
  Write-Out ("Matching events: {0}" -f @($ae).Count)
  Write-Out "--- by day"
  Write-Out ($ae | Group-Object { $_.TimeCreated.ToString('yyyy-MM-dd') } | Sort-Object Name | Select-Object Name, Count | Format-Table -AutoSize)
  Write-Out "--- by app/appver/module/modver/exception"
  Write-Out ($ae | ForEach-Object { [pscustomobject]@{ App=$_.Properties[0].Value; AppVer=$_.Properties[1].Value; Module=$_.Properties[3].Value; ModVer=$_.Properties[4].Value; Exception=$_.Properties[6].Value; Offset=$_.Properties[7].Value; Path=$_.Properties[10].Value } } | Group-Object App, AppVer, Module, ModVer, Exception | Sort-Object Count -Descending | Select-Object Count, Name | Format-Table -AutoSize -Wrap)
  Write-Out "--- first and last event"
  Write-Out ($ae | Sort-Object TimeCreated | Select-Object -First 1 -Last 1 | ForEach-Object { "{0}  {1}" -f $_.TimeCreated, ($_.Message -replace "`r?`n",' | ') })
  Write-Out "--- earliest nvcontainer 1000 event in whole Application log (oldest 1 within 365 days)"
  try { $old = Get-WinEvent -FilterHashtable @{ LogName='Application'; Id=1000; StartTime=(Get-Date).AddDays(-365) } -ErrorAction Stop | Where-Object { $_.Properties[0].Value -match 'nvcontainer' }; Write-Out ("365d count: {0}; oldest: {1}" -f @($old).Count, ($old | Sort-Object TimeCreated | Select-Object -First 1).TimeCreated) } catch { Write-Out "365d query failed: $($_.Exception.Message)" }
} catch { Write-Out "FAILED: $($_.Exception.Message)" }
Write-Sec "FOLLOW-UP 2: WER reports for nvcontainer (ReportArchive folder names, ProgramData - read only)"
try { Write-Out (Get-ChildItem 'C:\ProgramData\Microsoft\Windows\WER\ReportArchive' -ErrorAction Stop | Where-Object { $_.Name -match 'nvcontainer|LibHWInfo' } | Sort-Object LastWriteTime -Descending | Select-Object -First 5 Name, LastWriteTime | Format-Table -AutoSize) } catch { Write-Out "WER ReportArchive failed: $($_.Exception.Message)" }
Write-Sec "FOLLOW-UP 2: NVIDIA container services (all) and NVIDIA App files"
Write-Out (Get-CimInstance Win32_Service | Where-Object { $_.Name -match '^(Nv|NV)' -or $_.DisplayName -match 'NVIDIA' } | Select-Object Name, DisplayName, State, StartMode, ProcessId | Format-Table -AutoSize)
Write-Out (Get-CimInstance Win32_Process | Where-Object { $_.Name -match '^nv' } | Select-Object Name, ProcessId, ParentProcessId, CreationDate, CommandLine | Format-Table -AutoSize -Wrap)

Write-Sec "FOLLOW-UP 2: SCM 7009/7000 event details"
try { Get-WinEvent -FilterHashtable @{ LogName='System'; ProviderName='Service Control Manager'; Id=7000,7009,7023,7043; StartTime=(Get-Date).AddDays(-14) } -ErrorAction Stop | ForEach-Object { Write-Out ("{0} [{1}] {2}" -f $_.TimeCreated, $_.Id, ($_.Message -replace "`r?`n",' ')) } } catch { Write-Out "FAILED: $($_.Exception.Message)" }

Write-Sec "FOLLOW-UP 2: CPU attribution with PID + svchost services (3 x 3 s samples)"
$svcByPid = @{}; Get-CimInstance Win32_Service | Where-Object { $_.ProcessId -gt 0 } | ForEach-Object { $k = [int]$_.ProcessId; if ($svcByPid.ContainsKey($k)) { $svcByPid[$k] += ",$($_.Name)" } else { $svcByPid[$k] = $_.Name } }
for ($i = 1; $i -le 3; $i++) {
  try {
    $s = Get-Counter '\Process(*)\% Processor Time','\Process(*)\ID Process' -SampleInterval 3 -MaxSamples 1 -ErrorAction SilentlyContinue
    $cs = $s.CounterSamples | Where-Object { $_.Status -eq 0 }
    $ids = @{}; $cs | Where-Object { $_.Path -like '*\id process' } | ForEach-Object { $ids[$_.InstanceName + '|' + ($_.Path -replace '^.*\\process\(([^)]*)\)\\.*$','$1')] = [int]$_.CookedValue }
    $tot = ($cs | Where-Object { $_.Path -like '*processor(_total)*' })
    $rows = $cs | Where-Object { $_.Path -like '*% processor time' -and $_.InstanceName -notin '_total','idle' } | ForEach-Object { $inst = ($_.Path -replace '^.*\\process\(([^)]*)\)\\.*$','$1'); $procId = $ids[$_.InstanceName + '|' + $inst]; [pscustomobject]@{ Instance=$inst; PID=$procId; CPU_core_pct=[math]::Round($_.CookedValue,1); Services=$(if($procId -and $svcByPid.ContainsKey($procId)){$svcByPid[$procId]}) } } | Sort-Object CPU_core_pct -Descending | Select-Object -First 12
    Write-Out ("--- sample {0} at {1:HH:mm:ss}" -f $i, (Get-Date))
    Write-Out ($rows | Format-Table -AutoSize -Wrap)
  } catch { Write-Out "sample failed: $($_.Exception.Message)" }
}
Write-Out ("Total CPU now: {0}%" -f [math]::Round((Get-Counter '\Processor(_Total)\% Processor Time' -SampleInterval 2 -MaxSamples 1).CounterSamples[0].CookedValue,1))
Write-Sec "FOLLOW-UP 2: servicing / updater processes present"
Write-Out (Get-CimInstance Win32_Process | Where-Object { $_.Name -match '^(TiWorker|TrustedInstaller|msiexec|updater|MoUsoCoreWorker|setuphost|SearchIndexer|SearchProtocolHost|SearchFilterHost|wuauclt|MusNotification|CompatTelRunner|DismHost)' } | Select-Object Name, ProcessId, ParentProcessId, CreationDate | Format-Table -AutoSize)
