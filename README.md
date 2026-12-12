# WSPRadar Custom Firmware for ZachTek WSPR Transmitters

**Collision-free dual-transmitter A/B antenna benchmarking, GPS-locked 4-, 10-, and 20-minute time slots (plus continuous 2-minute), true-random subband hopping, and 60-second browser flashing for ZachTek WSPR-TX Desktop (`01012`, ESP8285 HW v2).**

**[Open Zero-Bricking Browser Flasher →](https://www.wspradar.org/en/tools/zachtek/#firmware)** · **[Open Browser Configurator →](https://www.wspradar.org/en/tools/zachtek/)** · **[Download Latest `.bin` Release (`v2.19-wspradar.4`) →](https://github.com/markusthemaker/WSPRadar-ZachTek-Firmware/releases/latest)**

> [!TIP]
> **No Arduino IDE, compiler, or Windows `.exe` needed.** Plug your transmitter into USB and open **[wspradar.org/en/tools/zachtek](https://www.wspradar.org/en/tools/zachtek/)** in desktop Chrome, Edge, Brave, or Opera. The browser flasher verifies your hardware model, saves a **mandatory full 1 MB flash backup** to your computer first, writes **sketch-only** firmware (`0x00000`), and **never touches Factory EEPROM at `0xFB000`** (your unit's individual 26 MHz TCXO calibration `{FRF}` and LPF bank table `{FLP}` stay intact).

- **Custom firmware hardware support:** Currently built and bench-verified for **ZachTek WSPR-TX Desktop (`01012`, HW v2 ESP8285)**.
- **Browser Configurator & CW Signal Generator support:** Works with **all** ZachTek HW v1 (`1.15`) and HW v2 (`2:19` & `v2.19-wspradar.4`) transmitters over Web Serial—even on stock firmware.

---

## Why Upgrade? (Stock ZachTek `2:19` vs. WSPRadar `v2.19-wspradar.4`)

| Capability | Stock ZachTek `2:19` | WSPRadar `v2.19-wspradar.4` |
| :--- | :--- | :--- |
| **Dual-TX A/B Antenna Testing** | Both units hop across the same 200 Hz band and can collide on top of each other | **Zero self-collisions:** Splits subband into Lower (`+20..+80 Hz`) & Upper (`+120..+180 Hz`) lanes (`≥ 40 Hz` guard) with GPS-locked **`A-B-B-A`** lane swapping for exact 50/50 passband symmetry |
| **Transmit Schedules** | `2 min` continuous, `10 min`, or `20 min` only | Adds **GPS-locked `4 min` UTC slots** (`:00, :04, …` and `:02, :06, …` — 50% duty cycle, 15 cycles/hr) **on top of** `2 min` continuous, `10 min`, and `20 min`, with automatic pause-drift protection |
| **Random Frequency Hopping** | Calls `random(RandomSeed())` instead of `randomSeed()`, leaving PRNG unseeded (deterministic repeats) and allowing ~`3.4 Hz` upper-edge tone spillover | **True hardware RNG** (`RANDOM_REG32` + Murmur3 mixer, Wi-Fi stays asleep) and clean band-edge protection (`+10..+185 Hz` on single-TX `StockSafe`) |
| **2-Minute GPS Start Reliability** | Occasional skipped `:00` slots due to 300 ms status blink right before top of minute | **Hardened pre-`:00` GPS poll** + `:00`/`:01` start window with anti-double-fire latch and resilient stationary GPS lock |
| **Flashing & Configuration** | Legacy Windows `.exe` (no ESP8285 flashing, no 4-min slot support, and inconsistent serial flushing that often required toggling fields back and forth to verify settings landed) or full Arduino IDE setup | **Zero-install browser configurator & flasher:** systematically reads, writes, commits, and **read-back verifies every parameter** in one pass, plus 1 MB flash backup/restore and 1-click `StockSafe` revert |

---

## Flash & Configure in 3 Steps (60 Seconds in Browser)

```mermaid
flowchart LR
    A["1. Connect USB & Save 1 MB Backup"] --> B["2. Flash Profile 1, Profile 2, or StockSafe"]
    B --> C["3. Set Callsign & Schedule in Configurator"]
```

1. **Connect & Back Up:** Close ZachTek's Windows app (so the COM port is free), open **[wspradar.org/en/tools/zachtek/#firmware](https://www.wspradar.org/en/tools/zachtek/#firmware)** in Chrome/Edge/Brave/Opera, click **Connect USB Serial**, and download your **1 MB full-flash backup**.
2. **Pick & Flash Your Profile:** Select one of the three verified `01012` profiles below and click **Flash** (takes ~25 seconds; Factory EEPROM calibration at `0xFB000` is never modified, and you can restore your 1 MB backup or flash `StockSafe` anytime):

| Profile to Choose | Binary Asset (`01012` Desktop) | Subband Hopping Window | When to Use It |
| :--- | :--- | :---: | :--- |
| **Profile 1 (Unit A)** | `zachtek_01012_profile1_v2.19-wspradar.4.bin` | `+20..+80 Hz` ↔ `+120..+180 Hz` | **Transmitter A** (Reference antenna) in a 2-unit simultaneous A/B benchmark |
| **Profile 2 (Unit B)** | `zachtek_01012_profile2_v2.19-wspradar.4.bin` | `+120..+180 Hz` ↔ `+20..+80 Hz` | **Transmitter B** (Antenna under test) in a 2-unit simultaneous A/B benchmark |
| **StockSafe (Profile 0)** | `zachtek_01012_stocksafe_v2.19-wspradar.4.bin` | Full single lane `+10..+185 Hz` | **Single-transmitter operation** (or reverting from A/B testing) while keeping true RNG, band-edge protection, GPS timing fixes, and **4-minute slots** |

3. **Configure & Operate:** Switch to the **WSPR Beacon** tab, choose your callsign, band, and schedule (`2 min`, **`4 min`**, `10 min`, or `20 min`), and click **Save to Device (EEPROM)**.

> [!IMPORTANT]
> **Configuring 4-minute slots requires the WSPRadar Browser Configurator** (or raw Serial API `[OTS] S 18` / `19`). ZachTek's legacy Windows `WSPR_TX_Config.exe` only knows stock slot codes `0–17` and will overwrite a 4-minute schedule if you click Save in the Windows app.

---

## Where to Find Everything in This Repository

This repository is a GPL-3.0 fork of Harry Zachrisson's (SM7PNV) upstream [`HarrydeBug/WSPR-transmitters`](https://github.com/HarrydeBug/WSPR-transmitters). Upstream's complete unmodified baseline is preserved on the `master` branch so every WSPRadar C++ change is directly auditable via:

```powershell
git diff master..wspradar-zachtek-firmware -- "Standard Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino"
```

| Looking For… | Where It Lives |
| :--- | :--- |
| **Ready-to-flash `.bin` firmware files** | **[GitHub Releases (`v2.19-wspradar.4`)](https://github.com/markusthemaker/WSPRadar-ZachTek-Firmware/releases/latest)** *(or auto-loaded directly in the [Browser Flasher](https://www.wspradar.org/en/tools/zachtek/#firmware))* |
| **WSPRadar custom firmware C++ source** | [`Standard Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino`](Standard%20Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino) |
| **Reproducible build & binary verifier** | [`scripts/build_01012.ps1`](scripts/build_01012.ps1) |
| **Hardware schematics & Serial API PDFs** | [`Documentation/`](Documentation/) |
| **Upstream ZachTek legacy tools & archives** | Preserved untouched on the `master` branch and upstream at [`HarrydeBug/WSPR-transmitters`](https://github.com/HarrydeBug/WSPR-transmitters) / [www.zachtek.com](https://www.zachtek.com) |

---

## Technical Deep Dive: How This Fork Differs from Upstream `2:19`

All firmware modifications live in [`Standard Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino`](Standard%20Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino).

### 1. GPS-Alternating Split-Subband Hopping & 4-Minute Time Slots

- **Disjoint lanes with `≥ 40 Hz` forced guard band:** Profiles 1 and 2 divide the 200 Hz WSPR subband into two 61 Hz lanes (`+20..+80 Hz` and `+120..+180 Hz`), guaranteeing `40–160 Hz` separation on every simultaneous cycle, skipping the crowded `+100 Hz` default pileup, and avoiding both extreme band edges (`0..+19 Hz` and `+181..+200 Hz`, eliminating upstream's ~`3.4 Hz` upper-edge tone spillover when tone 0 lands near `+199 Hz`).
- **Stateless GPS-UTC randomized `A-B-B-A` lane alternation (`v2.19-wspradar.2+`):** Both units compute a continuous UTC epoch minute (no daily/hourly wrap, ±29 s pre-start jitter snapping) and evaluate a stateless randomized `A-B-B-A` swap bit (`wspradar_lane_swap`) adapted to the active ZachTek time-slot cadence:
  - **2-minute continuous (`OTS = 16`), 4-minute (`OTS = 18` / `19`), 10-minute (`OTS = 0–4`), and 20-minute (`OTS = 5–14`) schedules** all achieve exact 50/50 subband symmetry without phase-locking or stalling across schedules.
  - **Per-frame evaluation for 6-character Type 2 + Type 3 (`OLP = 6`):** The lane and frequency picker runs right before **each** 2-minute frame (Frame 1 Type 2 at `T` and Frame 2 Type 3 at `T+2 min`), so Frame 1 and Frame 2 automatically take opposite lanes on 2-min, 4-min, 10-min, and 20-min schedules while Profile 1 (`swap ? Upper : Lower`) and Profile 2 (`swap ? Lower : Upper`) stay 100% orthogonal.
- **GPS-locked 4-minute time slots (`v2.19-wspradar.4`, All Profiles):** Adds both mathematically possible 4-minute even-UTC schedules—**`OTS = 18`** (`:00, :04, :08, …, :56`) and **`OTS = 19`** (`:02, :06, :10, …, :58`)—across all three profiles (`15` slots/hour, `50%` duty cycle with `OLP = 4`, continuous `100%` Type 2 + Type 3 with `OLP = 6`), with matching `cadence = 4` `A-B-B-A` lane alternation and an automatic post-TX `TXPause` bypass so stale EEPROM pauses (such as ZachTek's `480 s` default) cannot skip 4-minute slots. For simultaneous dual-TX benchmarks, use the **same** starting slot (`OTS 18` on both units, or `OTS 19` on both units).
- **4-minute UTC slot alignment for continuous Type 2 + Type 3 (`OTS = 16`):** When running continuous 4-minute Type 2 + Type 3 under `No Schedule` (`TimeSlotCode = 16`, `LocationPrecision = 6`, and `TXPause = 0`), Profiles 1 and 2 wait for `(minute % 4) == 0` (`:00, :04, :08, …`) before starting Frame 1 so two independently booted transmitters synchronize within ≤ 2 minutes and always transmit Type 2 together and Type 3 together.

### 2. GPS / 2-Minute-Cycle Timing Hardening (`v2.19-wspradar.3+`, All Profiles)

Fixes intermittent skipped 2-minute slots observed on continuous cycles (`OTS = 16`, `TXPause = 0`) without touching `SendWSPRMessage()` RF/tone timing:
- **Zero blind delay before `:00`:** Moves `LEDBlink(2)` + `smartdelay(100)` (`300 ms` total) inside `GPSS < 57`, keeping the ESP8285 watchdog fed via `yield()` during seconds `57–59` so `:00` is never swallowed by a blind `gps.read()`.
- **`:00` / `:01` start window with per-minute latch:** Triggers on `GPSS == 0` or `GPSS == 1` (recovering from 1-second NMEA hiccups while staying within WSPR's nominal `:01` start) and latches `lastTxMinute` so a serial interrupt at `:00` cannot double-fire at `:01`.
- **Resilient Desktop / Manual location gating:** Requires valid UTC time and date (`fix.valid.time && fix.valid.date`) while allowing stationary Desktop (`01012`) or `Manual` locator units to transmit across brief 3D-location dips once an initial GPS locator is locked (keeping live-location gating intact for Altitude-to-Power and Tracker modes).
- **Faster post-TX NMEA resync on Desktop `01012`:** Reduces post-TX flush `smartdelay` from `3,000 ms` to `1,000 ms` on model `1012` (where GPS never sleeps), leaving `~7–7.5 s` before the next `:00` mark.

### 3. Fixed PRNG Seeding & True-Random Hardware Entropy Mixing

- Upstream `WSPR-TX2.19.ino` calls `random(RandomSeed());` (which computes and discards a random number instead of calling `randomSeed(...)`), leaving the PRNG unseeded on every boot—causing deterministic hopping sequences (documented in WSPRadar `EXP-001`).
- This fork replaces `random(RandomSeed())` and both `random(-100, 100)` calls with an inline **Murmur3-finalized (`fmix32`) 32-bit entropy mixer** inside `ApplySplitSubbandOffset()` combining ESP8285 hardware RNG (`RANDOM_REG32`), unique chip ID (`ESP.getChipId()`), CPU cycle count (`ESP.getCycleCount()`), a golden-ratio step counter (`seq += 0x9E3779B9UL`), and live GPS coordinates/minute. Wi-Fi remains untouched and asleep.

### 4. Read-Only `[WSP] G` / `[WSM] G` Serial API Queries & `{MIN}` Telemetry

To let the WSPRadar browser configurator detect the running firmware profile, lane bounds, and exact custom version even on mid-run serial connects (after boot messages have already passed), this fork adds two strictly read-only Serial API commands on the unused `W` command namespace:

| Command | Firmware Variant | Exact Reply |
| :--- | :--- | :--- |
| `[WSP] G` | Profile 1 (`zachtek_01012_profile1_v2.19-wspradar.4.bin`) | `{WSP} 1 20 80 120 180` |
| `[WSP] G` | Profile 2 (`zachtek_01012_profile2_v2.19-wspradar.4.bin`) | `{WSP} 2 20 80 120 180` |
| `[WSP] G` | StockSafe (`zachtek_01012_stocksafe_v2.19-wspradar.4.bin`) | `{WSP} 0 10 185 10 185` |
| `[WSM] G` | Any `v2.19-wspradar.4+` profile | `{WSM} WSPRADAR_META:FPN=01012;PROF=<0\|1\|2>;VER=2.19-wspradar.4` |
| `[WSP] G` / `[WSM] G` | Unmodified upstream `2:19` | *(no reply — unrecognized command)* |

Both perform no writes and have zero effect on RF output, GPS state, or EEPROM. The firmware also logs `{MIN} GPS-Alt Split-Subband Profile <0|1|2>` and `{MIN} WSPRADAR_META:FPN=01012;PROF=<0|1|2>;VER=2.19-wspradar.4` at boot, plus `{MIN} Subband hop: +<subHz> Hz` before each 2-minute WSPR frame.

### 5. Embedded Binary FPN Lock (`WSPRADAR_META`) & Model Overrides (`Product_Model = 1012`)

- Defaults `PRODUCT_MODEL` to `1012` (**WSPR-TX Desktop**; upstream defaults to `1048`) and wraps `PRODUCT_MODEL` and `WSPR_SPLIT_PROFILE` in `#ifndef` guards for reproducible single-source builds.
- Embeds **one contiguous `PROGMEM` ASCII marker** (`WSPRADAR_META:FPN=01012;PROF=<0|1|2>;VER=2.19-wspradar.4`) in every `.bin` so the browser flasher verifies the compiled hardware model directly from binary bytes—even on local file uploads—and hard-blocks FPN mismatches.

### 6. Recommended Settings for Synchronized Dual-TX Benchmarks (`v2.19-wspradar.4`)

- Enable **one band at a time** (stateless GPS-locked multiband synchronization is planned for a future release).
- Set **`Pause = 0 s`** (`[OTP] S 00000`) with a matching schedule across both units: **`No Schedule`** (`OTS 16`, 2-min continuous or 4-min continuous Type 2 + Type 3), a **4-minute schedule** (`OTS 18` for `:00, :04, …` or `OTS 19` for `:02, :06, …`), a **10-minute schedule** (`OTS 00–04`), or a **20-minute schedule** (`OTS 05–14`).
- Match `LocationPrecision` across both transmitters (`4` for Type 1 or pre-registered Type 2 without grid; `6` for 4-minute Type 2 + Type 3 QTH registration).

---

## Reproducible ESP8285 Build Instructions (Developers Only)

> [!NOTE]
> Ordinary users do not need to compile from source—use the **[WSPRadar Browser Configurator & Flasher](https://www.wspradar.org/en/tools/zachtek/#firmware)** or grab pre-built binaries from **[GitHub Releases](https://github.com/markusthemaker/WSPRadar-ZachTek-Firmware/releases/latest)**. The steps below are for developers and GPL-3.0 auditors reproducing the official `01012` binaries.

### Toolchain & Dependencies

| Component | Exact Version / Setting |
| :--- | :--- |
| **Board Manager URL** | `https://arduino.esp8266.com/stable/package_esp8266com_index.json` |
| **Board Core** | `esp8266:esp8266@3.1.2` (`xtensa-lx106-elf-gcc@3.1.0-gcc10.3-e5f9fec`) |
| **Board / FQBN** | `esp8266:esp8266:esp8285:eesz=1M64,xtal=80,CrystalFreq=26,ResetMethod=nodemcu,baud=57600,wipe=none` |
| **Target MCU / Flash** | Generic ESP8285 Module, **1 MB** embedded flash (`DOUT` mode), **80 MHz** CPU, **26 MHz** crystal |
| **Flash Partitioning (`eesz=1M64`)** | Sketch `@ 0x00000` (max `0xE9FF0`), FS `64 KB` `@ 0xEB000`, **EEPROM `4 KB` `@ 0xFB000`** (`_EEPROM_start = 0x402FB000`) |
| **Erase Flash Setting** | `wipe=none` (**Only Sketch** — never erase Factory EEPROM at `0xFB000`) |
| **Library** | `NeoGPS@4.2.9` by SlashDevin (`NMEAGPS_PARSE_GSV`, `NMEAGPS_PARSE_SATELLITE_INFO`, `NMEAGPS_PARSE_SATELLITES`) |

### One-Time Setup & Build (`arduino-cli`)

```powershell
arduino-cli core update-index --additional-urls https://arduino.esp8266.com/stable/package_esp8266com_index.json
arduino-cli core install esp8266:esp8266@3.1.2 --additional-urls https://arduino.esp8266.com/stable/package_esp8266com_index.json
arduino-cli lib install NeoGPS@4.2.9

# Build and verify all three 01012 binaries under build/01012/
.\scripts\build_01012.ps1
```

*(If building in the **Arduino IDE** instead of `arduino-cli`, uncomment `#define NMEAGPS_PARSE_GSV`, `#define NMEAGPS_PARSE_SATELLITES`, and `#define NMEAGPS_PARSE_SATELLITE_INFO` in `Documents/Arduino/libraries/NeoGPS/src/NMEAGPS_cfg.h`, select **Generic ESP8285 Module**, **Flash Size: `1MB (FS:64KB OTA:~470KB)`**, **Erase Flash: `Only Sketch`**, and set `WSPR_SPLIT_PROFILE` to `1`, `2`, or `0`. Manual `esptool` / `arduino-cli` users: always flash with `wipe=none` / sketch-only at `0x00000`, and back up `{FRF}` and `{FLP}` via Serial API first.)*

---

## License, Attribution & Support Etiquette

- **Original Software & Hardware Documentation:** Copyright © **Harry Zachrisson (SM7PNV) / ZachTek** ([`HarrydeBug/WSPR-transmitters`](https://github.com/HarrydeBug/WSPR-transmitters) · [www.zachtek.com](https://www.zachtek.com)).
- **License:** Distributed under the **GNU General Public License v3.0** — see [`LICENSE`](LICENSE) (preserved verbatim). WSPRadar modifications carry dated GPL-3.0 §5(a) notices at the top of [`WSPR-TX2.19.ino`](Standard%20Firmware/Release/Hardware_Version_2_ESP8285/WSPR-TX2.19/WSPR-TX2.19.ino).
- **Support & Feedback:** This is an independent community fork by **WSPRadar** — please direct questions, bug reports, or feature requests for `v2.19-wspradar.*` firmware and the WSPRadar Browser Flasher/Configurator to [GitHub Issues](https://github.com/markusthemaker/WSPRadar-ZachTek-Firmware/issues) or [WSPRadar Community](https://www.wspradar.org/), not to ZachTek's official support inbox.
