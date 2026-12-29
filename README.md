# Carbon TWRP & TWRP Unofficial with Decrypt (`dm1q` / `dm3q`)

Dual-variant **TWRP custom recovery** with **One UI 9 (Android 17) & AOSP (Evolution X / LineageOS)** metadata + FBE decryption for the **Samsung Galaxy S23 series** (Snapdragon 8 Gen 2 / `kalama`, single-slot / A-only partition layout):

- **`dm1q` (`SM-S911B`, Galaxy S23 Base)** — live-verified on One UI 9 (`S911BXXSAGZL3`).
- **`dm3q` (`SM-S918B`, Galaxy S23 Ultra)** — ported via `magiskboot` repack of stock `dm3q` TWRP with dual One UI 9 + Evolution X / LineageOS AOSP support (`-service-qti`, merged `manifest.xml` StrongBox strip, conditional VNDK 33/`LD_PRELOAD`, multi-fs `recovery.fstab`); flashing `recovery` preserves KernelSU root in `boot`/`init_boot`; build-verified (on-device test on physical `SM-S918B` pending).
- **`b0s` (`SM-S908B`, Galaxy S22 Ultra Exynos)** is **NOT supported** (different Exynos 2200 / `s5e9925` TEEGRIS platform — see [DM1Q vs DM3Q vs B0S](docs/DM1Q_VS_DM3Q_VS_B0S.md)).

> Repacks a stock TWRP `recovery.img` using `magiskboot` — no full AOSP/TWRP source tree required.

