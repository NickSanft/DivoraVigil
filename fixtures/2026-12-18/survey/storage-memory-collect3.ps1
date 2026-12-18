param([string]$Out = "C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey\storage-memory.txt")

function Write-Section {
    param([string]$Title, [scriptblock]$Block)
    $hdr = "`r`n===== $Title =====  [" + (Get-Date -Format s) + "]`r`n"
    Add-Content -Path $Out -Value $hdr -Encoding UTF8
    try {
        $res = & $Block 2>&1 | Out-String -Width 400
    } catch {
        $res = "EXCEPTION: " + $_.Exception.Message
    }
    if ([string]::IsNullOrWhiteSpace($res)) { $res = "(no output)" }
    Add-Content -Path $Out -Value $res -Encoding UTF8
}

# Fast directory size estimate using .NET enumeration; skips access-denied subtrees; time-boxed.
function Get-DirSizeFast {
    param([string]$Path, [int]$TimeoutSec = 25)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if (-not (Test-Path -LiteralPath $Path)) { return [pscustomobject]@{ Path=$Path; Exists=$false; SizeGB=$null; Files=$null; Denied=$null; TimedOut=$false; Seconds=0 } }
    $total = [int64]0; $files = 0; $denied = 0; $timedOut = $false
    $stack = New-Object System.Collections.Stack
    $stack.Push($Path)
    while ($stack.Count -gt 0) {
        if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) { $timedOut = $true; break }
        $dir = $stack.Pop()
        try {
            $di = New-Object System.IO.DirectoryInfo($dir)
            foreach ($f in $di.GetFiles()) { $total += $f.Length; $files++ }
            foreach ($sd in $di.GetDirectories()) {
                if (($sd.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0) { $stack.Push($sd.FullName) }
            }
        } catch { $denied++ }
    }
    [pscustomobject]@{ Path=$Path; Exists=$true; SizeGB=[math]::Round($total/1GB,2); Files=$files; DeniedDirs=$denied; TimedOut=$timedOut; Seconds=[math]::Round($sw.Elapsed.TotalSeconds,1) }
}

Write-Section "Folder size estimates (no deletion; access-denied subtrees skipped; 25s cap each)" {
    $paths = @($env:TEMP, 'C:\Windows\Temp', 'C:\Windows\SoftwareDistribution\Download', 'C:\Windows.old', 'C:\ProgramData\Microsoft\Search', 'C:\Windows\Prefetch', 'C:\Windows\LiveKernelReports', 'C:\ProgramData\Microsoft\Windows\WER', ($env:LOCALAPPDATA + '\CrashDumps'), ($env:LOCALAPPDATA + '\NVIDIA\DXCache'), ($env:LOCALAPPDATA + '\D3DSCache'), 'C:\ProgramData\NVIDIA Corporation\Downloader', 'C:\$Recycle.Bin')
    foreach ($p in $paths) { Get-DirSizeFast -Path $p }
}

Write-Section "Search index database file (Windows.edb / Windows.db)" {
    foreach ($f in 'C:\ProgramData\Microsoft\Search\Data\Applications\Windows\Windows.edb','C:\ProgramData\Microsoft\Search\Data\Applications\Windows\Windows.db') {
        try { Get-Item -LiteralPath $f -Force -ErrorAction Stop | Select-Object FullName, @{n='SizeGB';e={[math]::Round($_.Length/1GB,2)}}, LastWriteTime | Format-List } catch { "$f : " + $_.Exception.Message }
    }
    try { Get-Service WSearch | Select-Object Name, Status, StartType | Format-List } catch { "WSearch: " + $_.Exception.Message }
}

Write-Section "System Restore / shadow storage (vssadmin list shadowstorage - likely admin)" {
    & vssadmin.exe list shadowstorage 2>&1 | Select-Object -First 25
    "exit=" + $LASTEXITCODE
}

Write-Section "Disk perf counters (3 x 2s): queue length, latency, %idle" {
    $c = '\PhysicalDisk(*)\Avg. Disk sec/Read','\PhysicalDisk(*)\Avg. Disk sec/Write','\PhysicalDisk(*)\Current Disk Queue Length','\PhysicalDisk(*)\% Idle Time','\PhysicalDisk(*)\Disk Bytes/sec'
    $s = Get-Counter -Counter $c -SampleInterval 2 -MaxSamples 3 -ErrorAction Stop
    $s.CounterSamples | Group-Object Path | ForEach-Object { [pscustomobject]@{ Counter = $_.Name; Avg = [math]::Round((($_.Group | Measure-Object CookedValue -Average).Average),4); Max = [math]::Round((($_.Group | Measure-Object CookedValue -Maximum).Maximum),4) } } | Format-Table -AutoSize
}

Write-Section "Storage driver versions (stornvme / storahci / iaStor / Seagate)" {
    Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object { $_.DeviceClass -in 'SCSIADAPTER','HDC','DISKDRIVE' } | Select-Object DeviceName, DriverProviderName, DriverVersion, DriverDate, InfName | Format-Table -AutoSize
}

Write-Section "Get-StorageFirmwareInformation (FireCuda)" {
    Get-PhysicalDisk | ForEach-Object { "--- " + $_.FriendlyName; try { $_ | Get-StorageFirmwareInformation -ErrorAction Stop | Format-List } catch { "ERROR: " + $_.Exception.Message } }
}

Write-Section "Top processes by private bytes / working set (memory pressure context)" {
    Get-Process | Sort-Object PrivateMemorySize64 -Descending | Select-Object -First 15 Name, Id, @{n='PrivateMB';e={[math]::Round($_.PrivateMemorySize64/1MB,0)}}, @{n='WS_MB';e={[math]::Round($_.WorkingSet64/1MB,0)}}, HandleCount | Format-Table -AutoSize
}

Write-Section "Crash dump config (CrashControl registry)" {
    Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' -ErrorAction Stop | Select-Object CrashDumpEnabled, DumpFile, MinidumpDir, AutoReboot, Overwrite, AlwaysKeepMemoryDump, DumpFileSize | Format-List
}
