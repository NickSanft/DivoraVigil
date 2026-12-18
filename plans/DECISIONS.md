# Decisions

Decisions the owner made, numbered in the order they were made. **These override the corresponding plan text.** Plans propose more decisions in their own "Decisions to record" sections. A proposal becomes a decision when the owner accepts it or a PR lands it, and is then copied here.

# Founding decisions (2026-12-18)

## 1. Name: Divora Vigil

The app is **Divora Vigil**. The folder is `DivoraVigil` (renamed from `DivoraWindowsReliabilityMonitor`).

- Identifier: `com.divora.vigil`
- Service name: `DivoraVigil`
- Pipe: `\\.\pipe\divora-vigil-v1`
- Data: `%ProgramData%\Divora\Vigil`
- Dev server port: 1432 (MisterFritz uses 1431, DivoraVoice 1420, a private project 1430)

"The Pulse" is the home screen, not the product name.

These names are fixed before the first service install, because the service, pipe and data-path names are painful to change afterwards.

---

## 2. Audience: the owner first, public later

Build for this PC: Windows 11 24H2+ x64, an Intel CPU and an NVIDIA GPU. Keep the code clean enough to release.

Collector interfaces stay vendor-neutral from day one (NVML now, ADLX/IGCL later). Signing, the updater and support for other hardware wait for Phase 5.

---

## 3. Collection is always on, from Windows start

Snapshots are taken whether or not the window is open. This needs a service; a tray app alone would miss boot, logon and anything that happens while it isn't running.

---

## 4. A background service holds admin rights; the window does not

One UAC prompt at install. A LocalSystem service collects everything that needs privilege. The window runs as the normal user and is never elevated to read data.

---

## 5. Capture this PC's evidence, then fix it

The read-only evidence pack was exported on 2026-12-18 to `fixtures/raw/2026-12-18/` (plan 02 § 7). The owner then fixes the PC (plan 02 § 5). The fixtures, not the live fault, are the test bed for the rules.

---

## 6. Deep sensors: opt-in LibreHardwareMonitor + PawnIO

CPU temperatures, throttle reasons, fan and pump RPM and voltages come from LibreHardwareMonitorLib, in a small .NET helper run by the service, using the signed PawnIO driver. The owner opts in from inside the app.

- Never WinRing0.
- Never a driver of our own.
- Vigil stays useful without deep sensors.

---

## 7. Testing: proven tools first

The first version only watches. Later, Vigil drives trusted testers with safety cut-offs and reads their results back:

- y-cruncher
- Prime95
- memtest_vulkan
- Windows Memory Diagnostic
- Memtest86+

Quick built-in benchmarks set baselines. Vigil does not build its own stress engine first.

---

## 8. Stack: follow MisterFritz

The owner's brief: "good with whatever", with MisterFritz as the example. So: Tauri 2 + Rust + SolidJS + TypeScript + Vite + pnpm + Vitest, with the Divora design kit and MisterFritz's conventions:

- exact pins
- licence gate
- lift provenance
- contract fixtures
- paced motion

Plan 01 proposes dropping the Python brain (proposed decision 10).

---

## 9. Installing missing tools is allowed

The owner's brief allows downloading what this PC lacks. Each download is still named, with its source and size, in the PR or message that installs it.

---

## Still open — deliberately not decided

- Plan 01's proposed decisions 10–24 (no Python brain, the three-process topology, the sensor tiers, the pipe as the only door, storage, rules, scoring, advice-only, privacy, effective-clock measurement, the Tauri version, the wire fixture, test gating, WebView flags, unsigned builds). They stand as defaults until the owner accepts or flips them.
- Public or private repository (plan 01, open question 2).
- Which games and anti-cheats the owner plays (needed before deep sensors ship).
- Hardware facts: BIOS tuning, whether XMP was turned off on purpose. (Cooler and PSU answered 18 December: plan 02 § 3.1.)
- Product order and scope added after the plan review (plan 01, open questions 13–19): Vigil's own licence, CPU temperature sooner, the Sensors table and the driverless heat rule R21 in the MVP, `import-pack`, starting values, and a local score instead of an online one.
