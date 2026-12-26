# Carbon TWRP & TWRP Unofficial with Decrypt (`dm1q`)

Dual-variant **TWRP custom recovery** with working **Android 17 / One UI 9 (`S911BXXSAGZL3`)** metadata + FBE decryption for the **Samsung Galaxy S23 Base** (`dm1q` / `SM-S911B`, Snapdragon 8 Gen 2, single-slot / A-only partition layout).

> Repacks a stock TWRP `recovery.img` using `magiskboot` — no full AOSP/TWRP source tree required.

## Variants

| Feature | **TWRP Carbon** (`out/recovery_carbon_dm1q.img`) | **TWRP Unofficial with Decrypt** (`out/recovery_twrp_unofficial_decrypt_dm1q.img`) |
| --- | --- | --- |
| Target | UN1CA Carbon ROM (`dm1q`) | Generic Galaxy S23 (`dm1q`) |
| Branding | `TWRP Carbon` / `By ALRI` / Carbon hexagon emblem | `Team Win Recovery Project` / `Unofficial • Decrypt` / monochrome TeamWin logo |
| Default Theme | Full OLED `#000000` (with live toggle to Stock TeamWin) | Full OLED `#000000` (with live toggle to Stock TeamWin) |
| Decrypt Mode | **Locked by default**; on-demand via PIN / Password / 3×3 Pattern | **Locked by default**; on-demand via PIN / Password / 3×3 Pattern |
| OTA Pre-flash | `carbon_ota_prep` (default `/data/misc/unica_ota/staged/update.zip`) | `twrp_ota_prep <ZIP_PATH>` (generic, requires path arg) |
| OTA Overlay | Localized OLED overlay (`Show/Hide Logs`) | Localized OLED overlay (`Show/Hide Logs`) |
| Theme Switcher | `/system/bin/carbon_theme` (`carbon` ↔ `stock`) | `/system/bin/twrp_theme` (`oled` ↔ `stock`) |

Both variants share the exact same **native decryption stack** (`de_keyinstall`, `weaver_hidl_read`, `apexservice_stub`, `libicu_stub.so`) and **safety invariants**.

## Screenshots (TWRP+ v2 on `dm1q`)

| Home — Full OLED | Locked by Default (`/sdcard`) | Advanced Menu |
| :---: | :---: | :---: |
| <img src="docs/screenshots/01_home_oled.png" width="240" alt="Home Full OLED"> | <img src="docs/screenshots/02_install_locked_oled.png" width="240" alt="Install Zip Locked"> | <img src="docs/screenshots/03_advanced_oled.png" width="240" alt="Advanced Menu"> |

| Decrypt (PIN / Password / Pattern) | Decrypted `/sdcard` | Stock TeamWin Theme |
| :---: | :---: | :---: |
| <img src="docs/screenshots/04_decrypt_pin_oled.png" width="240" alt="Decrypt PIN/Password"> | <img src="docs/screenshots/05_install_decrypted_oled.png" width="240" alt="Decrypted /sdcard"> | <img src="docs/screenshots/06_home_stock.png" width="240" alt="Stock TeamWin Theme"> |

## Quick Start

1. Place your base stock TWRP image at `prebuilt/recovery_stock_twrp_dm1q.img` (or pass `--stock-img <path>`).
2. Ensure `magiskboot` is in `PATH`, in `tools/magiskboot`, or pass `--magiskboot <path>`.
3. Run the unified builder:

```bash
# Build both variants with their defaults
./build.sh

# Build TWRP Carbon (Full OLED + Carbon OTA)
./build.sh --variant carbon --theme carbon --ota carbon

# Build TWRP Unofficial (Full OLED + Generic OTA)
./build.sh --variant unofficial --theme oled --ota generic

# Build TWRP Unofficial booting into Stock TeamWin theme by default, no OTA script
./build.sh --variant unofficial --theme stock --ota none

# Regenerate Full-OLED PNG assets before packing (requires Python 3 + Pillow)
./build.sh --variant all --regen-images
```

Run `./build.sh --help` to see all options.

## Repository Layout

