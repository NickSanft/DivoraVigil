# 02. This PC: what the survey found, and what to fix first

[← back to index](README.md) · [plan 01: Divora Vigil](01-divora-vigil.md) · [decisions](DECISIONS.md)

_Written 18 December 2026 from a read-only, unelevated survey of the owner's PC: an MSI MEG Z490 ACE with an i9-10900K, an RTX 3080 and Windows 11 Pro build 26200. The survey had five parts (CPU/memory/live counters, GPU/display, reliability/crashes, storage/memory, software/config), followed by a cross-examination pass and a re-check today. The owner reported game stutter and FPS drops, and a PC that is noisy or hot. Nothing was changed on the PC. The raw evidence is in `fixtures/raw/2026-12-18/` (gitignored). This list is the first Pulse Vigil has to reproduce on its own (plan 01, V8 and V16)._

---

## 1. Bottom line

- **The CPU runs at about a third of its speed, or less.** In a 10-minute PDH trace at mostly light load the effective clock was about **1.6 GHz median and 2.1 GHz peak**, and an `imul` probe read 1.4–1.7 GHz (18 December, from 10:47). Earlier in the morning it was about 1.0–1.3 GHz. In the P0b capture (11:29–11:40, one thread kept busy) the busy cores ran at a median **1.3 GHz** while Windows requested a median 3.1 GHz for them. A stock i9-10900K boosts to 4.9–5.3 GHz. Windows asks for more (up to about 3 GHz requested) and reports **no limit**: `% Performance Limit` 100, `Performance Limit Flags` 0, Kernel-Processor-Power 37 count 0. Something below Windows holds the clock down, and **HWiNFO64 named it at 12:53: heat.**
  - The CPU package sat at 99–101 °C while drawing only about 13 W, with core and package thermal throttling flagged in every sample. PROCHOT and every power-limit flag stayed off, and the BIOS power limits are unlimited.
  - Everything else is cool (VRM 50 °C, chipset 33 °C, RAM 31–35 °C, GPU 26 °C), so the cooler is not taking heat away from the CPU: a stopped, dry or air-locked pump, a loose mount, or paste that dried out during the 10.5 months the PC was off. The cooler is a Thermaltake Water 3.0 360 ARGB Sync AIO from the original late-2020 build, about six years old (§ 3.1).
  - The pump is on the CPU fan header, which reads about 7,900 RPM: about twice the pump's 3,600 RPM rating. A pump with little to push, or a failing one reporting a wrong speed.
  - **The fix is a new cooler.** The evidence trail, the replacement options and the steps are in the case study, [`docs/case-studies/2026-12-18-failed-cpu-cooler/`](../docs/case-studies/2026-12-18-failed-cpu-cooler/README.md).

  Every CPU-bound task, games included, runs several times slower than it should. That fits both "stutter" and "noisy or hot".
- **The one serious crash is old, but it points the same way.** A fatal machine check in the January 2026 session: WHEA-Logger 18, bugcheck 0x124, MCA bank 4. On client Comet Lake, bank 4 is the power control unit (PCU), the same block that enforces clock limits. The dump write failed (volmgr 161).
- **Also active now:**
  - a runaway Dropbox updater;
  - catch-up after about 10.5 months off;
  - RGB and peripheral software polling hardware.
- **Smaller items:**
  - RAM at JEDEC 2133;
  - the GPU at PCIe x8;
  - NVIDIA App crash bursts;
  - Fast Startup resume failures.

## 2. The ranked list (Pulse #0)

