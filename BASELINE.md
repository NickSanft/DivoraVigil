# Baseline: the owner's PC on 18 December 2026

This page is the "before" record of the PC that Divora Vigil is first being built for: what it is, what it measured, what is wrong, and how to measure it again after the fix. It is Vigil's first test case (plan 01, V8 and V16) and the comparison point for the repair. The full survey and its evidence are in [plans/02-this-pc-survey.md](plans/02-this-pc-survey.md). The data is in [fixtures/2026-12-18/](fixtures/2026-12-18/README.md), a scrubbed copy of the raw evidence pack.

## Hardware

An iBUYPOWER build from about late 2020 (build sheet, plus Windows inventory taken on 18 December 2026).

| Part | What |
|---|---|
| CPU | Intel Core i9-10900K: Comet Lake, LGA1200, 10 cores / 20 threads, 3.7 GHz base, up to 5.3 GHz boost, 125 W TDP |
| CPU cooler | Thermaltake Water 3.0 360 ARGB Sync: all-in-one liquid cooler, pump in the CPU block, 360 mm radiator mounted at the top of the case with the tubes running down to the CPU. Pump cable on CPU_FAN1. Thermaltake TG-7 paste. **Failed** (see Diagnosis) |
| Motherboard | MSI MEG Z490 ACE (MS-7C71). BIOS 1.10 (AMI, May 2020). Newest is 7C71v1G1 (16 April 2026), downloaded and hash-checked but not flashed |
| Memory | 2 × 16 GB G.Skill Ripjaws V F4-3200C16-16GVS (DDR4-3200 CL16, 42 mm tall), dual channel, running at 2133 MT/s and 1.20 V (JEDEC; XMP off) |
| GPU | NVIDIA GeForce RTX 3080 10 GB (MSI-made board), driver 32.0.16.2147, running at PCIe 3.0 x8 because the USB card shares the CPU lanes |
| Display | 3840 × 2160 at about 120 Hz (143 Hz maximum) over DisplayPort, a G-SYNC monitor |
| Storage | Seagate FireCuda 520 2 TB NVMe (firmware STNSC014), the C: drive; Seagate ST2000DM008 2 TB 7200 RPM SATA hard drive, the D: drive |
| Power supply | Thermaltake Toughpower TPD-1000MPCGUS-1, 1000 W, 80 PLUS Gold |
| Case and fans | InWin 309 Lite; 3 Thermaltake Pure 12 ARGB case fans plus the cooler's 3 radiator fans; Thermaltake LUMI LED strips |
| Expansion cards | Creative Sound BlasterX AE-5; Intel PRO/1000 network card; a 4-port PCIe USB 3.0 card (Renesas) |
| Operating system | Windows 11 Pro, build 26200 (shipped with Windows 10 Pro) |
| Firmware and security | UEFI boot; Secure Boot off; BitLocker off on C:; VBS on (because of VirtualMachinePlatform/WSL); Memory Integrity off. Microcode 0xCA from the BIOS, 0xE0 loaded by Windows. Power plan Balanced |
| Vendor software | TT RGB Plus and Thermaltake Tool (bundles the HWiNFO driver), Razer Synapse/Chroma (23 processes), Logitech, MSI Mystic Light SDK, NVIDIA App, Dropbox |

The PC had been off for about 10.5 months (from 30 January to 15 December 2026) before this survey.

## What was measured

