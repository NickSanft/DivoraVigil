$ErrorActionPreference = 'Continue'
$d = 'C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey'
$out = Join-Path $d 'cpu-memory-live_procs.txt'
function Sec($t) { "`n==================== $t ====================" | Out-File $out -Append -Encoding utf8 }
function W($o) { $o | Out-String -Width 300 | Out-File $out -Append -Encoding utf8 }
"process survey started $(Get-Date -Format o)" | Out-File $out -Encoding utf8

Sec 'Get-Process CPU delta over 10 s (two samples)'
$deniedCpu = 0
$s1 = @{}; foreach ($p in Get-Process) { try { if ($p.CPU -ne $null) { $s1[$p.Id] = $p.CPU } else { $deniedCpu++ } } catch {} }
$t1 = Get-Date
Start-Sleep -Seconds 10
$t2 = Get-Date
$el = ($t2 - $t1).TotalSeconds
$procs2 = Get-Process
$cores = [Environment]::ProcessorCount
$delta = foreach ($p in $procs2) { if ($s1.ContainsKey($p.Id) -and $p.CPU -ne $null) { $dc = $p.CPU - $s1[$p.Id]; [pscustomobject]@{ Name=$p.ProcessName; Id=$p.Id; DeltaCPUsec=[math]::Round($dc,2); PctOfOneCore=[math]::Round(100*$dc/$el,1); PctOfAllCores=[math]::Round(100*$dc/$el/$cores,2); TotalCPUsec=[math]::Round($p.CPU,1); StartTime=$(try{$p.StartTime}catch{$null}) } } }
W "Elapsed $([math]::Round($el,2)) s; logical CPUs $cores; processes where CPU was null (access denied, typically SYSTEM/protected): $deniedCpu of $(@($s1.Keys).Count + $deniedCpu)"
W ($delta | Sort-Object DeltaCPUsec -Descending | Select-Object -First 25 | Format-Table -AutoSize)
W ("Sum of visible delta CPU sec: " + [math]::Round((($delta | Measure-Object DeltaCPUsec -Sum).Sum),2) + "  => " + [math]::Round(100*(($delta | Measure-Object DeltaCPUsec -Sum).Sum)/$el/$cores,1) + " % of all cores")

Sec 'Grouped by process name (delta CPU, 10 s)'
W ($delta | Group-Object Name | ForEach-Object { [pscustomobject]@{ Name=$_.Name; Count=$_.Count; DeltaCPUsec=[math]::Round(($_.Group | Measure-Object DeltaCPUsec -Sum).Sum,2); PctOfAllCores=[math]::Round(100*(($_.Group | Measure-Object DeltaCPUsec -Sum).Sum)/$el/$cores,2) } } | Sort-Object DeltaCPUsec -Descending | Select-Object -First 15 | Format-Table -AutoSize)

