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

Set-Content -Path $Out -Value ("storage-memory survey  " + (Get-Date -Format s) + "  user=" + $env:USERNAME) -Encoding UTF8

Write-Section "Elevation check" {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    "IsAdmin: " + $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

Write-Section "Get-PhysicalDisk" {
    Get-PhysicalDisk | Select-Object DeviceId, FriendlyName, Model, SerialNumber, MediaType, BusType, SpindleSpeed, HealthStatus, OperationalStatus, FirmwareVersion, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, CanPool, Usage | Format-List
}

Write-Section "Get-StorageReliabilityCounter (per physical disk)" {
    Get-PhysicalDisk | ForEach-Object {
        "--- " + $_.FriendlyName
        try {
            $_ | Get-StorageReliabilityCounter -ErrorAction Stop | Select-Object DeviceId, Temperature, TemperatureMax, Wear, ReadErrorsTotal, ReadErrorsCorrected, ReadErrorsUncorrected, WriteErrorsTotal, WriteErrorsUncorrected, PowerOnHours, StartStopCycleCount, LoadUnloadCycleCount, ReadLatencyMax, WriteLatencyMax, FlushLatencyMax, ManufactureDate, UpdateTime | Format-List
        } catch { "ERROR: " + $_.Exception.Message }
    }
}

Write-Section "MSStorageDriver_FailurePredictStatus (root\wmi)" {
    Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop | Select-Object InstanceName, PredictFailure, Reason | Format-List
}

Write-Section "MSFT_PhysicalDisk / Win32_DiskDrive" {
    Get-CimInstance Win32_DiskDrive | Select-Object Index, Model, InterfaceType, MediaType, FirmwareRevision, Status, Partitions, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, PNPDeviceID | Format-List
}

Write-Section "Get-Disk" {
    Get-Disk | Select-Object Number, FriendlyName, SerialNumber, BusType, PartitionStyle, IsBoot, IsSystem, IsOffline, HealthStatus, OperationalStatus, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, @{n='AllocatedGB';e={[math]::Round($_.AllocatedSize/1GB,1)}} | Format-Table -AutoSize
}

Write-Section "Get-Partition" {
    Get-Partition | Select-Object DiskNumber, PartitionNumber, DriveLetter, Type, GptType, IsBoot, IsSystem, IsActive, @{n='SizeGB';e={[math]::Round($_.Size/1GB,2)}} | Format-Table -AutoSize
}

Write-Section "Get-Volume" {
    Get-Volume | Select-Object DriveLetter, FileSystemLabel, FileSystem, DriveType, HealthStatus, OperationalStatus, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, @{n='FreeGB';e={[math]::Round($_.SizeRemaining/1GB,1)}}, @{n='FreePct';e={ if ($_.Size -gt 0) { [math]::Round(100*$_.SizeRemaining/$_.Size,1) } else { $null } }} | Format-Table -AutoSize
}

Write-Section "Drive letter -> physical disk mapping" {
    Get-Partition | Where-Object { $_.DriveLetter } | ForEach-Object {
        $d = Get-Disk -Number $_.DiskNumber
        $pd = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq [string]$d.Number }
        [pscustomobject]@{ Drive = $_.DriveLetter; DiskNumber = $_.DiskNumber; Disk = $d.FriendlyName; MediaType = $pd.MediaType; BusType = $d.BusType; PartSizeGB = [math]::Round($_.Size/1GB,1) }
    } | Format-Table -AutoSize
}

Write-Section "Win32_LogicalDisk" {
    Get-CimInstance Win32_LogicalDisk | Select-Object DeviceID, DriveType, FileSystem, VolumeName, @{n='SizeGB';e={[math]::Round($_.Size/1GB,1)}}, @{n='FreeGB';e={[math]::Round($_.FreeSpace/1GB,1)}}, @{n='FreePct';e={ if ($_.Size) { [math]::Round(100*$_.FreeSpace/$_.Size,1) } }} | Format-Table -AutoSize
}

Write-Section "Pagefile: Win32_ComputerSystem AutomaticManagedPagefile" {
    Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, AutomaticManagedPagefile, @{n='TotalPhysicalMemoryGB';e={[math]::Round($_.TotalPhysicalMemory/1GB,2)}} | Format-List
}

Write-Section "Pagefile: Win32_PageFileSetting" {
    Get-CimInstance Win32_PageFileSetting | Select-Object Name, InitialSize, MaximumSize | Format-List
}

Write-Section "Pagefile: Win32_PageFileUsage" {
    Get-CimInstance Win32_PageFileUsage | Select-Object Name, AllocatedBaseSize, CurrentUsage, PeakUsage, TempPageFile, InstallDate | Format-List
}

Write-Section "Pagefile registry (Memory Management)" {
    Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' | Select-Object PagingFiles, ExistingPageFiles, ClearPageFileAtShutdown, DisablePagingExecutive, LargeSystemCache, SwapfileControl | Format-List
}

