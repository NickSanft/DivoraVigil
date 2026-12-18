# Diagnosis and pulse: MEG Z490 ACE / i9-10900K / RTX 3080 (2026-12-18)

Everything here was read-only and run without elevation. Section 1 lists new probes run in this pass to confirm or refute the survey's findings.

## Bottom line

- **The main problem: the CPU runs at about 0.9-1.3 GHz.** It stays there even when Windows asks for 2-3 GHz and a thread is 100% busy. A stock 10900K boosts to 4.9-5.3 GHz, so CPU-bound work, games especially, runs about 4-5x slower than it should. Something below Windows is capping the clock: heat, a PROCHOT signal from the board/VRM, power delivery, or a BIOS power limit. Windows reports no limit, so finding the cause needs admin-level sensors or a look in the BIOS.
- **The only real crash evidence is old but serious.** A fatal CPU machine-check (WHEA 18, bugcheck 0x124) occurred in January 2026, in MCA bank 4, which is the power-control unit (PCU). Two more unclean shutdowns happened in the same two days. The PCU is also the block that enforces clock limits, so this crash and the low clock may share a cause.
- **Also active right now:** a Dropbox Updater spinning one thread since boot, catch-up from about 10.5 months powered off, and RGB/peripheral software that polls hardware sensors constantly.
- **Secondary items:** RAM at 2133 MT/s, GPU at PCIe x8, NVIDIA App container crash loops, and Fast Startup resume failures.

## 1. Verification done in this pass

| Probe | Result | Effect on findings |
|---|---|---|
| Timed single-thread loop (64-bit multiply-add chain, 4 cycles per iteration): 6 runs of 0.2 s, then one 5 s run | Effective clock **977 MHz** and **1,128 MHz** | Confirms the low clock without relying on the APERF/MPERF counters, so it is not a hypervisor counting artifact |
| During the 5 s run: CallNtPowerInformation, plus PDH `Actual Frequency` and `Performance Limit Flags` | OS requested up to **2,900 MHz**. Actual Frequency was 948-1,321 MHz. Flags = 0, % Performance Limit = 100, MhzLimit = 3701 | The hardware delivers about 40% of what Windows requests, and no OS or firmware (_PPC) limit is reported |
| NtQuerySystemInformation class 88 (SystemProcessIdInformation), no admin | PID 18092 is `C:\Program Files\Dropbox\DropboxUpdater\136.0.7068.317\updater.exe`. The Dropbox app (282.4.9012) is installed but not running. Still at 104% of one thread at 10:15 | The runaway updater is now identified |
| Kernel-Boot 27 | 2026-12-18 09:40:20 BootType=1 (Fast Startup resume) | The "explorer/sihost restart at 09:40:23" was the logon after resume, not a shell crash. The updater started with the boot |
| User32 1074 since 12/15 | Restarts came from TrustedInstaller (13:44), MoNotificationUx (13:31) and Start menu (11:32). Power-offs at 09:20 and 23:13 | None of the 12/15 restarts was a crash |
| Kernel-Power 41 and Kernel-General 12, re-read | The 12/15 09:15 KP41 is about the session that ended uncleanly after 2026-01-30 15:43, which was then followed by 10.5 months off. The 09:20 KP41 is a Fast Startup failure | No unclean shutdown has happened since 12/15 |
| NVMe re-sampled for 15 s under heavy load (defrag plus servicing: 1,621 reads/s, 3,112 writes/s) | Average read 0.28 ms (max 0.48), average write 0.09 ms | The drive is healthy under load. The storage "high" finding is downgraded |
| Kernel-General 1 (system time changes) | No large real-time-clock jumps on any boot | Rules out a dead CMOS battery or BIOS reset as the reason XMP is off or Fast Startup fails |
| Services, PnP devices and uninstall keys | No Intel XTU, ThrottleStop, MSI Center or Intel DTT installed | A software-applied power limit is unlikely. Look at the BIOS and hardware instead |
| Top CPU users at 10:15 (Win32_Process time deltas) | updater.exe 104%, LibHWInfo 29%, System 19%, defragsvc 18%, TT RGB Plus 12%, Razer CefSharp 10% (all % of one thread) | Servicing (AppXSvc, wuauserv) has calmed down. ScheduledDefrag finished D: at 10:13, but the C: run ended with 0x800710E0, so C: retrim is still not completing |
| Shell property System.Volume.BitLockerProtection | 2 (off) on both C: and D: | BitLocker is not a factor |