| # | Issue | Confidence | Impact | Needs the owner? |
|---|---|---|---|---|
| 1 | CPU clock capped at about 1–2 GHz, below the OS (1.3 GHz median on busy cores in P0b) | **High**, cause named: thermal throttling at 100 °C and 13 W (HWiNFO64) | Severe: everything CPU-bound is several times slower | Yes: replace the cooler ([case study](../docs/case-studies/2026-12-18-failed-cpu-cooler/README.md)) |
| 2 | Fatal machine check 0x124 (PCU bank), with clustered unclean shutdowns, January 2026 | Medium | Crash and freeze risk | Yes: BIOS update, stock settings |
| 3 | Dropbox Updater spinning one thread (`updater.exe`, 102% of one thread at 10:50, and 99% for 599 of 600 s with no I/O in P0b) | High | About 5% of total CPU, plus heat; may stop the PC counting as idle | A restart ends it; update or remove Dropbox |
| 4 | Update, Store, Defender, indexer and Optimize Drives catch-up after ~10.5 months off (`defragsvc` at 82% of one thread from 10:11) | High; temporary | Heavy background load for hours or days, made longer by #1 | Leave it on and online, then restart |
| 5 | Thermaltake (LibHWInfo, which bundles the HWiNFO driver, loaded from `%TEMP%`) and Razer pollers | High for CPU cost; low-medium for stutter | About a third to half of a thread now; possible DPC hitches; bus contention with other sensor tools | Optional: close or trim them |
| 6 | RAM at JEDEC 2133 MT/s; the kit is rated DDR4-3200 CL16 | High (fact) | 5–10% in memory-bound work; not a crash cause | Later: XMP is an overclock beyond the 10900K's 2933 rating, so enable it only once the PC is stable |
| 7 | NVIDIA App container crash bursts: 144 crashes on 2026-01-29/30 and 88 on 2026-12-15, all within hours of an NVIDIA software change, none since | High for the past; medium that it recurs | CPU and disk churn during bursts | Reinstall or remove the NVIDIA App if it happens again; use one driver source |
| 8 | GPU at PCIe 3.0 x8: the Renesas USB 3.0 card in the second CPU-wired slot splits the lanes | High (fact) | About 2–5% FPS | Move the card to a chipset slot |
| 9 | Fast Startup resume failures: 3 (Kernel-Boot 29 + KP41 SleepInProgress=6) | High (fact) | Slow or failed boots; stale kernel state; misleading uptime | Turn off Fast Startup (admin) |
| 10 | NVMe: one stornvme 129 reset, on 2026-12-15 at 19:42 during heavy update I/O | Low-medium | Possible multi-second freezes if it recurs | Monitor. SMART is clean: 1% used, 0 media errors, 46 lifetime unsafe shutdowns |

## 3. Evidence

### 3.1 The clock cap

- **Survey, about 10:00.** `% Processor Performance` was 21.6–37.9% of 3.7 GHz on all 20 logical CPUs for 86 s. The value was the same on every core, which fits a package-wide cap.
- **Cross-examination, about 10:15.** Timed single-thread loops read 977 and 1,128 MHz while `CallNtPowerInformation` showed Windows requesting up to 2,900 MHz.
- **Re-check, from 10:47.**
  - In the 10-minute trace (10:47–10:57, mostly light load: `% Processor Time` median 10.7%), `_Total` `% Processor Performance` read 19.3 / 44.4 / 56.0 (min / median / max), so the effective clock was about 0.7 / 1.6 / 2.1 GHz. The lowest readings came in the two busiest samples (62% and 54% busy, about 0.71 and 0.77 GHz).
  - In the same trace: `% Performance Limit` was 100 throughout, `Performance Limit Flags` 0 throughout, and `% Processor Utility` 4.6–12.8% (median 5.5%) against `% Processor Time` 8.0–61.7% (median 10.7%).
  - An `imul`-chain probe read 1,376–1,679 MHz.