```text
.
├── build.sh                     # Unified dual-variant CLI builder
├── prebuilt/
│   └── bin/                     # Precompiled aarch64 NDK binaries (~1.3 MB)
│       ├── apexservice_stub
│       ├── de_keyinstall
│       ├── libicu_stub.so
│       └── weaver_hidl_read
├── scripts/
│   ├── build_recovery.sh        # Packs TWRP Carbon
│   ├── build_unofficial_recovery.sh # Packs TWRP Unofficial with Decrypt
│   ├── gen_carbon_images.py     # Generates Carbon Full-OLED PNGs
│   ├── gen_unofficial_images.py # Generates Unofficial Full-OLED PNGs
│   ├── decrypt.sh               # 3-layer decrypt & vendor_teardown orchestrator
│   ├── hal_run.sh               # Bootstrap linker64 + LD_PRELOAD/VNDK shim wrapper
│   ├── password                 # On-demand CE unlock helper (PIN/Password/Pattern)
│   ├── run_de_keyinstall.sh     # Runs de_keyinstall via GZL3 bootstrap linker64
│   ├── carbon_ota_prep          # Carbon OTA pre-flash orchestrator
│   ├── carbon_theme             # Live Carbon ↔ Stock theme switcher
│   ├── carbon_teardown_ui       # GUI wrapper for vendor_teardown
│   ├── init.recovery.qcom.rc
│   └── init.recovery.carbon_decrypt.rc
├── src/                         # Full C/C++ sources for all native binaries
│   ├── apexservice_stub/
│   ├── de_keyinstall/
│   ├── icu_stub/
│   ├── include/
│   ├── sockexec/
│   └── weaver_hidl_read/
├── twres/                       # TWRP Carbon UI XMLs, fonts, languages, & PNG sets
├── variants/
│   └── unofficial/              # Fully isolated generic Unofficial UI & scripts
└── docs/
    ├── HOW_TO_BUILD.md          # End-to-end guide: stock .img → modded .img → flash
    ├── ARCHITECTURE.md          # Technical breakdown of dm1q A17 decryption
    ├── OTA_INTEGRATION.md       # OpenRecoveryScript contracts & live theme switching
    ├── PHASE0_ANALYSIS.md       # pa1q (S25) → dm1q (S23) port analysis
    ├── WORKLOG.md               # Development & validation log (sanitized)
    └── reference_pa1q/          # Upstream reference files
```

## Security & Non-Destructive Invariants

- **Keyring-only FBE unlock:** `de_keyinstall` never persists upgraded KeyMint blobs or decrypted keys to disk; all kernel keys are ephemeral per boot (`FS_IOC_ADD_ENCRYPTION_KEY`).
- **Automatic `/metadata` protection:** snapshots `/metadata/vold/metadata_encryption/key` and `/metadata/sec_backup/metadata_encryption/key` before mounting `/data`, and restores them unconditionally afterward so normal Android boot stays intact.
- **Keystore DB shielding:** `/data/misc/keystore/persistent.sqlite` is bind-mounted from `tmpfs` while recovery `keystore2` runs, then unmounted cleanly.
- **Safe `hermesd` gating:** `hermesd` is only started after DE unlock confirms gatekeeper markers (`.weaver_support` / `.coldboot`) exist, preventing accidental eSE Weaver factory resets.
- **Zero personal data:** credentials are cleared from GUI variables immediately after invocation; no PINs, serials, or real key material are stored in images or logs.

## Documentation

- [How to Build & Implement on Stock TWRP (`docs/HOW_TO_BUILD.md`)](docs/HOW_TO_BUILD.md)
- [Decryption Architecture (`docs/ARCHITECTURE.md`)](docs/ARCHITECTURE.md)
- [OTA Integration & Theme Switching (`docs/OTA_INTEGRATION.md`)](docs/OTA_INTEGRATION.md)
- [Port Analysis: `pa1q` → `dm1q` (`docs/PHASE0_ANALYSIS.md`)](docs/PHASE0_ANALYSIS.md)
- [Worklog (`docs/WORKLOG.md`)](docs/WORKLOG.md)

## Credits & License

- Reference decryption architecture inspired by `naden01/android_device_samsung_pa1q` (branch `S25`).
- Built on top of Team Win Recovery Project (TWRP) for `dm1q`.
- Licensed under **ARGNL (ALRI Group No License v2)** — see [LICENSE](LICENSE) ([alrigroup/licenses](https://github.com/alrigroup/licenses/blob/main/LICENSE-ARGNL)).
