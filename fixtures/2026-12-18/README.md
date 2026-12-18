# Evidence pack, 2026-12-18 (scrubbed copy)

Read-only, unelevated exports from the owner's PC (MSI MEG Z490 ACE, i9-10900K, RTX 3080, Windows 11 26200),
taken before any fixes. Summary: ../../BASELINE.md. Context and findings: ../../plans/02-this-pc-survey.md.

This is a scrubbed copy of fixtures/raw/2026-12-18/ (gitignored), made with scripts/scrub-fixtures.py:
- replaced: the Windows user name (USER), the computer name (THISPC), the account SID (S-1-5-21-0-0-0-<rid>),
  BIOS, board, disk and GPU serials and the system UUID (BIOS-SERIAL and so on), MAC addresses (02-00-00-00-xx-xx),
  IP addresses (192.0.2.x), e-mail addresses (owner@example.com), the product ID and the registered owner;
- each file keeps its encoding and line count, so parsers see real data;
- not included: the four EVTX logs below, because a binary log cannot be scrubbed. They stay in the raw pack.

| File | What |
|---|---|
| eventlog-System.evtx, eventlog-Application.evtx, eventlog-Setup.evtx, eventlog-Microsoft-Windows-Kernel-PnP_Configuration.evtx | `wevtutil epl` exports. Raw pack only, not in this copy |
| reliability-records.json, reliability-stability.json | Win32_ReliabilityRecords / Win32_ReliabilityStabilityMetrics (about 30 days) |
| pdh-trace-10min.csv | typeperf, 2 s x 300 samples, counters in probes/counters.txt (CPU perf %, frequency, limit, utility vs time, DPC, memory, commit, disks, thermal zone) |
| nvidia-smi-q.txt, nvidia-smi-query.csv | GPU state, clocks, PCIe link, clocks-event reasons |
| inv-*.json, inv-powerplan.txt | Inventory: CPU, BIOS, board, memory, video, disks, volumes, OS, DeviceGuard, non-Microsoft drivers, problem devices, hotfixes, PCIe links, Windows Update history |
| proc-top-cpu-10s.json | Top processes by CPU over 10 s (Win32_Process time deltas) |
| probe-effective-clock.json | INVALID probe (x*3+1 was strength-reduced to LEA; read 2.6-3.5 GHz). Kept as the counter-example |
| nvme-smart-log02.txt | NVMe health log 02h via IOCTL_STORAGE_QUERY_PROPERTY, zero-access handle |
| capture-log.txt | What ran and exit codes |
| survey/ | The five survey domains' raw outputs, counter CSVs, helper scripts and diagnosis.md |
| probes/ | The capture script and counter list used here |
| prefix/ | P0b, the capped state before any fix (11:29-11:39, unelevated, read-only; one thread kept busy by the probe). See below |

The first valid `imul` probe result (1,376-1,679 MHz at 10:5x) is recorded in plan 02 section 3.1; P0b saved a full run.

## prefix/ (P0b, plan 02 section 5 step 0)

| File | What |
|---|---|
| pdh-percpu-process-1s.csv | typeperf, 1 s x 600: per logical CPU `% Processor Time`, `% Processor Performance`, `Processor Frequency`, `% Processor Utility`; `_Total` `% Performance Limit` and limit flags; per process `% Processor Time`, `IO Data Operations/sec`, `ID Process`. Counters in counters-p0b.txt |
| callntpower-currentmhz-2s.csv | `CallNtPowerInformation(ProcessorInformation)` per logical CPU every 2 s: MaxMhz, CurrentMhz, MhzLimit |
| probe-imul-1s.csv | The `imul` probe (x = x * 0x5DEECE66D + 11, 4 cycles per iteration), one 1 s run after another on one thread |
| p0b-capture.ps1 | The script that took all three |

## prefix/hwinfo-run/ (12:53)

| File | What |
|---|---|
| hwinfo-sensors.csv | HWiNFO64 8.60-6120 portable (signed REALiX s.r.o.), sensors only, run as administrator, logging every 2 s (ANSI CSV, 484 columns). CPU package 99-101 C at about 13 W, thermal throttling in every row, no PROCHOT or power limit |

The staged load was not run: the CPU was already at its 100 C limit near idle.