## 2. Pulse: ranked issues

| # | Issue | Confidence | Impact | Needs the user? |
|---|---|---|---|---|
| 1 | CPU clock capped at about 1 GHz below the OS | **High** that it is happening; medium-low on the cause | Severe: everything CPU-bound is 4-5x slower, games stutter | Yes (BIOS, physical check, admin tool) |
| 2 | Fatal MCE 0x124 (PCU bank) plus clustered unclean shutdowns, Jan 2026 | Medium | Crash and freeze risk | Yes (BIOS, stock settings) |
| 3 | Dropbox Updater spinning one thread since boot | High | 5% of total CPU, heat, may starve idle maintenance | A restart fixes it. Ending it now needs admin |
| 4 | Update, Store, Defender and indexer catch-up after ~10.5 months off | High; transient | Heavy background load for hours or days, made longer by #1 | Leave the PC on and online, then restart |
| 5 | Thermaltake (LibHWInfo/HWiNFO) and Razer pollers | High for CPU cost; low-medium for stutter | About half a thread now, plus possible DPC hitches | Optional: trim or close them |
| 6 | RAM at JEDEC 2133 MT/s, kit rated DDR4-3200 CL16 | High (fact) | 5-10% in memory-bound work; not a crash cause | BIOS (XMP), after #1 and #2 |
| 7 | NVIDIA App container crash loops (232 crashes) | High for the past; medium that it recurs | CPU and disk churn during bursts | Reinstall or remove NVIDIA App |
| 8 | GPU at PCIe 3.0 x8 (USB card in the second CPU slot) | High (fact) | 2-5% FPS | Move the card |
| 9 | Fast Startup resume failures (3), misleading uptime | High (fact) | Slow or failed boots; stale kernel state | Turn off Fast Startup (admin) |
| 10 | NVMe: one controller reset; slow I/O only at near-idle | Low-medium | Possible multi-second freeze if resets recur | Monitor |

### 1. CPU clock capped at about 1 GHz

- **Evidence.** The survey measured % Processor Performance at 21.6-37.9% of 3.7 GHz on all 20 logical CPUs for 86 s. The value was the same on every core, which fits a package-wide cap (client Comet Lake has a single core-frequency domain). This pass measured 0.98 and 1.13 GHz with timed loops while Windows requested up to 2.9 GHz. No limit is visible to Windows: % Performance Limit 100, Limit Flags 0, Kernel-Processor-Power 37 count 0, ACPI thermal zone throttle 0.
- **The PC is slow, not overloaded.** % Processor Time reads 40-60%, but % Processor Utility, the actual work done, is only 11-13%.
- **Likely causes, most likely first:**
  - (a) CPU thermal throttling from a cooler fault: pump or fan failure, a loose mount, or paste that dried out during storage. The rest of the system is cool (GPU 24 C, NVMe 35 C, HDD 28 C), so the fault would be at the CPU cooler, not case airflow. The intake answer "noisy or hot" fits this.
  - (b) BD PROCHOT asserted by the VRM or board, or a problem with the EPS 12 V CPU power feed. Both are classic causes of a CPU stuck near its 800 MHz minimum.
  - (c) Very low PL1/PL2/IccMax limits set in the BIOS.
  - (d) Least likely: an interaction between the hypervisor (VBS and VirtualMachinePlatform are on) and the legacy P-state firmware.
