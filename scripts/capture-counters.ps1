# Counter capture (P0b, plan 02 section 5 step 0). Read-only. Per-CPU and per-process PDH at 1 s, CallNtPowerInformation every 2 s,
# and, unless -NoProbe, one thread kept busy by the imul probe for the duration.
param([string]$Out, [int]$Seconds = 600, [switch]$NoProbe)
New-Item -ItemType Directory -Force $Out | Out-Null

$counters = @(
  '\Processor Information(*)\% Processor Time',
  '\Processor Information(*)\% Processor Performance',
  '\Processor Information(*)\Processor Frequency',
  '\Processor Information(*)\% Processor Utility',
  '\Processor Information(_Total)\% Performance Limit',
  '\Processor Information(_Total)\Performance Limit Flags',
  '\Process(*)\% Processor Time',
  '\Process(*)\IO Data Operations/sec',
  '\Process(*)\ID Process'
)
$cf = Join-Path $Out 'counters-p0b.txt'; $counters | Out-File $cf -Encoding ascii
$tp = Start-Process typeperf -ArgumentList @('-cf', "`"$cf`"", '-si', '1', '-sc', "$Seconds", '-f', 'CSV', '-o', "`"$(Join-Path $Out 'pdh-percpu-process-1s.csv')`"", '-y') -NoNewWindow -PassThru

# CurrentMhz / MaxMhz / MhzLimit per logical CPU every 2 s
$power = Start-Job -ArgumentList $Out, $Seconds -ScriptBlock {
  param($Out, $Seconds)
  Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class PowInfo {
  [StructLayout(LayoutKind.Sequential)] public struct PPI { public uint Number, MaxMhz, CurrentMhz, MhzLimit, MaxIdleState, CurrentIdleState; }
  [DllImport("powrprof.dll")] static extern uint CallNtPowerInformation(int level, IntPtr inBuf, uint inLen, [Out] PPI[] outBuf, uint outLen);
  public static PPI[] Read() { int n = Environment.ProcessorCount; var a = new PPI[n]; CallNtPowerInformation(11, IntPtr.Zero, 0, a, (uint)(n * Marshal.SizeOf(typeof(PPI)))); return a; }
}
"@
  $f = Join-Path $Out 'callntpower-currentmhz-2s.csv'
  'ts,cpu,max_mhz,current_mhz,mhz_limit' | Out-File $f -Encoding ascii
  $end = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $end) {
    $ts = (Get-Date).ToString('o')
    foreach ($p in [PowInfo]::Read()) { "$ts,$($p.Number),$($p.MaxMhz),$($p.CurrentMhz),$($p.MhzLimit)" | Out-File $f -Append -Encoding ascii }
    Start-Sleep -Seconds 2
  }
}

# imul probe: one thread, 1 s runs, logged
$probe = if ($NoProbe) { $null } else { Start-Job -ArgumentList $Out, $Seconds -ScriptBlock {
  param($Out, $Seconds)
  Add-Type -TypeDefinition @"
public static class ImulProbe {
  // x = x * 0x5DEECE66D + 11: imul r64,imm (3-cycle latency) + add (1) = 4 cycles per dependent iteration on Comet Lake.
  // Do NOT use a small constant such as 3: the JIT strength-reduces it to LEA and the estimate is wrong.
  public static double Run(int ms) {
    var sw = System.Diagnostics.Stopwatch.StartNew(); long x = 1, iters = 0;
    while (sw.ElapsedMilliseconds < ms) { for (int i = 0; i < 1000000; i++) { x = x * 0x5DEECE66DL + 11; } iters += 1000000; }
    double secs = sw.Elapsed.TotalSeconds; if (x == 42) iters++; return iters * 4.0 / secs / 1e6;
  }
}
"@
  $f = Join-Path $Out 'probe-imul-1s.csv'
  'ts,estimated_mhz' | Out-File $f -Encoding ascii
  $end = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $end) { $m = [ImulProbe]::Run(1000); "$((Get-Date).ToString('o')),$([math]::Round($m))" | Out-File $f -Append -Encoding ascii }
} }

$tp.WaitForExit()
$jobs = @($power, $probe) | Where-Object { $_ }
Wait-Job $jobs | Out-Null
Receive-Job $jobs -ErrorAction SilentlyContinue
Remove-Job $jobs
Copy-Item $MyInvocation.MyCommand.Path (Join-Path $Out 'capture-counters.ps1')
"P0b capture finished $(Get-Date -Format o)"

