# Staged CPU load for the capped-state HWiNFO64 run (plan 02 section 5 step 0).
# Stages: idle -> 1 thread -> all logical CPUs -> cool-down. Each load thread runs the imul chain
# (x = x * 0x5DEECE66D + 11, 4 cycles per iteration) and reports its own MHz every second.
# Safety cut: if HWiNFO64's CSV shows the CPU package at or above -MaxTempC, the load stops at once.
param(
    [Parameter(Mandatory)][string]$Out,
    [string]$HwinfoCsv = '',
    [int]$IdleSec = 120, [int]$OneSec = 180, [int]$AllSec = 180, [int]$CoolSec = 120,
    [double]$MaxTempC = 95
)
New-Item -ItemType Directory -Force $Out | Out-Null
Add-Type -TypeDefinition @"
using System; using System.Threading;
public static class Load {
    static volatile bool stop = true;
    static Thread[] threads = new Thread[0];
    public static long[] Iters = new long[0];
    public static void Start(int n) {
        Stop(); stop = false; Iters = new long[n]; threads = new Thread[n];
        for (int i = 0; i < n; i++) {
            int k = i;
            threads[i] = new Thread(() => {
                long x = 1 + k;
                while (!stop) {
                    for (int j = 0; j < 1000000; j++) { x = x * 0x5DEECE66DL + 11; }
                    Interlocked.Add(ref Iters[k], 1000000);
                }
                if (x == 42) Console.Write("");
            });
            threads[i].IsBackground = true; threads[i].Priority = ThreadPriority.BelowNormal; threads[i].Start();
        }
    }
    public static void Stop() { stop = true; foreach (var t in threads) t.Join(); threads = new Thread[0]; }
}
"@

$log = Join-Path $Out 'staged-load-1s.csv'
'ts,stage,threads,median_mhz_per_thread,min_mhz,max_mhz,package_c,note' | Out-File $log -Encoding ascii

function Get-PackageTemp {
    if (-not $HwinfoCsv -or -not (Test-Path $HwinfoCsv)) { return $null }
    try {
        $fs = [IO.File]::Open($HwinfoCsv, 'Open', 'Read', 'ReadWrite')
        $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::Default)
        $header = $sr.ReadLine(); $last = $null
        while (($line = $sr.ReadLine()) -ne $null) { if ($line.Trim()) { $last = $line } }
        $sr.Close()
        if (-not $last) { return $null }
        $h = $header.Split(','); $v = $last.Split(',')
        for ($i = 0; $i -lt $h.Length; $i++) {
            if ($h[$i] -match '^"?CPU Package \[') { return [double]($v[$i].Trim('"')) }
        }
    } catch { }
    return $null
}

$stages = @(
    @{ name = 'idle';     threads = 0;                             sec = $IdleSec },
    @{ name = 'one';      threads = 1;                             sec = $OneSec },
    @{ name = 'all';      threads = [Environment]::ProcessorCount; sec = $AllSec },
    @{ name = 'cooldown'; threads = 0;                             sec = $CoolSec }
)
$cut = $false
foreach ($s in $stages) {
    $n = if ($cut) { 0 } else { $s.threads }
    if ($n -gt 0) { [Load]::Start($n) } else { [Load]::Stop() }
    Write-Host "$(Get-Date -Format HH:mm:ss) stage $($s.name): $n load threads for $($s.sec) s"
    $prev = [long[]][Load]::Iters.Clone(); $t0 = Get-Date
    for ($sec = 0; $sec -lt $s.sec; $sec++) {
        Start-Sleep -Milliseconds 1000
        $now = [long[]][Load]::Iters.Clone(); $dt = 1.0
        $mhz = @(); for ($i = 0; $i -lt $now.Length; $i++) { $mhz += ($now[$i] - $prev[$i]) * 4.0 / $dt / 1e6 }
        $prev = $now
        $temp = Get-PackageTemp
        $note = ''
        if ($n -gt 0 -and $temp -ne $null -and $temp -ge $MaxTempC) {
            [Load]::Stop(); $n = 0; $cut = $true; $note = "SAFETY CUT at $temp C"
            Write-Host "$(Get-Date -Format HH:mm:ss) $note; load stopped for the rest of the run" -ForegroundColor Yellow
        }
        $sorted = $mhz | Sort-Object
        $med = if ($sorted.Count) { [math]::Round($sorted[[int][math]::Floor(($sorted.Count - 1) / 2)]) } else { '' }
        $mn = if ($sorted.Count) { [math]::Round($sorted[0]) } else { '' }
        $mx = if ($sorted.Count) { [math]::Round($sorted[-1]) } else { '' }
        "$((Get-Date).ToString('o')),$($s.name),$n,$med,$mn,$mx,$temp,$note" | Out-File $log -Append -Encoding ascii
    }
}
[Load]::Stop()
Copy-Item $MyInvocation.MyCommand.Path (Join-Path $Out 'staged-load.ps1') -Force
Write-Host "STAGED-LOAD-DONE $(Get-Date -Format o) safety_cut=$cut"
