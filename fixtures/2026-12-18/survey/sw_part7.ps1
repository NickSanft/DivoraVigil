$out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\software-config.txt"
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class PImg {
  [DllImport("kernel32.dll", SetLastError=true)] static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr h, int flags, StringBuilder sb, ref int size);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  public static string Get(int pid) {
    IntPtr h = OpenProcess(0x1000, false, pid);
    if (h == IntPtr.Zero) return "<OpenProcess failed: " + Marshal.GetLastWin32Error() + ">";
    try { var sb = new StringBuilder(1024); int n = sb.Capacity; if (QueryFullProcessImageName(h, 0, sb, ref n)) return sb.ToString(); return "<query failed: " + Marshal.GetLastWin32Error() + ">"; }
    finally { CloseHandle(h); }
  }
}
"@
$r = @("`r`n==================== FOLLOW-UP 6: image paths via QueryFullProcessImageName(PROCESS_QUERY_LIMITED_INFORMATION) for processes WMI could not resolve ====================")
$cim = Get-CimInstance Win32_Process | Where-Object { -not $_.ExecutablePath }
$ok = 0; $fail = 0
$rows = foreach ($p in $cim) { $path = [PImg]::Get([int]$p.ProcessId); if ($path -like '<*') { $fail++ } else { $ok++ }; [pscustomobject]@{ Name=$p.Name; PID=$p.ProcessId; Path=$path } }
$r += ("Resolved {0}, failed {1} (of {2} processes without WMI ExecutablePath)" -f $ok, $fail, @($cim).Count)
$r += ($rows | Where-Object { $_.Path -notmatch '(?i)^C:\\Windows\\' } | Sort-Object Path | Format-Table -AutoSize -Wrap | Out-String -Width 400)
$r | Out-File -FilePath $out -Append -Encoding utf8
$r