- **Safest next steps, in order:**
  1. Restart (not Shut down). Then open Task Manager > CPU and watch Speed while launching an app. It should exceed 3.7 GHz.
  2. If it doesn't, open BIOS > Hardware Monitor; nothing needs installing. Check the CPU temperature (about 30-45 C at idle is normal) and the CPU fan and pump RPM. Physically confirm the pump is running and both EPS 8-pin connectors are fully seated.
  3. As admin, run HWiNFO64 in sensors-only mode. Read the core clocks, package temperature and power, and the throttle reasons: thermal, PROCHOT EXT, PL1/PL2, current/EDP, VR thermal.
  4. Update the BIOS from 1.10 to the latest, load optimized defaults, and confirm that Turbo, Speed Shift and C-states are on and the power limits are at default.
  5. Only if all of that is clean: test with the hypervisor disabled. This needs admin and a reboot, is reversible, and stops WSL2 until re-enabled.

### 2. Fatal machine-check crash and clustered unclean shutdowns (Jan 2026)

- **Evidence.**
  - The crash was a WHEA-Logger 18 event: Processor Core, MCE bank 4, MCi_STATUS 0xBA00000081000402 (valid, uncorrected, processor context corrupt; MCACOD 0x0402 = internal error). It was paired with Kernel-Power 41 BugcheckCode 292 (0x124), logged at the 2026-01-30 12:26 boot. The crash happened in the session that started 2026-01-29 13:13, whose last log entry was at 13:42.
  - volmgr 161 shows that writing the crash dump failed.
  - Three of the four January sessions ended uncleanly: one about 1 minute after boot (1/29 12:13), the MCE session, and the 1/30 session after 15:43.
  - The NVMe drive's lifetime SMART log counts 46 unsafe shutdowns.
  - Since then: no WHEA events of any kind, but only about 3 days of runtime.
- **Correlation with #1.** On client Comet Lake, bank 4 is the PCU, the same unit that enforces thermal, PROCHOT and power limits. A shared root cause (power delivery or VR, thermal, or a marginal CPU) is plausible.
- **Microcode.** The BIOS supplies 0xCA and Windows loads 0xE0 at boot, which is not the newest. BIOS-level fixes are also missing.
- **Next steps.** Fix #1 first. Then update the BIOS, keep the CPU at Intel defaults (no MSI Enhanced Turbo, no undervolt), and leave XMP off until the system is stable. Set Startup and Recovery to "Automatic memory dump" (admin) so the next crash leaves a dump. If it happens again, check the PSU and run a stability test (with the user's consent).

### 3. Dropbox Updater spinning one thread

- **Evidence.** The process runs as SYSTEM and was started by Task Scheduler at the 09:40:20 resume. It uses 97-104% of one thread with zero I/O and writes nothing to its log (last written 12/15 22:38). The Dropbox app itself is not running.
- **Impact.** One of 20 threads is burned around the clock, adding heat. It may also keep the PC from counting as idle, which would starve Automatic Maintenance such as the C: retrim (low confidence).
- **Next steps.** A restart ends it. If it returns after the next boot, update or reinstall Dropbox, or uninstall Dropbox and its updater if Dropbox isn't used. To end it now: Task Manager as admin > Details > End task.

### 4. Servicing catch-up after being off for about 10.5 months

- **Evidence.**
  - Windows Update history has no installs between 2026-01-30 and 2026-12-15.
  - The 26H2 download failed 3 times with 0x80240034.
  - At about 10:06 the survey sampled AppXSvc at about 1 thread, wuauserv at 0.4-0.9, MsMpEng at 0.5-0.9 and SearchIndexer re-indexing. These had calmed by 10:15.
  - 129 file operations are waiting for a restart (PendingFileRenameOperations).
- **Next steps.** Leave the PC online and idle until servicing finishes, restart once, then re-measure. Look into the 26H2 failures only if they continue.

### 5. RGB and peripheral pollers

