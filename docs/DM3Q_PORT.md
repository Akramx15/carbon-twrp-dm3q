# Galaxy S23 Ultra (`dm3q` / `SM-S918B`) Port Guide

This document records the `dm3q` (Samsung Galaxy S23 Ultra, Snapdragon 8 Gen 2 / `kalama`, A-only) port of **Carbon TWRP** and **TWRP Unofficial with Decrypt**, originally developed and live-verified on `dm1q` (`SM-S911B`, Galaxy S23 Base).

> [!IMPORTANT]
> **Platform Support Boundary:** This repository supports **Qualcomm SM8550 (`kalama`)** Galaxy S23 models (`dm1q` and `dm3q`) only.
> **`b0s` (`SM-S908B`, Galaxy S22 Ultra Exynos 2200 / `s5e9925` TEEGRIS) is NOT supported** and cannot reuse this Qualcomm QSEE / KeyMint / `hermesd` decryption stack. See [DM1Q_VS_DM3Q_VS_B0S.md](DM1Q_VS_DM3Q_VS_B0S.md) for the full comparison.

> [!WARNING]
> **Hardware Validation Status:** The `dm3q` images are **build- and repack-verified** in this environment (`magiskboot unpack`/`repack`, device prop assertions, required ramdisk entries, `AVB0`/`AVBf`/`SEANDROIDENFORCE` integrity, and Odin `.tar` packaging). **Live on-device testing on a physical One UI 9 `SM-S918B` (`dm3q`) has NOT yet been performed** and is required before daily-driving or publishing release builds.

---

## 1. Base Image & Tool Verification

| Artifact | Value |
| --- | --- |
| Repack tool | `tools/magiskboot` (Magisk v30.7 `lib/x86_64/libmagiskboot.so`, statically linked x86-64 ELF) |
| `magiskboot` SHA-256 | `a18ecbd7981179494b7d281453d6c4e25b5c719e7d2ef7f6eba3c6be3043c58e` |
| Source archive | `twrp-dm3q-20250421-2216.img.tar` (`62,709,760` bytes, MD5 `d50b05a12936ca690af4a8398c5c5d6f`) |
| Archive entry | `recovery.img.lz4` (`62,700,903` bytes, decompressed via `magiskboot decompress`) |
| Base image path | `prebuilt/recovery_stock_twrp_dm3q.img` |
| Base image size | `109,051,904` bytes (`0x6800000`, matches `dm3q` recovery partition limit) |
| Base image MD5 | `7dee8818027d350947546eefe5715725` |
| Base image SHA-256 | `8aae7757700fee8b6e5ae49df581ee622db13b8ccb7feec04c133b9e1a16a1c7` |
| Identity (`prop.default`) | `dm3q` / `SM-S918B` / `kalama` / `twrp_dm3q` (genuine TWRP 12.1, **not** OrangeFox) |
| Header | `HEADER_VER=2`, `hdr_sz=1660`, `PAGESIZE=4096`, `NAME=SRPVH05C005`, `OS_VERSION=12.0.0`, `OS_PATCH_LEVEL=2029-12` (`0x180001dc`) |
| Load addresses | `kernel=0x8000`, `ramdisk=0x02000000`, `second=0x0`, `tags=0x01e00000`, `dtb=0x01f00000` |
| Kernel | `5.15.151-gffbf5283eb06 (edgars@arch)` clang 18.0.1 (Jul 14 2024), `KERNEL_FMT=raw` (`42,437,120` bytes, SHA-256 `756a0a664d5a35cbbb66901eda7ffbb8ba554ca61bd080667b9c66cac673e7bf`) |
| Ramdisk | `RAMDISK_FMT=gzip` (`33,257,447` bytes compressed → `105,169,920` bytes cpio) |
| `dtb` | `1,705,840` bytes, SHA-256 `512a72abf2c8479b11e766cffbde6a22dcd1b6ec4b67153f1662828e84b182c8` |
| `recovery_dtbo` | `9,960,914` bytes (`0x4832000`), SHA-256 `837d93e99f5ed644cc2169459b3283db9709319b56d78048d6884a7c6cf18713` |
| Samsung signatures / AVB | `SEANDROIDENFORCE` at `0x5353000` (16 B), `AVB0` v1.0 at `0x5354000` (`vb_sz=0x840`, `auth_sz=576`, `aux_sz=1280`, `algo=2`), `AVBf` v1.0 at `0x67fffc0` (`orig_sz=0x5353010`) |
| Stock headroom before `AVBf` | `21,673,856` bytes (~20.67 MiB) — smaller than `dm1q`'s gzipped kernel (~33.97 MiB) because the stock `dm3q` kernel is stored `raw` |

