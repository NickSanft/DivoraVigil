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

$since = (Get-Date).AddDays(-90)

Write-Section "System log disk/storage events, last 90 days (summary by provider+id)" {
    $prov = @('disk','stornvme','storahci','Ntfs','Microsoft-Windows-Ntfs','volmgr','partmgr','iaStorAC','iaStorAVC','nvme','Microsoft-Windows-StorPort')
    $all = @()
    foreach ($p in $prov) {
        try { $all += Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName=$p; StartTime=$since} -ErrorAction Stop } catch { if ($_.Exception.Message -notmatch 'No events') { "Provider $p : " + $_.Exception.Message } }
    }
    "Total events from storage providers: " + $all.Count
    $all | Group-Object ProviderName, Id | Sort-Object Count -Descending | ForEach-Object {
        $g = $_.Group | Sort-Object TimeCreated
        [pscustomobject]@{ ProviderId = $_.Name; Count = $_.Count; Level = $g[0].LevelDisplayName; First = $g[0].TimeCreated; Last = $g[-1].TimeCreated }
    } | Format-Table -AutoSize
    $global:storEvents = $all
}

Write-Section "Targeted IDs: disk 7/11/15/51/52/153/154/157, stor* 129, Ntfs 50/55/57/98/140 (latest 40 with message)" {
    $ids = @{ 'disk' = @(7,11,15,51,52,153,154,157); 'stornvme' = @(129,11); 'storahci' = @(129,11); 'Ntfs' = @(50,55,57,98,140,137,136); 'Microsoft-Windows-Ntfs' = @(50,55,57,98,140,137,136) }
    $hits = @()
    foreach ($k in $ids.Keys) {
        try { $hits += Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName=$k; Id=$ids[$k]; StartTime=$since} -ErrorAction Stop } catch { if ($_.Exception.Message -notmatch 'No events') { "$k : " + $_.Exception.Message } }
    }
    "Targeted hit count: " + $hits.Count
    $hits | Group-Object ProviderName, Id | Sort-Object Count -Descending | ForEach-Object { $g = $_.Group | Sort-Object TimeCreated; [pscustomobject]@{ ProviderId=$_.Name; Count=$_.Count; First=$g[0].TimeCreated; Last=$g[-1].TimeCreated } } | Format-Table -AutoSize
    $hits | Sort-Object TimeCreated -Descending | Select-Object -First 40 TimeCreated, ProviderName, Id, LevelDisplayName, @{n='Msg';e={ ($_.Message -replace '\s+',' ').Substring(0, [math]::Min(300, ($_.Message -replace '\s+',' ').Length)) }} | Format-List
}

Write-Section "Other storage-provider events (non-informational) latest 25" {
    $global:storEvents | Where-Object { $_.Level -le 3 } | Sort-Object TimeCreated -Descending | Select-Object -First 25 TimeCreated, ProviderName, Id, LevelDisplayName, @{n='Msg';e={ $m = ($_.Message -replace '\s+',' '); if ($m) { $m.Substring(0,[math]::Min(300,$m.Length)) } }} | Format-List
}

