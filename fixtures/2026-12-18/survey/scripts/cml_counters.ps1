$ErrorActionPreference = 'Continue'
$d = 'C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey'
$out = Join-Path $d 'cpu-memory-live_counters.txt'
$csv = Join-Path $d 'cpu-memory-live_counters.csv'
$paths = @(
 '\Processor(_Total)\% Processor Time',
 '\Processor(_Total)\% DPC Time',
 '\Processor(_Total)\% Interrupt Time',
 '\Processor(_Total)\% Privileged Time',
 '\Processor(_Total)\Interrupts/sec',
 '\Processor(_Total)\DPCs Queued/sec',
 '\Processor Information(_Total)\% Processor Performance',
 '\Processor Information(_Total)\% Processor Utility',
 '\Processor Information(_Total)\% of Maximum Frequency',
 '\Processor Information(_Total)\Processor Frequency',
 '\Processor Information(_Total)\% Performance Limit',
 '\Processor Information(_Total)\Parking Status',
 '\System\Processor Queue Length',
 '\System\Context Switches/sec',
 '\System\Threads',
 '\System\Processes',
 '\Memory\Available MBytes',
 '\Memory\Pages/sec',
 '\Memory\Page Faults/sec',
 '\Memory\Page Reads/sec',
 '\Memory\Pages Input/sec',
 '\Memory\% Committed Bytes In Use',
 '\Memory\Committed Bytes',
 '\Memory\Commit Limit',
 '\Memory\Pool Nonpaged Bytes',
 '\Memory\Pool Paged Bytes',
 '\Memory\Cache Bytes',
 '\Memory\Modified Page List Bytes',
 '\Memory\Standby Cache Normal Priority Bytes',
 '\Memory\Free & Zero Page List Bytes',
 '\Paging File(_Total)\% Usage',
 '\PhysicalDisk(_Total)\Avg. Disk sec/Transfer',
 '\PhysicalDisk(_Total)\Current Disk Queue Length',
 '\PhysicalDisk(_Total)\% Idle Time',
 '\PhysicalDisk(_Total)\Disk Bytes/sec',
 '\PhysicalDisk(*)\Avg. Disk sec/Transfer',
 '\PhysicalDisk(*)\Current Disk Queue Length',
 '\PhysicalDisk(*)\% Idle Time'
)
"=== Get-Counter sample: 40 samples x 2 s, started $(Get-Date -Format o) ===" | Out-File $out -Encoding utf8
$t0 = Get-Date
$samples = $null
try {
  $samples = Get-Counter -Counter $paths -SampleInterval 2 -MaxSamples 40 -ErrorAction Stop
} catch {
  "Get-Counter (batch) error: $($_.Exception.Message)" | Out-File $out -Append -Encoding utf8
  # retry with SilentlyContinue to see which ones work
  $samples = Get-Counter -Counter $paths -SampleInterval 2 -MaxSamples 40 -ErrorAction SilentlyContinue -ErrorVariable gcErr
  foreach ($e in $gcErr) { "  counter error: $($e.Exception.Message)" | Out-File $out -Append -Encoding utf8 }
}
"Elapsed: $([int]((Get-Date)-$t0).TotalSeconds) s; samples collected: $(@($samples).Count)" | Out-File $out -Append -Encoding utf8
if ($samples) {
  $rows = foreach ($s in $samples) { foreach ($c in $s.CounterSamples) { [pscustomobject]@{ Time=$s.Timestamp.ToString('HH:mm:ss'); Path=$c.Path; Value=[math]::Round($c.CookedValue,4); Status=$c.Status } } }
  $rows | Export-Csv $csv -NoTypeInformation -Encoding utf8
  "`n--- Summary per counter (min / avg / max / last) ---" | Out-File $out -Append -Encoding utf8
  $rows | Group-Object Path | ForEach-Object {
    $v = $_.Group | Measure-Object Value -Minimum -Maximum -Average
    [pscustomobject]@{ Counter = ($_.Name -replace '^\\\\[^\\]+',''); N=$v.Count; Min=[math]::Round($v.Minimum,4); Avg=[math]::Round($v.Average,4); Max=[math]::Round($v.Maximum,4); Last=($_.Group[-1].Value) }
  } | Format-Table -AutoSize | Out-String -Width 300 | Out-File $out -Append -Encoding utf8
  "`n--- Raw time series (Processor Time, % of Max Freq, Perf, DPC, Interrupt, Queue, AvailMB, Pages/sec, Disk sec/Transfer) ---" | Out-File $out -Append -Encoding utf8
  $pick = '% processor time$','% of maximum frequency$','% processor performance$','% dpc time$','% interrupt time$','processor queue length$','available mbytes$','memory\\pages/sec$','_total\)\\avg. disk sec/transfer$','% performance limit$','processor frequency$'
  $rows | Where-Object { $p=$_.Path.ToLower(); ($pick | Where-Object { $p -match $_ }).Count -gt 0 } | Group-Object Time | ForEach-Object {
    $line = $_.Name + '  '
    foreach ($r in $_.Group) { $line += (($r.Path -split '\\')[-1]) + '=' + $r.Value + '; ' }
    $line
  } | Out-File $out -Append -Encoding utf8 -Width 400
}
"=== done $(Get-Date -Format o) ===" | Out-File $out -Append -Encoding utf8
