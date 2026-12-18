# 01. Divora Vigil: a Windows reliability and performance monitor

[← back to index](README.md) · [plan 02: what the survey found on this PC](02-this-pc-survey.md) · [decisions](DECISIONS.md)

_Written 18 December 2026, from an empty folder, a read-only survey of the owner's PC (plan 02), MisterFritz at `ded4a7c` and the sources at the end. The owner asked for an app that tests CPU, GPU, memory and anything else that causes slowdowns or crashes. It should take snapshots at set intervals, show a "pulse" of the top issues and, later, suggest what would make the PC faster. It is modelled on MisterFritz's stack and on HWMonitor, GPUScore and Windows Reliability Monitor. The slices are P (prerequisites) in Phase 0, S (spikes) in Phases 0 and 2, V (Vigil MVP) in Phase 1, then H (heat and stutter), T (tests), F (fixes) and G (going public). R01–R21 are rules, not slices. MisterFritz's build conventions (its plan 14 build § 0) apply: tests and mutants in scratch (throwaway experiments and deliberate breakages of each change, kept out of the repo, with "N mutants, all caught" in each slice's notes), one commit at a time, and the owner reviews each commit before it is pushed. Line numbers drift, so find the symbol. Facts from outside the tree were checked on 18 December 2026 against the sources at the end. Anything unverified is marked._

---

## Goal

Vigil is a quiet, always-on watcher for one Windows PC. Its job is to say *why* the PC is slow or unstable, with evidence, rather than claim it can make the PC faster. A small service starts with Windows and records cheap measurements all the time. It turns them into a ranked **Pulse** of the issues most likely to be causing slowdowns or crashes, and keeps enough history to catch problems that happen while nobody is watching. Tests and suggestions come later and are built on that evidence.

| The owner's requirement | Where it lands |
|---|---|
| 1. Test CPU, GPU, memory and anything that could cause slowdowns or crashes | Passive detection in Phase 1 (V2–V8). Deep sensors in Phase 2 (H1–H3). Benchmarks and stress tests driven through proven tools in Phase 3 (T1–T8) |
| 2. Tech stack like MisterFritz | Tauri 2 + Rust + SolidJS + the Divora kit, lifted from MisterFritz (V12, Appendix B). The Python brain is dropped (decision 10) |
| 3. Snapshots at set intervals (CPU, temperature, GPU) | Sampling tiers with intervals the owner can change, plus scheduled, manual, incident and boot snapshots, and a view that compares two snapshots (V9, V13). Phase 1 temperatures are the GPU core and fan (V4) and the NVMe and HDD (V6). CPU package and core temperatures, fans and pump arrive with opt-in deep sensors (H1–H2); until then the CPU page says "CPU temperature: needs deep sensors" |
| 4. A "pulse" of the top issues | The Pulse home screen, fed by a rule catalogue with evidence and confidence (V1, V2, V13) |
| 5. Use this PC as the example | The survey (plan 02) and the evidence pack in `fixtures/raw/2026-12-18/` become golden tests (P0, V16) |
| 6. Suggest what may improve speed | Advice only from Phase 1 onwards. Changes Vigil makes itself, each allowlisted, reversible and measured, arrive in Phase 4 (F1–F4) |
| 7. Name and folder | **Divora Vigil**, folder `DivoraVigil` (decision 1) |
| 8. Install what is missing | P1 installs the toolchain. Each download is named in the PR |

**Definition of done for the whole plan:** Vigil runs from boot under its overhead budget. It would have shown this PC's December 2026 problems on the Pulse without anyone going looking, and it says which suggestion fixed what.

## What the owner chose (18 December 2026)

| Question | Answer |
|---|---|
| Symptoms on this PC | Game stutter and FPS drops; noisy or hot |
| Who is it for? | The owner first, public later |
| When does it collect? | Always, from Windows start |
| Admin rights | A background service with admin rights (one UAC prompt at install); the window runs as a normal user |
| This PC's faults | Capture the evidence first (done: P0, and the capped state in P0b), then the owner fixes the PC |
| CPU temperatures, throttle reasons, fans | Opt-in "deep sensors": LibreHardwareMonitor with the PawnIO driver |
| What "test CPU, GPU, memory" means | Proven tools first. The MVP only watches |
| Name | Divora Vigil |
| Stack (from the brief) | "Good with whatever", with MisterFritz as the example |
| Downloads (from the brief) | Installing missing tools is fine |

## What was verified (18 December 2026)

**This PC** (details in plan 02; evidence pack in `fixtures/raw/2026-12-18/`):
- The hardware is an MSI MEG Z490 ACE (BIOS 1.10, May 2020), an i9-10900K, an RTX 3080 (driver 621.47 / 32.0.16.2147), 2×16 GB G.Skill F4-3200C16 running at 2133 MT/s, a Seagate FireCuda 520 2 TB NVMe and an ST2000DM008 2 TB HDD. It runs Windows 11 Pro build 26200.
- **The CPU's clock is capped below Windows.** The effective clock was about 1.6 GHz (median) and 2.1 GHz (peak) in a 10-minute trace at mostly light load, and 1.4–1.7 GHz in an `imul` probe, where a stock part boosts to 4.9–5.3 GHz. In the P0b capture (11:29–11:40, one thread kept busy) busy cores ran at a median 1.29 GHz while Windows requested 3.1 GHz for them, and the probe agreed (1.30 GHz). HWiNFO64 then named the cause: thermal throttling, with the package at 100 °C while drawing only about 13 W (plan 02 § 3.1). Windows reports no limit: `% Performance Limit` 100, `Performance Limit Flags` 0, no Kernel-Processor-Power 37. This was measured four ways: `% Processor Performance` × 3.7 GHz in a 10-minute PDH trace, two timed-loop probes during the survey, an `imul` probe, and P0b's per-CPU counters with the probe running alongside.
  - A first probe, `x = x*3 + 1`, read 2.6–3.5 GHz because the JIT turned the multiply into an LEA. A probe must use an instruction sequence the compiler cannot rewrite (see "Measuring how fast the CPU really runs").
- There was a fatal machine check (WHEA-Logger 18, bugcheck 0x124, MCA bank 4) in the session of 29 January 2026, and the dump write failed (volmgr 161).
- Also found:
  - a Dropbox updater spinning one thread;
  - catch-up after about 10.5 months powered off;
  - Thermaltake and Razer pollers;
  - the GPU at PCIe x8 because a USB card shares the CPU lanes;
  - three Fast Startup resume failures;
  - one stornvme 129 reset.
- What reads without admin:
  - event logs (System and Application);
  - the reliability WMI classes;
  - PDH counters, including GPU Engine;
  - NVML;
  - NVMe SMART log 02h and drive temperatures, through `IOCTL_STORAGE_QUERY_PROPERTY` on a zero-access handle;
  - image paths of SYSTEM processes, through `NtQuerySystemInformation` class 88.
- What needs admin or a driver:
  - CPU temperatures, package power, fan and pump RPM, voltages and throttle-reason MSRs (all need a kernel driver);
  - `Get-StorageReliabilityCounter`;
  - SATA SMART attributes;
  - LiveKernelReports and `MEMORY.DMP`;
  - the Diagnostics-Performance log;
  - kernel ETW.

**MisterFritz** (`ded4a7c`, 17 December 2026):
- **Stack.** The desk is a Windows-only Tauri app in `desktop/`:
  - Tauri `=2.11.3` with four companion crates pinned exactly; Rust MSRV 1.89;
  - SolidJS 1.9.16, TypeScript ~5.9.3, Vite ~8.3.6, Vitest ^5.1 (node and jsdom projects);
  - pnpm 12.18.0; Node `^22.12 || ^24 || >=26`, with CI on Node 26.
- **Structure.** A Python brain is hosted as a child process (brain pack, Job Object, stdin lifeline) and spoken to over a versioned JSON WebSocket.
- **Conventions:**
  - Pinning: exact versions everywhere, `--locked` and `--frozen-lockfile`, GitHub Actions pinned by SHA.
  - Licences: a licence allowlist gate (`desktop/scripts/licences.mjs`), plus `desktop/docs/LIFTED.md` provenance with a header in every lifted file.
  - Tests: a wire-contract fixture shared by the Rust and TypeScript tests; WCAG AA contrast tests.
  - Motion: paced-motion build gates for always-visible windows.
  - Releases: NSIS per-user installer, unsigned, with SHA256SUMS and attestations.
- **What lifts, and how much changes** (Appendix B):
  - `desktop/src/divora/`: tokens, fonts, sigils and components;
  - tray, autostart (a Startup-folder `.lnk`, never the Run key), settings store, logs, power and cover watchers;
  - the update checker;
  - CI and installer workflows.

**Toolchain on this PC.**
- Missing: Rust/rustup/cargo, the Visual Studio C++ Build Tools (the VS 2019 folder is empty), pnpm, and the GitHub CLI.
- Out of date: Node is 18.17.1 (too old); the only .NET runtimes are 3.1, 6.0 and 8.0.19, with no SDK. .NET 8 reached end of support on 2026-11-10.
- Present: git 2.42, WebView2 159.0.4402.55, winget and Chocolatey.
- Smart App Control is off, so unsigned local builds run. C: has about 1.5 TB free.

**Sensors on Windows:**
- **LibreHardwareMonitorLib 0.9.6** (2026-02-14, MPL-2.0, NuGet). Targets net472, netstandard2.0 and net8/9/10.
  - It gets kernel access through **PawnIO**: PawnIO.Setup 2.2.0 (2026-03-15), on winget as `namazso.PawnIO`. The installer may be redistributed; the modules are LGPL-2.1.
  - PawnIO 2.1.0 moved to a new certificate after FACEIT blocked the old one in September 2025, so require at least 2.1.0.
  - LHM is not Native-AOT-friendly, because it depends on `System.Management`.
  - LHM master merged the HAWK driver on 2026-12-09, in prereleases only.
- **WinRing0.** Defender has flagged WinRing0 (CVE-2020-14979) as HackTool / VulnerableDriver since March 2025.
- **.NET 10** is the current LTS, supported to 2028-11-14.
- **NVIDIA (NVML):**
  - nvml-wrapper 0.13.0 (2026-08-31) loads NVML at runtime.
  - Use `nvmlDeviceGetCurrentClocksEventReasons`, not the deprecated throttle-reason calls.
  - GeForce support is "limited", so detect each feature.
  - GDDR6X junction temperature is not in NVML; LHM reads it through NVAPI.
- **D3DKMT `ADAPTERPERFDATA`** gives a vendor-neutral GPU temperature, fan and power without a driver.
- **CPU and board temperatures.** `MSAcpi_ThermalZoneTemperature` needs admin and on this board is a static board value (301 K), not the CPU.
- **HWiNFO shared memory** turns itself off after 12 hours in the free edition.
- **Crate versions:**
  - sysinfo 0.40.5 (2026-11-30);
  - wmi 0.18.4;
  - windows 0.101.0 exists, but Tauri 2.13.1 depends on `windows ^0.62`;
  - windows-service 0.8.1 (May 2026);
  - rusqlite 0.44.0 (2026-12-10, bundles SQLite 3.55.0);
  - interprocess 2.4.11 (0BSD OR Apache-2.0);
  - ferrisetw has had no crates.io release since 1.2.0 (June 2024).

**Crash and reliability data:**
- **Reliability Monitor's data.**
  - RacTask and `ProgramData\RAC` are gone on build 26200, yet `Win32_ReliabilityStabilityMetrics` (hourly) and `Win32_ReliabilityRecords` are still filled. Both read without admin.
  - About 30 days are kept, so Vigil must keep its own history. This PC's index is about 3.5 out of 10.
  - The `wmic.exe` tool was removed in 2026; the WMI classes remain.
- **Kernel-Power 41 and 6008** are written at the *next* boot and describe the end of the previous session.
  - A `BugcheckCode` that isn't zero is a stop error, stored in decimal (292 = 0x124).
  - A `PowerButtonTimestamp` that isn't zero means a forced power-off.
  - All zeros means a hard hang or power loss.
  - Correlate events by boot session, never by wall-clock nearness.
- **Event IDs collide across providers.** On this PC, 22 of the 23 events with IDs 129/153 were Hyper-V-Hypervisor or Kernel-Boot, not storage. Match on (provider, ID) and parse the EventData XML, never the localised message text.
- **Small (triage) minidumps:**
  - Their header layout (DUMP_HEADER64 + TRIAGE_DUMP64) is community-documented. It gives the stop code, its parameters and the driver list without WinDbg.
  - kdmp-parser 0.9.0 (MIT) reads kernel and full dumps but not type-4 minidumps.
  - This PC writes small dumps today (`CrashDumpEnabled=3`), and many PCs are left that way, so Vigil needs an in-house small-dump parser (H7). After plan 02 § 5 step 6, this PC will write kernel dumps, which kdmp-parser reads.
  - The Windows SDK REDIST list allows shipping DbgEng/DbgHelp/SymSrv and the debuggers MSI, with conditions.
- **Per-driver DPC/ISR timing** needs a kernel ETW session, startable only by admins or LocalSystem. Use `EVENT_TRACE_SYSTEM_LOGGER_MODE` with a private session name; there are at most 8 system loggers, 2 of them reserved.
- **PresentMon** (MIT) measures frame times through ETW.