### Upstream `dtb` / `recovery_dtbo` Cross-Check

Both `dtb` and `recovery_dtbo` extracted from `recovery_stock_twrp_dm3q.img` matched all three upstream `dm3q` TWRP repositories **bit-for-bit**:

- `TeamWin/android_device_samsung_dm3q` (`prebuilt/dtb`, `prebuilt/dtbo`)
- `dmXq-twrp-development/android_device_samsung_dm3q` (`prebuilt/dtb`, `prebuilt/recovery_dtbo`)
- `samsung-sm8550-cola2261/android_device_samsung_dm3q-recovery` (`prebuilt/dtb`, `prebuilt/recovery_dtbo`)

### Native Binaries (`prebuilt/bin/*`)

No NDK recompilation is required. All four prebuilt binaries (`apexservice_stub`, `de_keyinstall`, `libicu_stub.so`, `weaver_hidl_read`) are `aarch64` ELF artifacts with zero `dm1q`-specific board, resolution, partition, or offset assumptions.

### Stock Ramdisk Parity

- Required utilities and fonts are present at identical paths in stock `dm3q`: `system/bin/toybox`, `system/bin/resetprop`, `system/bin/unzip`, `system/bin/awk`, `system/bin/mountpoint`, `system/bin/logcat`, `twres/fonts/RobotoCondensed-Regular.ttf`, `twres/fonts/DroidSansMono.ttf`.
- Stock `dm3q` `twres/ui.xml`, `portrait.xml`, and `splash.xml` use standard `portrait_hdpi` (`1080×1920`, no `y_offset`), so the existing Full-OLED and Stock TeamWin XML/PNG assets are retained unchanged.

### Kernel `IKCFG` & Modules Parity Audit (`5.15.151` vs `dm1q` `5.15.184`)

- Both kernels come from `edgars@arch` (`sm8550-common`) and have identical crypto/decrypt kernel config: `CONFIG_DM_DEFAULT_KEY=y`, `CONFIG_FS_ENCRYPTION=y`, `CONFIG_FS_ENCRYPTION_INLINE_CRYPT=y`, `CONFIG_BLK_INLINE_ENCRYPTION=y`, `CONFIG_BLK_INLINE_ENCRYPTION_FALLBACK=y`, `CONFIG_F2FS_FS=y`, `CONFIG_EROFS_FS=y`, `CONFIG_EROFS_FS_ZIP=y`, `CONFIG_ANDROID_BINDER_IPC=y`, `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`, `CONFIG_KEYS=y`, `CONFIG_BLK_DEV_LOOP=y`, `CONFIG_VFAT_FS=y`, `CONFIG_EXT4_FS=y`, `CONFIG_SECURITY_SELINUX=y`, and `CONFIG_HID_WACOM=y`.
- Security/crypto/TEE `.ko` modules are **10/10 identical** in both `dm3q` and `dm1q`: `crypto-qti-common.ko`, `crypto-qti-hwkm.ko`, `hdcp_qseecom_dlkm.ko`, `hwkm.ko`, `mz_tee_driver_qc.ko`, `nfc_sec.ko`, `qsee_ipc_irq_bridge.ko`, `qseecom_proxy.ko`, `sec_qc_user_reset.ko`, and `ufshcd-crypto-qti.ko`, plus `smcinvoke_dlkm.ko`, `tz_log_dlkm.ko`, and display/touch modules.
- `dm3q`-exclusive modules preserved in the stock ramdisk include `wez02.ko` (Wacom S-Pen), `uwb.ko`, `stmvl53l8.ko`, and `cps4038_charger.ko`; `vendor/etc/ueventd.rc` retains `/dev/qseecom`, `/dev/k250a`, and `# WACOM` (`sec_epen`) permissions.
- **Do NOT swap `dm3q`'s `5.15.151` kernel with `dm1q`'s `5.15.184` kernel:** keeping the matched stock kernel guarantees `vermagic` compatibility with all 383 `dm3q` `.ko` modules.