- **P0b capture, 11:29–11:40** (600 samples at 1 s, unelevated; `fixtures/raw/2026-12-18/prefix/`). One thread was kept busy by the `imul` probe, and the Dropbox updater and Optimize Drives were also running.
  - **Effective clock on busy cores.** Logical CPUs at ≥ 50% `% Processor Time` read 1,099 / 1,292 / 1,461 MHz (10th percentile / median / 90th), from per-CPU `% Processor Performance` × 3.7 GHz. The probe read 908 / 1,296 / 1,680 MHz (min / median / max over 597 one-second runs). Two independent methods agree.
  - **Requested clock.** `CallNtPowerInformation` `CurrentMhz` was a median 3,100 MHz on those busy CPUs and 800 MHz on idle ones; `MaxMhz` and `MhzLimit` were 3,701 throughout. Effective over requested had a median of 0.42, and was below 0.6 in 80% of busy samples.
  - **No limit reported.** `% Performance Limit` 100 and `Performance Limit Flags` 0 in every sample.
  - **`Processor Frequency` is neither.** On `_Total` it read a median 1,785 MHz, against 1,309 MHz effective (`_Total` `% Processor Performance` 26.0 / 35.4 / 43.9). In the 10:47 trace it sat below the effective clock instead (1,203 vs 1,644 MHz), so Vigil stores it only as a "reported" value.
  - **R01 as now written** (plan 01) holds for 589 of 600 s, with a longest run of 322 s against the 60 s it needs.
  - **Not captured here:** the HWiNFO64 log, taken next.
