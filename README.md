# Divora Vigil

A quiet, always-on watcher for a Windows PC. Vigil records cheap measurements from boot, keeps its own history, and ranks the issues most likely to be causing slowdowns or crashes into a **Pulse**, with the evidence for each one. Deep sensors, frame-time capture, stress tests and guided fixes come in later phases.

Status: **planning**. Nothing is built yet.

- [plans/01-divora-vigil.md](plans/01-divora-vigil.md) — the plan: architecture, rule catalogue, phases and slices.
- [plans/02-this-pc-survey.md](plans/02-this-pc-survey.md) — what a read-only survey found on the owner's PC, and the safe order to fix it.
- [plans/DECISIONS.md](plans/DECISIONS.md) — decisions so far.
- [BASELINE.md](BASELINE.md) — the owner's PC on 18 December 2026: hardware, readings, diagnosis, and how to measure it again after the fix.
- [docs/case-studies/2026-12-18-failed-cpu-cooler/](docs/case-studies/2026-12-18-failed-cpu-cooler/README.md) — a worked example of the method Vigil automates: a slow, hot PC traced to a failed CPU cooler, with the evidence and the fix.

Stack (following MisterFritz):
- a Rust LocalSystem service;
- a Tauri 2 + SolidJS + TypeScript UI with the Divora design kit;
- SQLite;
- later, an optional .NET 10 helper for LibreHardwareMonitor + PawnIO.

Targets Windows 11 24H2+ x64.

Developer setup: run `scripts/install-toolchain.ps1` in an ordinary PowerShell (pinned Node, pnpm, GitHub CLI, VS 2022 C++ Build Tools and Rust; Windows asks for admin rights three times).

`fixtures/raw/` holds machine-identifying evidence and is never committed. `scripts/scrub-fixtures.py` makes the committed copies in `fixtures/<date>/`.
