# Divora Vigil: plans

_Index of the plans for Divora Vigil, a Windows reliability and performance monitor. Plans follow MisterFritz's format: Goal, the owner's choices, what was verified, Design, Slices, What not to build, Risks, Open questions with defaults, Decisions to record, Sources. Decisions are numbered continuously in [DECISIONS.md](DECISIONS.md), and those override plan text. Sizes: XS under an hour, S a couple of hours, M half a day, L one to three days, XL more than three days._

> 2026-12-18. Plans 01 and 02 written. P0 (the evidence pack) is done. P0b, the unelevated capture of the capped state, is done too. The HWiNFO64 log named the cause: the CPU is overheating at 13 W, so the cooler is failing. Next, the owner checks or replaces the cooler (plan 02 § 5). P1 (toolchain) is installed. The repository is started: [BASELINE.md](../BASELINE.md), a scrubbed copy of the evidence, and the [failed-cooler case study](../docs/case-studies/2026-12-18-failed-cpu-cooler/README.md) are committed. Next come the rest of P2 and the spikes.

## Contents

1. [01. Divora Vigil](01-divora-vigil.md): the whole app, Phases 0–5. Depends on nothing.
2. [02. This PC: what the survey found](02-this-pc-survey.md): the owner's PC on 2026-12-18. The ranked list (Pulse #0), the evidence, the safe fix order, and what Vigil must detect. Feeds 01's rule catalogue and golden tests.

## Entries

> [01. Divora Vigil](01-divora-vigil.md) — the whole app:
> - an always-on Rust LocalSystem service collects driverless metrics and event evidence into SQLite;
> - a deterministic rule catalogue ranks them into a Pulse;
> - an unelevated Tauri 2 + SolidJS + Divora UI shows it over an ACL'd named pipe.
>
> Later phases: opt-in deep sensors (LHM + PawnIO), frame-time and latency capture, stress tests through proven tools, and reversible guided fixes (Phases 2–4).
>
> Status: planned. P0 and P0b (unelevated part) done 18 December 2026.

> [02. This PC](02-this-pc-survey.md) — read-only survey of the MSI MEG Z490 ACE / i9-10900K / RTX 3080. Findings:
> - the CPU is thermally throttled to about 1.3 GHz on busy cores: 100 °C at only 13 W, so the cooler is failing (critical);
> - a fatal PCU machine check in January 2026;
> - a runaway Dropbox updater;
> - catch-up after 10.5 months off;
> - RGB/peripheral pollers;
> - RAM at 2133;
> - the GPU at PCIe x8;
> - Fast Startup failures.
>
> Includes what Vigil must detect and what needs admin.

## Phase map

| Phase | Slices | Ends with |
|---|---|---|
| 0. Groundwork | P0, P0b, P1–P3, S1–S5 | Evidence, toolchain, repository, CI, spike answers |
| 1. MVP "Watch" | V1–V16 | `vigil-svc scan` report (V8), then the always-on service + Pulse and Sensors UI + installer |
| 2. Heat and stutter | S6–S8, H1–H8 | Deep sensors, frame times, latency scan, dump parsing, incident correlation |
| 3. Tests and baselines | T1–T8 | Quick benchmarks, interlocks, proven-tool stress runs (T2, T3 and T6–T8 can overlap Phase 2 once V15 is done; the CPU soaks wait for H2) |
| 4. Guided fixes | F1–F5 | Reversible actions with measured effect |
| 5. Going public | G1–G8 | Signing, updater, support bundle, other hardware |