- **Evidence.**
  - LibHWInfo (the Thermaltake Tool engine; it bundles HWiNFO and loads the HWiNFO_204 kernel driver from %TEMP%) uses 29-35% of one thread, and TT RGB Plus 12-45%.
  - The Razer stack runs 23 processes using 1.3 GB, with its CefSharp subprocesses at about 10%.
  - Two HWiNFO engines, the MSI MysticLight SDK, Razer Chroma and Logitech LampArray all run at once.
  - DPC time is 0.5-1.2%, which is not alarming now.
- **Context.** These CPU costs are inflated by about 4x by #1; at a normal clock they would be roughly a quarter of what is shown.
- **Next steps.** Compare stutter with TT RGB Plus and Thermaltake Tool exited. Remove unused Razer modules. Avoid running several sensor tools at once (HWMonitor, HWiNFO, and the future app).

### 6. RAM at JEDEC speed

- **Evidence.** Two G.Skill F4-3200C16-16GVS sticks in A2/B2 run at 2133 MT/s and 1.20 V. XMP is off.
- **Next step.** Enable XMP only after #1 and #2 are fixed and the BIOS is updated, then run a memory test.

### 7. NVIDIA App container crash loops

- **Evidence.** All crashes share one signature: nvcontainer 1.48.3660.2504, exception 0xc0000409 at offset 0xd9d05. There have been two bursts, each within hours of an NVIDIA software change:
  - 2026-01-29/30: 144 crashes, after the NVIDIA App was installed.
  - 2026-12-15: 88 crashes from 12:35 to 16:28, after driver 621.47 was installed at 10:01. Windows Update also pushed NVIDIA driver 32.0.16.1088 that day.
  - None since then.
- **Next steps.** Update or reinstall the NVIDIA App, or uninstall it and keep only the driver. Use a single driver source.

### 8. GPU at PCIe x8

- **Evidence.** The Renesas USB 3.0 card sits on the x8 CPU root port (1905). That splits the CPU lanes, so the GPU runs at x8 instead of x16.
- **Next step.** Move the card to a chipset-wired slot, then confirm the GPU reports width 16.

### 9. Fast Startup resume failures

- **Evidence.** Kernel-Boot 29 appears on 2025-09-28, 2026-01-29 and 2026-12-15, each paired with a Kernel-Power 41 showing SleepInProgress=6.
- **Next step.** Turn off Fast Startup (admin). Until then, use Restart rather than Shut down when troubleshooting.

### 10. NVMe

- **Evidence.**
  - There was one stornvme 129 controller reset, at 12/15 19:42, during heavy Windows Update install I/O.
  - Latency spikes appear only at very low IOPS. That fits power-state wake-ups: the NVMe idle timeout is 200 ms and PCIe ASPM is set to Moderate.
  - Under load the drive is healthy, and SMART is clean: 1% used, 0 media errors.
- **Next steps.** Monitor. If 129 resets recur, check the drive's firmware with Seagate's tools, test with ASPM off, and update the BIOS.

### Low priority and hygiene (no likely speed impact)

- **Power and timers:**
  - Timer resolution is held at 1 ms. Finding the requesting app needs `powercfg /energy` (admin).
  - Windows sees legacy P-states only (event 55, unchanged since 2025-06), meaning Speed Shift isn't exposed. Enable it after the BIOS update.
- **Firmware and security:**
  - Resizable BAR is off (BAR1 256 MiB); enabling it needs both a BIOS and a VBIOS update.
  - The BIOS is 1.10 from 2020.
  - Secure Boot is off, and the 2023 Secure Boot certificate update is pending (TPM-WMI 1801).
- **Maintenance and cleanup:**
  - C: has had no successful periodic retrim since 2025-07-03 (real-time TRIM is on). Run Optimize Drives once while the PC is idle.
  - About 12 apps start at logon, and the OneDrive logon task runs even though its Run entry is disabled.
  - A stale 2.3 GB MEMORY.DMP from 2022 sits on C:.