Sec 'Perf counter \Process(*)\% Processor Time (one 3 s sample; includes protected processes)'
try { $pc = Get-Counter '\Process(*)\% Processor Time' -SampleInterval 3 -MaxSamples 1 -ErrorAction Stop
  W ($pc.CounterSamples | Where-Object { $_.InstanceName -notin '_total','idle' } | Sort-Object CookedValue -Descending | Select-Object -First 20 @{n='Instance';e={$_.InstanceName}}, @{n='PctOneCore';e={[math]::Round($_.CookedValue,1)}}, @{n='PctAllCores';e={[math]::Round($_.CookedValue/$cores,2)}} | Format-Table -AutoSize)
  W ($pc.CounterSamples | Where-Object { $_.InstanceName -in '_total','idle' } | Select-Object InstanceName, @{n='PctAllCores';e={[math]::Round($_.CookedValue/$cores,1)}} | Format-Table -AutoSize)
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Top 20 by WorkingSet64 (MB)'
W ($procs2 | Sort-Object WorkingSet64 -Descending | Select-Object -First 20 ProcessName, Id, @{n='WS_MB';e={[math]::Round($_.WorkingSet64/1MB,0)}}, @{n='Private_MB';e={[math]::Round($_.PrivateMemorySize64/1MB,0)}}, @{n='PeakWS_MB';e={[math]::Round($_.PeakWorkingSet64/1MB,0)}}, HandleCount, @{n='Threads';e={$_.Threads.Count}} | Format-Table -AutoSize)
Sec 'Top 20 by PrivateMemorySize64 (MB)'
W ($procs2 | Sort-Object PrivateMemorySize64 -Descending | Select-Object -First 20 ProcessName, Id, @{n='Private_MB';e={[math]::Round($_.PrivateMemorySize64/1MB,0)}}, @{n='WS_MB';e={[math]::Round($_.WorkingSet64/1MB,0)}}, @{n='PagedPool_KB';e={[math]::Round($_.PagedSystemMemorySize64/1KB,0)}}, @{n='NonPagedPool_KB';e={[math]::Round($_.NonpagedSystemMemorySize64/1KB,0)}}, HandleCount, @{n='StartTime';e={try{$_.StartTime}catch{'denied'}}} | Format-Table -AutoSize)
Sec 'Grouped memory by process name (Private MB sum)'
W ($procs2 | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ Name=$_.Name; Count=$_.Count; Private_MB=[math]::Round(($_.Group | Measure-Object PrivateMemorySize64 -Sum).Sum/1MB,0); WS_MB=[math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum/1MB,0); Handles=($_.Group | Measure-Object HandleCount -Sum).Sum } } | Sort-Object Private_MB -Descending | Select-Object -First 20 | Format-Table -AutoSize)

Sec 'Top 20 by HandleCount'
W ($procs2 | Sort-Object HandleCount -Descending | Select-Object -First 20 ProcessName, Id, HandleCount, @{n='Threads';e={$_.Threads.Count}}, @{n='Private_MB';e={[math]::Round($_.PrivateMemorySize64/1MB,0)}}, @{n='StartTime';e={try{$_.StartTime}catch{'denied'}}} | Format-Table -AutoSize)
Sec 'Top 15 by thread count'
W ($procs2 | Sort-Object { $_.Threads.Count } -Descending | Select-Object -First 15 ProcessName, Id, @{n='Threads';e={$_.Threads.Count}}, HandleCount | Format-Table -AutoSize)
Sec 'Totals'
W ("Processes: " + @($procs2).Count + "; total handles: " + (($procs2 | Measure-Object HandleCount -Sum).Sum) + "; total threads: " + (($procs2 | ForEach-Object { $_.Threads.Count } | Measure-Object -Sum).Sum))
W ("Sum private MB: " + [math]::Round((($procs2 | Measure-Object PrivateMemorySize64 -Sum).Sum)/1MB,0) + "; sum WS MB: " + [math]::Round((($procs2 | Measure-Object WorkingSet64 -Sum).Sum)/1MB,0))

Sec 'Win32_Process (CIM) - access check: CommandLine/Owner visibility for top private-bytes procs'
try { $wp = Get-CimInstance Win32_Process -ErrorAction Stop
  W ("Win32_Process rows: " + @($wp).Count + "; rows with CommandLine visible: " + @($wp | Where-Object { $_.CommandLine }).Count)
  W ($wp | Sort-Object PrivatePageCount -Descending | Select-Object -First 12 Name, ProcessId, ParentProcessId, @{n='Private_MB';e={[math]::Round($_.PrivatePageCount/1MB,0)}}, HandleCount, ThreadCount, @{n='Created';e={$_.CreationDate}}, @{n='Cmd';e={ if ($_.CommandLine) { $_.CommandLine.Substring(0,[math]::Min(110,$_.CommandLine.Length)) } else { '<null>' } }} | Format-Table -AutoSize)
} catch { W "ERROR: $($_.Exception.Message)" }

"`nprocess survey done $(Get-Date -Format o)" | Out-File $out -Append -Encoding utf8