---

## 2. Why Stock `init.recovery.qcom.rc` Is Intentionally Replaced

The repacked images intentionally replace the stock `dm3q` `init.recovery.qcom.rc` with this repository's `init.recovery.qcom.rc` (`scripts/init.recovery.qcom.rc` for Carbon; `variants/unofficial/scripts/init.recovery.qcom.rc` for Unofficial):

1. **Locked-by-default design (no `qcom_decrypt.rc` conflict):** Stock `dm3q` imports `/init.recovery.qcom_decrypt.rc`, sets `prepdecrypt.setpatch true`, and starts/stops `keymint-default` / `keymaster-sb-4-0` via `crypto.ready=1/0`. Removing those triggers prevents stock recovery HALs from fighting the on-demand One UI 9 decrypt stack (`decrypt-*` services) or touching `/vendor` and `/data` on boot.
2. **Proper `apnhlos` vfat ownership/permissions:** Stock `dm3q` mounts `/dev/block/bootdevice/by-name/apnhlos` at `/vendor/firmware_mnt` with bare default options. Our `init.recovery.qcom.rc` mounts it first with:
   ```text
   ro uid=0,gid=1000,fmask=337,dmask=227,context=u:object_r:firmware_file:s0,shortname=lower
   ```
   Because the first mount owns the vfat superblock options, setting `gid=1000` (`system`) with `0440`/`0550` permissions ensures the `system`-uid KeyMint HAL can read `skeymast.mdt` / `skeymast.mbn`.
3. **Avoids premature `apnhlos` unmount:** Omits stock `twrp.user.0.decrypt=0` unmount rules so the on-demand decrypt stack and explicit `vendor_teardown` control mount lifetimes cleanly.

---

## 3. Summary of Multi-Device Code Changes

- **`build.sh`**:
  - Added `--device <dm1q|dm3q>` (default: `dm1q`, validated).
  - Added `--tar` to package each output image into an Odin AP-slot ustar `.tar` containing `recovery.img` at the archive root.
  - Exports `DEVICE` and `PACK_TAR` to `scripts/build_recovery.sh` and `scripts/build_unofficial_recovery.sh`.
- **`scripts/build_recovery.sh` & `scripts/build_unofficial_recovery.sh`**:
  - Parameterized `DEVICE`, `RECOVERY_LIMIT=109051904`, `STOCK_IMG`, `OUT_IMG`, `OUT_TAR`, and `STAGE`.
  - Added **pre-pack safety assertions** after `magiskboot unpack` (using a separate `ramdisk_check.cpio` copy so `ramdisk.cpio` is not rewritten before packing): verifies non-empty `dtb` and `recovery_dtbo`, validates `prop.default` / `default.prop` matches `DEVICE` (bypassable only via `ALLOW_DEVICE_MISMATCH=1`), and checks required base entries (`system/bin/toybox`, `system/bin/resetprop` or `sbin/resetprop`, `twres/fonts/RobotoCondensed-Regular.ttf`, `twres/fonts/DroidSansMono.ttf`).
  - Added `AVBf` footer, `AVB0`, `SEANDROIDENFORCE`, and headroom inspection via Python 3 (`vb_off + vb_sz <= footer_off`).
  - Added optional Odin AP `.tar` creation (`tar -H ustar -C <stage>/tar -cf <out>.tar recovery.img`) and SHA-256 reporting.