> [!NOTE]
> **AI-Assisted Port Disclosure:** The Galaxy S23 Ultra (`dm3q` / `SM-S918B`) port, Evolution X / LineageOS AOSP compatibility layer, KernelSU probe helper, offline verification suite (`PASS=41 FAIL=0`), and handoff documentation were **created with AI assistance** on top of upstream [`alrigroup/carbon-twrp`](https://github.com/alrigroup/carbon-twrp) and stock `twrp-dm3q`. **Physical `SM-S918B` hardware testing is still pending** — back up `recovery` and `/metadata` before flashing.

## Variants

| Feature | **TWRP Carbon** (`out/recovery_carbon_<device>.img`) | **TWRP Unofficial with Decrypt** (`out/recovery_twrp_unofficial_decrypt_<device>.img`) |
| --- | --- | --- |
| Target | UN1CA Carbon ROM (`dm1q` / `dm3q`) | Generic Galaxy S23 / S23 Ultra (`dm1q` / `dm3q`) |
| Odin AP `.tar` / `.tar.md5` | `out/recovery_carbon_<device>.tar{,.md5}` (with `--tar`) | `out/twrp_unofficial_decrypt_<device>.tar{,.md5}` (with `--tar`) |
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

1. Place your base stock TWRP image at `prebuilt/recovery_stock_twrp_<device>.img` (e.g., `recovery_stock_twrp_dm1q.img` or `recovery_stock_twrp_dm3q.img`), or pass `--stock-img <path>`.
2. Ensure `magiskboot` is in `PATH`, in `tools/magiskboot`, or pass `--magiskboot <path>`.
3. Run the unified builder:

```bash
# Build both dm3q (Galaxy S23 Ultra) variants + Odin AP .tar / .tar.md5 + out/SHA256SUMS.txt
./build.sh --device dm3q --variant all --tar

# Run automated offline verification suite
./scripts/test_dm3q_port.sh

# On-device read-only Android root probe (KernelSU / Evolution X / AOSP) & TWRP preflight/backup
./scripts/dm3q_live_check.sh android-probe --print   # standalone Termux script
./scripts/dm3q_live_check.sh preflight
./scripts/dm3q_live_check.sh backup-metadata

# Build both dm1q (Galaxy S23 Base) variants with their defaults
./build.sh

# Build TWRP Carbon (Full OLED + Carbon OTA) for dm1q
./build.sh --device dm1q --variant carbon --theme carbon --ota carbon

# Build TWRP Unofficial (Full OLED + Generic OTA) for dm3q with Odin .tar/.tar.md5
./build.sh --device dm3q --variant unofficial --theme oled --ota generic --tar

# Build TWRP Unofficial booting into Stock TeamWin theme by default, no OTA script
./build.sh --device dm1q --variant unofficial --theme stock --ota none

# Regenerate Full-OLED PNG assets before packing (requires Python 3 + Pillow)
./build.sh --device dm3q --variant all --regen-images
```

Run `./build.sh --help` to see all options.

## Repository Layout

```text
.
├── build.sh                     # Unified dual-device (dm1q/dm3q) dual-variant CLI builder
├── prebuilt/
│   └── bin/                     # Precompiled aarch64 NDK binaries (~1.3 MB, shared dm1q/dm3q)
│       ├── apexservice_stub
│       ├── de_keyinstall
│       ├── libicu_stub.so
│       └── weaver_hidl_read
├── scripts/
│   ├── build_recovery.sh        # Packs TWRP Carbon (+ optional Odin AP .tar/.tar.md5)
│   ├── build_unofficial_recovery.sh # Packs TWRP Unofficial with Decrypt (+ optional Odin AP .tar/.tar.md5)
│   ├── test_dm3q_port.sh        # Automated offline verification & regression test suite
│   ├── dm3q_live_check.sh       # Non-destructive ADB preflight / metadata backup / verify / android-probe helper
│   ├── recovery.fstab.sm8550    # Multi-fs logical fstab (erofs + f2fs + ext4 for One UI & EvoX/AOSP)
│   ├── gen_carbon_images.py     # Generates Carbon Full-OLED PNGs
│   ├── gen_unofficial_images.py # Generates Unofficial Full-OLED PNGs
│   ├── decrypt.sh               # 3-layer decrypt & vendor_teardown orchestrator (One UI + AOSP)
│   ├── hal_run.sh               # Bootstrap linker64 + KeyMint/hwsm auto-resolve + conditional VNDK/preload
│   ├── password                 # On-demand CE unlock helper (PIN/Password/Pattern)
│   ├── run_de_keyinstall.sh     # Runs de_keyinstall via bootstrap linker64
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
    ├── DM3Q_PORT.md             # Galaxy S23 Ultra (dm3q) port notes, flashing, & checklist
    ├── DM1Q_VS_DM3Q_VS_B0S.md   # Platform & TEE comparison: dm1q vs dm3q vs b0s
    ├── HOW_TO_BUILD.md          # End-to-end guide: stock .img → modded .img → flash
    ├── ARCHITECTURE.md          # Technical breakdown of sm8550 A17 decryption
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

- [Project Handoff & Quick Start (`HANDOFF.md`)](HANDOFF.md)
- [Galaxy S23 Ultra (`dm3q`) Port Guide (`docs/DM3Q_PORT.md`)](docs/DM3Q_PORT.md)
- [Platform Comparison: `dm1q` vs `dm3q` vs `b0s` (`docs/DM1Q_VS_DM3Q_VS_B0S.md`)](docs/DM1Q_VS_DM3Q_VS_B0S.md)
- [How to Build & Implement on Stock TWRP (`docs/HOW_TO_BUILD.md`)](docs/HOW_TO_BUILD.md)
- [Decryption Architecture (`docs/ARCHITECTURE.md`)](docs/ARCHITECTURE.md)
- [OTA Integration & Theme Switching (`docs/OTA_INTEGRATION.md`)](docs/OTA_INTEGRATION.md)
- [Port Analysis: `pa1q` → `dm1q` (`docs/PHASE0_ANALYSIS.md`)](docs/PHASE0_ANALYSIS.md)
- [Worklog (`docs/WORKLOG.md`)](docs/WORKLOG.md)

## Credits & License

- Reference decryption architecture inspired by `naden01/android_device_samsung_pa1q` (branch `S25`).
- Built on top of Team Win Recovery Project (TWRP) for `dm1q` and `dm3q`.
- Licensed under **ARGNL (ALRI Group No License v2)** — see [LICENSE](LICENSE) ([alrigroup/licenses](https://github.com/alrigroup/licenses/blob/main/LICENSE-ARGNL)).
