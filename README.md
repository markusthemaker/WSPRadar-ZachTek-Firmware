# WSPRadar ZachTek Firmware Fork (ESP8285 HW v2)

> **Just want to flash or configure your ZachTek WSPR transmitter?**  
> **You do not need to install Arduino tools or compile anything.** Open the **[WSPRadar Browser Configurator & Zero-Bricking Flasher](https://www.wspradar.org/en/tools/zachtek/#firmware)** in Chrome or Edge to configure your unit and flash pre-compiled, SHA-256-verified firmware directly over USB. It checks your hardware model, backs up your full 1 MB flash first, writes **sketch-only** images at `0x00000` (`wipe=none`), and **never modifies Factory EEPROM at `0xFB000`** (your unit's individual 26 MHz TCXO calibration `{FRF}` and LPF bank table `{FLP}` stay untouched).

### Who This README Is For

- **Everyday users:** Use the web tool at **[wspradar.org/en/tools/zachtek/#firmware](https://www.wspradar.org/en/tools/zachtek/#firmware)** — no local setup required.
- **Curious operators & researchers:** Read **[How This Fork Differs from Upstream ZachTek 2:19](#how-this-fork-differs-from-upstream-zachtek-219)** below to see the exact split-subband, RNG, and Serial API improvements.
- **Developers & auditors:** See **[Reproducible ESP8285 Build Instructions (Developers Only)](#reproducible-esp8285-build-instructions-developers-only)** further down to compile from source and verify release checksums.

---

### About This Fork

This repository is the **WSPRadar** GPL-3.0 fork of Harry Zachrisson's (SM7PNV) upstream ZachTek WSPR transmitter firmware ([`HarrydeBug/WSPR-transmitters`](https://github.com/HarrydeBug/WSPR-transmitters)).

- **Upstream baseline:** `WSPR-TX2.19.ino` (Hardware Version 2, ESP8285) — kept unmodified on the `master` branch so every fork change is directly auditable via `git diff master..wspradar-zachtek-firmware`.
- **Upstream ZachTek overview:** Arduino firmware, documentation, and PC executable for ZachTek WSPR transmitters ([www.zachtek.com](https://www.zachtek.com)). Firmware version `1:xx` is for Hardware Version 1 (ATmega328P); firmware version `2:xx` is for Hardware Version 2 (ESP8285).

---

## How This Fork Differs from Upstream ZachTek 2:19

All modifications live in [`Standard Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino`](Standard%20Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino).

### 1. GPS-Alternating Split-Subband Hopping (`Profile 1` / `Profile 2` / `StockSafe`)

Designed for **simultaneous dual-TX WSPR antenna benchmarking** with zero self-collisions and exact 50/50 subband symmetry:

| Binary (`01012` Desktop) | Profile | Active Hopping Lanes (offset from subband start) | Intended Role |
| :--- | :---: | :--- | :--- |
| `zachtek_01012_profile1_v2.19-wspradar.4.bin` | `1` | Lower **`+20..+80 Hz`** ↔ Upper **`+120..+180 Hz`** | Unit A (Reference / Antenna A) |
| `zachtek_01012_profile2_v2.19-wspradar.4.bin` | `2` | Upper **`+120..+180 Hz`** ↔ Lower **`+20..+80 Hz`** | Unit B (AUT / Antenna B) |
| `zachtek_01012_stocksafe_v2.19-wspradar.4.bin` | `0` | Single full lane **`+10..+185 Hz`** | **StockSafe 2:19** single-TX full-subband revert |

- **Disjoint lanes with `≥ 40 Hz` forced guard band:** Profiles 1 and 2 divide the 200 Hz WSPR subband into two 61 Hz lanes (`+20..+80 Hz` and `+120..+180 Hz`), guaranteeing `40–160 Hz` separation on every simultaneous cycle, skipping the crowded `+100 Hz` default pileup, and avoiding both extreme band edges (`0..+19 Hz` and `+181..+200 Hz`, eliminating upstream's ~`3.4 Hz` upper-edge tone spillover when tone 0 lands near `+199 Hz`).
- **Stateless GPS-UTC randomized `A-B-B-A` lane alternation (`v2.19-wspradar.2+`):** Both units compute a continuous UTC epoch minute (no daily/hourly wrap, ±29 s pre-start jitter snapping) and evaluate a stateless randomized `A-B-B-A` swap bit (`wspradar_lane_swap`) adapted to the active ZachTek time-slot cadence:
  - **2-minute continuous (`OTS = 16`), 4-minute (`OTS = 18` / `19`), 10-minute (`OTS = 0–4`), and 20-minute (`OTS = 5–14`) schedules** all achieve exact 50/50 subband symmetry without phase-locking or stalling across schedules.
  - **Per-frame evaluation for 6-character Type 2 + Type 3 (`OLP = 6`):** The lane and frequency picker runs right before **each** 2-minute frame (Frame 1 Type 2 at `T` and Frame 2 Type 3 at `T+2 min`), so Frame 1 and Frame 2 automatically take opposite lanes on 2-min, 4-min, 10-min, and 20-min schedules while Profile 1 (`swap ? Upper : Lower`) and Profile 2 (`swap ? Lower : Upper`) stay 100% orthogonal.
- **GPS-locked 4-minute time slots (`v2.19-wspradar.4`, All Profiles):** Adds both mathematically possible 4-minute even-UTC schedules—**`OTS = 18`** (`:00, :04, :08, …, :56`) and **`OTS = 19`** (`:02, :06, :10, …, :58`)—across all three profiles (`15` slots/hour, `50%` duty cycle with `OLP = 4`, continuous `100%` Type 2 + Type 3 with `OLP = 6`), with matching `cadence = 4` `A-B-B-A` lane alternation and an automatic post-TX `TXPause` bypass so stale EEPROM pauses (such as ZachTek's `480 s` default) cannot skip 4-minute slots. For simultaneous dual-TX benchmarks, use the **same** starting slot (`OTS 18` on both units, or `OTS 19` on both units).
- **4-minute UTC slot alignment for continuous Type 2 + Type 3 (`OTS = 16`):** When running continuous 4-minute Type 2 + Type 3 under `No Schedule` (`TimeSlotCode = 16`, `LocationPrecision = 6`, and `TXPause = 0`), Profiles 1 and 2 wait for `(minute % 4) == 0` (`:00, :04, :08, …`) before starting Frame 1 so two independently booted transmitters synchronize within ≤ 2 minutes and always transmit Type 2 together and Type 3 together. Scheduled slots (`OTS = 0–14`), 4-character mode (`OLP = 4`), and `TXPause > 0` behavior are unchanged.
- **About `zachtek_01012_stocksafe_v2.19-wspradar.4.bin` (`StockSafe 2:19`, Profile 0):** Rather than raw upstream `2:19` (which defaults to model `1048`, leaves the PRNG unseeded, can spill past `+200 Hz`, and lacks `[WSP] G` / `[WSM] G` / `OTS 18–19`), `StockSafe` reverts to single-lane full-subband hopping (`+10..+185 Hz`) while retaining the fixed hardware RNG, band-edge protection, GPS/2-minute cycle timing hardening, 4-minute slot support, model `1012` default, embedded `WSPRADAR_META` FPN lock, and `[WSP] G` / `[WSM] G` telemetry.

### 2. GPS / 2-Minute-Cycle Timing Hardening (`v2.19-wspradar.3`, All Profiles)

Fixes intermittent skipped 2-minute slots observed on continuous cycles (`OTS = 16`, `TXPause = 0`) without touching `SendWSPRMessage()` RF/tone timing:
- **Zero blind delay before `:00`:** Moves `LEDBlink(2)` + `smartdelay(100)` (`300 ms` total) inside `GPSS < 57`, keeping the ESP8285 watchdog fed via `yield()` during seconds `57–59` so `:00` is never swallowed by a blind `gps.read()`.
- **`:00` / `:01` start window with per-minute latch:** Triggers on `GPSS == 0` or `GPSS == 1` (recovering from 1-second NMEA hiccups while staying within WSPR's nominal `:01` start) and latches `lastTxMinute` so a serial interrupt at `:00` cannot double-fire at `:01`.
- **Resilient Desktop / Manual location gating:** Requires valid UTC time and date (`fix.valid.time && fix.valid.date`) while allowing stationary Desktop (`01012`) or `Manual` locator units to transmit across brief 3D-location dips once an initial GPS locator is locked (keeping live-location gating intact for Altitude-to-Power and Tracker modes).
- **Faster post-TX NMEA resync on Desktop `01012`:** Reduces post-TX flush `smartdelay` from `3,000 ms` to `1,000 ms` on model `1012` (where GPS never sleeps), leaving `~7–7.5 s` before the next `:00` mark.

### 3. Fixed PRNG Seeding & True-Random Hardware Entropy Mixing

- Upstream `WSPR-TX2.19.ino` calls `random(RandomSeed());` (which computes and discards a random number instead of calling `randomSeed(...)`), leaving the PRNG unseeded on every boot—causing deterministic hopping sequences (documented in WSPRadar `EXP-001`).
- This fork removes `random(RandomSeed())` and both `random(-100, 100)` calls and replaces them with an inline **Murmur3-finalized (`fmix32`) 32-bit entropy mixer** inside `ApplySplitSubbandOffset()` combining:
  - ESP8285 hardware RNG register (`RANDOM_REG32`),
  - unique chip ID (`ESP.getChipId()`),
  - live CPU cycle count (`ESP.getCycleCount()`),
  - golden-ratio step counter (`seq += 0x9E3779B9UL`),
  - live GPS coordinates (`fix.latitudeL()`, `fix.longitudeL()`) and UTC minute (`GPSM << 8`).
- Wi-Fi remains untouched and asleep during operation.

### 4. Read-Only `[WSP] G` / `[WSM] G` Serial API Queries & `{MIN}` Telemetry

To let the WSPRadar browser configurator detect the running firmware profile, lane bounds, and exact custom version even on mid-run serial connects (after boot messages have already passed), this fork adds two strictly read-only Serial API commands on the unused `W` command namespace:

| Command | Firmware Variant | Exact Reply |
| :--- | :--- | :--- |
| `[WSP] G` | Profile 1 (`zachtek_01012_profile1_v2.19-wspradar.4.bin`) | `{WSP} 1 20 80 120 180` |
| `[WSP] G` | Profile 2 (`zachtek_01012_profile2_v2.19-wspradar.4.bin`) | `{WSP} 2 20 80 120 180` |
| `[WSP] G` | StockSafe (`zachtek_01012_stocksafe_v2.19-wspradar.4.bin`) | `{WSP} 0 10 185 10 185` |
| `[WSM] G` | Any `v2.19-wspradar.4+` profile | `{WSM} WSPRADAR_META:FPN=01012;PROF=<0\|1\|2>;VER=2.19-wspradar.4` |
| `[WSP] G` / `[WSM] G` | Unmodified upstream `2:19` | *(no reply — unrecognized command)* |

Format:
- `{WSP} <profile> <lowMinHz> <lowMaxHz> <highMinHz> <highMaxHz>`
- `{WSM} WSPRADAR_META:FPN=<5-digit>;PROF=<0|1|2>;VER=<ver>` (used by the browser configurator to gate `v2.19-wspradar.4+` features such as the 4-minute `OTS 18–19` schedules safely away from upstream `2:19` and older `.1`–`.3` builds)

Both perform no writes and have zero effect on RF output, GPS state, or EEPROM.

In addition, the firmware logs:
- At boot: `{MIN} GPS-Alt Split-Subband Profile <0|1|2>` and `{MIN} WSPRADAR_META:FPN=01012;PROF=<0|1|2>;VER=2.19-wspradar.4`
- Before each 2-minute WSPR frame: `{MIN} Subband hop: +<subHz> Hz`

### 5. Embedded Binary FPN Lock (`WSPRADAR_META`) & Model Overrides (`Product_Model = 1012`)

- Upstream `WSPR-TX2.19.ino` defaults to `Product_Model = 1048` (WSPR-TX XP Plus).
- This fork defaults to `PRODUCT_MODEL = 1012` (**WSPR-TX Desktop**) and wraps both `PRODUCT_MODEL` and `WSPR_SPLIT_PROFILE` in `#ifndef` guards so all binaries build reproducibly from one source file via compiler flags (while Arduino IDE users can still edit the defaults directly).
- Every compiled binary embeds **one contiguous `PROGMEM` ASCII marker** (`WSPRADAR_META:FPN=01012;PROF=<0|1|2>;VER=2.19-wspradar.4`), allowing the WSPRadar browser flasher to verify the compiled hardware model directly from the `.bin` bytes—even on local file uploads—and hard-block FPN mismatches regardless of filename.

### 6. Recommended Settings for Synchronized Dual-TX Benchmarks (`v2.19-wspradar.4`)

- Enable **one band at a time** (stateless GPS-locked multiband synchronization is planned for a future release).
- Set **`Pause = 0 s`** (`[OTP] S 00000`) with matching schedule across both units: **`No Schedule`** (`[OTS] S 16`, 2-min continuous or 4-min continuous Type 2 + Type 3), a **4-minute schedule** (`OTS 18` for `:00, :04, :08, …` or `OTS 19` for `:02, :06, :10, …` — 50% duty cycle with `OLP = 4`, 100% continuous with `OLP = 6`), a **10-minute schedule** (`OTS 00–04`), or a **20-minute schedule** (`OTS 05–14`). All four cadences alternate lanes 50/50 cleanly via the randomized `A-B-B-A` rule.
- Match `LocationPrecision` across both transmitters (`4` for Type 1 or pre-registered Type 2 without grid; `6` for 4-minute Type 2 + Type 3 QTH registration).

---

## Reproducible ESP8285 Build Instructions (Developers Only)

> **Note:** Ordinary users do not need to build firmware from source—use the **[WSPRadar Browser Configurator & Flasher](https://www.wspradar.org/en/tools/zachtek/#firmware)** instead. The steps below are for developers, contributors, and GPL-3.0 auditors reproducing the official `01012` release binaries from source with **Arduino CLI**.

### Toolchain & Dependencies

| Component | Exact Version / Setting |
| :--- | :--- |
| **Board Manager URL** | `https://arduino.esp8266.com/stable/package_esp8266com_index.json` |
| **Board Core** | `esp8266:esp8266@3.1.2` (`xtensa-lx106-elf-gcc@3.1.0-gcc10.3-e5f9fec`) |
| **Board / FQBN** | `esp8266:esp8266:esp8285:eesz=1M64,xtal=80,CrystalFreq=26,ResetMethod=nodemcu,baud=57600,wipe=none` |
| **Target MCU / Flash** | Generic ESP8285 Module, **1 MB** embedded flash (`DOUT` mode), **80 MHz** CPU, **26 MHz** crystal |
| **Flash Partitioning (`eesz=1M64`)** | Sketch `@ 0x00000` (max `0xE9FF0`), FS `64 KB` `@ 0xEB000`, **EEPROM `4 KB` `@ 0xFB000`** (`_EEPROM_start = 0x402FB000`) |
| **Erase Flash Setting** | `wipe=none` (**Only Sketch** — never erase Factory EEPROM at `0xFB000`) |
| **Library** | `NeoGPS@4.2.9` by SlashDevin |
| **Required NeoGPS Defines** | `NMEAGPS_PARSE_GSV`, `NMEAGPS_PARSE_SATELLITE_INFO`, `NMEAGPS_PARSE_SATELLITES` |

### One-Time Setup (`arduino-cli`)

```powershell
arduino-cli core update-index --additional-urls https://arduino.esp8266.com/stable/package_esp8266com_index.json
arduino-cli core install esp8266:esp8266@3.1.2 --additional-urls https://arduino.esp8266.com/stable/package_esp8266com_index.json
arduino-cli lib install NeoGPS@4.2.9
```

*(If building in the **Arduino IDE** instead of `arduino-cli`, uncomment `#define NMEAGPS_PARSE_GSV`, `#define NMEAGPS_PARSE_SATELLITES`, and `#define NMEAGPS_PARSE_SATELLITE_INFO` in `Documents/Arduino/libraries/NeoGPS/src/NMEAGPS_cfg.h`, select **Generic ESP8285 Module**, **Flash Size: `1MB (FS:64KB OTA:~470KB)`**, **Erase Flash: `Only Sketch`**, and set `WSPR_SPLIT_PROFILE` to `1`, `2`, or `0`.)*

### Build All Three `01012` Release Binaries

Run the included verification script (outputs `zachtek_01012_profile1_v2.19-wspradar.4.bin`, `zachtek_01012_profile2_v2.19-wspradar.4.bin`, and `zachtek_01012_stocksafe_v2.19-wspradar.4.bin` under `build/01012/`, verifying header bytes, 1 MB flash header, EEPROM headroom, embedded `WSPRADAR_META` marker, and Profile 1 vs. Profile 2 determinism, and printing SHA-256 digests):

```powershell
.\scripts\build_01012.ps1
```

Or compile an individual profile directly (example for **Profile 1**; change `-DWSPR_SPLIT_PROFILE=1` to `2` or `0` for Profile 2 / StockSafe):

```powershell
arduino-cli compile --clean `
  --fqbn esp8266:esp8266:esp8285:eesz=1M64,xtal=80,CrystalFreq=26,ResetMethod=nodemcu,baud=57600,wipe=none `
  --build-property "compiler.cpp.extra_flags=-DNMEAGPS_PARSE_GSV= -DNMEAGPS_PARSE_SATELLITE_INFO= -DNMEAGPS_PARSE_SATELLITES= -DPRODUCT_MODEL=1012 -DWSPR_SPLIT_PROFILE=1" `
  --output-dir build/01012 `
  "Standard Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19"
```

### Flashing & Factory EEPROM Safety

- **Recommended (Browser Flasher):** Use the WSPRadar configurator & zero-bricking flasher at **[https://www.wspradar.org/en/tools/zachtek/#firmware](https://www.wspradar.org/en/tools/zachtek/#firmware)**, which verifies hardware model/version, backs up the full 1 MB flash first, and writes only the sketch at `0x00000`—leaving Factory EEPROM at `0xFB000` untouched.
- **Safety Invariants:** Every release `.bin` is verified before publishing to begin with the ESP magic byte `0xE9`, use `DOUT` flash mode (`0x03`) with `1 MB` flash-size header nibble (`0x2`), remain strictly `≤ 0xFB000` (`1,028,096` bytes; actual builds are ~`300 KB`), contain exactly one matching `WSPRADAR_META` marker, and pass the Profile 1 vs. Profile 2 determinism check. GitHub Immutable Releases expose native SHA-256 digests for every attached `.bin` asset.
- **Manual `esptool` / `arduino-cli` Users:** Always use `wipe=none` / sketch-only write at `0x00000`, and back up `{FRF}` (TCXO frequency) and `{FLP}` (LPF banks) via the Serial API before flashing.

---

## License & Attribution

- Original software and hardware documentation: **Copyright © Harry Zachrisson (SM7PNV) / ZachTek** ([`HarrydeBug/WSPR-transmitters`](https://github.com/HarrydeBug/WSPR-transmitters)).
- Licensed under the **GNU General Public License v3.0** — see [`LICENSE`](LICENSE) (preserved verbatim).
- WSPRadar modifications carry a dated GPL-3.0 §5(a) notice at the top of `WSPR-TX2.19.ino`.