- **`scripts/decrypt.sh` & `variants/unofficial/scripts/decrypt.sh`**:
  - Log banner reads `ro.product.device` dynamically (fallback: `sm8550`).
  - Trustlet wait loop and status line accept both `/vendor/firmware_mnt/image/skeymast.mdt` (split) and `/vendor/firmware_mnt/image/skeymast.mbn` (monolithic).
  - `resetprop` path falls back to `/sbin/resetprop` if `/system/bin/resetprop` is not executable.
  - Fingerprint lookup falls back from `ro.system.build.fingerprint` to `ro.build.fingerprint`.
  - **All safety invariants preserved unchanged:** `/metadata` ext4 mount + `remount,rw`, pristine `/metadata` key snapshot & unconditional restore, `persistent.sqlite` tmpfs bind-mount shield, gated `hermesd` after `.weaver_support`/`.coldboot`, keyring-only `de_keyinstall`, `vendor_teardown`, and `chmod 0755` on `/tmp/vndk33`, `/tmp/km_shims`, `/decrypt`, `/decrypt_se`, and `/tmp/vintf_src`.
- **Helper scripts & init `.rc` files** (`scripts/*`, `variants/unofficial/scripts/*`):
  - Generalized `(dm1q)` header comments to `(sm8550: dm1q/dm3q)` and updated `skeymast.mbn` comment in `init.recovery.qcom.rc` to `skeymast.mdt / skeymast.mbn`. Zero functional changes to `init.recovery.qcom.rc` or `init.recovery.*_decrypt.rc`.

- **Verification & live-test helpers:**
  - `scripts/test_dm3q_port.sh`: Automated offline verification & regression test suite (syntax/XML checks, `dm3q` VINTF StrongBox-stripping unit test, cross-device mismatch guard & `dm1q` regression build when `--dm1q-ref` is supplied, full `dm3q` image/AVB/ramdisk/ELF audit, `.tar`/`.tar.md5`/`SHA256SUMS.txt` verification).
  - `scripts/dm3q_live_check.sh`: Non-destructive PC-side `adb` helper (`preflight`, `backup-metadata`, `verify-post-decrypt`) for physical `SM-S918B` testing.

---

## 4. Building & Verifying `dm3q` Outputs

```bash
./build.sh --device dm3q --variant all --tar
./scripts/test_dm3q_port.sh
(cd out && sha256sum -c SHA256SUMS.txt)
```

Outputs are written to `out/`:

- `out/recovery_carbon_dm3q.img`, `out/recovery_carbon_dm3q.tar`, `out/recovery_carbon_dm3q.tar.md5`
- `out/recovery_twrp_unofficial_decrypt_dm3q.img`, `out/twrp_unofficial_decrypt_dm3q.tar`, `out/twrp_unofficial_decrypt_dm3q.tar.md5`
- `out/SHA256SUMS.txt`

*(Run `./build.sh --device dm1q --variant all --tar` to build `dm1q` from `prebuilt/recovery_stock_twrp_dm1q.img`.)*

*(Build checksums and AVB headroom from this build run are recorded in Section 6 below.)*

---

## 5. Flashing & Safe First-Boot Verification Checklist (`SM-S918B`)

> [!CAUTION]
> Always back up your currently working recovery image **and** `/metadata` before testing a new recovery image on a physical device. Keep a known-good stock TWRP `.tar` handy in case you need to revert via Download Mode / Odin.

### Pre-Flash Backups & Preflight (`scripts/dm3q_live_check.sh`)

From an existing working TWRP shell on `SM-S918B` (non-destructive, read-only):

```sh
./scripts/dm3q_live_check.sh preflight
./scripts/dm3q_live_check.sh backup-metadata
# Also save a full raw recovery backup:
adb shell "dd if=/dev/block/by-name/recovery of=/tmp/recovery_backup.img bs=4M"
adb pull /tmp/recovery_backup.img .
```