| Reading | Value | Source |
|---|---|---|
| CPU package temperature, near idle | **99–101 °C at 11.0–15.4 W (median 13.4 W)** | HWiNFO64 8.60, 12:53–12:56, 84 samples at 2 s |
| CPU temperature at the BIOS screen | **100 °C**, with Windows not running | BIOS Hardware Monitor, after a restart |
| Throttling flags | Core and package thermal throttling and "IA: Thermal Event" in every sample; PROCHOT, package and core power-limit and critical-temperature flags never set (the ring domain's "Max VR Voltage, ICCmax, PL4" reason was set throughout) | HWiNFO64 |
| Power limits | PL1 and PL2 4095.9 W (unlimited, the board's default) | HWiNFO64 |
| Effective clock, busy cores | 1.1 / 1.3 / 1.5 GHz (10th percentile / median / 90th), while Windows requested a median 3.1 GHz | P0b capture, 11:29–11:40, two methods agree |
| Effective clock, near idle | 233–502 MHz average (median 276 MHz) | HWiNFO64 |
| Windows' own limit counters | `% Performance Limit` 100 and limit flags 0: Windows reports no limit. The ACPI thermal zone read a constant 28 °C (301 K) | P0b and the 10:47 trace |
| CPU fan header (the pump) | 7,741–8,163 RPM | HWiNFO64 and BIOS |
| Other fan headers | System 5 about 1,060–1,075 RPM; PUMP 1, System 1–4 and 6 at 0 RPM | BIOS |
| Rest of the system | VRM 45–50 °C, chipset 31–34 °C, case 28–29 °C, RAM 31–35 °C, GPU 24–28 °C, NVMe 34–37 °C, hard drive 28–31 °C | HWiNFO64, BIOS, survey |
| Reliability | Stability index about 3.5/10; one fatal machine check (0x124, CPU bank 4) in January 2026; NVIDIA App crash bursts | Reliability Monitor, event logs |
| Background load | Dropbox updater at 99% of one thread; Optimize Drives and Windows Update catching up; RGB pollers about a third to half of a thread | P0b, survey |

## Diagnosis

**The CPU cooler has failed.** The CPU reaches 100 °C at about 13 W, even at the BIOS screen, so heat is not getting from the CPU into the coolant. The pump runs (it vibrates, and its header reads about twice its 3,600 RPM rating), the block is firmly mounted and the cables are seated. Most likely there is no coolant flow: lost coolant, a broken or seized impeller, or a clogged cold plate. With the radiator at the top, a small bubble would sit in the radiator rather than the pump. Less likely, the plate isn't touching the CPU; the paste imprint will tell when the cooler comes off. The cooler is sealed, discontinued and out of warranty. The fix is a new cooler: see the [case study](docs/case-studies/2026-12-18-failed-cpu-cooler/README.md) for the evidence trail, the replacement options and the steps.

The full ranked list (Pulse #0) is in plan 02 § 2, and the safe order of fixes in § 5: replace the cooler, then flash the BIOS and load optimised defaults, then the housekeeping (Fast Startup, Dropbox, pollers, the USB card's slot, XMP later).

## After the fix: measure again

What a healthy result looks like: about 3–10 °C above room temperature at idle, 5.1–5.3 GHz on one or two busy cores, and no thermal-throttling flags at light load. The full target table is in the [case study](docs/case-studies/2026-12-18-failed-cpu-cooler/README.md#4-check-it-in-windows).

1. Close MSI Center if it is installed (it corrupts HWiNFO's readings of the board's sensor chip).
2. Run HWiNFO64 portable as administrator in sensors-only mode, and start its CSV log (the free version needs the Start Logging button).
3. In two PowerShell windows, for about 10 minutes:
   - `scripts/capture-counters.ps1 -NoProbe -Out fixtures/raw/<date>-fixed/run -Seconds 600`
   - `scripts/staged-load.ps1 -Out fixtures/raw/<date>-fixed/run -HwinfoCsv <path to the HWiNFO CSV>`: idle, one thread, all threads, cool-down, with a 95 °C safety cut.
4. Rerun `fixtures/2026-12-18/probes/capture-inventory.ps1` into the same folder.
5. Scrub it for git:
   - `scripts/collect-scrub-ids.ps1 -Out fixtures/raw/scrub-ids.json`
   - `python -I scripts/scrub-fixtures.py fixtures/raw/<date>-fixed fixtures/<date>-fixed fixtures/raw/scrub-ids.json`

## The evidence in this repository

- [fixtures/2026-12-18/](fixtures/2026-12-18/README.md): the scrubbed evidence pack. The Windows user name, computer name, account SID, serial numbers, MAC addresses, IP addresses and e-mail addresses are replaced with placeholders. The four EVTX event logs are not included, because a binary log cannot be scrubbed; the reliability records and the survey's text extracts cover the events that matter.
- `fixtures/raw/` stays on this PC only, and is gitignored. To carry it to another computer, copy it by hand rather than through git.