- **Outdated software and drivers:**
  - Outdated or end-of-life software: 7-Zip 19, PuTTY 0.74, .NET 3.1/6, Node 18.
  - Several audio stacks are installed side by side.
  - The Realtek 2.5GbE and Intel MEI drivers are old.

## 3. Cross-domain correlation

| When | What happened |
|---|---|
| 2025-06-11 | OS installed. Event 55 (legacy P-states) unchanged on every boot since |
| 2025-09-28 | Fast Startup failure. The only GPU timeout ever (6x nvlddmkm 153) |
| ~2025-09 to 2026-01-29 | PC mostly off |
| 2026-01-29/30 | Fast Startup failure; a session died 1 minute after boot; NVIDIA App installed, then 144 nvcontainer crashes; **fatal MCE 0x124 (dump failed)**; unclean end after 15:43 |
| 2026-01-30 to 2026-12-15 | PC off for about 10.5 months |
| 2026-12-15 | Cold boot (KP41 logged for the January session); power-off, then Fast Startup failure; Thermaltake Tool installed 09:32; NVIDIA driver 10:01 (LibHWInfo crashed in the old nvml.dll at 10:01:42); 88 nvcontainer crashes 12:35-16:28; update restarts 13:31 and 13:44; stornvme reset 19:42 during update installs; hybrid shutdown 23:13 |
| 2026-12-18 09:40 | Fast Startup resume. Dropbox Updater starts spinning. CPU measured at about 1 GHz all morning |

- **Instability follows each wake from long storage.** On the software side, catch-up updates and driver changes explain it: both nvcontainer loops start within hours of an NVIDIA change. On the hardware side, an AIO pump, thermal paste or PSU can degrade while a PC sits unused. Check for this as part of #1.
- **#1 and #2 both point at the PCU.** The fatal MCE was in the PCU bank, and the clock cap sits below the OS with no limit reported to Windows, which is also PCU territory.
- **#1 amplifies #3-#5.** Every background CPU cost looks about 4x larger. Busy time of 40-60% against only 11-13% utility likely keeps idle detection from firing, so maintenance is cancelled again and again (Defrag 264 and 0x800710E0) and the backlog lingers.
- **No GPU link to the slowdown.** Since the driver loaded 68 hours ago, the GPU has logged 0 us of hardware slowdown, thermal slowdown or power brake. It idles at 24 C, and there have been no timeouts since 2025-09-28. The display runs 4K at 120 Hz and HAGS is on.

## 4. Refuted or downgraded findings

- **"Shell crash at 09:40:23"** was the logon after the Fast Startup resume.
- **"18 GPU LiveKernelEvent 117"** is a single 2025-09-28 timeout report that WER re-submits on every boot (same Report Id and dump).
- **The 12/15 Kernel-Power 41 events** are not new crashes. One records the session that ended on Jan 30; the other is a Fast Startup failure.
- **NVMe "erratic high latency"** is downgraded from high to watch. Latency is under 0.5 ms under load; the near-idle spikes are a power-state artifact. The single 129 reset is what to watch.
- **PCIe Gen1 at idle** (GPU) is normal power saving. Gen3 maximum on the GPU and NVMe is the Z490/Comet Lake platform limit.
- **"Counters may be a hypervisor artifact"** is refuted by the timed loop.
- **"Old microcode"** is only partly true: Windows loads 0xE0 at boot, but that is still not current.
- **CMOS reset as the cause of XMP-off or Fast Startup failures:** refuted, because the real-time clock shows no jump.
- **A software power limit from a tuning tool:** none is installed.
- **Memory pressure, pagefile, handle leaks, disk space, Defender and display settings:** all healthy. The nonpaged pool (about 675 MB) is worth trending.

## 5. Order of operations (safest first)