- **HWiNFO64 8.60, 12:53** (sensors only, as administrator, 2 s; `prefix/hwinfo-run/hwinfo-sensors.csv`), near idle (total CPU use 19–39%):
  - 84 samples over 2 min 46 s (12:53:07–12:55:53);
  - CPU package 99–101 °C (the board's own CPU sensor 99.5–100 °C, CPU socket 76 °C) at 11.0–15.4 W package power (median 13.4 W);
  - core and package thermal throttling, "IA: Thermal Event" and the ring domain's "Max VR Voltage, ICCmax, PL4" reason set in every sample (per core: cores 1 and 2 throttled in every sample, cores 5, 8 and 9 never); PROCHOT, every package and core power-limit flag and critical temperature never set; PL1 and PL2 at 4095.9 W (unlimited);
  - average effective clock 233–502 MHz (median 276 MHz);
  - VRM (MOS) 50 °C, power stage 50–52 °C, PCH 31–34 °C, system 28–29 °C, DIMMs 31–35 °C, GPU 25–28 °C, drives 31–37 °C;
  - CPU fan header 7,741–8,163 RPM, System 5 header about 1,075 RPM, no pump header reading.

  The staged load (`scripts/staged-load.ps1`) was not run, because the CPU was already at its 100 °C limit.
- **BIOS Hardware Monitor, after a restart and a few minutes at the BIOS screen** (the owner's photo): CPU Core 100 °C, CPU socket 70 °C, MOS 45 °C, PCH 33 °C, system 29 °C, PCIE_1 28 °C, M.2 35 °C; CPU core voltage 0.976 V; the CPU fan curve is on Auto with CPU Core as its source. So the CPU overheats with Windows not running at all, and a restart did not change it. A second photo shows the fan headers:
  - CPU 1 reads 7,792 RPM. That is the pump, on its 3-pin cable; the radiator fans top out at 1,500 RPM.
  - PUMP 1 reads 0 RPM, System 5 1,062 RPM, and System 1–4, System 6 and MOS 0 RPM.
  - CPU 1 is on Auto with CPU Core as its source, so at 100 °C it gets the full 12 V.
- **The owner's touch check:** the pump block vibrates, it is firmly mounted, the cables are seated and the radiator fans spin, and the tubes feel cool. The cool tubes prove little: at about 13 W even a healthy cooler barely warms its coolant. The decisive fact is 100 °C at 13 W, even at the BIOS screen: heat is not getting from the CPU into the coolant. Most likely there is no coolant flow (air or lost coolant, a broken or seized impeller, or a cold plate clogged by deposits after 10.5 months of standing still). Less likely, with a firm mount, the plate isn't touching the CPU. The paste imprint, seen when the cooler comes off, tells which.
  - The radiator is mounted at the top of the case, with the tubes running down to the CPU block. That makes the radiator the highest point of the loop, so a little air should collect there and not in the pump. A trapped bubble in the pump is therefore unlikely unless a lot of coolant has been lost.
- **The cooler and the build** (the owner's build sheet, 18 December): an iBUYPOWER system from about late 2020 (RTX 3080 pre-order, Windows 10 Pro, since upgraded).
  - CPU cooler: **Thermaltake Water 3.0 360 ARGB Sync**, an all-in-one liquid cooler with the pump in the CPU block and a 360 mm radiator with three Pure 12 ARGB fans (500–1,500 RPM). Paste: Thermaltake TG-7.
  - Thermaltake rates the 360's pump at 3,600 RPM (CL-W234-PL12SW-A, now discontinued, sealed, with no refill port). An owner of the same cooler reports an MSI board showing about 1,820 RPM. The pump's header here reads 7,741–8,163 RPM: about twice the rating and four times that report. That means a pump with little to push (air or lost coolant), or a failing pump reporting a wrong speed.
  - Warranty: Thermaltake's is non-transferable and three years at most; iBUYPOWER's for a 2020 build was 1 year parts and 3 years labour. Both have ended.
  - Also: Thermaltake Toughpower TPD-1000MPCGUS-1 (1000 W, 80 PLUS Gold); InWin 309 Lite case with three more Pure 12 ARGB fans and Thermaltake LUMI strips; Sound BlasterX AE-5, an Intel PRO/1000 NIC and the PCIe USB 3.0 card (the Renesas card in R15's finding).
- **Lesson for the app.** A first probe using `x = x*3 + 1` read 2.6–3.5 GHz, because the JIT turned the multiply into an LEA. Probes must use an instruction sequence the compiler cannot rewrite (plan 01, "Measuring how fast the CPU really runs").
- **What the cap is not:**
  - The rest of the system is cool: GPU 24 °C at idle, NVMe 34–36 °C, HDD about 28–31 °C.
  - No tuning tool is installed (no Intel XTU, ThrottleStop or MSI Center), so a software power limit is unlikely.
  - The real-time clock shows no jumps, so there was no CMOS reset.
- **What Windows can't see.** The ACPI thermal zone (`\_TZ.TZ00`) read a constant 301 K (28 °C) for the whole 10:47 trace while the CPU sat near 100 °C, so it is no CPU thermometer. Windows sees only legacy P-states (event 55, unchanged since 2025-06), so Speed Shift isn't exposed. The clock-cap reason (thermal, PROCHOT, PL1/PL2, current) can only be read with a kernel driver (MSRs 0x19C/0x1B1/0x64F) or in the BIOS.

### 3.2 Crashes and shutdowns

- **The January crash.**
  - WHEA-Logger 18: Processor Core, MCE bank 4, MCi_STATUS 0xBA00000081000402 (valid, uncorrected, processor context corrupt; MCACOD 0x0402), APIC ID 7.
  - It was logged together with Kernel-Power 41 BugcheckCode 292 (0x124) at the 2026-01-30 12:26 boot. The crash itself happened in the session that began 2026-01-29 13:13.
  - volmgr 161: dump creation failed.
- **Unclean ends in January.** Three of the four January sessions ended uncleanly: one about 1 minute after boot (1/29 12:13), the MCE session, and the 1/30 session after about 15:17–15:43. The System log then has no events until 2026-12-15 09:15. The PC was off for about 10.5 months.
- **The 12/15 events were not new crashes.**
  - The 09:15 all-zero Kernel-Power 41 records the January session.
  - The 09:20 KP41 (SleepInProgress = 6, PowerButtonTimestamp set, BootAppStatus 0xC000007B) records a failed Fast Startup resume (Kernel-Boot 29, 0xC000007B) after the 1074 power-off; the session was then ended with the power button.
  - The 13:31 and 13:44 restarts were Windows Update and Start-menu restarts (User32 1074).
  - Nothing unclean has happened since.
- **Reliability Monitor.** The stability index is about 3.5/10. Windows keeps only about 30 days of reliability data (since 2026-11-17 here). RacTask no longer exists on this build, but the WMI classes still update hourly.

### 3.3 The rest

- **Dropbox Updater.**
  - `C:\Program Files\Dropbox\DropboxUpdater\136.0.7068.317\updater.exe` runs as SYSTEM.
  - Task Scheduler started it at the 09:40 Fast Startup resume.
  - It uses 97–104% of one thread with no I/O, and its log is silent. In P0b it held 99% of one thread for 599 of 600 s, with 0 I/O operations per second. The Dropbox app (282.4.9012) isn't running.
  - Found through `NtQuerySystemInformation` class 88, which gives the image path of a SYSTEM process without admin.
- **Servicing catch-up.**
  - No updates were installed between 2026-01-30 and 2026-12-15.
  - The 26H2 download failed 3 times (0x80240034).
  - 129 file operations are waiting for a restart.
  - The scheduled C: retrim ended 0x800710E0, and C: has had no successful retrim since 2025-07-03 (real-time TRIM is on).
- **Pollers.**
  - LibHWInfo (Thermaltake Tool) uses 22–35% of one thread, with the HWiNFO_x64_204.sys driver loaded from `%TEMP%` (27% averaged over P0b's 10 minutes).
  - TT RGB Plus uses 12–45% (15% averaged over P0b).
  - Razer runs 23 processes using about 1.3 GB.
  - Also running: the MSI MysticLight SDK, Razer Chroma, Logitech LampArray, and two HWiNFO engines.
  - DPC time is 0.0–1.2%, which is not alarming now.
- **Memory.**
  - G.Skill F4-3200C16-16GVS ×2 in slots A2/B2 (dual channel), at 2133 MT/s and 1.20 V.
  - Commit, page file, handles and free disk space are all healthy.
  - Nonpaged pool was about 675–680 MB in the morning survey and 724–735 MB in the 10:47 trace, so it is worth trending.
- **GPU.**
  - Since the driver loaded, the GPU has logged 0 µs of hardware slowdown, thermal slowdown or power brake.
  - Only one timeout ever (2025-09-28, 6× nvlddmkm 153). WER re-submits that report on every boot; it is the same Report Id, not 18 events.
  - The display runs 4K at about 120 Hz over DisplayPort, with HAGS on.
  - Resizable BAR is off (BAR1 256 MiB).
- **Security and firmware.**
  - VBS is running because VirtualMachinePlatform/WSL is enabled (not Hyper-V). Memory Integrity (HVCI) is off.
  - Secure Boot is off, and the 2023 Secure Boot certificate update is pending (TPM-WMI 1801).
  - The BIOS is 1.10 from 2020-05-19. Microcode is 0xCA from the BIOS, and Windows loads 0xE0.
- **Hygiene.**
  - A 2.3 GB `C:\Windows\MEMORY.DMP` from 2022-08-16. It is the only kernel dump on the machine, so analyse it (plan 01, H7) before anyone deletes it.
  - About 12 startup apps.
  - Old versions: 7-Zip 19, PuTTY 0.74, HWMonitor 1.45 (the current version is 1.68), .NET 3.1/6/8 runtimes, Node 18.
  - Old Realtek 2.5GbE and Intel MEI drivers.

## 4. Refuted or downgraded during the survey

- **"Shell crash at 09:40."** This was the logon after a Fast Startup resume.
- **"18 GPU LiveKernelEvent 117."** One 2025 report, re-submitted on every boot.
- **"Hard hang on 2026-12-15."** That Kernel-Power 41 describes the January session. KP41 and 6008 are written at the *next* boot, so events must be dated by the boot session they describe.
- **"NVMe erratic latency."** Under load the drive reads at 0.28 ms on average and writes at 0.09 ms. The near-idle spikes are power-state wake-ups (NVMe idle timeout 200 ms, ASPM Moderate).
- **"PCIe Gen1 on the GPU."** This is normal power saving at idle. Gen3 is the platform maximum.
- **"Counters are a hypervisor artefact."** Refuted by the timed loops.
- **"VBS because of Hyper-V."** Refuted: it's VirtualMachinePlatform/WSL, and HVCI is off.
- **"Event IDs 129/153 = 23 storage errors."** 22 of them are Hyper-V-Hypervisor 129 and Kernel-Boot 153, not storage.
- **A 2022 BIOS "from MSI" at a GitHub mirror.** It is a modded third-party image. Never use or link it. Check msi.com by hand.

## 5. What to do, safest first

**Update, 18 December afternoon:** the cooler has failed, so steps 1 and 2 are settled and the fix is a new cooler. The case study, [`docs/case-studies/2026-12-18-failed-cpu-cooler/`](../docs/case-studies/2026-12-18-failed-cpu-cooler/README.md), has the replacement options, the swap and the checks. Steps 3 to 7 below still apply afterwards.

0. **Before restarting, capture the capped state (read-only).** This cannot be redone once the PC is fixed, and S2 and R01's golden test depend on it.
   - **Done, 11:29–11:40:** the unelevated part (§ 3.1, P0b) in `fixtures/raw/2026-12-18/prefix/`: a 1 s typeperf log with per-CPU `% Processor Time`, `% Processor Performance` and `Processor Frequency` and per-process CPU and I/O; `CallNtPowerInformation` `CurrentMhz` and `MhzLimit` per CPU every 2 s; the `imul` probe in a loop on one thread; and the script that took them.
   - **Done at 12:53, and it named the cause** (§ 3.1): heat, with no PROCHOT or power limit. As planned: HWiNFO64 portable (named, with its source and size, as decision 9 asks), run as administrator, sensors only, logging to CSV every 2 s for 10 minutes while something keeps a core busy: core effective clocks, package temperature and power, the limit-reason and throttling flags (thermal, PROCHOT EXT, PL1/PL2, current/EDP), fan and pump RPM. Save the CSV in the same folder. It is the only reading that names the cause, and it decides whether step 2 starts with the cooler or the BIOS. At the very least, open the installed HWMonitor and note the CPU package temperature and the fan and pump speeds while the PC is busy.
1. **Restart (not Shut down).** This ends the Dropbox updater, applies the pending file operations and resets kernel state. It will not fix the clock, because the cause is heat (§ 3.1), so go on to step 2's cooler checks. Then open Task Manager → Performance → CPU and watch **Speed** while starting a game or a big app. It should go well above 3.7 GHz.
2. **If it stays near 1–2 GHz (expected: the cooler is the cause):**
   - Enter the BIOS (Del at boot) and open **Hardware Monitor**. Read the CPU temperature (about 30–45 °C at idle is normal; 90 °C or more is a cooler problem) and the CPU fan and pump speeds.
   - With the PC off, check that the pump runs, the cooler is seated, and both 8-pin EPS CPU power connectors are fully clipped in.
   - Back in Windows, run HWiNFO64 (sensors only) **as administrator**. Note the core clocks, package temperature and power, and the throttling flags: thermal, PROCHOT EXT, PL1/PL2, current/EDP. HWMonitor 1.45 is already installed and shows temperatures, but it is 4 years old.
3. **Update the BIOS** from MSI's official MEG Z490 ACE support page (not a mirror). Then load optimised defaults, and confirm Turbo, Speed Shift (if offered) and C-states are on, with the power limits at default. Keep XMP off for now.
4. **Housekeeping, once the clock is fixed:**
   - turn off Fast Startup (Control Panel → Power Options → "Choose what the power buttons do");
   - update or remove Dropbox;
   - close TT RGB Plus/Thermaltake Tool when not needed, and trim the Razer modules;
   - stop the USB 3.0 card splitting the GPU's lanes. A free chipset slot may not exist (the AE-5 and the Intel NIC already use them, and PCI_E2 is probably under the GPU), so the options are removing the Intel NIC (the board has onboard 2.5 GbE) and using its slot, or removing the USB card. A card in PCI_E5 drops M2_3 to x2;
   - let updates finish, restart once, then run Optimize Drives on C:.
5. **Only once the PC has been stable for a while:** XMP (then a memory test), Resizable BAR (needs BIOS + VBIOS support), and Secure Boot.
6. **Set crash dumps to "Automatic memory dump"** (System → Advanced → Startup and Recovery, admin), so the next crash leaves a dump.
7. **Once the PC is fixed and stable,** rerun `probes/capture-inventory.ps1` and the step 0 trace, at idle and during a game, into `fixtures/raw/<date>-fixed/`. This becomes the healthy fixture for V16.

## 6. What Vigil must detect, and how

This section is the requirement list for the Phase 1 rule catalogue (plan 01). In short:

| Finding | Vigil rule | Main source |
|---|---|---|
| Clock cap | R01 | Per-CPU PDH performance % and busy %, per-CPU `CurrentMhz`, limit flags; imul probe; deep sensors name the cause |
| January MCE | R02, R03, R04 | WHEA-Logger 18 MCi_STATUS decode; KP41 fields; volmgr 161; boot sessions |
| Dropbox updater | R08 | CPU deltas + NtQSI class 88 image path |
| Catch-up | R12, R19 | Update history; servicing CPU; event-log gap |
| Pollers | R13 | Known-vendor table; drivers from user-writable paths |
| RAM speed | R14 | `Win32_PhysicalMemory` + part-number table |
| NVIDIA App bursts | R11 | Application Error 1000 signature + driver-change annotation |
| PCIe x8 | R15 | DEVPKEY link width + the device on the other CPU PEG root port |
| Fast Startup | R03 | Kernel-Boot 27/29 |
| NVMe reset | R06 (R07 watches for recurrence) | stornvme 129 by provider; NVMe log 02h; latency with an IOPS floor |

**Unavailable without admin or a driver:** CPU temperatures, package power, throttle reasons, fan and pump RPM, voltages, `Get-StorageReliabilityCounter`, SATA SMART, LiveKernelReports, `MEMORY.DMP`, the Diagnostics-Performance log, per-driver DPC/ISR (kernel ETW), and `powercfg /energy`. The service (LocalSystem) covers all of these except the driver-only items, which need deep sensors (decision 6).

## 7. The evidence pack

`fixtures/raw/2026-12-18/` holds:
- the System, Application, Setup and Kernel-PnP/Configuration EVTX logs;
- the reliability records and stability index (JSON);
- a 10-minute PDH trace (CSV, 2 s);
- the HWiNFO64 sensor log of the capped state (`prefix/hwinfo-run/`);
- the P0b capture of the capped state (`prefix/`: per-CPU and per-process counters at 1 s, `CurrentMhz` every 2 s, the `imul` probe and its script);
- `nvidia-smi -q` and a query CSV;
- inventory JSON (CPU, BIOS, board, memory, video, disks, volumes, OS, DeviceGuard, non-Microsoft drivers, problem devices, hotfixes, power plan, PCIe links, Windows Update history);
- the top processes over 10 s;
- the invalid `x*3+1` clock probe, kept as the counter-example (P0b holds the valid `imul` runs);
- NVMe SMART log 02h;
- a copy of the survey's raw outputs and helper scripts (`survey/`).

It identifies this machine (serials, user paths), so it stays out of git. A scrubbed copy without the EVTX logs is committed in `fixtures/2026-12-18/`, made by `scripts/scrub-fixtures.py` (an early form of V1's scrub tool, which adds the no-PII test). [BASELINE.md](../BASELINE.md) summarises the PC and its readings.