**Stress tools:**
- **Prime95:**
  - 30.19b20; redistribution restricted, so download on demand.
- **y-cruncher:**
  - v0.8.7.9547; distribution allowed; free for non-commercial use.
- **memtest_vulkan:**
  - v0.5.0 stable; zlib licence; needs no admin.
- **Memtest86+:**
  - v9.20 (2026-12-16); GPL-2.0.
  - Can save its report to a FAT32 USB drive.
- **MemTest86 V12 Free:**
  - Uses only 16 cores.
- **OCCT:**
  - 18.0.3 is current.
  - The free edition is capped at 1 hour.
  - The CLI is in the Enterprise editions.
- **AIDA64 and 3DMark:**
  - Need paid editions for their CLIs.
- **Interlocks:**
  - For the i9-10900K, TjMax is 100 °C and Intel's PL1/PL2/Tau are 125 W / 250 W / 56 s, though MSI boards often lift them.
  - Intel's maximum supported memory speed is DDR4-2933, so XMP-3200 overclocks the memory controller.
  - TDR fires at 2 s and 5 TDRs in 60 s cause a bugcheck, so GPU work must be split into short dispatches.

**Platform:**
- **Tauri:**
  - 2.13.1 (2026-12-12) is the latest stable; 3.0 is in alpha.
  - NSIS supports `installerHooks` and `installMode: perMachine`.
  - WiX v3 is out of community support.
- **Signing:**
  - Azure Artifact Signing has been GA since January 2026, at about $9.99 a month.
  - Individuals are accepted only in the US and Canada.
  - Code-signing certificates issued from 2026-03-01 last at most 460 days.
- **Driver policy:**
  - Since April 2026, Windows is withdrawing kernel trust from the legacy cross-signed driver programme (in evaluation mode).
  - Writing our own driver is out.
  - A Microsoft-signed PawnIO is not obviously affected.
- **Elevation at logon:**
  - Windows blocks elevated programs at logon, so an elevated UI cannot autostart.
  - The privileged part has to be a service.

## Design

_Abbreviations: KPP = Kernel-Processor-Power events; KP41 = Kernel-Power event 41; NtQSI = NtQuerySystemInformation; MAD = median absolute deviation; TDR = Timeout Detection and Recovery (Windows resetting a hung GPU); DND = Do Not Disturb; the cover watcher = the fullscreen and lock watch lifted from MisterFritz's cover.rs._

### Architecture

```
             boot                                       user logon
               │                                            │
┌──────────────▼─────────────────────────┐   ┌──────────────▼─────────────────────────┐
│ vigil-svc.exe  (LocalSystem service)   │   │ Divora Vigil.exe  (Tauri 2, asInvoker) │
│  collectors ─► ring buffer ─► rules    │   │  tray · window · notifications         │
│  SQLite writer (WAL) ─► Pulse/findings │   │  user-session agent (HKCU, Startup     │
│  %ProgramData%\Divora\Vigil\vigil.db   │   │  folder, foreground/fullscreen)        │
│  named pipe \\.\pipe\divora-vigil-v1   │◄─►│  pipe client ─► Tauri commands/events  │
│  spawns + supervises (Job Object):     │   │  SolidJS pages (Divora kit, uPlot)     │
│   Phase 2: vigil-sensors.exe (.NET 10, │   │  Phase 3: test runners run HERE,       │
│    LibreHardwareMonitorLib) ─► PawnIO  │   │  as the user, never in the service     │
│   Phase 2: PresentMon / kernel ETW     │   │                                        │
└────────────────────────────────────────┘   └────────────────────────────────────────┘
```

There are three processes, and only one holds privilege:
- **`vigil-svc.exe`**, Rust (decision 11), registered with SCM as `DivoraVigil` (decision 1). A LocalSystem service with start type Automatic and SCM recovery set to restart. It runs from boot with no user session. It does all collection, owns the only SQLite writer, runs the rules and serves the pipe. In Phase 2 it spawns and supervises the sensor sidecar.
- **`Divora Vigil.exe`**, Tauri 2 + SolidJS. It runs unelevated, starts at logon through a Startup-folder shortcut (lifted `autostart.rs`) and is single-instance.
  - It is the window, the tray and the notifier, and acts as a small agent for data that exists only in the user's session: HKCU Run, StartupApproved, the Startup folder, and fullscreen/Do Not Disturb state.
  - It reads everything through the pipe and never opens the database.
- **`vigil-sensors.exe`** (Phase 2, opt-in). A .NET 10 console host for LibreHardwareMonitorLib 0.9.6. The service starts it inside a Job Object, and it streams newline-delimited JSON on stdout. If LHM throws or hangs, the sidecar dies, not the service. A fault inside `PawnIO.sys` is a bugcheck that takes the whole PC down. Vigil records it like any crash: a heartbeat gap, KP41, and the dump's driver list naming `pawnio.sys`. The sidecar runs:
  - with a restricted token (`CreateRestrictedToken` with `DISABLE_MAX_PRIVILEGE`, keeping only what opening the PawnIO device needs; H1 checks what that is);
  - with a cleared environment and an allowlist;
  - under Job limits: `KILL_ON_JOB_CLOSE`, one process, a memory cap (about 200 MB), a hard CPU-rate cap and `DIE_ON_UNHANDLED_EXCEPTION`.

  Its stdout lines are capped at 64 KiB, and an overflow restarts it.

The service is the only always-on piece. Closing the window costs nothing, and the WebView doesn't stay resident.

### Repository layout

```
DivoraVigil/
  Cargo.toml                 workspace: crates/*, desktop/src-tauri
  crates/
    vigil-core/              pure Rust, no Win32: metric keys, the rule engine and scoring, the catalogue loader,
                             the boot-session model, protocol types, the triage-dump parser (Phase 2). Fully unit-tested on fixtures
    vigil-collect/           Win32 collectors behind traits: PDH, NVML, D3DKMT, NVMe IOCTL, EvtQuery/EvtSubscribe,
                             WMI (rare reads), NtQuerySystemInformation, power APIs
    vigil-store/             rusqlite schema, writer thread, rollups, retention, incident windows
    vigil-svc/               the service binary, plus `vigil-svc scan` (one-shot report) and `install`/`uninstall`
  desktop/                   the Tauri 2 + SolidJS app, scaffolded from MisterFritz's desktop/
    src/divora/              lifted wholesale (tokens, fonts, sigils, components)
    src/vigil/               pages: pulse, timeline, sensors, cpu, gpu, memory, storage, reliability, snapshots, suggestions, settings, about
    src/shared/              lifted helpers (oneAtATime, clock, testContrast, motion) + the protocol types
    src-tauri/               pipe client, tray, autostart, settings (UI prefs), logs, notifications
  sensors/                   Phase 2: Vigil.Sensors (.NET 10, LibreHardwareMonitorLib)
  rules/catalogue.toml       the data-driven rules (ids, providers, fields, thresholds, wording)
  protocol/wire.fixture.json the pipe contract, tested from both Rust and TypeScript
  fixtures/                  scrubbed fixtures for golden tests (committed); fixtures/raw/ is gitignored
  scripts/                   install-toolchain.ps1 (P1) and other developer scripts
  plans/                     this plan, plan 02, DECISIONS.md
```

The rules and scoring sit in `vigil-core`, apart from collection. The pure state is then tested without Windows, the way MisterFritz keeps `overlay_machine.rs` apart from its side effects. The same core also runs in `vigil-svc scan` (V8), which gives a useful report before the service exists.

### Collection tiers and the snapshot model

Apart from the sampling tiers in the table below, sensors come in two tiers (decision 12). **Tier 0** is everything in this table except Deep, and needs no driver. **Tier 1** is the opt-in deep sensors (LHM + PawnIO, Phase 2).

**Samples** are continuous, and every interval is a setting the owner can change (requirement 3):

| Tier | Default interval | What | Source |
|---|---|---|---|
| Core | 1 s (range 1–10 s) | CPU `% Processor Time` (per logical CPU and total) and `% Processor Utility` (both, always shown together), `% Processor Performance` (per CPU), requested frequency (`CurrentMhz` per CPU, every 2 s), `Processor Frequency` (stored as "reported"), `% Performance Limit`, limit flags, `% DPC Time`, `% Interrupt Time`, commit and limit, available memory, pages/s, per-disk latency/IOPS/queue, GPU utilisation (NVML, plus encoder and decoder; `D3DKMTQueryStatistics` node running time as the vendor-neutral fallback, since PDH has no aggregate `GPU Engine` instance) | One PDH query (`PdhAddEnglishCounter`), `CallNtPowerInformation`, NVML, D3DKMT |
| Extended | 5 s | Top-N processes (CPU delta, private bytes, I/O, handles), with image path; GPU temperature, clocks, power vs limit, fan, clocks-event reasons, PCIe gen/width; per-process GPU engine attribution | `NtQuerySystemInformation(SystemProcessInformation)` (one call for every process) + `QueryFullProcessImageNameW`, with class 88 as the fallback, NVML, PDH `GPU Engine(*)` (5 s, not 1 s: this PC exposes 371 instances; S4 measures the cost) |
| Slow | 60 s | NVMe health log 02h and drive temperatures, volume free space, nonpaged pool trend | IOCTL, `GetDiskFreeSpaceEx` |
| Inventory | hourly + at boot | BIOS version and date, RAM modules and configured speed, drivers, power plan, VBS/HVCI, PCIe link widths, page-file config, reliability classes, Windows Update history | WMI and COM (rare reads only, since WMI is expensive), DEVPKEY properties |
| Events | push | The event-rule catalogue | `EvtSubscribe` on System and Application (more channels from the service as LocalSystem) |
| Deep (Phase 2) | 2 s; slow sensors ≥ 60 s | CPU package and core temperatures, package power, effective clocks, throttle-reason bits, fan and pump RPM, voltages, GDDR6X junction | vigil-sensors (LHM + PawnIO) |

**Snapshots** are frozen, named bundles the owner can open and compare. A snapshot holds:
- every metric's value at time t, plus min, avg, max and p95 over the preceding 60 s;
- the top-N processes;
- context: power plan, driver and BIOS versions, temperatures if known, whether a game is running;
- the open findings.

| Kind | When | Kept |
|---|---|---|
| Scheduled | every 15 min (setting) | follows the 1-minute rollup retention |
| Manual | "Take snapshot now" from the tray, the window or a hotkey, with an optional note | until deleted |
| Incident | when a rule fires at warning or above; the raw window from T−10 min to T+2 min is copied into `incident_sample` | forever (outside retention) |
| Boot | the first 2 minutes after each boot (BootType 0, not a Fast Startup resume) | 30 days |

**Compare** puts two snapshots side by side and highlights what moved. "Before the BIOS update vs after" is the example that matters for this PC.

### Measuring how fast the CPU really runs

The headline fault on this PC is a clock capped below Windows, so effective frequency is a first-class metric, computed and labelled honestly (decision 19):
- **Requested:** `CallNtPowerInformation(ProcessorInformation)` `CurrentMhz` per logical CPU, and `MhzLimit`. PDH `Processor Frequency` is stored as a separate "reported" value and is not used as requested until S2 shows what it tracks. On `_Total` it averages all 20 logical CPUs, idle and parked ones included, and it sat below the derived effective clock in the P0 trace (median 1,203 vs 1,644 MHz) but above it in P0b (1,785 vs 1,309 MHz).
- **Effective (Tier 0):** `% Processor Performance` × nominal MHz. S2 checks this against the HWiNFO64 effective clocks in the P0b capture, because one survey sample disagreed with `Processor Frequency`.
- **Effective (probe):** a timed dependent chain of `imul r64, r64, imm32` + `add` (4 cycles/iteration on Comet Lake), run for 1 s on one pinned thread. It is written with `core::arch::asm!`, so no compiler can strength-reduce it.
  - The probe thread opts out of EcoQoS (`SetThreadInformation(ThreadPowerThrottling)` with state 0), runs at normal priority, and records that state in its result. Under EcoQoS, Windows picks the most efficient clock, which would look like a cap on a healthy PC.
  - It runs only when a rule needs confirmation or the owner asks.
  - A test checks the result against `QueryPerformanceCounter` and `CallNtPowerInformation` `MaxMhz` on a healthy machine, and S2 compares the probe in the service with the same probe in a console.
  - The survey's PowerShell `x*3+1` probe read 2.6–3.5 GHz here, because the JIT turned it into an LEA, while an `imul` probe run alongside read 1.4–1.7 GHz.
- **Effective (Tier 1):** APERF/MPERF (0xE7/0xE8) per logical CPU for the effective clock, plus LHM's per-core effective clocks and package power. MSRs 0x19C/0x1B1 give the thermal status and log (TjMax from 0x1A2), 0x64F the core performance-limit reasons, 0x198 the current ratio, and 0x610/0x611 RAPL (units from 0x606). PawnIO's IntelMSR module allows all of these reads; S6 confirms it on this PC.

### Storage

