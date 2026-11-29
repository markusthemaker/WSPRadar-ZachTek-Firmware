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
| `zachtek_01012_profile1_v2.19-wspradar.1.bin` | `1` | Lower **`+20..+80 Hz`** ↔ Upper **`+120..+180 Hz`** | Unit A (Reference / Antenna A) |
| `zachtek_01012_profile2_v2.19-wspradar.1.bin` | `2` | Upper **`+120..+180 Hz`** ↔ Lower **`+20..+80 Hz`** | Unit B (AUT / Antenna B) |
| `zachtek_01012_stocksafe_v2.19-wspradar.1.bin` | `0` | Single full lane **`+10..+185 Hz`** | **StockSafe 2:19** single-TX full-subband revert |

- **Disjoint lanes with `≥ 40 Hz` forced guard band:** Profiles 1 and 2 divide the 200 Hz WSPR subband into two 61 Hz lanes (`+20..+80 Hz` and `+120..+180 Hz`), guaranteeing `40–160 Hz` separation on every simultaneous cycle, skipping the crowded `+100 Hz` default pileup, and avoiding both extreme band edges (`0..+19 Hz` and `+181..+200 Hz`, eliminating upstream's ~`3.4 Hz` upper-edge tone spillover when tone 0 lands near `+199 Hz`).
- **Automatic UTC 50/50 lane alternation:** Both units compute `totalUTCMin = 60 * GPSH + GPSM` and swap Lower ↔ Upper automatically so neither antenna is systematically biased toward one half of the WSPR passband:
  - **`LocationPrecision = 4` (2-minute slots):** Swaps every 2 minutes (`(totalUTCMin / 2) & 1`). Preserves deliberate **WSPR Type 2 without grid** (`LocationPrecision = 4` with prefix/suffix) on synchronized 2-minute cycles.
  - **`LocationPrecision = 6` (4-minute Type 2 + Type 3 pairs):** Swaps every 4 minutes (`(totalUTCMin / 4) & 1`) and holds one frequency across both messages of the pair.
- **4-minute UTC slot alignment for 6-character pairs:** Under `No Schedule` (`TimeSlotCode = 16`) with `LocationPrecision = 6`, Profiles 1 and 2 lock transmission starts to `:00, :04, :08, …` UTC so two independent transmitters cannot start 2 minutes out of phase.
- **About `zachtek_01012_stocksafe_v2.19-wspradar.1.bin` (`StockSafe 2:19`, Profile 0):** Rather than raw upstream `2:19` (which defaults to model `1048`, leaves the PRNG unseeded, can spill past `+200 Hz`, and lacks `[WSP] G`), `StockSafe` reverts to single-lane full-subband hopping (`+10..+185 Hz`) while retaining the fixed hardware RNG, band-edge protection, model `1012` default, embedded `WSPRADAR_META` FPN lock, and `[WSP] G` telemetry.

### 2. Fixed PRNG Seeding & True-Random Hardware Entropy Mixing

- Upstream `WSPR-TX2.19.ino` calls `random(RandomSeed());` (which computes and discards a random number instead of calling `randomSeed(...)`), leaving the PRNG unseeded on every boot—causing deterministic hopping sequences (documented in WSPRadar `EXP-001`).
- This fork removes `random(RandomSeed())` and both `random(-100, 100)` calls and replaces them with an inline **Murmur3-finalized (`fmix32`) 32-bit entropy mixer** inside `ApplySplitSubbandOffset()` combining:
  - ESP8285 hardware RNG register (`RANDOM_REG32`),
  - unique chip ID (`ESP.getChipId()`),
  - live CPU cycle count (`ESP.getCycleCount()`),
  - golden-ratio step counter (`seq += 0x9E3779B9UL`),
  - live GPS coordinates (`fix.latitudeL()`, `fix.longitudeL()`) and UTC minute (`GPSM << 8`).
- Wi-Fi remains untouched and asleep during operation.

### 3. Read-Only `[WSP] G` Serial API Query & `{MIN}` Telemetry

To let the WSPRadar browser configurator detect the running firmware profile and lane bounds even on mid-run serial connects (after boot messages have already passed), this fork adds a strictly read-only Serial API command on the unused `W` command namespace:

| Command | Firmware Variant | Exact Reply |
| :--- | :--- | :--- |
| `[WSP] G` | Profile 1 (`zachtek_01012_profile1_v2.19-wspradar.1.bin`) | `{WSP} 1 20 80 120 180` |
| `[WSP] G` | Profile 2 (`zachtek_01012_profile2_v2.19-wspradar.1.bin`) | `{WSP} 2 20 80 120 180` |
| `[WSP] G` | StockSafe (`zachtek_01012_stocksafe_v2.19-wspradar.1.bin`) | `{WSP} 0 10 185 10 185` |
| `[WSP] G` | Unmodified upstream `2:19` | *(no reply — unrecognized command)* |

Format: `{WSP} <profile> <lowMinHz> <lowMaxHz> <highMinHz> <highMaxHz>`.  
It performs no writes and has zero effect on RF output, GPS state, or EEPROM.

In addition, the firmware logs:
- At boot: `{MIN} GPS-Alt Split-Subband Profile <0|1|2>` and `{MIN} WSPRADAR_META:FPN=01012;PROF=<0|1|2>;VER=2.19-wspradar.1`
- Before each WSPR transmission: `{MIN} Subband hop: +<subHz> Hz`

### 4. Embedded Binary FPN Lock (`WSPRADAR_META`) & Model Overrides (`Product_Model = 1012`)

- Upstream `WSPR-TX2.19.ino` defaults to `Product_Model = 1048` (WSPR-TX XP Plus).
- This fork defaults to `PRODUCT_MODEL = 1012` (**WSPR-TX Desktop**) and wraps both `PRODUCT_MODEL` and `WSPR_SPLIT_PROFILE` in `#ifndef` guards so all binaries build reproducibly from one source file via compiler flags (while Arduino IDE users can still edit the defaults directly).
- Every compiled binary embeds **one contiguous `PROGMEM` ASCII marker** (`WSPRADAR_META:FPN=01012;PROF=<0|1|2>;VER=2.19-wspradar.1`), allowing the WSPRadar browser flasher to verify the compiled hardware model directly from the `.bin` bytes—even on local file uploads—and hard-block FPN mismatches regardless of filename.

### 5. Recommended Settings for Synchronized Dual-TX Benchmarks (`v2.19-wspradar.1`)

- Enable **one band at a time** (stateless GPS-locked multiband synchronization is planned for a future release).
- Set **`Pause = 0 s`** (`[OTP] S 00000`) and **`No Schedule`** (`[OTS] S 16`)—or a **10-minute schedule** (`OTS 00–04`). *(Note: 20-minute schedules `:00, :20, :40` stay on even UTC 2-minute parity and do not alternate lanes 50/50.)*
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

Run the included verification script (outputs `zachtek_01012_profile1_v2.19-wspradar.1.bin`, `zachtek_01012_profile2_v2.19-wspradar.1.bin`, and `zachtek_01012_stocksafe_v2.19-wspradar.1.bin` under `build/01012/`, verifying header bytes, EEPROM headroom, and the embedded `WSPRADAR_META` marker, and printing SHA-256 digests):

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
- **Safety Invariants:** Every release `.bin` is verified before publishing to begin with the ESP magic byte `0xE9`, use `DOUT` flash mode (`0x03`), remain strictly `≤ 0xFB000` (`1,028,096` bytes; actual builds are ~`300 KB`), and contain exactly one matching `WSPRADAR_META` marker. GitHub Immutable Releases expose native SHA-256 digests for every attached `.bin` asset.
- **Manual `esptool` / `arduino-cli` Users:** Always use `wipe=none` / sketch-only write at `0x00000`, and back up `{FRF}` (TCXO frequency) and `{FLP}` (LPF banks) via the Serial API before flashing.

---

## License & Attribution

- Original software and hardware documentation: **Copyright © Harry Zachrisson (SM7PNV) / ZachTek** ([`HarrydeBug/WSPR-transmitters`](https://github.com/HarrydeBug/WSPR-transmitters)).
- Licensed under the **GNU General Public License v3.0** — see [`LICENSE`](LICENSE) (preserved verbatim).
- WSPRadar modifications carry a dated GPL-3.0 §5(a) notice at the top of `WSPR-TX2.19.ino`.
