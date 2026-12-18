# Case study: a slow, hot gaming PC that turned out to be a failed CPU cooler

_18 December 2026. A worked example of the method Divora Vigil automates, done by hand on the owner's PC before any of Vigil was built: read-only measurements first, each claim checked a second way, then the cause named and the fix chosen. Every figure below was re-computed from the raw data by an independent fact-check. The PC, its readings and the evidence are in [BASELINE.md](../../../BASELINE.md), [plan 02](../../../plans/02-this-pc-survey.md) and [fixtures/2026-12-18/](../../../fixtures/2026-12-18/README.md)._

## Summary

- **Symptom.** Game stutter and FPS drops, and a PC that felt noisy or hot. It had been off for about 10.5 months.
- **Cause.** The CPU's all-in-one liquid cooler (a Thermaltake Water 3.0 360 from the original 2020 build) no longer moves heat off the CPU. In Windows the i9-10900K sat at its 100 °C limit while drawing only about 13 W, and it was still at 100 °C at the BIOS screen. It slowed itself to stay there: about 1.3 GHz on busy cores, and a median 0.28 GHz average near idle, against a 3.7 GHz base clock and up to 5.3 GHz boost.
- **Why it was hard to see.** Windows' own counters reported **no limit at all**. Its `Processor Frequency` counter disagreed with the real clock, higher in one capture and lower in another. Windows' ACPI thermal zone read a flat 28 °C throughout. Only two independent clock measurements, and then the CPU's own sensors, showed the truth.
- **Fix.** Replace the cooler with one that fits this socket, case and RAM. Check the old paste imprint on the way out, confirm the temperatures and clocks, then update the BIOS. Details in [The fix](#the-fix).
- **Time taken.** One morning: the survey started at 09:58, and the cause was confirmed in the BIOS early in the afternoon.

## The PC

An iBUYPOWER build from about late 2020:
- Intel Core i9-10900K on an MSI MEG Z490 ACE;
- 2 × 16 GB G.Skill Ripjaws V DDR4-3200 (42 mm tall);
- RTX 3080;
- Thermaltake Water 3.0 360 ARGB Sync, radiator mounted at the top of an InWin 309 Lite case;
- Windows 11 Pro.

Full list in [BASELINE.md](../../../BASELINE.md#hardware).

## How the cause was found

Each step either measured something new or checked the previous step a different way. Nothing was changed on the PC until the cause was known.

| Step | What was measured | What it showed | What it ruled in or out |
|---|---|---|---|
| 1. Survey (from 09:58) | Five read-only passes: CPU and memory, GPU and display, crashes, storage, software | `% Processor Performance` at 21.6–37.9% of 3.7 GHz over 86 s; a per-CPU re-check read 24.3–36.2% on every one of the 20 logical CPUs | Something holds every core down equally, which fits a package-wide cap |
| 2. Is the counter real? (about 10:15) | Timed single-thread loops | 977 and 1,128 MHz while Windows requested up to 2,900 MHz. This pass also ranked ten candidate issues, from the clock cap and a runaway Dropbox updater to RAM at 2133 | The slowdown is real, not a counter artefact |
| 3. Does Windows know? (10:47–10:57) | `% Performance Limit` and `Performance Limit Flags` over a 10-minute trace (300 samples); Kernel-Processor-Power event 37 in the System log | 100 and 0 in every sample; no event 37 logged (checked up to 10:46) | The cap is **below Windows**: firmware, the CPU itself, or its cooling |
| 4. Measure it precisely (P0b, 11:29–11:40) | 600 samples at 1 s of per-CPU effective clock from `% Processor Performance`; an `imul` timing probe on one thread (597 one-second runs); the clock Windows requested (`CallNtPowerInformation`, every 2 s) | Busy cores at a median **1.3 GHz** by both methods (1,292 and 1,296 MHz), while Windows requested a median **3.1 GHz** | Two independent methods agree. Windows is asking for speed and not getting it |
| 5. Load it (12:27, an 8-second dry run) | `scripts/staged-load.ps1`: 3 s with one busy thread, then 3 s with all 20 | One thread 1.2–1.3 GHz; all 20 threads 664–776 MHz (per-second medians) | The clock falls as load rises. That points to heat, PROCHOT, or a power or current limit |
| 6. Read the CPU's own sensors (12:53–12:56) | HWiNFO64 8.60 as administrator, sensors only, 84 samples at 2 s | **99–101 °C at 11.0–15.4 W (median 13.4 W).** Core and package thermal throttling and "IA: Thermal Event" set in every sample. PROCHOT, every package and core power-limit flag, and critical temperature never set; power limits unlimited | **Heat.** Not a power limit, not PROCHOT, not a BIOS setting |
| 7. Is it software? (after a restart) | BIOS Hardware Monitor, with Windows not running | CPU 100 °C at the BIOS screen ([photo](#evidence-photos)) | Hardware. No Windows driver, service or setting is involved |
| 8. Which part? (early afternoon) | The rest of the board's sensors; the BIOS fan page; a hands-on check; the build sheet | VRM 45–50 °C, chipset 31–34 °C, RAM 31–35 °C, GPU 24–28 °C: only the CPU is hot. The pump (on CPU_FAN1) reads 7,741–8,163 RPM, about twice its 3,600 RPM rating. The pump block vibrates and is firmly mounted. The cooler is about six years old | The cooler is not moving heat off the CPU |

Details a careful reader will want:
- **Which cores throttled.** HWiNFO's "core thermal throttling" is an any-core summary. Per core, cores 1 and 2 throttled in every sample, the rest less often, and cores 5, 8 and 9 never.
- **One flag that looks like a power limit.** The ring (cache) domain's "Max VR Voltage, ICCmax, PL4" reason was set in every sample. The cores' only limit reason was the thermal event.
- **The log is short.** The HWiNFO log covers 2 minutes 46 seconds, not the 10 minutes planned, because the cause was obvious at once.
- **The dry run ran unguarded.** It had no temperature input, so its 95 °C safety cut was not active.

### What the evidence says about the cooler

- **The decisive fact is 100 °C at about 13 W in Windows, and still 100 °C at the BIOS screen.** A working cooler holds that load a few degrees above room temperature. NZXT puts a healthy idle at "around 30 degrees", and calls 70 °C or more at idle a sign that something is wrong. Here, heat is not getting from the CPU into the coolant.
- **The likely causes are no coolant flow or no contact.**
  - No flow means one of three things: air in the pump or lost coolant; a broken or seized impeller; or a cold plate clogged by deposits from coolant that sat still for 10.5 months.
  - The over-speed pump reading fits a pump with little to push. But a tach reading alone cannot tell air from a blockage, and a failing pump can also report a wrong speed.
  - No contact means a cold plate that isn't touching the CPU. A firm mount makes this less likely but doesn't rule it out.
- **The tubes feeling cool proves little.** At 13 W even a healthy cooler warms its coolant only slightly.
- **A trapped bubble is unlikely to be the whole story.** With the radiator at the top, it is the highest point in the loop, so a little air should collect there and not in the pump. Air in the pump would mean a lot of coolant has gone.
- **It cannot be repaired.**
  - The cooler is sealed (no refill port) and discontinued.
  - It is out of warranty: Thermaltake's coverage is non-transferable and three years at most, and iBUYPOWER's 2020 coverage (1 year parts, 3 years labour) has ended.

The paste imprint, seen when the old cooler comes off, settles the contact question:
- Paste spread across the CPU means the plate was touching, so the failure is inside the cooler.
- An untouched patch means it never seated.
- A dry or patchy imprint is normal for a six-year-old cooler and does not change the diagnosis.

### What was ruled out along the way

A survey of a PC that has been off for most of a year finds plenty that looks alarming. These were checked and set aside as the cause of the slowdown:

- **A software or BIOS power limit.** No tuning tool is installed, the power limits read 4095.9 W (unlimited), and no package or core power-limit flag was ever set.
- **PROCHOT from the motherboard.** The PROCHOT flags were never set.
- **The voltage regulators overheating.** VRM at 45–50 °C.
- **Background load.** The runaway Dropbox updater (99% of one thread for 599 of 600 s) and Windows catching up on 10.5 months of updates add heat and slow things down. But they cannot put a working cooler's CPU at 100 °C at 13 W, and the CPU was just as hot at the BIOS screen.
- **Things that looked like faults but weren't:**
  - a "shell crash" that was a logon after a Fast Startup resume;
  - "18 GPU crashes" that were one 2025 report re-submitted at every boot;
  - a "hard hang" on 15 December that described the January session;
  - "NVMe latency" that was the drive waking from power saving;
  - "PCIe Gen1" on the GPU, which is normal at idle;
  - a "2022 BIOS from MSI" on a GitHub mirror, which was a modded third-party image.

  The full list is in [plan 02 § 4](../../../plans/02-this-pc-survey.md#4-refuted-or-downgraded-during-the-survey).

One older problem stays open, separately: a **fatal machine check in January 2026** (WHEA 18, bugcheck 0x124, MCA bank 4, the CPU's power control unit), whose crash dump failed to write. It may also have been heat. Plan 02 ranks it second; the BIOS update and stock settings below are its fix, and a new crash dump setting will catch it if it comes back.

## The fix

### 1. Choose a replacement that fits

Four things decide what fits this PC:
- **Socket.** The board is LGA1200, which uses the same 75 mm hole spacing as LGA115x, so LGA115x hardware fits. Many newer coolers ship only LGA1700/1851 hardware (78 mm), which does not. The cooler's spec page must list LGA1200 or LGA115x. Arctic's Liquid Freezer III, for example, needs a separate kit that is currently out of stock.
- **Case.** The InWin 309 takes a 360 mm radiator at the top (where the current one is) or a slim one at the bottom. It has no front mount and no front intake: air comes in at the bottom and leaves at the top and rear. A tower air cooler can be at most 160 mm tall.
- **RAM.** The G.Skill Ripjaws V modules are 42 mm tall, which rules out air coolers whose front fan hangs over the RAM in a 160 mm case.
- **Brand.** Avoid DeepCool: it has been under US sanctions since June 2024, so US support is doubtful.

| Option | Why | About | Watch out for |
|---|---|---|---|
| **Thermaltake TH360 V3 ARGB Sync** (CL-W466-PL12SW-A): **recommended**, a like-for-like drop-in | A 360 mm AIO for the same top mount, with the same 120 mm × 27 mm radiator footprint as the old one. LGA1200/115x in its socket list. PWM pump (800–2,500 RPM). One 360 mm fan module with a single 4-pin lead. Two 5 V ARGB leads. Matches the case's Thermaltake fans | $99.99 at Thermaltake USA; $99.99 + shipping at Newegg | Fans reach 2,500 RPM: set a fan curve. Thermaltake US lists liquid coolers at 1 year of warranty (some retailers show 2): keep the receipt. Check the manual's parts list for the Intel 115x/1200 hardware |
| **be quiet! Pure Loop 3 LX 360** (BW031US): quieter, refillable | 360 mm AIO, 27 mm radiator, LGA1200/115x listed, PWM pump, 3-year warranty, refill port | About $85–100 at Newegg | Its fans chain on a proprietary connector, with PWM and ARGB adapters in the box. No coolant bottle included |
| **Noctua NH-U12A**: air, no pump to fail | 158 mm tall and does not overhang the RAM. LGA1200 listed. Noctua rates it "best turbo/overclocking headroom" for the 10900K and compatible with this board. 6-year warranty | $123+ (Newegg marketplace sellers; Noctua also sells through its Amazon store) | Only 2 mm under the 160 mm limit, so measure from the CPU to the side glass first. The NH-D12L (145 mm, also clear of the RAM, a little weaker) is the roomier choice. Needs the airflow changes below |

Why not the popular Thermalright Peerless Assassin 120 SE (155 mm, about $48)? Its front fan sits over the RAM slots. Clearing 42 mm modules would probably mean raising the fan to about 162 mm, over this case's limit.

**Set Intel's default power limits whichever cooler you choose.** In the BIOS, under OC → Advanced CPU Configuration:
- Long Duration Power Limit: 125 W;
- Long Duration Maintained: 56 s;
- Short Duration Power Limit: 250 W.

The exact labels may differ slightly on this board. Don't use the "CPU Cooler Tuning" presets "Tower Air Cooler" or "Water Cooler": both allow 255 W sustained. "Boxed Cooler" gives Intel's limits.
- **Games:** they stay under 125 W, so they lose essentially nothing.
- **Long all-core renders:** about 16% slower (all-core clock 4.0 GHz instead of 4.9).
- **Why it helps here:** this case feeds its top radiator with air already warmed by the RTX 3080, and its exhaust passes the top-mounted power supply. With a 360 mm AIO you can raise the limits later if temperatures allow.

Prices are as seen on 18 December 2026 and move often.

### 2. Swap the cooler

1. Shut down, switch off the power supply, and unplug the PC. Touch the metal case to discharge static before handling parts.
2. Photograph and unplug the old cooler's leads: the pump on CPU_FAN1, the radiator fans and the ARGB.
3. Take the pump block off first, so the radiator doesn't hang by its tubes over the board and graphics card. Twist the block slightly to break the dried paste before lifting it. **Look at the paste on the CPU and the cold plate before cleaning**, and take a photo (see the paste-imprint guide above).
4. Look for coolant residue or corrosion around the socket, the top PCIe slot and the graphics card, and clean and dry any you find. Don't open or drain the old cooler; dispose of it under local rules.
5. Remove the old backplate from behind the motherboard tray. Clean the old paste off the CPU with isopropyl alcohol (90% or stronger) and a lint-free cloth, and let it dry completely.
6. Fit the new cooler's Intel 115x/1200 backplate and standoffs as its manual says.
   - Remove any protective film from the cold plate.
   - If paste is pre-applied, don't add more. Otherwise use a pea-sized dot.
   - Tighten the screws evenly, in a cross pattern.
7. **AIO wiring.** Mount the radiator at the top, as before, with the tubes running down to the CPU.
   - **Pump:** PUMP_FAN1.
   - **Fans:** the TH360 V3's single fan lead goes to CPU_FAN1, so no splitter is needed. Something must be on CPU_FAN1, or the BIOS reports a CPU fan error.
   - **Cables:** route them so the radiator and fans can't pinch them, especially the CPU power (EPS) cables near the top-mounted power supply.
8. **Air-cooler wiring and airflow.** Mount the tower with its fans blowing towards the rear and plug it into CPU_FAN1.
   - Make sure the bottom fans blow **in**: they are the case's only intake.
   - Fit the old radiator's three fans at the top as exhaust, plus one at the rear if that position is empty.
   - Put the moved fans on SYS_FAN headers.
9. **Lighting.** Plug ARGB leads into a **3-pin 5 V JRAINBOW** header (JRAINBOW1 or JRAINBOW2, up to 75 LEDs each). The existing case fans and LED strips may already use them, so chain or split as needed. Don't use JCORSAIR1, which is for Corsair devices. **Never plug ARGB into the 4-pin 12 V JRGB header:** that destroys the LEDs.

### 3. Check it at the BIOS screen

Power on and press Del, then open Hardware Monitor.
- Look for leaks around the pump block.
- The CPU should settle well below 50 °C and stay steady, nowhere near 100 °C. The BIOS keeps the CPU at full voltage, so it reads warmer than Windows at idle.
- PUMP_FAN1 should show the pump's speed and CPU_FAN1 the fans'. Set PUMP_FAN1 to a fixed 100%: the TH360 V3's pump then reads about 2,500 RPM.
- Set the power limits (step 1).

If the CPU climbs towards 100 °C, power off at once and recheck the mount, the standoffs and the pump cable.

### 4. Check it in Windows

Repeat the measurements from this case study and compare them with [the baseline](../../../BASELINE.md#what-was-measured):
- run HWiNFO64 as administrator, sensors only, with CSV logging started;
- run `scripts/capture-counters.ps1 -NoProbe` and `scripts/staged-load.ps1` together for 10 minutes (idle, one thread, all threads, cool-down, with a 95 °C safety cut). The commands are in [BASELINE.md](../../../BASELINE.md#after-the-fix-measure-again).

The safety cut reads the HWiNFO CSV, so check that the load log's `package_c` column is filling in, and keep HWiNFO in view during the all-thread stage.

| Reading | Before (18 December) | Healthy target |
|---|---|---|
| CPU package temperature at idle | 99–101 °C at about 13 W | About 3–10 °C above room temperature (roughly 25–35 °C) |
| Thermal-throttling flags at light load | Set in every sample | Never set |
| Clock on one or two busy cores | About 1.3 GHz | 5.1–5.3 GHz (5.3 GHz only below 70 °C); 4.5–4.9 GHz means something still limits it |
| All-core clock under load | 0.66–0.78 GHz per thread (dry run) | About 4.8–4.9 GHz with unlimited power; with Intel's limits, falling to about 4.0 GHz after 56 s |
| Average clock near idle | 0.23–0.50 GHz (median 0.28 GHz) | Low at idle, rising straight away under load |
| Temperature during the all-thread stage | Not tested (already at the limit) | No throttling flags, no safety cut, and roughly the 80s or lower. 90 °C or more on a new 360 mm AIO points to the mount or the pump |

### 5. Then the rest, in order

1. **Update the BIOS** from 1.10 (May 2020) to **7C71v1G1** (16 April 2026). It is downloaded and checked against MSI's published SHA-256.
   - Copy `E7C71IMS.1G1` to a FAT32 USB stick, use M-Flash in the BIOS, and don't switch off during the flash.
   - If a flash is interrupted, the board's Flash BIOS Button recovers it: rename the file to `MSI.ROM` and use the rear Flash BIOS port, as the manual describes.
   - Then load optimised defaults. **Defaults reset the fan curves and power limits, so set PUMP_FAN1 to 100% and the power limits again.**
   - Recent versions may switch Secure Boot on by default, which is fine: the PC boots in UEFI mode. Afterwards, check in Windows that the pending Secure Boot certificate update (TPM-WMI event 1801) has applied.
   - Keep XMP off for now. If an "MSI Driver Utility Installer" pops up in Windows, decline it, so the software trimming below isn't undone.
2. **Housekeeping:**
   - turn off Fast Startup;
   - update or remove Dropbox;
   - close TT RGB Plus and Thermaltake Tool when you don't need them, and trim Razer's modules;
   - let Windows Update finish, restart once, then run Optimize Drives on C:.
   - The USB 3.0 card splits the graphics card's lanes (x8 instead of x16). The obvious fix, moving it to a chipset slot, may not be possible: the sound card and the network card already use those, and the slot under the graphics card is probably covered. The simplest options are removing the Intel network card (the board has its own 2.5 GbE port) and moving the USB card into its slot, or removing the USB card and using the board's own USB ports. A card in PCI_E5 drops M2_3 to x2.
3. **Once it has been stable for a while:**
   - turn on XMP, then run a memory test;
   - turn on Resizable BAR, which needs a graphics card VBIOS update from MSI, CSM off and Above 4G Decoding on;
   - set crash dumps to "Automatic memory dump".

## What Vigil does with a case like this

Vigil is being built to run these steps by itself and keep the evidence. On this PC:

- **Phase 1 (no driver).** About a minute after a core got busy, the service would have raised **R01, "Clock capped below the OS", as critical**: a busy core at under half its nominal clock while Windows reports no limit. That is steps 2–4 above. The same **Pulse** would also hold:
  - the January machine check (R02, pinned as critical);
  - the Dropbox updater (R08);
  - the update catch-up (R12);
  - the RGB pollers (R13);
  - RAM at 2133 (R14);
  - the GPU at x8 (R15);
  - the Fast Startup failures (R03).
- **Phase 2 (opt-in deep sensors).** With the sensor driver, the HWiNFO64 step above becomes automatic:
  - **R18a** flags the package near its 100 °C limit at modest load;
  - **R18b** names the throttle reason: thermal;
  - **R18c** watches the pump speed.
- **New from this case.** R18c as planned flags a pump at 0 RPM or falling, but here the pump read about **twice its rated speed**, which is as suspicious as zero. Plan 01 now adds **R18g, heat per watt**: a CPU at 90 °C or more while drawing 30 W or less means the cooler is not moving heat, whatever the pump reads.

### Lessons for the app

1. **Windows' limit counters can say "no limit" while the CPU throttles for heat.** Vigil never treats them as proof of health.
2. **The ACPI thermal zone is not the CPU temperature.** It read a constant 301 K (28 °C) for the whole 10-minute trace while the CPU sat at 100 °C. Vigil never shows it as CPU temperature.
3. **`Processor Frequency` is not the real clock.** In the P0b capture it read a median 1.8 GHz while the effective clock was 1.3 GHz; in the 10:47 trace it read 1.2 GHz against 1.6 GHz. Vigil stores it only as a "reported" value.
4. **Timing probes must resist the compiler.** A probe in the 10:47 capture (`x = x*3 + 1`) read 2.6–3.5 GHz, because the .NET JIT turned the multiply into a cheaper instruction (LEA). The `imul` chain used in P0b cannot be rewritten that way.
5. **Temperature per watt beats temperature alone.** 100 °C at 250 W is a hard-working CPU; 100 °C at 13 W is a broken cooler.
6. **A sensor reading far above normal is as telling as zero.**
7. **Vigil must learn which header carries the pump.** Here the pump was on the CPU fan header, and the PUMP 1 header read 0. The header's role has to come from the owner or a hardware table, not from its name.
8. **Check from the BIOS to split hardware from software.**
9. **Scrub before sharing.** The evidence went into git only after a scrub and a separate review, which found more than 30 further identifiers. One, a time-based GUID, embedded the PC's MAC address.

## Evidence photos

The owner's photos of the BIOS Hardware Monitor, taken after a restart with Windows not running (metadata removed):

![BIOS Hardware Monitor: CPU Core 100 °C, CPU Socket 70 °C, MOS 45 °C, PCH 33 °C](bios-hardware-monitor.jpg)

![BIOS fan control: CPU 1 header 7,792 RPM, PUMP 1 0 RPM, System 5 1,062 RPM, CPU Core 100 °C](bios-fan-control.jpg)

## Sources

- The evidence: [fixtures/2026-12-18/](../../../fixtures/2026-12-18/README.md). The P0b capture is in `prefix/`, the HWiNFO64 log in `prefix/hwinfo-run/`, the load dry run in `prefix/load-dryrun/` and the 10-minute trace in `pdh-trace-10min.csv`.
- Thermaltake Water 3.0 360 ARGB Sync (pump 3,600 RPM, discontinued, no coolant to top up): https://thermaltakeusa.com/products/water-3-0-360-argb-sync-cl-w234-pl12sw-a
- Thermaltake US warranty policy: https://thermaltakeusa.com/pages/store-policy
- iBUYPOWER warranty: https://www.ibuypower.com/support/warranty
- Intel Core i9-10900K specifications (TJUNCTION 100 °C, turbo clocks, TVB): https://www.intel.com/content/www/us/en/products/sku/199332/intel-core-i910900k-processor-20m-cache-up-to-5-30-ghz/specifications.html
- Intel on overheating and protection: https://www.intel.com/content/www/us/en/support/articles/000005597/processors.html
- NZXT, "Is my AIO cooler failing?" (idle temperatures, the paste-imprint check): https://nzxt.com/blogs/news/is-my-aio-cooler-failing
- NZXT AIO radiator mounting guide (top mount, pump height): https://nzxt.com/blogs/news/aio-radiator-mounting-guide
- An owner of the same cooler on an MSI board, pump at about 1,820 RPM: https://www.techpowerup.com/forums/threads/is-pump-motor-rpm-same-as-pump-fan-rpm.284757/
- InWin 309 reviews (radiator positions, no front intake, 160 mm cooler height, top PSU): https://www.techpowerup.com/review/inwin-309-atx-case/ and https://www.tweaktown.com/reviews/9437/inwin-309-mid-tower-chassis/index.html
- G.Skill memory heights (Ripjaws V 42 mm): https://www.gskill.com/faq/1502180912/DRAM-Memory
- CPU cooler hole spacing (LGA115x/1200 75 mm, LGA1700/1851 78 mm): https://www.watercoolinguk.co.uk/mounting-hole-spacing-cpu-coolers-water-blocks/
- MSI MEG Z490 ACE specifications and manual: https://www.msi.com/Motherboard/MEG-Z490-ACE/Specification
- MSI's CPU Cooler Tuning presets on Z490 boards: https://www.tomshardware.com/news/msis-comet-lake-supported-motherboards-change-cpu-power-limit-based-on-cpu-cooler-type
- Thermaltake TH360 V3 ARGB Sync: https://thermaltakeusa.com/products/th360-v3-argb-sync-aio-liquid-cooler-cl-w466-pl12sw-a
- be quiet! Pure Loop 3 LX 360mm: https://www.bequiet.com/en-us/products/pure-loop-3-lx-360mm-1
- Noctua NH-U12A and its 10900K and board compatibility: https://www.noctua.at/en/products/nh-u12a/specifications, https://www.noctua.at/en/compatibility/by-components/cpus/intel-core-i9-10900k and https://www.noctua.at/en/compatibility/by-components/motherboards/msi-meg-z490-ace
- Thermalright Peerless Assassin 120 SE: https://www.thermalright.com/product/peerless-assassin-120-se/
- Arctic's separate LGA1200/115x kit: https://arctic.de/us/1200-115x-mounting-kit/MPSAS01117A
- DeepCool sanctions: https://www.tomshardware.com/pc-components/cooling/us-sanctions-pc-cooling-and-power-supply-maker-deepcool-for-selling-products-to-russia-fueling-its-war-efforts-in-ukraine
- i9-10900K under Intel's default limits (games unaffected, renders slower): https://www.computerbase.de/2020-05/intel-core-i9-10900k-i5-10600k-test/2/