- **rusqlite 0.44 with `bundled`** (SQLite 3.55). WAL mode, STRICT tables, one writer thread in the service, inserts batched every 5 s in one transaction.
- **Durability around crashes.** The single writer thread commits bulk samples with `synchronous=NORMAL`. It switches to `PRAGMA synchronous=FULL` for the heartbeat (every 15 s), findings, incident markers, event bookmarks and the "test in progress" marker, then back. In WAL mode each FULL commit fsyncs the WAL, so everything committed before it is durable too. After an unclean boot, the gap between the last heartbeat and the next boot gives the crash time, independent of Kernel-Power 41.
- **Schema:**
  - `metric(id, key UNIQUE, unit, source, kind)`
  - `sample_raw(metric_id, ts_ms, value) WITHOUT ROWID`
  - `rollup_1m` / `rollup_1h(metric_id, bucket, n, min, max, avg, p95)`
  - `event(channel, record_id, ts, provider, provider_guid, event_id, level, boot_id, data JSON, UNIQUE(channel, record_id, ts))`. Record IDs are numbered per channel (System and Application here both start at 1), and they restart when a log is cleared.
  - `event_bookmark(channel PRIMARY KEY, bookmark_xml)`
  - `boot_session(id, start, end, kind, how_it_ended)`
  - `finding(id, rule_id, first_seen, last_seen, occurrences, score, confidence, status, evidence JSON)`
  - `snapshot(id, kind, ts, note, payload JSON)`
  - `incident_sample(...)`
  - `action(...)` (Phase 4)
  - `inventory(ts, payload JSON)`
  - `process_image(id, path, first_seen)` and `process_sample(image_id, pid, ts_ms, cpu_ms, private_bytes, io_bytes, handles) WITHOUT ROWID`, for the top-N at 5 s (raw for 48 powered-on hours, then a per-image 1-minute rollup for 90 days). R08, R09's leak arm and R13 need these across boots.
  - `schema_version`
- **Retention (decision 14):** raw 1 s data for 48 powered-on hours; 1-minute rollups and scheduled snapshots for 90 days; 1-hour rollups for 2 years; boot snapshots for 30 days; events, findings, incidents and manual snapshots for good.
  - Raw retention counts powered-on time, like the Pulse decay, so a PC left off after a crash keeps the minutes before it.
  - After an unclean previous session, which the service detects from the FULL-sync heartbeat before any event arrives, it first copies the 10 minutes before the last heartbeat into `incident_sample`, and only then lets retention run.
  - There is a soft cap of 2 GB. It trims raw data first, then 1-minute rollups, and never the classes kept for good. Vigil warns if those alone pass 1 GB. Rollups and deletes run in small batches; the service checkpoints with `wal_checkpoint(PASSIVE)` and uses `auto_vacuum=INCREMENTAL`.
- **Location and permissions.** The database lives at `%ProgramData%\Divora\Vigil\vigil.db`, with an ACL of SYSTEM and Administrators only. `vigil-svc install` creates `%ProgramData%\Divora` and `\Vigil` itself, owned by Administrators, with the protected DACL `D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)` (no inheritance from ProgramData, no CREATOR OWNER). Any user can create folders under ProgramData, so a folder that already exists is accepted only if its owner is SYSTEM or Administrators, it is not a reparse point and its DACL is protected; otherwise it is renamed aside and recreated. The service re-checks both folders at every start, and refuses to open the database if a check fails (R20: "evidence store untrusted"). Service logs live here too, and `PRAGMA temp_store=MEMORY` keeps SQLite's temp files out of SYSTEM's temp folder. The UI never reads the database directly; every read goes through the pipe (decision 13). Read-only WAL access across a privilege boundary is fiddly and leaks the -wal and -shm files.
- **Metric keys** are Vigil's own stable keys (`cpu.effective_mhz`, `gpu0.temp_c`), with a mapping layer from source identifiers. LHM's sensor IDs changed once already, in the WinRing0-to-PawnIO move.

### The Pulse: rules, scoring and evidence

- **Deterministic rules, not machine learning** (decision 15).
  - Each rule in `rules/catalogue.toml` has:
    - an id;
    - its inputs, either (provider, event ID, EventData field extractors) or metric conditions;
    - a severity from 1 to 5 and a confidence formula;
    - a category;
    - an explanation, evidence templates and advice text.
  - The catalogue is versioned with the app, and every rule has a golden test on fixtures (V16).
  - Vendor events with no manifest, such as nvlddmkm, get lower confidence.
  - Any interactive user can write to the Application log (`wevtutil gl Application` shows `(A;;0x3;;;IU)`).
    - Manifest providers are matched on their GUID as well as their name.
    - Events from channels that ordinary users can write cap confidence at "likely", unless data the service observes itself corroborates them (process exits, SYSTEM-written WER archives, reliability records).
    - Such events never pin a finding, gate a test or drive a Phase 4 action.
    - Ingestion is rate-limited per (provider, ID).
  - Field names come from the provider manifest on the machine (`EvtOpenPublisherMetadata`) where one exists.
- **Boot sessions.** Every event is placed in a boot session, using Kernel-Boot 27 BootType (0 = cold, 1 = Fast Startup resume, 2 = hibernate), 6008, 1074 and the heartbeat.
  - Incidents are dated from the session they describe, not from when they were logged.
  - Powered-off gaps are detected and shown. This PC had a gap from 2026-01-30 to 2026-12-15.
- **Scoring:** `score = severity × confidence × Σ exp(−powered_on_hours_since / 168)`, capped (decision 16).
  - Decay counts powered-on hours, not calendar days, so a crash on a PC left off for a month does not fade.
  - Critical findings, such as any WHEA 18 or a clock cap, stay pinned until resolved or acknowledged.
  - **Lifecycle.** `finding.status` goes open → acknowledged (by the owner) → resolved. Each rule states when it resolves. A metric finding resolves once its condition has been false for 24 powered-on hours under load. An event finding resolves after 168 powered-on hours with no recurrence; R02 needs a clean stress run or 30 powered-on days without WHEA events. Gates (tests, baselines, XMP advice) treat an acknowledged critical finding as still open.
- **The view.** The Pulse shows the top 5 findings overall (pinned critical findings first), then every other open finding, grouped by category:
  - Crashes and hardware errors;
  - Heat and throttling;
  - Memory;
  - Storage;
  - Drivers and firmware;
  - Background load;
  - Context.

  Each card shows a severity word, sigil and colour (never colour alone), its confidence (confirmed, likely or possible), the evidence (links to events, samples and snapshots) and the advice.

  Windows' own stability index is shown beside it for calibration but is never relied on. Windows backfills 10.0 for hours the PC was off, so those hours are greyed out.
- **Missing evidence counts as evidence** (rule R20). Logs cleared, the reliability policy off, a failed dump write, a sensor unavailable: Vigil says so instead of reporting "no issues".

### The first rule catalogue (Phase 1)

The last column says how each rule is proven. "P0 pack": it fires on this PC's evidence pack. "P0b capture" or "P0b process trace": it fires on the capped-state capture taken before the fix (plan 02 § 3.1). "Synthetic": it never happened here, or the pack cannot trigger it, and it is tested on a synthetic fixture built from a real event or counter shape. Thresholds are starting values, tuned in V16 against a healthy machine as well.

| Id | Detects | Inputs (no admin unless marked) | Fires when | Proven here? |
|---|---|---|---|---|
| R01 | Clock capped below the OS | Per-CPU `CurrentMhz` (requested) vs per-CPU effective MHz, per-CPU `% Processor Time`, `% Performance Limit`, limit flags, KPP 37 and 55; probe to confirm | ≥ 60 s with `% Performance Limit` 100, flags 0 and no KPP 37, while at least one logical CPU is ≥ 50% busy and that CPU's effective clock is < 0.5 × nominal → **critical**, "capped below Windows". That CPU's effective clock also being < 0.6 × its own `CurrentMhz` raises confidence to confirmed. On the P0b capture both conditions held for 589 of 600 s (longest run 322 s; busy cores at a median 1.29 GHz against 3.1 GHz requested). The thresholds still need the healthy fixture (V16). If `% Performance Limit` < 100, flags ≠ 0 or KPP 37 fired → "firmware/OS limit" (warning) | P0b capture |
| R02 | Machine-check / WHEA errors | WHEA-Logger 17/18/19/47; decode MCi_STATUS (VAL/UC/PCC, MCACOD, bank); APIC ID → core via CPUID | Any 18 → critical, pinned. 19/47 in 24 h → warning. 17 floods alone → low | P0 pack |
| R03 | How each session ended | Kernel-Power 41 fields, 6008, 1074, Kernel-Boot 27/29, heartbeat gap | Classifies each end: BSOD, forced power-off, hard hang/power loss, Fast Startup failure (Boot 29 + SleepInProgress = 6, which takes precedence; annotated "ended with power button" when PowerButtonTimestamp ≠ 0). More than one bad end in 7 powered-on days → warning | P0 pack |
| R04 | Stop codes and dump health | BugCheck 1001, KP41 BugcheckCode (decimal → hex → name table), volmgr 45/46/161, CrashControl | Any stop error → warning or critical by code. Dump write failed → warning "next crash will leave no dump" | P0 pack |
| R05 | GPU timeouts | Display 4101, LiveKernelEvent 117/141/1A8/1B8 (reliability records, WER folder names), nvlddmkm 13/14/153 (lower confidence), bugcheck 0x116 | Two or more timeouts in 7 powered-on days (events within 5 minutes of each other count as one), or any 0x116 → warning. Dedupe WER re-submissions by Report Id | Synthetic. The P0 pack's 2025-09-28 burst (six nvlddmkm 153 within 2 minutes, one WER report) counts as one timeout and must not fire |
| R06 | Storage errors and SMART drift | stornvme/storahci 129, disk 7/51/153, Ntfs 55/98 (by provider); NVMe log 02h deltas | Any 129/153/7/51 → warning. CriticalWarning ≠ 0, MediaErrors rising or PercentageUsed ≥ 90 → critical | P0 pack |
| R07 | Storage stalls | PDH latency + IOPS per physical disk, media type | Per disk type: NVMe avg > 5 ms with ≥ 50 IOPS for ≥ 30 s; HDD > 50 ms with ≥ 20 IOPS → warning. Idle wake spikes are ignored | Synthetic |
| R08 | Runaway process | CPU deltas + I/O per process, image path | ≥ 90% of one thread for ≥ 10 min with I/O ≈ 0 → "spinning" (warning). ≥ 30% for ≥ 60 min → "heavy" (low). Recurrence across boots raises confidence | P0b process trace (`updater.exe`, 99% for 599 of 600 s, no I/O) |
| R09 | Memory pressure and leaks | Commit vs limit, Resource-Exhaustion-Detector 2004, private-bytes slope | Commit ≥ 90% for ≥ 5 min, or any 2004 → warning. Private bytes rising steadily for 24 powered-on hours → low ("possible leak") | Synthetic |
| R10 | Low disk space | Free space on the system volume and volumes holding games | < 10% (warning) / < 5% (critical) on C:; < 10% elsewhere → low | Synthetic |
| R11 | Crash loops | Application Error 1000 (app, version, module, offset), WER 1001, ReportArchive counts, driver installs (UserPnp 20003, update history) | The same signature ≥ 10 per hour becomes one finding (medium), annotated with driver changes in the previous 24 h. Advice to reinstall only once it repeats across ≥ 2 sessions or days | P0 pack |
| R12 | Servicing backlog | Update history (HResult), TiWorker / wuauserv / MsMpEng / SearchIndexer / defragsvc (Optimize Drives) CPU, PendingFileRenameOperations | > 30 days since the last install → "catch-up expected" (context). Servicing CPU > 1 thread for > 15 min → low ("servicing active"). The same update failing ≥ 3 times → warning | P0 pack |
| R13 | Background pollers | Known-vendor process table + CPU deltas; drivers loaded from user-writable paths | A vendor utility averaging ≥ 10% of one thread over 10 min → low. Two or more sensor engines at once → warning (bus contention). A kernel driver loaded from `%TEMP%`/AppData → warning (hygiene) | P0b process trace (LibHWInfo 27%, TT RGB Plus 15%); driver path: `survey/software-config.txt` |
| R14 | RAM below rated | `Win32_PhysicalMemory` ConfiguredClockSpeed + part-number decode table (SPD needs PawnIO) | Configured > 5% below the decoded rating → info. Advice is gated: never suggest XMP while R01, R02 or R03 are open | P0 pack |
| R15 | PCIe link degraded | DEVPKEY CurrentLinkWidth/MaxLinkWidth, NVML live gen, devices with an active link on the other CPU PEG root ports (Comet Lake 8086:1905/1909), excluding the GPU's own functions | GPU current width < max → low, naming the device on the other CPU-wired slot that splits the x16 lanes. Generation drops at idle are ignored | P0 pack |
| R16 | Firmware age | `Win32_BIOS` date, per-board table later | BIOS more than 2 years old → low; combined with R01/R02 → raised to medium | P0 pack |
| R17 | GPU throttling | NVML clocks-event reasons (HW slowdown, thermal, power brake, SW thermal), temperature vs slowdown threshold | Any HW, thermal or power-brake reason under load for ≥ 30 s → warning | Synthetic |
| R19 | Dormancy and catch-up | Event-log gaps, boot sessions | Gap > 30 days → context card "expect catch-up". Greys the timeline | P0 pack |
| R20 | Missing evidence | Logs cleared (104/1102), reliability classes empty, dump-write failures, sensors unavailable | Always shown as a context line, never as "healthy" | P0 pack (volmgr 161) |
| R21 | Heat without deep sensors | NVML GPU temperature vs its slowdown threshold, NVML fan %, GPU utilisation; NVMe composite temperature vs WCTEMP and `WarnTempTimeMin` (log 02h) | GPU within 10 °C of its slowdown threshold under load for ≥ 60 s → warning. Fan ≥ 70% while the GPU is < 10% busy for ≥ 5 min → low ("noisy at idle"). NVMe at or above WCTEMP, or `WarnTempTimeMin` rising → warning. While R01 is open and deep sensors are off, a context line says the CPU temperature is unknown | Synthetic |