1. **Restart** (not Shut down). This ends the Dropbox Updater, applies the 129 pending file operations and resets kernel state. Then re-check the CPU speed under load.
2. **If the CPU is still around 1 GHz:** check temperatures and fan/pump RPM in the BIOS Hardware Monitor, inspect the cooler and EPS connectors, then run HWiNFO64 as admin to read the throttle reasons.
3. **BIOS update** to the latest version, load defaults, and check Turbo, Speed Shift and C-states, the power limits, and BD PROCHOT.
4. **Housekeeping:**
   - Turn off Fast Startup.
   - Reinstall or remove the NVIDIA App and use one driver source.
   - Trim TT RGB Plus and Razer.
   - Move the USB card.
   - Update or remove Dropbox.
   - Let updates finish, then run Optimize Drives on C: once.
5. **Only once the PC is stable:** enable XMP, then ReBAR, then Secure Boot.

## 6. What the app must detect (data source and rule)

| # | Detector | Data source (no admin unless marked) | Rule |
|---|---|---|---|
| 1 | Hardware clock cap | PDH `\Processor Information(*)\Actual Frequency` (or % Processor Performance x nominal), `Processor Frequency` (requested), `Performance Limit Flags`, `% Performance Limit`; Win32_Processor.MaxClockSpeed; Kernel-Processor-Power 37 and 55. Optional user-run 1 s timed loop as an independent check. **Admin service** reads MSRs 0x19C/0x1B1 (thermal and PROCHOT log), 0x64F (core perf limit reasons), RAPL package power, temperatures and fan RPM (LibreHardwareMonitor driver) to name the cause | Over at least 60 s with any CPU at 50% or more busy: actual < 0.6 x requested **and** < 0.5 x nominal, with flags = 0, means "clock capped below OS (critical)". Perf Limit < 100, flags not 0, or event 37 means "firmware limit". Show Utility next to % Processor Time |
| 2 | Machine checks and crash type | System log WHEA-Logger 17/18/19/47 (decode MCi_STATUS: VAL/UC/PCC, MCACOD, bank); Kernel-Power 41 fields; volmgr 161; Kernel-Boot 27/29 | Any event 18 is critical and stays in the pulse. Corrected events (19/47) in the last 24 h mean warning. Classify KP41: Bugcheck not 0 = BSOD; SleepInProgress=6 plus Boot 29 = Fast Startup failure; PowerButtonTimestamp not 0 = forced off; all zero = hang or power loss. Flag "dump failed" |
| 3 | Runaway process | Win32_Process Kernel/UserModeTime deltas (works for SYSTEM); **NtQuerySystemInformation class 88 for the image path of any PID**; Win32_Service.ProcessId for the host service; `\Process(*)\IO Data Operations/sec` | At least 90% of one thread for 10 minutes or more with I/O near 0 means "spinning". At least 30% for 60 minutes means "heavy". Track recurrence across boots |
| 4 | Servicing backlog | Microsoft.Update.Session QueryHistory (UTC, HResult); svchost-to-service mapping (Win32_Service PID joined with `\Process(*)\ID Process`); TiWorker, MsMpEng, SearchIndexer CPU; PendingFileRenameOperations count | More than 30 days since the last install means "catch-up expected". Servicing CPU above 1 thread for more than 15 minutes means an active-servicing item. The same update failing 3 or more times means an error |
| 5 | Background pollers | Known-vendor process list plus CPU deltas; Win32_SystemDriver PathName in user-writable folders; ETW DPC/ISR per driver (**admin**) | A vendor utility averaging 10% or more of one thread over 10 minutes means an overhead item. Two or more sensor engines running means a contention warning. A kernel driver loaded from Temp or AppData means a hygiene warning |
| 6 | RAM below rated speed | Win32_PhysicalMemory ConfiguredClockSpeed, ConfiguredVoltage, PartNumber (decode table) | Configured speed more than 5% below rated |
| 7 | Crash loops | Application log 1000 (app, version, module, offset), WER 1001 (Report Id), ReportArchive folder counts; driver-install times (UserPnp 20003, Windows Update history, uninstall InstallDate) | The same app and offset 10 or more times per hour becomes one issue, annotated with any driver change in the prior 24 h. Dedupe WER by Report Id or dump path |
| 8 | PCIe link width | Get-PnpDeviceProperty, enumerating all properties: DEVPKEY_PciDevice_CurrentLinkWidth / MaxLinkWidth (a boot-time snapshot); nvidia-smi pcie.link.* for the live generation; DEVPKEY_Device_Parent/Children for root-port siblings | GPU current width below max width: warn and name the sibling device on the other CPU root port. Ignore generation downshift at idle |
| 9 | Fast Startup health and true uptime | Kernel-Boot 27 BootType and 29; HiberbootEnabled | Any Boot 29 means a warning. Uptime counts from the last BootType 0, not LastBootUpTime |
| 10 | Storage stalls | PDH PhysicalDisk latency plus IOPS; stornvme/storahci/disk 129/153/7/51/11; NVMe SMART via IOCTL_STORAGE_QUERY_PROPERTY (protocol-specific, log 0x02, access=0) | Flag NVMe latency only when IOPS is at least 50 and the average exceeds 5 ms for at least 30 s. Any 129/153 event is an item. Alert on SMART deltas (UnsafeShutdowns, MediaErrors, CriticalWarning, PercentageUsed) |
| 11 | Context and hygiene | NtQueryTimerResolution (the requesting app needs **admin** `powercfg /energy`); event 55 parse (legacy vs CPPC); nvidia-smi BAR1 size; Win32_BIOS date against a per-board table; Defrag 258/264 events and ScheduledDefrag result; event-log month histogram (dormancy); Secure Boot registry | ReBAR off on a GPU with 8 GB or more; BIOS more than 2 years behind; no C: retrim in more than 30 days; event-log gap of more than 30 days means "expect catch-up" |