*(Backup directory defaults to `prebuilt/metadata_backup_pc/dm3q_<timestamp>`, which is git-ignored. Treat key backups as sensitive and never share them publicly.)*

### Flashing Options

1. **Existing TWRP (image flash):**
   - Copy `recovery_carbon_dm3q.img` or `recovery_twrp_unofficial_decrypt_dm3q.img` to device/OTG, then **Install → Install Image → select `.img` → Recovery**.
2. **`adb` / `dd` (from existing TWRP or root Android shell):**
   ```sh
   adb push out/recovery_twrp_unofficial_decrypt_dm3q.img /tmp/recovery_new.img
   adb shell "dd if=/tmp/recovery_new.img of=/dev/block/by-name/recovery bs=4M && sync"
   ```
3. **Odin (AP slot `.tar.md5` recommended, or `.tar`):**
   - Reboot to Download Mode (`Vol Up + Vol Down` while connecting USB).
   - Load `out/twrp_unofficial_decrypt_dm3q.tar.md5` or `out/recovery_carbon_dm3q.tar.md5` (or the `.tar`) into the **AP** slot.
   - Disable **Auto Reboot** if you want to boot directly into recovery (`Power + Vol Down` to exit Download Mode, immediately hold `Power + Vol Up` with USB connected).
   - Ensure vbmeta patching matches your existing unlocked `SM-S918B` bootloader setup (same as stock `twrp-dm3q`).

*(After decrypting and testing `vendor_teardown`, run `./scripts/dm3q_live_check.sh verify-post-decrypt <backup_dir>` to pull `/tmp/decrypt.log` and confirm `/metadata` SHA-256 hashes are untouched.)*

### First-Boot, Decrypt, & Teardown Verification Checklist

- [ ] **Boot & display:** Recovery boots cleanly with no crash/bootloop; Full-OLED theme renders properly on the `1440×3088` panel; touch input (and S-Pen if used) and brightness (`panel0-backlight`) work.
- [ ] **Locked by default:** `/data` is NOT auto-mounted on boot; `/vendor` and `/system` stay free.
- [ ] **Theme toggle:** Live toggle between Full-OLED and Stock TeamWin works (`carbon_theme` / `twrp_theme`).
- [ ] **On-demand decrypt & log check:** Trigger decrypt (PIN/Password/Pattern prompt or `adb shell "setprop twrp.decrypt.run 1"`), then inspect `/tmp/decrypt.log` via `adb pull /tmp/decrypt.log`:
  - [ ] Banner shows `dm3q` (from `ro.product.device`).
  - [ ] `/metadata mounted (... ext4)` (and remounted `rw` if initially `ro`).
  - [ ] `linker=ok vendor=ok trustlet=ok` (`skeymast.mdt` or `skeymast.mbn` accessible under `/vendor/firmware_mnt/image/`).
  - [ ] `vndk33 apex mounted` and `vintf overlay bound (manifest_kalama -> manifest.xml, strongbox stripped)`.
  - [ ] `props:` line shows valid Android release, `dm_fmt=2`, and `fp=` populated (non-empty).
  - [ ] `sm ready=true`, `hwservicemanager` running, `qseecomd: TEE up`.
  - [ ] `keymint registered` and `keymint TA warm` (handshake seen).
  - [ ] `[pristine key snapshot captured -> /metadata/_pristine_metakey]` and `SUCCESS: /data mounted`.
  - [ ] `de_keyinstall` DE pass succeeds; `ks2-db-protected: bind-mount active`.
  - [ ] `hermes/Weaver started (marker present -> eSE safe)` (confirm `.weaver_support` or `.coldboot` present — do NOT bypass gating).
  - [ ] `weaver_hidl_read` / CE unlock succeeds with your LSKF and `/sdcard` lists decrypted files.
  - [ ] `keystore2 stopped`, `ks2-db shield removed`, and `pristine metadata key restored -> Android boot safe`.