(R18 is reserved for the Phase 2 thermal rules, H3. R21 answers "noisy or hot" in Phase 1 without a driver; open question 16.)

Severity levels: 5 critical, 4 warning, 3 medium, 2 low, 1 info. Context lines (R19, R20, R12's "catch-up expected" and R21's CPU-temperature line) are not scored, have no lifecycle status and never count as findings for gates.

### Crash and reliability history (the Reliability Monitor part)

The **Reliability page** is Vigil's answer to Reliability Monitor:
- a day-by-day strip of sessions, crashes, hangs, driver and update installs, and WHEA events;
- Windows' stability index drawn faintly behind it, with powered-off days greyed out;
- each entry opening its evidence.

On first run the service imports what Windows still holds: about 30 days of reliability classes, plus the System and Application logs as far back as they go. From then on Vigil keeps its own history for good.

### The UI

The main window lifts MisterFritz's DivoraVoice-style Settings shell (`layout.tsx`: Section, Row and the title bar). Its pages:

| Page | Contents |
|---|---|
| **Pulse** (home) | The top findings, a "since you last looked" line, the overhead readout, the last snapshot |
| **Timeline** | All metrics on one zoomable time axis, with incidents, boots and off periods marked. Picking a range offers "take snapshot of this range" |
| **Sensors** | One HWMonitor-style table: every sensor Vigil reads, with its current value, the minimum and maximum since boot (kept by the service, so they survive the window closing) and a reset. Deep-sensor rows appear once Phase 2 is opted into |
| **CPU / GPU / Memory / Storage** | Live charts (≤ 1 Hz), the current values with what each one measures, and the relevant findings |
| **Reliability** | As above |
| **Snapshots** | List, take, annotate, compare |
| **Tests** | Phase 3 |
| **Suggestions** | Every suggestion with its evidence, risk and "how to undo". Phase 4 adds "apply" |
| **Settings** | Intervals, retention, quiet mode, notifications, theme, autostart, deep sensors (Phase 2) |
| **About** | Versions, licences, data location, and the service's own CPU, memory and disk writes |

- **Charts.** uPlot (MIT, about 50 KB, canvas). Divora has no chart component.
  - Charts are paced at no more than 1 Hz and paused when the window is hidden.
  - Each chart has a table alternative and keyboard focus.
  - Every new text-on-surface pair gets a `testContrast` test.
- **WebView2 throttling.** MisterFritz's `BROWSER_ARGS` are **not** lifted at all, and Vigil windows use WebView2 defaults. In particular, `CalculateNativeWinOcclusion` and `UseEcoQoSForBackgroundProcess` stay enabled, and there are no anti-backgrounding or autoplay switches. A source-grep test asserts that `additionalBrowserArgs` contains none of them. Fritz's avatar needs them; a monitor that keeps rendering while hidden adds the load it measures (decision 23).
- **Tray.** The icon has states (ok, attention, critical), each with a text tooltip. The menu holds Open Pulse, Take snapshot now, Quiet mode, Pause sampling (1 h) and Quit window (the service keeps running).
- **Notifications.**
  - Only critical new findings, batched.
  - Suppressed while a fullscreen app runs or Do Not Disturb is on (`SHQueryUserNotificationState`, as in `windows_ext.rs`, polled by `cover.rs`).
  - Never steal focus; reuse MisterFritz's `the_shell_never_calls_set_focus` test (`desktop/src-tauri/src/keyboard.rs`, a source-grep over every module; DivoraVoiceMod called it `the_overlay_never_calls_set_focus`).
- **Accessibility.** Severity is never shown by colour alone. `aria-live` updates are throttled. Check `forced-colors` (Windows contrast themes) against tokens.css early in V13; it is probably unhandled.

### The pipe protocol

- **Transport.** The pipe is `\\.\pipe\divora-vigil-v1`, carrying length-prefixed JSON frames of at most 1 MiB, each with a `v` field.
- **Handshake.** `hello{protocol, client}` gets back `welcome{service_version, caps}`.
- **Requests:**
  - `get_pulse`
  - `get_series{keys, from, to, resolution}`
  - `get_events{filter}`
  - `list_snapshots`
  - `get_snapshot{id}`
  - `take_snapshot{note}`
  - `compare_snapshots{a, b}`
  - `get_inventory`
  - `get_overhead`
  - `get_sensor_table`
  - `reset_minmax` (owner class)
  - `get_settings`
  - `set_settings{patch}` (validated and bounded)
  - `ack_finding{id}`
  - `agent_report{fullscreen, dnd, foreground_pid, startup_items}`, from the UI's user-session agent. The service stamps each report with the caller's session ID and SID, taken from the pipe and token and never from the payload, and keeps one per session. Only the active console session's report drives quiet mode, and agent data is labelled "user-reported" in evidence. Where it can, the service also detects games itself (the 3D-engine PID from `GPU Engine`, presenting processes from PresentMon), so H4 works with no UI running. "User agent not running" is an R20 line.
- **Subscriptions.** `subscribe{topics}` streams `live{ts, values}` at the UI's chosen rate, plus `pulse_changed` and `snapshot_taken`.
- **Phase 4.** Adds `propose_action` / `apply_action{token}` / `revert_action`, which require an elevated admin client token (see Security). That client is a small native helper with no WebView and a `requireAdministrator` manifest (`vigil-svc.exe confirm <proposal-id>`, launched through ShellExecuteEx `runas`). It fetches the proposal from the service by id, shows the action and its before-state itself, and sends `apply_action` with a single-use token that expires in about 2 minutes. The service checks for a full elevated token, high integrity, Administrators membership and the proposer's session. The Tauri UI is never run elevated.
- **The contract** (decision 21). The pipe's frames are Rust types in `vigil-core`, used by both `vigil-svc` and the Tauri pipe client, so the two Rust ends cannot drift. The TypeScript side is held by `protocol/wire.fixture.json`, which lists every message with valid and broken examples and its access class, and is parsed by a Rust test and a Vitest test. This follows MisterFritz's hand-kept `desktop/src/avatar/wire.fixture.json` (Tauri event names and payload keys, read by `the_events_are_the_wire_contract` in `desktop/src-tauri/src/lib.rs`). For its own cross-process protocol, MisterFritz generates the TypeScript and fixtures instead (`scripts/gen_protocol_ts.py`, with `--check` failing CI when they are stale). ts-rs or a small vigil-core binary would be the generator here if the hand-kept file becomes a chore.

### Security of the service

- **Pipe DACL:**
  - SYSTEM and Administrators get full access.
  - The pipe is created at boot, before anyone logs on, and the first instance's security descriptor holds for every instance, so it cannot name a user. INTERACTIVE gets only `FILE_READ_DATA | FILE_WRITE_DATA | FILE_READ_ATTRIBUTES | SYNCHRONIZE`: `D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;0x00100083;;;IU)`, with a medium no-write-up label so low-integrity processes stay out. Not `GENERIC_WRITE`, which includes `FILE_CREATE_PIPE_INSTANCE` and would let any user create rogue pipe instances. No Everyone or Anonymous.
  - Each connection is then authorised in code. `GetNamedPipeClientSessionId` must name a session with a logged-on user (optionally only the active console session, as a setting), and per-user data is scoped by the SID from the client's token.
- **Pipe flags:**
  - `PIPE_REJECT_REMOTE_CLIENTS` (set `pipe_mode` first) and `FILE_FLAG_FIRST_PIPE_INSTANCE`.
  - tokio ≥ 1.23.1 (CVE-2023-22466).
- **Who is calling:**
  - Authorisation looks at the client's **token** (impersonate: session ID, elevation, admin group), not its PID or binary signature. PIDs get reused and early builds are unsigned.
  - Not every request is harmless. `set_settings`, `take_snapshot`, `ack_finding`, pause and, later, the latency scan can blind the monitor, unpin a critical finding or fill the disk. So each message in `wire.fixture.json` carries an access class:
    - **read**: any authorised session;
    - **owner**: Administrators members, or the SID recorded at install; needed for anything that reduces collection or retention, acknowledges, deletes, pauses or starts a scan;
    - **elevated**: Phase 4.
  - Every owner-class call is logged with the caller's SID in a FULL-sync transaction.
  - Limits: at most 8 pipe instances and 2 per SID; a 250 ms floor on subscriptions; a point cap with paging on `get_series`, under the 1 MiB frame; request timeouts; manual snapshots counted toward the 2 GB cap, with a daily limit.
  - The UI checks the server's PID (`GetNamedPipeServerProcessId`) against the service's own PID from `QueryServiceStatusEx`.
- **What the service runs:**
  - It never runs or loads anything from a user-writable path (`%TEMP%`, `%LOCALAPPDATA%`, Downloads): not updates, downloaded tools or sidecars.
  - Its binaries live under Program Files with ACLs that only admins can write.
  - DLLs load only from System32 or the install folder, by absolute path. The first thing the service does is call `SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32 | LOAD_LIBRARY_SEARCH_APPLICATION_DIR)` and set the image-load mitigation policy (no remote images, no low-label images, prefer System32). NVML is loaded as `<System32>\nvml.dll` through `Nvml::builder().lib_path(...)` after its NVIDIA signature is checked, never by bare name: on many PCs the machine PATH holds folders any signed-in user can write (for example Python or MSYS2 install folders). vigil-sensors sets `DefaultDllImportSearchPaths(System32 | AssemblyDirectory)`. A CI grep fails on any `LoadLibrary` or libloading call with a relative path.
  - Downloads and test runners run as the user, in the UI (decision 22).
- **Untrusted input.** Every parser of outside data (EventData XML, dump files, sidecar JSON, pipe frames) is bounds-checked and fuzzed with cargo-fuzz. The service never takes a filesystem path from a pipe client and never writes to one: support bundles stream over the pipe and the UI writes the file, and the UI, not the service, parses the Memtest86+ USB report.
- **Rendering.** Evidence and advice templates render as text (Solid text nodes, never `innerHTML`), and a build gate in the style of MisterFritz's `check-*.mjs` fails on `innerHTML`, `outerHTML` and `insertAdjacentHTML`. `tauri.conf.json` sets a strict CSP (`default-src 'self'; script-src 'self'`). The test runner takes a tool id from the pinned catalogue, never a URL or path. The static HTML report escapes every field and carries a script-free CSP (`default-src 'none'; style-src 'unsafe-inline'; img-src data:`). V16 adds a hostile-string event fixture.

### Privacy

All data stays on this PC, with no telemetry (decision 18). The collector:
- stores no window titles;
- does not store command lines, only the image path;
- stores machine identifiers (BIOS, disk and MAC serials) as HMAC-SHA-256 values, keyed with a random per-install key that is kept in the database and never exported (a plain hash of a MAC or serial can be brute-forced);
- keeps the foreground-app history only as a "game running: yes/no + exe name" flag.

The Phase 5 support bundle runs a scrubber for user name, machine name, serials and IPs before anything leaves the PC.

### Overhead budget

Vigil must not cause the stutter it is meant to diagnose.

**Targets for the service at steady state:**
- under 0.5% of one core on average;
- under 60 MB resident memory;
- under 2 disk writes per second.

**How it stays under them:**
- Collector threads use EcoQoS through `SetThreadInformation(ThreadPowerThrottling, EXECUTION_SPEED)`, and the process ignores timer-resolution requests through `SetProcessInformation(ProcessPowerThrottling, IGNORE_TIMER_RESOLUTION)`. The pipe, writer and probe threads stay at normal QoS, and burst mode clears the thread flag.
- Every sample carries a timestamp, because EcoQoS coalesces timers.
- The service measures its own CPU, memory and writes and shows them on About and the Pulse.

**Two modes:**
- **Quiet mode** (manual, or automatic while a fullscreen game runs): keeps the core tier, pauses the slow tier and per-process attribution, and lowers deep sensors to a minimal 5 s set (CPU package temperature, package power, effective clock, throttle-reason bits, fan and pump RPM), because stutter and heat happen while gaming. Deep sensors stop entirely only through the separate pause for anti-cheat. S4 and S7 measure the cost of the minimal set during a game.
- **Burst mode** (after a trigger, or a capture the owner starts): persists 1 s data for every tier and drops EcoQoS for the duration.

S4 measures the real costs before these targets are relied on.

### Deep sensors (Phase 2, opt-in)

- **Turning it on.** Settings → Deep sensors explains what PawnIO is: a signed kernel driver, needs a reboot, some anti-cheats have objected, and it is required for CPU temperatures, fans and throttle reasons. On consent, the **UI** runs `winget install --id namazso.PawnIO -e` or the official signed `PawnIO_setup.exe -install -silent` through UAC, and handles the reboot-required exit code. The service never downloads or runs the installer.
  - A direct download uses a fixed version URL, a SHA-256 and the expected signer, all compiled into the app, and they are checked again just before the UAC launch.
  - winget gets `--source winget --version <pinned>`, and winget's own reboot result code is mapped as well as 3010.
  - After the install, and before starting the sidecar, the service checks the PawnIO driver's image path (under `System32\drivers`), its signature and a file version of at least 2.1.0.
  - The reboot prompt says "Restart (not Shut down)", because with Fast Startup a shutdown does not reload drivers.
  - Turning deep sensors off offers to uninstall PawnIO, and the Vigil uninstaller says that PawnIO stays installed and how to remove it.