## 7. Data unavailable without admin, and workarounds

- **CPU temperature, package power, throttle reasons, fan/pump RPM, voltages.** These need a kernel driver (MSR, SuperIO, EC access). MSAcpi_ThermalZoneTemperature is access-denied, Win32_TemperatureProbe returns null, and `\Thermal Zone Information` is a static 28 C board value. Use an elevated service (LibreHardwareMonitorLib) or HWiNFO shared memory when HWiNFO is running.
- **SYSTEM and elevated processes.** Command line, path and Get-Process CPU/StartTime are hidden. Workarounds: NtQuerySystemInformation class 88 for the image path, Win32_Process for CPU times.
- **Hidden scheduled tasks** (Google, Dropbox and Edge updaters) and the C:\Windows\System32\Tasks folder.
- **Protected logs:** Diagnostics-Performance/Operational (boot and shutdown degradation), Kernel-LiveDump, Dxgkrnl-Admin/Operational. Get-WinEvent reports "No events found" instead of access denied, so check with `-ListLog` first.
- **Dumps:** LiveKernelReports, MEMORY.DMP contents, SYSTEM-context WER reports and the report queue.
- **Storage:** Get-StorageReliabilityCounter, MSStorageDriver_FailurePredictStatus, Get-StorageFirmwareInformation, raw or ATA SMART for the HDD (NVMe SMART works through the IOCTL), `defrag /A` (returns exit 0 even when denied), vssadmin, and protected folder sizes (which show as 0 bytes and must be reported as unknown).
- **Other:** Get-MMAgent; the timer-resolution requester (`powercfg /energy`); per-driver DPC/ISR (needs an ETW kernel trace); Defender exclusion values.
- **Has a non-admin alternative:** Confirm-SecureBootUEFI (read the registry instead); Get-WindowsOptionalFeature (use Win32_OptionalFeature instead).
- **Unavailable even with admin:**
  - nvidia-smi per-process VRAM under WDDM; use PDH `GPU Process Memory` instead.
  - Reliability Monitor (RAC) history only starts on 2026-12-15 on this build; build failure history from the event logs instead.