Write-Section "Memory: Win32_OperatingSystem (commit)" {
    Get-CimInstance Win32_OperatingSystem | Select-Object Caption, BuildNumber, LastBootUpTime, @{n='TotalVisibleMemGB';e={[math]::Round($_.TotalVisibleMemorySize/1MB,2)}}, @{n='FreePhysGB';e={[math]::Round($_.FreePhysicalMemory/1MB,2)}}, @{n='TotalVirtualGB';e={[math]::Round($_.TotalVirtualMemorySize/1MB,2)}}, @{n='FreeVirtualGB';e={[math]::Round($_.FreeVirtualMemory/1MB,2)}}, @{n='SizeStoredInPagingFilesGB';e={[math]::Round($_.SizeStoredInPagingFiles/1MB,2)}} | Format-List
}

Write-Section "Memory: perf counters (commit, cache, pages)" {
    $c = '\Memory\Committed Bytes','\Memory\Commit Limit','\Memory\% Committed Bytes In Use','\Memory\Available MBytes','\Memory\Cache Bytes','\Memory\Modified Page List Bytes','\Memory\Standby Cache Normal Priority Bytes','\Memory\Free & Zero Page List Bytes','\Memory\Pages/sec','\Memory\Page Faults/sec','\Memory\Pool Nonpaged Bytes','\Memory\Pool Paged Bytes','\Paging File(_Total)\% Usage','\Paging File(_Total)\% Usage Peak'
    $s = Get-Counter -Counter $c -SampleInterval 2 -MaxSamples 3 -ErrorAction Stop
    $s.CounterSamples | Group-Object Path | ForEach-Object { [pscustomobject]@{ Counter = $_.Name; Avg = [math]::Round((($_.Group | Measure-Object CookedValue -Average).Average),2); Max = [math]::Round((($_.Group | Measure-Object CookedValue -Maximum).Maximum),2) } } | Format-Table -AutoSize
}

Write-Section "Memory: commit peak via GetPerformanceInfo (kernel32)" {
    Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class PerfInfoX {
  [StructLayout(LayoutKind.Sequential)]
  public struct PERFORMANCE_INFORMATION { public uint cb; public UIntPtr CommitTotal; public UIntPtr CommitLimit; public UIntPtr CommitPeak; public UIntPtr PhysicalTotal; public UIntPtr PhysicalAvailable; public UIntPtr SystemCache; public UIntPtr KernelTotal; public UIntPtr KernelPaged; public UIntPtr KernelNonpaged; public UIntPtr PageSize; public uint HandleCount; public uint ProcessCount; public uint ThreadCount; }
  [DllImport("psapi.dll", SetLastError=true)] public static extern bool GetPerformanceInfo(out PERFORMANCE_INFORMATION pi, uint cb);
}
"@ -ErrorAction SilentlyContinue
    $pi = New-Object PerfInfoX+PERFORMANCE_INFORMATION
    $ok = [PerfInfoX]::GetPerformanceInfo([ref]$pi, [System.Runtime.InteropServices.Marshal]::SizeOf($pi))
    $pg = [double]$pi.PageSize.ToUInt64()
    [pscustomobject]@{
        OK = $ok
        CommitTotalGB = [math]::Round($pi.CommitTotal.ToUInt64()*$pg/1GB,2)
        CommitLimitGB = [math]::Round($pi.CommitLimit.ToUInt64()*$pg/1GB,2)
        CommitPeakGB  = [math]::Round($pi.CommitPeak.ToUInt64()*$pg/1GB,2)
        PhysicalTotalGB = [math]::Round($pi.PhysicalTotal.ToUInt64()*$pg/1GB,2)
        PhysicalAvailGB = [math]::Round($pi.PhysicalAvailable.ToUInt64()*$pg/1GB,2)
        SystemCacheGB = [math]::Round($pi.SystemCache.ToUInt64()*$pg/1GB,2)
        KernelPagedGB = [math]::Round($pi.KernelPaged.ToUInt64()*$pg/1GB,2)
        KernelNonpagedGB = [math]::Round($pi.KernelNonpaged.ToUInt64()*$pg/1GB,2)
        Handles = $pi.HandleCount; Processes = $pi.ProcessCount; Threads = $pi.ThreadCount
    } | Format-List
}

Write-Section "Memory: Get-MMAgent" {
    Get-MMAgent -ErrorAction Stop | Format-List
}

Write-Section "Memory Compression process" {
    Get-Process -Name 'Memory Compression' -ErrorAction Stop | Select-Object Name, Id, @{n='WS_MB';e={[math]::Round($_.WorkingSet64/1MB,1)}}, @{n='PM_MB';e={[math]::Round($_.PrivateMemorySize64/1MB,1)}} | Format-List
}

Write-Section "RAM: Win32_PhysicalMemory (installed)" {
    $m = Get-CimInstance Win32_PhysicalMemory
    $m | Select-Object BankLabel, DeviceLocator, Manufacturer, PartNumber, @{n='CapGB';e={[math]::Round($_.Capacity/1GB,1)}}, Speed, ConfiguredClockSpeed, ConfiguredVoltage, SMBIOSMemoryType, FormFactor | Format-Table -AutoSize
    "Installed total GB: " + [math]::Round((($m | Measure-Object Capacity -Sum).Sum)/1GB,2)
    "Usable (TotalPhysicalMemory) GB: " + [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB,2)
}

Write-Section "RAM: Win32_PhysicalMemoryArray" {
    Get-CimInstance Win32_PhysicalMemoryArray | Select-Object MemoryDevices, @{n='MaxCapacityGB';e={[math]::Round($_.MaxCapacityEx/1MB,0)}}, MemoryErrorCorrection | Format-List
}