- **Detection.** The service checks for the PawnIO driver through the driver/service state, not only the uninstall key, and then asks the sidecar whether LHM opened it.
- **The sidecar.** `vigil-sensors.exe` is net10.0, self-contained, deployed as a normal folder under Program Files. It is not single-file with native self-extraction, which would be a hijack risk as LocalSystem.
  - It enables Cpu, Motherboard, Gpu, Storage and Controller (USB AIO and fan controllers: pump RPM and liquid temperature), plus Memory and Psu if S8 shows they are cheap and stable.
  - It samples every 2 s, with slow sensors (EC, SMART) at 60 s or slower.
  - It has a read-only command set: no fan or voltage writes, ever.
- **Coexistence.** Detect other sensor engines (TT RGB Plus/LibHWInfo, HWiNFO, HWMonitor, Afterburner, MSI Center) and warn about bus contention. Deep sensors pause on request ("game mode for anti-cheat"). Stopping the sidecar does not unload `PawnIO.sys`, though, and an anti-cheat that checks loaded drivers still sees it. If S6 shows that stopping the PawnIO driver service unloads it, game mode stops the sidecar, then the driver, confirms the driver is gone, and restarts both after the game. If not, the setting says that pausing does not satisfy such anti-cheats, and offers to uninstall PawnIO (its own uninstaller, through UAC) for those games.
- **Rules this enables (H3):**
  - **R18a.** CPU package temperature within 5 °C of TjMax under modest load;
  - **R18b.** throttle reason named (thermal, PROCHOT EXT, PL1/PL2, current/EDP, VR thermal);
  - **R18c.** pump RPM 0 or falling;
  - **R18d.** fans hunting (a large RPM swing period);
  - **R18e.** GDDR6X junction warning and critical bands (verify the throttle point before hard-coding);
  - **R18f.** VRM temperature where the board exposes it;
  - **R18g.** heat per watt: package ≥ 90 °C at ≤ 30 W package power for ≥ 60 s → critical, "the cooler is not moving heat". A pump tach far above its usual reading (for example more than 1.5 × its first-week median) adds "pump running dry or failing". Learned from the 2026-12-18 case (`docs/case-studies/2026-12-18-failed-cpu-cooler/`), where the pump read about twice its rating, so R18c's "0 or falling" test would have stayed quiet.
- **HAWK.** Re-evaluate HAWK (MPL-2.0, attestation-signed, merged into LHM master 2026-12-09) once it ships in a stable LHM release and has been tested with Memory Integrity on. It could remove the separate PawnIO step.

### Game stutter capture (Phase 2)

Stutter is the owner's main complaint, and one-second averages cannot show it.

- **Detection.** A game counts as running when a fullscreen or borderless window owns the 3D engine (the cover watcher plus the PID on the `GPU Engine` 3D counters).
- **Capture.** The service runs **PresentMon** (MIT) for that PID and stores:
  - per-second summaries: average fps, 1% low, frame-time p99, stutter count (frames > 2× the rolling median);
  - PresentMode (composed vs independent flip is a common stutter cause);
  - raw frames only around incidents.

  S7 decides between the bundled PresentMon CLI and the PresentMon Service API, run as SYSTEM, and measures its CPU cost. Our own DxgKrnl ETW consumer through windows-rs is the fallback, because ferrisetw is stale.
- **Latency scan.** A 60-second kernel ETW session (private system-logger session; DPC, ISR and hard page faults) ranks drivers by highest and total DPC/ISR time, and maps each `.sys` to a device and vendor. It runs on demand, or automatically once after a stutter incident, never continuously.
- **Correlation.** Each stutter incident is cross-checked against the core samples in the same seconds: DPC spikes, the clock cap, disk stalls, GPU throttle reasons, background CPU.

### Tests and baselines (Phase 3)

- **Gate.** Tests unlock only when no critical Pulse finding is open, with an explicit override that warns. On this PC today, a soak would most likely just reproduce the clock cap or the January machine check.
- **Quick benchmarks (built in).** Deterministic integer and AVX2 kernels for CPU single- and multi-thread, a memory bandwidth and latency micro-benchmark, and a wgpu compute kernel with checked output. Each runs 3–5 times; Vigil keeps the median and a noise band of 3 × the MAD measured on this machine.
  - The **baseline** records its context (BIOS, drivers, RAM speed, power plan, temperatures).
  - It is reset after a BIOS, driver or hardware-profile change.
  - It is **refused while R01 is open**, because a baseline taken while capped would make every later run look like an improvement.