- [ ] **Teardown test:** Run `vendor_teardown` (GUI button or `adb shell "setprop twrp.decrypt.vendor_teardown 1"`), verify `/tmp/.vendor_freed` is created and `/vendor`, `/decrypt`, `/decrypt_se`, `/odm`, `/tmp/vndk33`, `/vendor/firmware_mnt`, `/vendor/etc/vintf`, and `/system_root` are unmounted.
- [ ] **Normal Android boot check:** Reboot to **System** and confirm One UI boots normally with lockscreen, biometrics, Samsung Wallet/Knox-independent features, and user data intact.

---

## 6. Build Outputs & Checksums

Built with `./build.sh --device dm3q --variant all --tar` (manifest saved to `out/SHA256SUMS.txt`):

| File | Size (bytes) | SHA-256 | Notes / AVB Headroom |
| --- | --- | --- | --- |
| `out/recovery_carbon_dm3q.img` | `109,051,904` | `29afb7295af0b5814323641f99033e91f75ff500a3e63639a54473873c45941e` | `AVBf` v1.0 at `0x67fffc0`, `orig_sz=0x53f3010`, `vb_off=0x53f4000`, `vb_sz=0x840`, `AVB0=yes`, `SEANDROIDENFORCE=yes`, **20.04 MiB** (`21,018,496` B) headroom |
| `out/recovery_carbon_dm3q.tar` | `109,056,000` | `b0778b24f4326e55fd7c32b61f1bc964771a7dcda8941cb404a93098d805c6a6` | Odin AP `ustar` archive (`recovery.img` at root) |
| `out/recovery_carbon_dm3q.tar.md5` | `109,056,059` | `7459db9797303592effde546691a2bf631b76594554a519ee8a46ca8d60b3bca` | Odin AP MD5-verified archive (MD5 `70093a9aa397faf231bd31c120f4df81`) |
| `out/recovery_twrp_unofficial_decrypt_dm3q.img` | `109,051,904` | `da418f2658b138bc492306784ebc6abd85670d33037a62c51746f4e00509c87f` | `AVBf` v1.0 at `0x67fffc0`, `orig_sz=0x53e6010`, `vb_off=0x53e7000`, `vb_sz=0x840`, `AVB0=yes`, `SEANDROIDENFORCE=yes`, **20.10 MiB** (`21,071,744` B) headroom |
| `out/twrp_unofficial_decrypt_dm3q.tar` | `109,056,000` | `1e4342030f84db419add7512f98dd222a0c10d7f3542971917e36e0ba54404f0` | Odin AP `ustar` archive (`recovery.img` at root) |
| `out/twrp_unofficial_decrypt_dm3q.tar.md5` | `109,056,067` | `3c8588dac21880fef32e8310256aae8c38adfaf03baaae752108e7f22ab7d5d6` | Odin AP MD5-verified archive (MD5 `541be2ddb659f305614508a6e0b2463b`) |

- Both variants preserved `HEADER_VER=2`, `NAME=SRPVH05C005`, `KERNEL_FMT=raw` (`42,437,120` B), `RAMDISK_FMT=gzip`, `DTB_SZ=1,705,840`, `RECOV_DTBO_SZ=9,960,914`, `SAMSUNG_SEANDROID`, and `VBMETA` (`AVB0` + `AVBf`), leaving ~`20.0–20.1 MiB` free before the `AVBf` footer without requiring kernel recompression.
- Verified with `./scripts/test_dm3q_port.sh --dm1q-ref ...`: **`PASS=39 FAIL=0`** (syntax & XML checks, `dm3q` VINTF StrongBox strip test, cross-device guard negative test, `dm1q` regression build, full `dm3q` image/AVB/ramdisk/ELF audit, `.tar`/`.tar.md5` verification, and `(cd out && sha256sum -c SHA256SUMS.txt)`).
- *(Note: `.tar` / `.tar.md5` hashes include `recovery.img` copy timestamps, whereas `.img` hashes remain deterministic for the same base image and inputs.)*