Write-Section "Windows Memory Diagnostic results (System log, all time)" {
    try { Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-MemoryDiagnostics-Results'} -ErrorAction Stop | Select-Object TimeCreated, Id, LevelDisplayName, Message | Format-List } catch { "Result: " + $_.Exception.Message }
    try { Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-MemoryDiagnostics-Schedule'} -ErrorAction Stop | Select-Object TimeCreated, Id, Message | Format-List } catch { "Schedule: " + $_.Exception.Message }
}

Write-Section "WHEA memory/hardware errors last 90 days (context)" {
    try { Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-WHEA-Logger'; StartTime=$since} -ErrorAction Stop | Group-Object Id | Select-Object Name, Count | Format-Table -AutoSize } catch { "WHEA: " + $_.Exception.Message }
}

Write-Section "Resource-Exhaustion-Detector (low virtual memory, event 2004) last 90 days" {
    try {
        $r = Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Resource-Exhaustion-Detector'; StartTime=$since} -ErrorAction Stop
        "Count: " + $r.Count
        $r | Select-Object -First 10 TimeCreated, Id, @{n='Msg';e={ $m = ($_.Message -replace '\s+',' '); $m.Substring(0,[math]::Min(600,$m.Length)) }} | Format-List
    } catch { "RED: " + $_.Exception.Message }
}

Write-Section "Application Popup 26 / pagefile-related (Kernel / Application Popup) last 90 days" {
    try { Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Application Popup'; StartTime=$since} -ErrorAction Stop | Select-Object -First 15 TimeCreated, Id, @{n='Msg';e={ $m = ($_.Message -replace '\s+',' '); $m.Substring(0,[math]::Min(300,$m.Length)) }} | Format-List } catch { "Popup: " + $_.Exception.Message }
    try { Get-WinEvent -FilterHashtable @{LogName='System'; ProviderName='Microsoft-Windows-Kernel-Memory'; StartTime=$since} -ErrorAction Stop | Group-Object Id | Select-Object Name, Count | Format-Table } catch { "Kernel-Memory: " + $_.Exception.Message }
}

Write-Section "TRIM: fsutil behavior query DisableDeleteNotify" {
    & fsutil behavior query DisableDeleteNotify 2>&1
    "exit=" + $LASTEXITCODE
}

Write-Section "TRIM fallback: registry FileSystem DisableDeleteNotification" {
    Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -ErrorAction Stop | Select-Object DisableDeleteNotification, NtfsDisableLastAccessUpdate, NtfsDisable8dot3NameCreation, LongPathsEnabled, RefsDisableDeleteNotification | Format-List
}

Write-Section "Optimize-drive schedule: Get-ScheduledTask ScheduledDefrag" {
    $t = Get-ScheduledTask -TaskPath '\Microsoft\Windows\Defrag\' -ErrorAction Stop
    $t | Select-Object TaskName, State, @{n='Triggers';e={ ($_.Triggers | ForEach-Object { $_.CimClass.CimClassName + ' ' + $_.Enabled }) -join '; ' }}, @{n='Action';e={ ($_.Actions | ForEach-Object { $_.Execute + ' ' + $_.Arguments }) -join '; ' }} | Format-List
    $t | Get-ScheduledTaskInfo -ErrorAction Stop | Select-Object TaskName, LastRunTime, LastTaskResult, NextRunTime, NumberOfMissedRuns | Format-List
}

Write-Section "Defrag/optimize events (Application log, Defrag provider) last 90 days" {
    try {
        $d = Get-WinEvent -FilterHashtable @{LogName='Application'; ProviderName='Microsoft-Windows-Defrag'; StartTime=$since} -ErrorAction Stop
        "Count: " + $d.Count
        $d | Select-Object -First 15 TimeCreated, Id, @{n='Msg';e={ ($_.Message -replace '\s+',' ') }} | Format-List
    } catch { "Defrag: " + $_.Exception.Message }
}

Write-Section "Get-Volume optimization: defrag /A analyse (read-only; likely needs admin)" {
    & defrag.exe C: /A 2>&1 | Select-Object -First 30
    "exit=" + $LASTEXITCODE
}

Write-Section "Storage Sense registry (HKCU StorageSense Parameters StoragePolicy)" {
    $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'
    if (Test-Path $k) { Get-ItemProperty $k | Format-List } else { "Key not present: $k (Storage Sense never configured -> off by default)" }
    $pk = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\StorageSense'
    if (Test-Path $pk) { Get-ItemProperty $pk | Format-List } else { "No Storage Sense policy key ($pk)" }
}

Write-Section "Hibernation / Fast Startup config (registry read)" {
    Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction Stop | Select-Object HibernateEnabled, HibernateEnabledDefault, HiberFileSizePercent, HiberFileType | Format-List
    Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -ErrorAction SilentlyContinue | Select-Object HiberbootEnabled | Format-List
}

Write-Section "Root system files (hiberfil.sys / pagefile.sys / swapfile.sys) sizes" {
    Get-ChildItem -Path 'C:\' -Force -File -ErrorAction Stop | Where-Object { $_.Name -in 'hiberfil.sys','pagefile.sys','swapfile.sys','DumpStack.log','DumpStack.log.tmp' } | Select-Object Name, @{n='SizeGB';e={[math]::Round($_.Length/1GB,2)}}, LastWriteTime | Format-Table -AutoSize
    foreach ($dl in (Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveLetter -ne 'C' -and $_.DriveType -eq 'Fixed' }).DriveLetter) {
        Get-ChildItem -Path ($dl + ':\') -Force -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -in 'pagefile.sys','swapfile.sys' } | Select-Object FullName, @{n='SizeGB';e={[math]::Round($_.Length/1GB,2)}} | Format-Table -AutoSize
    }
}

Write-Section "Memory dump files (C:\Windows\MEMORY.DMP, Minidump) sizes" {
    if (Test-Path 'C:\Windows\MEMORY.DMP') { Get-Item 'C:\Windows\MEMORY.DMP' -Force -ErrorAction SilentlyContinue | Select-Object FullName, @{n='SizeGB';e={[math]::Round($_.Length/1GB,2)}}, LastWriteTime | Format-List } else { "No C:\Windows\MEMORY.DMP (or not visible)" }
    try { Get-ChildItem 'C:\Windows\Minidump' -ErrorAction Stop | Sort-Object LastWriteTime -Descending | Select-Object -First 20 Name, Length, LastWriteTime | Format-Table -AutoSize } catch { "Minidump: " + $_.Exception.Message }
}