- **Stress through proven tools.** Downloaded third-party tools (y-cruncher, Prime95, memtest_vulkan, the Memtest86+ image) are fetched on demand with a pinned SHA-256 and run as the user by the UI. Windows Memory Diagnostic is built in, and scheduling it is a typed service action. Writing the Memtest86+ USB needs admin rights, so the guide has the owner write it with a named tool:
  - y-cruncher component stress;
  - Prime95, cycled core by core (APIC IDs mapped through CPUID on each logical processor, since `GetLogicalProcessorInformationEx` has no APIC field; CoreCycler's idea, not its CC BY-NC-SA code);
  - memtest_vulkan v0.5.0 for VRAM;
  - Windows Memory Diagnostic scheduling, then reading `MemoryDiagnostics-Results`;
  - a guided Memtest86+ v9 USB run whose saved report Vigil reads back.

  Vigil also detects an installed OCCT and links to it. It automates OCCT only if the owner buys an edition with a CLI.
- **Interlocks, mandatory.** Any one of these stops a test:
  - CPU package ≥ 95 °C for 5 s (needs deep sensors; without them CPU soaks are refused);
  - NVML slowdown threshold reached, or a thermal or power-brake reason active;
  - any new WHEA event (`EvtSubscribe`);
  - a failed check;
  - the time limit;
  - running on battery.

  A FULL-sync "test in progress" marker means a crash during a test is recorded as such after the reboot.
- **Wording.** A pass reads "no errors found in N minutes at X% coverage", never "stable".

### Suggestions and guided fixes (Phase 4)

- **Phases 1–3: advice only** (decision 17). Every finding carries a next step, its risk, whether it can be undone, and a link to the right Windows Settings page or the vendor's **official** page. Never a mirror: the survey turned up a modded BIOS repository that must never be linked.
- **Advice is gated on the CPU model and the evidence:**
  - The Intel 13th/14th-gen Vmin/0x12F advice never appears on a 10th-gen part.
  - XMP is offered only after a clean baseline and with no open R01/R02/R03, and is described as an overclock: DDR4-3200 is above the 10900K's supported 2933.
  - HVCI/VMP trade-offs are opt-in, with a security warning; VMP also breaks WSL.
- **Phase 4 actions.** Typed, allowlisted actions the service applies after the owner confirms each one. Each stores its before-state and has a tested revert. The first set:
  - power plan;
  - Fast Startup off;
  - crash-dump type;
  - startup items (done by the user agent in the UI);
  - page file back to system-managed.

  A restore point is attempted only if System Protection is already on; Windows allows one per 24 h.
- **Closing the loop.** Each applied suggestion is measured: benchmark and Pulse before, the change, then benchmark and Pulse after. The result is kept on the Suggestions page.
- **Mister Fritz (optional).** Fritz's `widget{name, payload, ttl_s}` frame could show the Pulse or voice "the CPU is throttling again". The pipe protocol leaves room for it; nothing is built until F5.

### Installer, updates and signing

- **Installer.** Tauri NSIS with `installMode: perMachine` and `installerHooks`:
  - PREINSTALL stops the old service and waits for STOPPED (with a timeout). This works around tauri#15134, where a running binary is not replaced.
  - POSTINSTALL runs `vigil-svc install`, which:
    - creates the service as `DivoraVigil` (decision 1), or updates it with `ChangeServiceConfig` if it exists: Automatic, a quoted image path, `DependOnService=EventLog`, a service SID, and required privileges limited to what S3 and H5 show is needed;
    - if an old registration is still marked for deletion (`ERROR_SERVICE_MARKED_FOR_DELETE`, from a handle held open by services.msc or Task Manager), waits, then asks for a restart;
    - sets recovery to restart at 5 s, 30 s and 60 s with `FAILURE_ACTIONS_FLAG` on;
    - creates `%ProgramData%\Divora\Vigil` with its ACL;
    - starts the service.
  - PREUNINSTALL stops and removes the service, with no prompt. It runs at the start of every uninstall, including the old version's uninstaller, which the default reinstall page runs on an interactive upgrade.
  - History in `%ProgramData%\Divora\Vigil` is deleted in POSTUNINSTALL only when the template's delete-app-data checkbox is ticked (or `/DELETEAPPDATA` is passed) and the uninstaller is not in update mode. `/UPDATE` skips the old uninstaller entirely. The template's own deletion covers only `%APPDATA%` and `%LOCALAPPDATA%`.
  - The V15 smoke test upgrades version N to N+1 through the default reinstall page and asserts that the database survives.
  - The service binary ships in `bundle.resources`, not as a shell sidecar.
- **Builds.** Unsigned builds for the owner's own use until Phase 5 (decision 24): CI artefacts with SHA256SUMS like MisterFritz, and no published releases.
- **Updates.** Lift `updates.rs` (WinHTTP, size + SHA-256 checks). With a per-machine install, every update is a UAC prompt, by design, and updates run as the user. If tauri-plugin-updater is used, use ≥ 2.12 with `requireSignedVersion` from the first public release.
- **Signing (Phase 5).** Azure Artifact Signing if the owner qualifies (US/Canada individual; validation takes 1–30 business days, so start early), otherwise an OV certificate. Submit to Microsoft WDSI if Defender flags a build.

## Slices: the PR sequence

Sizes: XS under an hour, S a couple of hours, M half a day, L one to three days, XL more than three days. Sides: core, collect, store, svc, ui, sensors, ci, docs.

### Phase 0: groundwork

- **P0. The evidence pack (docs, S). Done 18 December 2026.** Read-only exports are in `fixtures/raw/2026-12-18/` (gitignored, listed in its README):
  - System, Application, Setup and Kernel-PnP EVTX;
  - reliability classes as JSON;
  - a 10-minute PDH trace;
  - nvidia-smi output;
  - inventory JSON (CPU, BIOS, RAM, video, disks, volumes, drivers, PCIe links, hotfixes, update history, DeviceGuard);
  - top processes;
  - the invalid `x*3+1` clock probe, kept as the counter-example (P0b holds the valid `imul` runs);
  - NVMe log 02h;
  - the survey's raw outputs.

  Then the owner can fix the PC (plan 02 § 5), after P0b.
- **P0b. Capped-state capture (docs, S).** Plan 02 § 5 step 0: a HWiNFO64 sensor log as the reference, per-CPU counters, `CurrentMhz`, a 10-minute per-process trace and the saved `imul` probe, all taken before the restart. Done 18 December, 11:29–11:40, except the HWiNFO64 log, which needs admin rights; the owner takes it before restarting.
- **P1. Toolchain (docs, M). The owner's say on each download first; the brief already allows installs.**
  - rustup with stable MSVC; set `rust-version` to what Tauri 2.13.1 needs.
  - Visual Studio 2022 Build Tools with the "Desktop development with C++" workload and the Windows 11 SDK (about 7 GB).
  - Node 26 LTS to match MisterFritz CI (replacing 18.17.1).
  - pnpm 12.18.0. Node 26 no longer ships Corepack, so either run `npm install -g corepack@latest` then `corepack enable` (pnpm then comes from `packageManager`), or run `npm install -g pnpm@12.18.0`. CI keeps `pnpm/action-setup` reading `packageManager`, as MisterFritz does.
  - GitHub CLI.
  - Later, for H1: the .NET 10 SDK.
  - HWiNFO64 (portable, sensors only, free for non-commercial use) as the reference for S2, S6 and S8, if P0b has not already installed it. The installed HWMonitor 1.45 shows no effective clocks or limit flags.

  Each is named with its winget ID and size in the PR. The old .NET 3.1/6.0/8.0 runtimes stay unless the owner wants them gone.

  **Done 18 December 2026** with `scripts/install-toolchain.ps1` (pinned winget versions, rerunnable; log in `toolchain-install.log`, gitignored):
  - Node.js 26.15.1 LTS (`OpenJS.NodeJS.LTS`, 35 MB, replacing 18.17.1), with npm 11.21.3;
  - pnpm 12.18.0 through `npm install --global`. npm 11 skipped pnpm's own install scripts (its `allowScripts` warning), and pnpm runs without them;
  - GitHub CLI 2.108.0 (`GitHub.cli`, 15 MB);
  - Visual Studio 2022 Build Tools 17.14 (`Microsoft.VisualStudio.2022.BuildTools`, 4 MB bootstrapper, then the VCTools workload with its recommended parts, including the Windows 11 SDK 10.0.26100);
  - rustup 1.29.3 (`Rustlang.Rustup`, 12 MB) with stable `x86_64-pc-windows-msvc`, rustc 1.100.1.

  A test crate using `rusqlite` 0.44 with bundled SQLite (the C compiler, linker and SDK together) built and ran in 102 s, which the CPU cap makes slow. `rust-version` is set in P2. The .NET 10 SDK and HWiNFO64 are still to come.
- **P2. Repository (docs, S).**
  - `git init`, `core.autocrlf false`, `.gitignore` (with `fixtures/raw/`), licence, README.
  - The cargo workspace skeleton.
  - GitHub repository: public by default, like MisterFritz (open question 2). Nothing under `fixtures/` is pushed until V1's no-PII test passes.
- **P3. CI (ci, M).** Rust-only at first: a Windows runner, the Rust MSRV, rust-cache, `cargo test --workspace --locked` and the cargo licence check, with actions pinned by SHA. V12 extends it with MisterFritz's desktop job: Node 26, pnpm from `packageManager`, frozen installs, Vitest, `pnpm build`, then `cargo check --workspace --locked` and `cargo test --workspace --locked --lib --bins --features <tauri-crate>/custom-protocol` (never a bare cargo test on the Tauri crate), then licences.
- **S1. Tauri version (ui, XS).** Run `cargo check` on a scaffold with the lifted `tray.rs`, `autostart.rs`, `settings.rs` and `logs.rs` against Tauri 2.13.1 + `windows 0.62`. **Default:** 2.13.1, exact pins (decision 20). Fall back to 2.11.3 only if lifting costs more than a day.
- **S2. Effective clock (collect, S).** Compare `% Processor Performance` × nominal, `Processor Frequency`, `CurrentMhz` and the `imul` probe against the HWiNFO64 effective clocks in the P0b capture (capped) and in a post-fix run. Fix the R01 formula. P0b already answers part of it: per-CPU `% Processor Performance` × nominal matches the `imul` probe (median 1,292 vs 1,296 MHz on busy cores), `CurrentMhz` is the requested clock on busy CPUs (800 MHz on idle ones), and `_Total` `Processor Frequency` matches neither. What is left is the outside reference (HWiNFO64) and the post-fix run.
- **S3. Session 0 (collect, XS).** Can a LocalSystem service see PDH `GPU Engine`, D3DKMT adapter perf data and NVML? If not, GPU attribution moves to the UI agent, and is then unavailable before logon.
- **S4. Collection cost (collect, S).** CPU and allocation cost of the core PDH query at 1 s, `GPU Engine(*)` at 5 s, `D3DKMTQueryStatistics` node totals at 1 s, NVML at 5 s, and NVMe IOCTL at 60 s. Sets the tier defaults and checks the overhead budget.
- **S5. NVML on the RTX 3080 (collect, XS).** Which calls return `NotSupported` on this GeForce + driver, so feature detection is designed and not guessed.

### Phase 1: MVP "Watch"

- **V1. Core skeleton (core, M).**
  - Metric registry with stable keys and units.
  - Finding, evidence and score types; the scoring function.
  - Catalogue loader (TOML) with schema validation.
  - Golden-test harness that replays fixture events and samples through rules.
  - `fixtures/scrub`, a tool that turns the raw pack into committed fixtures:
    - EVTX becomes rendered event XML/JSON (`EvtQuery` on the file), with the user name, `<Computer>`, SIDs and serials replaced by fixed placeholders;
    - the PDH CSV headers lose the machine name;
    - inventory serials are replaced.
  - A CI test decodes every file under `fixtures/` and fails on the owner's user name, the computer name, the machine-SID prefix, or serial, MAC and IP patterns. Every later V slice adds its rule's golden test against these fixtures.
- **V2. Event evidence (collect + core, L).**
  - `EvtQuery` for history and `EvtSubscribe` for live events, resumed from one bookmark per channel with `EvtSubscribeStartAfterBookmark | EvtSubscribeStrict`. The bookmark (`EvtCreateBookmark`/`EvtUpdateBookmark`) is saved in the same FULL-sync transaction as the events it covers. This catches boot-time events (KP41, volmgr 161, WHEA 18, Kernel-Boot 27/29) and anything logged while the service was stopped or updating. If Strict reports the bookmarked record gone, R20 says "events lost between X and Y". A golden test imports both P0 EVTX files into one database and expects 9,800 + 18,886 rows.
  - EventData XML rendering and (provider, ID) matching.
  - The boot-session model (Kernel-Boot 27/29, 6008, 1074, KP41 fields).
  - Rules R02–R05 and R19–R20 (R05's reliability-record and WER inputs join in V7).
- **V3. Counters (collect, M).** The core PDH query through `PdhAddEnglishCounter`: utility vs time, performance, `Processor Frequency` (stored as "reported"), limit and flags, DPC/interrupt, memory and commit, per-disk latency and IOPS. Requested frequency is `CurrentMhz` per CPU from `CallNtPowerInformation`, every 2 s. Rules R01 (after S2), R07 and R09.
- **V4. GPU (collect, M).** nvml-wrapper 0.13 with feature detection, a D3DKMT fallback, GPU utilisation at 1 s from NVML (D3DKMT node statistics on other vendors), and per-process `GPU Engine(*)` attribution at 5 s. Rules R17 and R21's GPU arms and CPU-temperature line (R15 moves to V7, which reads the DEVPKEY links).
- **V5. Processes (collect, M).** `NtQuerySystemInformation(SystemProcessInformation)` for the CPU and I/O deltas, private bytes and handles of every process in one call. Image paths come from `QueryFullProcessImageNameW`, with class 88 as the fallback for protected processes and the unelevated `vigil-svc scan`. Top-N, a known-vendor table, and the `process_image`/`process_sample` tables. Rules R08, R09 (leak) and R13 (pollers; its driver-path arm lands in V7).
- **V6. Storage health (collect, S).** NVMe log 02h and temperatures through IOCTL, free space, media type. Rules R06, R10 and R21's NVMe arm.
- **V7. Inventory (collect, M).**
  - WMI rare reads, DEVPKEY PCIe links, Windows Update history (COM), reliability classes hourly, VBS/HVCI, power plan.
  - Rules R11, R12, R14, R15 and R16, plus R05's reliability inputs and R13's driver-path arm.
- **V8. `vigil-svc scan` (svc, M).** The first deliverable: a one-shot run of every collector plus history rules. It writes `vigil-report.json` and a self-contained `vigil-report.html` (Divora-styled, static). Run it elevated on this PC. `scan --pack <dir>` replays the scrubbed P0 and P0b fixtures through the rules. It must raise a finding for every row of plan 02 § 6, using the rule ids listed there, with R01 and R02 at critical and ranked first. Extra findings are expected from R04's dump-write arm, R16, R20 and R21's CPU-temperature line, and findings from one incident are grouped. On the live PC, which is fixed by then, the scan is a smoke test: every collector returns plausible values, and the event-derived items (R02–R04, R11, R12, R19) show with their history.
- **V9. Store (store, L).** Schema, writer thread, batching, FULL-sync heartbeat and markers, rollups, retention, incident windows, snapshots (scheduled, manual, incident, boot) and compare. `vigil-svc import-pack <dir>` loads the scrubbed P0 and P0b fixtures as a dated "before" snapshot, so the fixed PC keeps the history of what was wrong with it (open question 18).
- **V10. Service (svc, L).**
  - windows-service 0.8.1 host with `install`/`uninstall`/`run`. `install` refuses, with no override, an image path whose folder or any parent folder is writable by non-admins, owned by a non-admin or a reparse point. The dev loop is either `vigil-svc run --console` in an elevated terminal (no SCM registration), or a script that copies the build into an admin-only `%ProgramFiles%\Divora\Vigil Dev\` and registers that copy. The service resolves `vigil-sensors.exe` and PresentMon next to its own exe, and runs the same check before spawning them.
  - SCM recovery; `SERVICE_CONTROL_POWEREVENT` and `SESSIONCHANGE`. On `PBT_APMSUSPEND`, flush the batch and write a FULL heartbeat, because a Fast Startup shutdown hibernates the service without a SHUTDOWN control.
  - Fast Startup-aware boot detection; EcoQoS.
  - Self-overhead metrics, quiet and burst modes, logs (lifted `logs.rs` pattern).
- **V11. Pipe (svc + ui, M).**
  - tokio named-pipe server with the DACL and the token checks. Impersonation is per OS thread, so it happens in one synchronous block with no `.await` (`spawn_blocking`): `ImpersonateNamedPipeClient` → `OpenThreadToken` → `RevertToSelf`, inside a guard that aborts the process if revert fails. The result is cached per connection. The client opens the pipe with `SECURITY_SQOS_PRESENT | SECURITY_IDENTIFICATION`, and checks `GetNamedPipeServerProcessId` before sending `hello`.
  - Protocol v1.
  - `protocol/wire.fixture.json`, tested from both sides.
- **V12. UI scaffold (ui, L).**
  - Lift MisterFritz's `desktop/`: the Divora kit, layout, settings, logs, tray, autostart, DPI awareness (`windows_ext::set_dpi_awareness`), licences. Single-instance is new, not lifted (MisterFritz's desk has none): `tauri-plugin-single-instance` pinned exactly, or a `Local\` named mutex, with a test. The paced-motion gates come only with an always-on widget (Appendix B).
  - Leave out MisterFritz's WebView2 arguments (`BROWSER_ARGS`), and add the source-grep test from § The UI.
  - A Rust pipe client exposing Tauri commands and events.
  - Identifier `com.divora.vigil`; dev port 1432.
  - `desktop/docs/LIFTED.md` names both hops for every file: MisterFritz `ded4a7c`, and where MisterFritz got it. That is DivoraVoiceMod (MIT, at `62ed6a5`, with `LICENSES/DivoraVoiceMod.txt` copied) or another of the owner's private projects (private, plumbing only). `lifted.test.ts` gains a MisterFritz section.
- **V13. UI pages (ui, XL).**
  - Pulse, Timeline, Sensors, CPU, GPU, Memory, Storage, Reliability, Snapshots, Suggestions (advice only), Settings, About.
  - uPlot charts, paced and with table alternatives.
  - New sigils (cpu, gpu, memory, thermometer, disk, pulse, snapshot) in Sigil.tsx style, with tests.
- **V14. Notifications and tray states (ui, M).** Fullscreen/DND-aware, batched, no focus stealing.
- **V15. Installer (ci, L).** NSIS perMachine hooks as designed, the uninstall data option, an installed-build smoke test (the service starts, the pipe answers, the scan runs) and a CI artefact. Unsigned.
- **V16. Golden and false-positive tests (core, M).**
  - Every rule marked "P0 pack" fires on the scrubbed P0 fixtures. Every other rule fires on a labelled synthetic fixture that names the real event or counter shape it models. R01's positive fixture comes from the P0b capture instead, and R08's and R13's from its process trace.
  - The full catalogue stays quiet on healthy fixtures. First, this PC after plan 02 § 5 (step 7), which gives metric rules a false-positive test on identical hardware. Second, a fresh Windows 11 VM's logs for the event rules (no sensors). Third, if possible, a friend's PC.
  - Thresholds are tuned from both.

**Phase 1 is done when:**
- The installed service has run from boot for 7 days within the overhead budget, with no crashes and no lost heartbeats beyond real power-offs.
- The Pulse on the fixed PC shows the event-derived problems (R02–R04, R11, R12) as resolved or acknowledged, with their history, and R19's dormancy gap as a context card on the timeline. The sampled problems (R01, R08, R13) left no event-log trace (no Kernel-Processor-Power 37), so they appear in history through `vigil-svc import-pack` (V9), which loads the scrubbed P0 and P0b fixtures as a dated "before" snapshot.
- The golden tests pass in CI.

### Phase 2: heat and stutter

- **S6. PawnIO reach (sensors, S).** Confirm that PawnIO's IntelMSR module (allowlist in PawnIO.Modules `IntelMSR.p`) reads 0x19C, 0x1B1, 0x1A2, 0x64F, 0x198, 0x606, 0x610, 0x611 and 0xE7/0xE8 per logical CPU from an elevated test binary, with the thread pinned. 0x1FC (`MSR_POWER_CTL`) is not on the allowlist, so external PROCHOT is read from the PROCHOT bits of 0x19C/0x1B1 and 0x64F instead. Compare with HWiNFO's throttle flags. Also find out whether stopping the PawnIO driver service unloads `PawnIO.sys` once the sidecar has exited (check `EnumDeviceDrivers` before and after), and record the driver's start type.
- **S7. PresentMon as SYSTEM (svc, S).** Does it see the user-session game's presents, and what does it cost on this PC? Decides CLI vs service API vs our own ETW.
- **S8. Board and cooler mapping (sensors, XS).** Check LHM's NCT6687D labels (fans, pump, voltages) against the BIOS Hardware Monitor. Find out whether the cooler (Thermaltake AIO?) is readable while TT RGB Plus holds it. LHM has no Thermaltake controller group. If the cooler is a Thermaltake AIO, pump RPM is visible only when the pump is on a board header; otherwise the hardware profile records it as unreadable (H8).
- **H1. Sensor sidecar (sensors, L).** `Vigil.Sensors` (net10.0, LHM 0.9.6 pinned), JSONL protocol, Job Object supervision, restart with backoff, licence notices (MPL-2.0 + LGPL-2.1 PawnIO.Modules), with the licence gate extended to the NuGet tree before the sidecar lands.
- **H2. Deep-sensor opt-in (ui + svc, M).** The consent screen, the PawnIO install through the UI and UAC, reboot handling, detection, and pause-for-anti-cheat.
- **H3. Thermal and fan rules (core, M).** R18a–g as listed under Deep sensors, plus the R01 cause named from throttle bits.
- **H4. Frame-time capture (svc + ui, L).** Auto-capture while a game runs (with an off switch), summaries, incident frames, PresentMode, and a Stutter view on the GPU page.
- **H5. Latency scan (svc, L).** A private system-logger ETW session, DPC/ISR/hard faults, driver → device mapping, handling of `ERROR_NO_SYSTEM_RESOURCES`. ETW sessions outlive the process that starts them, so:
  - the session has one fixed name (`DivoraVigil-Latency`);
  - it is stopped with `ControlTraceW(EVENT_TRACE_CONTROL_STOP)` at service start and before each scan;
  - a watchdog stops it at 60 s plus a grace period, whatever the consumer's state, and STOP, PRESHUTDOWN and suspend stop it too;
  - PresentMon (H4) gets a fixed session name and the same clean-up.

  A test kills the service mid-scan and asserts that `logman query -ets` lists no Vigil session.
- **H6. Incident correlation (core, M).** For each crash, hang or stutter incident, check the precursors (temperatures, throttling, commit, disk stalls, TDRs, WHEA bursts) and raise confidence when one repeats across incidents. Add robust baselines (median and MAD by hour-of-week over 14 days).
- **H7. Dump parsing (core, L).** An in-house DUMP_HEADER64 + TRIAGE_DUMP64 parser (stop code, parameters, time, drivers, broken driver), cargo-fuzzed and checked against WinDbg on sample dumps. kdmp-parser for `MEMORY.DMP` and LiveKernelReports. Analyse this PC's 2022 `MEMORY.DMP` before anyone deletes it. An optional "Deep analysis" uses DbgEng under the SDK REDIST terms, with the owner's consent and the Microsoft symbol server. The service only opens each dump (read-only, reparse points refused, size cap) and hands the handle to a `vigil-parse.exe` worker. The worker runs with a restricted, low-integrity token inside a Job Object with memory, CPU-time and process limits and a timeout, and returns bounded JSON. A file that fails is recorded by hash and not retried, so a bad dump cannot crash-loop the service. DbgEng never runs in the service. It runs in that worker or in the UI's process tree, with an explicit per-user symbol cache, a cleared environment and DLLs loaded by absolute path.
- **H8. Display and hardware profile (ui + core, M).**
  - A detector for refresh rate against the EDID maximum, VRR/HDR/HAGS, MPO, and mixed refresh rates across monitors.
  - A hand-entered hardware profile: cooler, PSU model, wattage and age, known overclocks. Every field may be "unknown".

### Phase 3: tests and baselines

Dependencies: T2, T3 and T6–T8 can start after V15. T1, T4 and T5 (CPU soaks and baselines) need H2 for the CPU-temperature interlock. Phase 3 does not wait for H4–H8.

- **T1.** Quick benchmarks and baselines, and the Tests page (core + ui, L). Each component gets a local index, where its first clean baseline is 100, shown with its noise band; with H4, games add fps and 1% lows. There is no online ranking (open question 19).
- **T2.** Interlocks and the test-in-progress marker (svc + ui, M).
  - The UI starts each tool suspended in its own Job Object with `KILL_ON_JOB_CLOSE`, so a crashed or closed UI ends the test, and registers it with `start_test{tool, pid}` (owner class).
  - The service enforces the interlocks. It kills only a registered PID created after `start_test`, whose session and SID match the caller and whose image hash matches the pinned tool, and it tells the UI first.
  - If the UI disconnects mid-test, the service kills the verified PIDs itself.
- **T3.** The download-on-demand runner framework, run as the user (ui, M).
- **T4.** y-cruncher (ui, S).
- **T5.** Prime95 per-core cycling (ui, M).
- **T6.** memtest_vulkan (ui, S).
- **T7.** Windows Memory Diagnostic (ui + svc, S). Scheduling needs the elevated-admin check used for Phase 4 actions.
- **T8.** Memtest86+ v9 guided run and report import (ui, M).

### Phase 4: guided fixes

- **F1.** Action framework (svc + core, L): typed allowlist, before-state, revert, elevated-token check, audit log.
- **F2.** First actions (svc + ui, M): power plan, Fast Startup, crash-dump type, startup items (agent), page file.
- **F3.** Measure the effect of each applied suggestion (core + ui, M).
- **F4.** Optional restore points (svc, S).
- **F5.** Mister Fritz widget (ui, S; optional).

### Phase 5: going public

- **G1.** Signing (ci, M).
- **G2.** Updater (ui + ci, M).
- **G3.** Scrubbed support bundle (svc + ui, M).
- **G4.** AMD/Intel GPUs (ADLX/IGCL), laptops and battery, hybrid CPUs (EfficiencyClass), Modern Standby (collect, XL).
- **G5.** Licence notices for download-on-demand tools (ci, S). The cargo licence check starts in P3 and covers every shipped binary from V15; the NuGet and bundled-binary parts land with H1 and H4.
- **G6.** Validation on several healthy PCs (docs, M).
- **G7.** WDSI submissions and a trademark check of "Divora Vigil" (docs, S).
- **G8.** Windows 10? Default no (open question 11).

## What not to build

- **No registry cleaners, RAM or standby-list "optimisers", or driver-updater databases.** Microsoft does not support registry cleaners, and the rest are classified as snake oil.
- **No automatic overclocking, XMP changes, fan curves or voltage writes.** The sensor protocol is read-only.
- **No kernel driver of our own, and nothing that loads WinRing0.** Reuse the signed PawnIO, opt-in.
- **No in-game overlay or injection.**
- **No "debloat" scripts or wholesale service disabling.**
- **No cloud, telemetry or online leaderboard.** Compare against this machine's own history; GPUScore-style online ranking is out.
- **No automated BIOS flashing, and no links to modded BIOS images.**
- **No suggestion to disable TDR, Defender or Memory Integrity as a "fix".** Trade-offs are shown, opt-in, with warnings.
- **No single "stability score" from stress tests.** Report what ran, for how long, and what was found.
- **No Python runtime in the product** (decision 10).

## Risks, ranked

| # | Risk | Likelihood | Blast radius | Mitigation |
|---|---|---|---|---|
| 1 | Vigil adds the stutter it is diagnosing (sensor polling, ETW, WebView) | Medium | The product's credibility | S4 measures it; budget and self-overhead metric; quiet mode; per-sensor intervals; no WebView anti-throttling flags; latency scan only on demand |
| 2 | The LocalSystem service becomes a privilege-escalation path | Low–medium | Whole PC | Strict DACL, token-based checks, per-message access classes and limits, typed allowlisted actions only (Phase 4), nothing run or loaded from user-writable paths, a protected data folder, dump parsing in a sandboxed worker, fuzzed parsers |
| 3 | False positives erode trust (every threshold tuned on one faulty PC) | High | Trust | Confidence labels; evidence on every card; healthy-fixture tests (V16); boot-session dating; R20 for missing evidence; rules phrased as hypotheses |
| 4 | Incidents dated wrongly (KP41/6008/WHEA are logged at the next boot) | High if ignored | Wrong diagnosis | Boot-session model and heartbeat gap; never correlate by wall-clock nearness |
| 5 | PawnIO blocked by an anti-cheat, Defender or a future driver policy | Medium | Deep sensors only | Opt-in; Tier 0 stays useful without it; require ≥ 2.1.0; game mode unloads the driver if S6 shows it can, otherwise says it cannot; re-evaluate HAWK |
| 6 | Defender quarantines unsigned dev builds of a SYSTEM service that enumerates processes and starts ETW | Medium | Dev time | Expect it; report false positives to WDSI; a dev-folder exclusion is the owner's call, never the app's; sign before going public |
| 7 | Evidence lost at exactly the crash | Medium | The crash's story | FULL-sync heartbeat and markers; incident windows copied out of retention |
| 8 | Baselines taken on a broken machine | High on this PC | Every comparison | Refuse baselines while R01 is open; reset on BIOS, driver or hardware change |
| 9 | A stress test crashes this PC | High until fixed | Unsaved work | Gate on no critical findings; consent; "save your work"; interlocks; test-in-progress marker |
| 10 | Crate and toolkit churn (windows 0.62 → 0.101, sysinfo releases, Tauri 3 alpha, .NET 10 patches) | High | Maintenance | Exact pins (MisterFritz discipline), move Tauri crates together, monthly dependency review, Tauri 3 migration planned when stable |
| 11 | Undocumented Windows changes (RacTask vanished; reliability classes could stop) | Medium | Reliability page | Own history from event logs; reliability data optional |
| 12 | Scope: five phases for one owner | High | Nothing ships | V8 gives a useful report early; each phase ends in something usable; Phases 3–5 can wait |
| 13 | Licence obligations (MPL-2.0 LHM, LGPL PawnIO modules, GPL Memtest86+ and smartmontools, Prime95 EULA) | Low | Release | Extend the licence gate as each tree lands (V15, H1, H4; G5 for downloads); download rather than bundle; shell out to GPL tools, never link them |
| 14 | Developing on this PC while it is capped | Certain until fixed | Dev speed (LTO builds several times slower) | Capture the capped state (P0b), then fix the PC (plan 02 § 5); keep release-profile builds for CI |

## Open questions for the owner

Each has a recommended default; this plan is written to the defaults.

1. **Which Tauri version?** **Default: 2.13.1, exact pins**, with `windows 0.62` to match. The alternative is MisterFritz's 2.11.3, for verbatim lifts. S1 settles it.
2. **Public or private repository?** **Default: public**, like MisterFritz. Windows CI minutes are free, and the raw evidence pack is gitignored. Private halves the effective free Windows minutes.
3. **Service start type?** **Default: Automatic** (not Delayed), so the first two minutes of each boot are recorded; the Rust service is light. Delayed start shaves a little off boot time.
4. **History size?** **Default:** as in Storage → Retention: 1 s for 48 powered-on hours, 1 minute for 90 days, 1 hour for 2 years, boot snapshots for 30 days, events, findings, incidents and manual snapshots forever, and a 2 GB soft cap. The alternatives are lean (5 s for 7 days, about 500 MB) and forensic (1 s for 14 days, about 5 GB).
5. **Frame-time capture: automatic or button?** **Default: automatic** while a game runs, with a switch to turn auto-capture off. People don't press "record" before the hitch.
6. **Wire contract: fixture or codegen?** **Default: Rust types shared through `vigil-core`, and a hand-kept fixture for the TypeScript side** (no new crate). MisterFritz generates its own cross-process protocol (`scripts/gen_protocol_ts.py`), so this departs from it; ts-rs or a small generator is the alternative if keeping the fixture by hand gets tedious.
7. **Which games, and which anti-cheats?** Needed before H2. **Default:** the opt-in screen lists known conflicts and offers pause-for-game.
8. **Hardware facts no API gives:**
   - the cooler (an AIO or air, and the model);
   - the PSU (model, wattage, age);
   - any BIOS tuning (MSI Enhanced Turbo, an undervolt, a GPU curve);
   - whether XMP was turned off on purpose;
   - why the PC was off from January to December 2026.

   **Default:** "unknown" in the hardware profile (H8); the rules work without them, with lower confidence. **Partly answered 18 December:** a Thermaltake Water 3.0 360 ARGB Sync AIO and a Thermaltake Toughpower 1000 W Gold PSU, both from the original late-2020 iBUYPOWER build (plan 02 § 3.1). BIOS tuning, XMP and the long power-off are still unknown.
9. **External tools: bundle y-cruncher or download it?** **Default: download on demand for every third-party tool**, with pinned SHA-256: one code path, nothing extra in the installer.
10. **WSL/VMs in use?** VirtualMachinePlatform is what keeps VBS running here. **Default:** never suggest turning VMP off without saying that WSL stops.
11. **Windows 10 support?** **Default: no**, Windows 11 24H2+ x64 only until Phase 5.
12. **Mister Fritz integration?** **Default: later (F5)**; the protocol leaves room.
13. **What may people do with Vigil (its own licence)?** **Default:** a short MisterFritz-style notice (all rights reserved) until Phase 5, even in a public repository.
14. **CPU temperature sooner?** It arrives with deep sensors after the whole MVP. **Default: keep the order**: R21 covers GPU and NVMe heat in Phase 1, and the CPU page says "CPU temperature: needs deep sensors". The alternative moves S6, S8, H1 and H2 to right after V11, and the .NET 10 SDK into P1.
15. **A HWMonitor-style Sensors table in the MVP?** **Default: yes**, the Sensors page in V13 (current, min and max since boot). The alternative moves it to Phase 2.
16. **Driverless heat rules in Phase 1?** **Default: yes**, R21. Without it the MVP Pulse can only answer "noisy or hot" with silence.
17. **Starting values.** **Default: as written**, then tuned in V16: the severity levels of R05, R07, R08, R09's leak arm, R11, R12 and R13; R05's 5-minute grouping window; the lifecycle timers (24 and 168 powered-on hours, 30 days for R02); the pipe limits (8 instances, 2 per SID, a 250 ms floor); the sidecar's 200 MB cap; and whether the pipe admits only the active console session (default: any session with a logged-on user).
18. **Import the P0 and P0b evidence as history?** **Default: yes**, `vigil-svc import-pack` in V9, so the fixed PC remembers the clock cap, the Dropbox spin and the pollers.
19. **A score like GPUScore?** **Default:** a local index per component in T1 (first clean baseline = 100, with its noise band) plus per-game fps and 1% lows from H4; no online ranking.

## Decisions to record (proposed for `DECISIONS.md`, continuing from 9)

The owner's choices are decisions 1–9 in [DECISIONS.md](DECISIONS.md). This plan proposes:

- **10.** No Python brain. Vigil is Rust (service, collectors, rules) plus Tauri/SolidJS (UI). A SYSTEM service should be one small binary with no interpreter or writable site-packages, and Fritz's Python exists for LLM work Vigil doesn't do. MisterFritz's desk-side shell, Divora kit, CI and contract-test patterns still lift.
- **11.** Three processes: the `vigil-svc.exe` LocalSystem service (SCM name `DivoraVigil`, decision 1) holds all privilege and the only database writer; the unelevated `Divora Vigil` UI is window, tray, notifier and user-session agent; the opt-in `vigil-sensors` (.NET 10, LHM) is spawned and supervised by the service.
- **12.** Two sensor tiers. Tier 0 needs no driver and no admin rights in principle. Tier 1 is LHM 0.9.6 + PawnIO ≥ 2.1.0, opt-in. WinRing0 and OpenHardwareMonitor never; HAWK re-evaluated when stable.
- **13.** The pipe is the only door: a static DACL (SYSTEM, Administrators, INTERACTIVE), token-based authorisation of each connection, and an access class on every message. The database is SYSTEM/Admins-only and never opened by the UI. The Tauri UI is never run elevated; Phase 4 confirmations go through a separate native helper.
- **14.** Storage: rusqlite (bundled) in WAL mode; FULL-sync heartbeat and markers; retention as in open question 4; incident windows outside retention.
- **15.** Rules are a deterministic, versioned catalogue keyed on (provider, event ID) and metric conditions. Never match on message text or on an ID alone. Every event belongs to a boot session.
- **16.** Pulse scoring decays by powered-on hours, not calendar time. Critical findings stay pinned until resolved or acknowledged.
- **17.** Advice only until Phase 4. Then only allowlisted, reversible actions, each confirmed by the owner, with before-state and a tested revert. Never the "What not to build" list.
- **18.** Privacy: local only. No window titles or command lines; serials stored as keyed HMACs; a scrubbed bundle before anything leaves the PC.
- **19.** Effective CPU frequency is measured and labelled, never taken from one counter. `% Processor Utility` is always shown beside `% Processor Time`.
- **20.** Tauri 2.13.1, the companion crates and `windows 0.62` are pinned exactly and moved together (subject to S1).
- **21.** The pipe contract is Rust types in `vigil-core`, shared by the service and the Tauri pipe client, plus a hand-kept JSON fixture for the TypeScript side, tested from Rust and TypeScript; not codegen.
- **22.** Stress tests unlock only with no critical findings open, unless the owner takes an explicit, warned and logged override. Baselines are refused while R01 is open. Downloaded third-party tools are fetched with pinned hashes and run as the user by the UI, never by the service. Scheduling Windows Memory Diagnostic is a typed service action that needs an elevated admin token.
- **23.** MisterFritz's WebView2 arguments (`BROWSER_ARGS`) are not lifted at all; charts are paced at no more than 1 Hz and pause when hidden.
- **24.** Until Phase 5, builds are unsigned and for the owner's own use: CI artefacts with SHA256SUMS and no published releases, whatever the repository's visibility. Signing, the updater and release-time WDSI submissions come with going public. A Defender false positive may be reported at any time.

## Sources (checked 18 December 2026)

**Measured here:**
- plan 02;
- `fixtures/raw/2026-12-18/`;
- MisterFritz at `ded4a7c` (`desktop/src-tauri/Cargo.toml`, `desktop/package.json`, `plans/README.md`, `plans/DECISIONS.md`, `desktop/src/divora/`, `.github/workflows/`).

**Sensors:**
- https://www.nuget.org/packages/LibreHardwareMonitorLib
- https://github.com/LibreHardwareMonitor/LibreHardwareMonitor (README; commits incl. HAWK #2666)
- https://github.com/namazso/PawnIO.Modules/wiki/Using-PawnIO-Modules
- https://github.com/namazso/PawnIO.Setup/issues/1
- https://pawnio.eu/
- https://nvd.nist.gov/vuln/detail/CVE-2020-14979
- https://support.microsoft.com/en-us/windows/security/threat-malware-protection/microsoft-defender-antivirus-alert-vulnerabledriver-winnt-winring0
- https://devblogs.microsoft.com/dotnet/dotnet-8-9-end-of-support/
- https://crates.io/crates/nvml-wrapper
- https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/d3dkmthk/ns-d3dkmthk-_d3dkmt_adapter_perfdata
- https://devblogs.microsoft.com/directx/gpus-in-the-task-manager/
- https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/cpu-usage-exceeds-100
- https://learn.microsoft.com/en-us/windows/win32/fileio/working-with-nvme-devices
- https://www.hwinfo.com/forum/threads/remote-monitoring-cut-off-after-12-hours.8046
- https://www.cpuid.com/softwares/hwmonitor.html

**Crashes and reliability:**
- https://learn.microsoft.com/en-us/previous-versions/windows/desktop/racwmiprov/win32-reliabilitystabilitymetrics
- https://learn.microsoft.com/en-us/previous-versions/windows/desktop/racwmiprov/win32-reliabilityrecords
- https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/event-id-41-restart
- https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-code-reference2
- https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/kernel-live-dump-code-reference
- https://learn.microsoft.com/windows-hardware/drivers/display/tdr-registry-keys
- https://learn.microsoft.com/en-us/archive/blogs/ntdebugging/understanding-storage-timeouts-and-event-129-errors
- https://learn.microsoft.com/en-us/windows/win32/api/evntrace/nf-evntrace-starttracew
- https://learn.microsoft.com/en-us/legal/windows-sdk/redist
- https://docs.rs/kdmp-parser
- https://github.com/nforest/dumplib/blob/master/DMPTemplate.bt (community dump layout)
- https://github.com/GameTechDev/PresentMon
- https://support.microsoft.com/help/5067470 (WMIC removal)

**Tests:**
- https://www.intel.com/content/www/us/en/products/sku/199332/specifications.html
- https://www.mersenne.org/download/
- https://numberworld.org/y-cruncher/license.html
- https://github.com/GpuZelenograd/memtest_vulkan
- https://github.com/memtest86plus/memtest86plus/releases
- https://www.memtest86.com/compare.html
- https://www.ocbase.com/download
- https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-virtuallock
- https://docs.nvidia.com/datacenter/dcgm/latest/reference/diagnostics/plugins/memtest.html
- https://web.gpuscore.com/tests/

**Platform:**
- https://v2.tauri.app/distribute/windows-installer/
- https://v2.tauri.app/release/updater/v2.12.0/
- https://lib.rs/crates/windows-service
- https://learn.microsoft.com/en-us/windows/win32/ipc/named-pipe-security-and-access-rights
- https://learn.microsoft.com/en-us/archive/blogs/uac/elevations-are-now-blocked-in-the-users-logon-path
- https://learn.microsoft.com/en-us/troubleshoot/windows-server/system-management-components/troubleshoot-wmi-high-cpu-issues
- https://www.sqlite.org/wal.html
- https://docs.rs/crate/rusqlite
- https://learn.microsoft.com/azure/artifact-signing/quickstart
- https://techcommunity.microsoft.com/blog/windows-itpro-blog/advancing-windows-driver-security-removing-trust-for-the-cross-signed-driver-pro/4504818
- https://support.microsoft.com/kb/2563254 (registry cleaners)

**Reported, not independently confirmed:**
- the Tauri updater CVE identifiers (CVE aggregators plus release notes);
- the anti-cheat reaction to PawnIO beyond FACEIT (forum reports);
- the GDDR6X junction throttle point;
- the latest official MSI BIOS for the MEG Z490 ACE (msi.com returned 403; check by hand).

## Appendix A: index entry for `plans/README.md`

> [01. Divora Vigil](01-divora-vigil.md) — the whole app:
> - an always-on Rust LocalSystem service collects driverless metrics and event evidence into SQLite;
> - a deterministic rule catalogue ranks them into a Pulse;
> - an unelevated Tauri 2 + SolidJS + Divora UI shows it over an ACL'd named pipe.
>
> Later phases: opt-in deep sensors (LHM + PawnIO), frame-time and latency capture, stress tests through proven tools, and reversible guided fixes (Phases 2–4).
>
> Status: planned. P0 and P0b (unelevated part) done 18 December 2026.

## Appendix B: what lifts from MisterFritz (`ded4a7c`)

| Here | There | Change |
|---|---|---|
| `desktop/src/divora/` | `desktop/src/divora/` | Wholesale, with lift headers; add monitoring sigils |
| `desktop/scripts/sync-divora-tokens.mjs` | same | As is (needs `gh`) |
| `desktop/src/vigil/layout.tsx` | `desktop/src/control/layout.tsx` + `App.tsx` titlebar | Sections become Vigil's pages |
| `desktop/src-tauri/src/tray.rs` | same | A rework on its pattern, not a lift: it calls into the prompt, popup, overlay and updates modules. Add Take snapshot, Quiet mode, Pause |
| `desktop/src-tauri/src/autostart.rs` + `desktop/src-tauri/windows/hooks.nsh` (the `IsShortcutTarget` macro) | same | Change SHORTCUT. MisterFritz's uninstall line assumes a per-user uninstaller (`$SMSTARTUP` is the owner's Startup folder). Under perMachine, either PREUNINSTALL removes the shortcut from each profile's Startup folder when it targets this install's exe, or POSTINSTALL writes the all-users Startup folder and autostart.rs uses it. Review the upgrade rule the same way. V15's smoke test checks that no shortcut is left after uninstall |
| `desktop/src-tauri/src/settings.rs` | same | Keep the store and `write_atomic`; new schema (UI prefs only; service settings live in the service) |
| `desktop/src-tauri/src/logs.rs` | same | Verbatim minus the hook-thread case; the same pattern in `vigil-svc` |
| `desktop/src-tauri/src/cover.rs` (the watch) + `windows_ext.rs` (part: `notification_state`, `busy_state`, the fullscreen tests, `set_dpi_awareness`), `power.rs` | same | Fullscreen/DND for notifications and game detection; the park and lock logic (hook.rs, overlay_windows.rs) stays behind. power.rs ideas move into the service as SCM power events |
| `desktop/src-tauri/src/updates.rs` | same | Phase 5; point at the new repository; runs as the user. Needs voice_fetch's transport (next row); its folder (`brain_host::home()`) becomes a per-user Vigil path |
| `desktop/src-tauri/src/fetch.rs` + `tools.json` | `desktop/src-tauri/src/voice_fetch.rs` (Transport, `winhttp`, `download`, `follow`, `is_right`, the zip reader) + the `desktop/voice-assets.json` pin-file pattern | What updates.rs needs, and the base of T3's runner: each tool's URL, size and SHA-256 in one pin file, fetched as the user |
| `desktop/src-tauri/src/brain_host.rs` (Job Object, spawn, stdin lifeline) | same | The Job Object, spawn and the stdin lifeline (closed stdin means stop; the Job Object ends it after 10 s), in the service, for vigil-sensors (which calls `Computer.Close()` on EOF) and PresentMon |
| `desktop/src/shared/oneAtATime.ts`, `clock.ts`, `testContrast.ts`, `motion.ts` | same | As is, except `motion.ts`: only `CROSSFADE_MS`, `opacityMs` and `transformMs` (the rest is the speech bubble's timing) |
| `desktop/scripts/licences.mjs`, `desktop/LICENSES/`, `desktop/docs/LIFTED.md`, `desktop/tests/lifted.test.ts` | same | Walk every binary the installer ships, with the Tauri crate and `vigil-svc` each a root in the workspace's `cargo metadata` (V15). Add NuGet, and LGPL-2.1 for notices (PawnIO.Modules), before H1; add PresentMon before H4. Download-on-demand tool notices come in G5 |
| `desktop/scripts/check-*.mjs` gates | same | Only if a mini always-on widget is added |
| `.github/workflows/ci.yml` (desktop job), `installer.yml` | same | Drop brain-pack steps; perMachine NSIS; add the workspace crates. Replace the `python scripts/try_installer.py` step with a per-machine smoke test (elevated install, service running, pipe answers, uninstall leaves no service or shortcut). The bundle path becomes `target/release/bundle/nsis/` once the workspace root owns `target/` |
| `desktop/scripts/spike0-gpu.ps1` | same | Prior art for `GPU Engine` counters, ported to Rust in V4 |
| `protocol/wire.fixture.json` + a Rust test and a Vitest test | `desktop/src/avatar/wire.fixture.json` + `the_events_are_the_wire_contract` in `desktop/src-tauri/src/lib.rs` | Pipe messages instead of Tauri event names (see § The pipe protocol) |
