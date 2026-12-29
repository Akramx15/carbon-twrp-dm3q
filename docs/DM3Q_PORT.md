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
- **`scripts/hal_run.sh` & `variants/unofficial/scripts/hal_run.sh`**:
  - Auto-resolves KeyMint binary (`android.hardware.security.keymint-service` on One UI vs `-service-qti` / `.samsung` / `.qti` on EvoX/LineageOS AOSP) and `hwservicemanager` (`/decrypt_se/bin/` vs `/decrypt/system/bin/`).
  - Builds `LD_LIBRARY_PATH` only from existing directories (adding `/decrypt_se/lib64` for KeyMint and `hermesd`, omitting absent `/tmp/vndk33/lib64`), and conditionally appends `android.hardware.security.keymint-V1-ndk.so` to `LD_PRELOAD` only when present on disk.
  - Supports `HAL_DRY_RUN=1` + `HAL_*` path overrides for offline mock verification.
- **`scripts/decrypt.sh` & `variants/unofficial/scripts/decrypt.sh`**:
  - Log banner reads `ro.product.device` dynamically (fallback: `sm8550`); `mount_ro_part()` tries default, `erofs`, then `ext4`.
  - Conditional VNDK 33 APEX discovery (`$SE/apex/` and `$SYS/system/apex/`) with **no broken symlinks** in `/tmp/km_shims` on AOSP 15+.
  - Dual VINTF overlay (`strip_strongbox_xml()`): strips HIDL `@4.0::IKeymasterDevice/strongbox` from **either** `manifest_kalama.xml` (One UI) **or** merged `manifest.xml` (EvoX / LineageOS AOSP), plus any StrongBox fragments in `manifest/*.xml` while preserving `IKeyMintDevice/default` and `IWeaver`.
  - Trustlet wait loop accepts both `/vendor/firmware_mnt/image/skeymast.mdt` (split) and `skeymast.mbn` (monolithic).
  - `resetprop` falls back to `/sbin/resetprop`; `fp`, `type`, and `tags` fall back from `ro.system.build.*` to `ro.build.*`, and `sdk`/`vpatch` are logged.
  - Broadened KeyMint readiness (`KM_DONE` + binder `service check` fallback) and `vdc_mount_data()` arg-error fallback (`false ""` → `false` → 4-arg).
  - **All safety invariants preserved unchanged:** `/metadata` ext4 mount + `remount,rw`, pristine `/metadata` key snapshot & unconditional restore, `persistent.sqlite` tmpfs bind-mount shield, gated `hermesd` after `/vendor/bin/hermesd` + `.weaver_support`/`.coldboot` (logging only `weaver_files`/`pwd_files` extension counts if skipped), keyring-only `de_keyinstall`, `vendor_teardown`, and `chmod 0755` on `/tmp/vndk33`, `/tmp/km_shims`, `/decrypt`, `/decrypt_se`, and `/tmp/vintf_src`.
- **`scripts/recovery.fstab.sm8550`**:
  - Injected as `system/etc/recovery.fstab` (`0644`) in both build scripts, providing `erofs`, `f2fs`, and `ext4` entries for all 7 logical partitions (`system`, `vendor`, `system_ext`, `vendor_dlkm`, `product`, `odm`, `system_dlkm`) while preserving stock `dm3q` `/metadata`, `/data`, and `/misc` lines verbatim.
- **Helper scripts & init `.rc` files** (`scripts/*`, `variants/unofficial/scripts/*`):
  - `run_de_keyinstall.sh` includes `/decrypt_se/lib64` and guards `LD_PRELOAD` on `libicu_stub.so`.
  - `password` warns if `decrypt-hermes` (Weaver) is not running before invoking `run_de_keyinstall.sh`.
  - Generalized `(dm1q)` header comments to `(sm8550: dm1q/dm3q)` and updated `skeymast.mbn` comment in `init.recovery.qcom.rc` to `skeymast.mdt / skeymast.mbn`. Zero functional changes to `init.recovery.qcom.rc` or `init.recovery.*_decrypt.rc`.
- **Verification & live-test helpers:**
  - `scripts/test_dm3q_port.sh`: Automated offline verification & regression test suite (syntax/XML checks, One UI 9 + EvoX AOSP VINTF StrongBox strip tests, `hal_run.sh` mock One UI 9 / EvoX AOSP dry-run tests, cross-device mismatch guard & `dm1q` regression build when `--dm1q-ref` is supplied, full `dm3q` image/AVB/ramdisk/multi-fs fstab/ELF audit, `.tar`/`.tar.md5`/`SHA256SUMS.txt` verification).
  - `scripts/dm3q_live_check.sh`: Non-destructive PC-side `adb` helper (`preflight`, `backup-metadata`, `verify-post-decrypt`, and KernelSU/root `android-probe [--print]`).

### 3b. Evolution X / LineageOS AOSP (`bka` A16 / `cnb` A17) & KernelSU Notes

Official `Evolution-X-Devices/device_samsung_sm8550-common` (`bka` / `cnb`) shares the exact same `dm-default-key` + `wrappedkey_v0` encryption policy as One UI 9, but introduces 4 differences handled automatically by this port:

| # | Difference vs One UI 9 | Automatic Fix |
| --- | --- | --- |
| 1 | KeyMint binary renamed to `/vendor/bin/hw/android.hardware.security.keymint-service-qti` | `hal_run.sh` auto-resolves `-service` → `-service-qti` (and logs the binary found in `decrypt.sh`). |
| 2 | VINTF manifests merged into `/vendor/etc/vintf/manifest.xml` (no `manifest_kalama.xml`) with HIDL StrongBox still declared | `strip_strongbox_xml()` strips StrongBox from `manifest_kalama.xml`, merged `manifest.xml`, and any StrongBox fragments in `manifest/*.xml`. |
| 3 | No `com.android.vndk.v33.apex` on AOSP 15+; vendor blobs patched to `libcrypto-v33.so` / `libcppbor.so`; `keymint-V1-ndk.so` may be absent | `decrypt.sh` skips missing VNDK 33 symlinks (zero broken symlinks); `hal_run.sh` preloads `keymint-V1-ndk.so` only if present, adds `/decrypt_se/lib64`, and falls back to `/decrypt/system/bin/hwservicemanager`. |
| 4 | `system`, `system_ext`, and `product` built as `ext4` (not `erofs`) | `scripts/recovery.fstab.sm8550` declares `erofs`, `f2fs`, and `ext4` for all 7 logical partitions; `mount_ro_part()` tries default, `erofs`, then `ext4`. |

> [!NOTE]
> **Weaver vs Gatekeeper CE Unlock Caveat:** Official `Evolution-X-Devices` (`bka`/`cnb`) ships `vendor/bin/hermesd` + `iweaver_v1_manifest.xml` (Weaver-backed CE, supported out of the box when `.weaver_support` / `.coldboot` exist). If an **unofficial** EvoX build removes `hermesd` (Gatekeeper-only, no `.weaver` files in `/data/system_de/0/spblob/`), Layer 1+2 (Metadata + DE) still decrypt cleanly, while Layer 3 (CE PIN/Pattern) would require Gatekeeper support in `de_keyinstall`. Run `android-probe` with KernelSU root before flashing to check your exact ROM.

> [!TIP]
> **KernelSU Root Is 100% Preserved:** On `dm3q` (`SM-S918B`), `recovery` (`109,051,904` B) is a dedicated partition physically separate from `boot` (`100,663,296` B) and `init_boot` (`8,388,608` B). Flashing TWRP to `recovery` does NOT touch KernelSU.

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

### Pre-Flash Backups, KernelSU Android Probe, & Preflight (`scripts/dm3q_live_check.sh`)

1. **From booted Evolution X / AOSP Android with KernelSU root** (via PC `adb` or directly in Termux):

   ```sh
   # Via PC ADB:
   ./scripts/dm3q_live_check.sh android-probe

   # Or print the standalone Termux script and run as root on the phone:
   ./scripts/dm3q_live_check.sh android-probe --print
   ```

   Back up your current `recovery` image and `/metadata` key dir from Android (`su`):

   ```sh
   su -c "dd if=/dev/block/by-name/recovery of=/sdcard/Download/recovery_backup_dm3q.img bs=4M && sync"
   su -c "tar -C /metadata -czf /sdcard/Download/metadata_key_backup_dm3q.tar.gz vold/metadata_encryption/key sec_backup/metadata_encryption/key 2>/dev/null || tar -C /metadata -czf /sdcard/Download/metadata_key_backup_dm3q.tar.gz vold/metadata_encryption/key"
   ```

   *(Treat `metadata_key_backup_dm3q.tar.gz` as private sensitive data and copy it off the device; do NOT share or commit it.)*

2. **From an existing working TWRP shell on `SM-S918B`** (non-destructive, read-only):

   ```sh
   ./scripts/dm3q_live_check.sh preflight
   ./scripts/dm3q_live_check.sh backup-metadata
   # Also save a full raw recovery backup:
   adb shell "dd if=/dev/block/by-name/recovery of=/tmp/recovery_backup.img bs=4M"
   adb pull /tmp/recovery_backup.img .
   ```

*(Backup directory defaults to `prebuilt/metadata_backup_pc/dm3q_<timestamp>`, which is git-ignored. Treat key backups as sensitive and never share them publicly.)*

### Flashing Options

1. **Direct flash via KernelSU root (Termux or `adb` on booted Android):**
   - Flashing ONLY the `recovery` partition does **NOT** modify `boot` or `init_boot`, so KernelSU root is preserved.
   ```sh
   su -c "dd if=/sdcard/Download/recovery_twrp_unofficial_decrypt_dm3q.img of=/dev/block/by-name/recovery bs=4M && sync"
   su -c "reboot recovery"
   ```
2. **Existing TWRP (image flash):**
   - Copy `recovery_carbon_dm3q.img` or `recovery_twrp_unofficial_decrypt_dm3q.img` to device/OTG, then **Install → Install Image → select `.img` → Recovery**.
3. **`adb` / `dd` (from existing TWRP):**
   ```sh
   adb push out/recovery_twrp_unofficial_decrypt_dm3q.img /tmp/recovery_new.img
   adb shell "dd if=/tmp/recovery_new.img of=/dev/block/by-name/recovery bs=4M && sync"
   ```
4. **Odin (AP slot `.tar.md5` recommended, or `.tar`):**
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
  - [ ] One UI 9: `vndk33 apex mounted` and `vintf overlay bound (manifest_kalama -> manifest.xml, strongbox stripped)`. EvoX / AOSP 15+: `vndk33 apex absent (AOSP 15+ / patched vendor libs mode)` and `vintf overlay bound (manifest.xml in-place (AOSP), strongbox stripped)`.
  - [ ] `props:` line shows valid Android release, `sdk=`, `vpatch=`, `dm_fmt=2`, and `fp=` populated (non-empty).
  - [ ] `sm ready=true`, `hwservicemanager` running, `qseecomd: TEE up`.
  - [ ] `keymint binary:` shows `-service` (One UI) or `-service-qti` (EvoX/LineageOS); `keymint registered` (or binder check verified) and `keymint TA warm` (handshake seen).
  - [ ] `[pristine key snapshot captured -> /metadata/_pristine_metakey]` and `SUCCESS: /data mounted`.
  - [ ] `de_keyinstall` DE pass succeeds; `ks2-db-protected: bind-mount active`.
  - [ ] `hermes/Weaver started (marker present -> eSE safe)` (if skipped, inspect `spblob summary: weaver_files=N pwd_files=M` — do NOT bypass gating).
  - [ ] `weaver_hidl_read` / CE unlock succeeds with your LSKF and `/sdcard` lists decrypted files.
  - [ ] `keystore2 stopped`, `ks2-db shield removed`, and `pristine metadata key restored -> Android boot safe`.
- [ ] **Teardown test:** Run `vendor_teardown` (GUI button or `adb shell "setprop twrp.decrypt.vendor_teardown 1"`), verify `/tmp/.vendor_freed` is created and `/vendor`, `/decrypt`, `/decrypt_se`, `/odm`, `/tmp/vndk33`, `/vendor/firmware_mnt`, `/vendor/etc/vintf`, and `/system_root` are unmounted.
- [ ] **Normal Android boot check:** Reboot to **System** and confirm One UI / Evolution X boots normally with KernelSU root, lockscreen, biometrics, and user data intact.

---

## 6. Build Outputs & Checksums

Built with `./build.sh --device dm3q --variant all --tar` (manifest saved to `out/SHA256SUMS.txt`):

| File | Size (bytes) | SHA-256 | Notes / AVB Headroom |
| --- | --- | --- | --- |
| `out/recovery_carbon_dm3q.img` | `109,051,904` | `5caa8d3e1aa0ca451f537cca1a1c663ec5d3cd862b7ef3fec832ca2151dea866` | `AVBf` v1.0 at `0x67fffc0`, `orig_sz=0x53f4010`, `vb_off=0x53f5000`, `vb_sz=0x840`, `AVB0=yes`, `SEANDROIDENFORCE=yes`, **20.04 MiB** (`21,014,400` B) headroom |
| `out/recovery_carbon_dm3q.tar` | `109,056,000` | `bc2008d17d61e773a1cda3b314e72359abd8e592536584aa8f9cf35e733770a7` | Odin AP `ustar` archive (`recovery.img` at root) |
| `out/recovery_carbon_dm3q.tar.md5` | `109,056,059` | `2ee313a953fd8239a938d5b03a48c128dfa218483b24f339ff86bb01fa49fbc2` | Odin AP MD5-verified archive (MD5 `ebd2a38a09ddfa5b9a6df4f95c48273b`) |
| `out/recovery_twrp_unofficial_decrypt_dm3q.img` | `109,051,904` | `7536349251452568adcf7918caabe1c7aec873615b4989bf60c73cbbcfc1cc07` | `AVBf` v1.0 at `0x67fffc0`, `orig_sz=0x53e7010`, `vb_off=0x53e8000`, `vb_sz=0x840`, `AVB0=yes`, `SEANDROIDENFORCE=yes`, **20.09 MiB** (`21,067,648` B) headroom |
| `out/twrp_unofficial_decrypt_dm3q.tar` | `109,056,000` | `025b29d1f6fbcf14eda7fc0d16aed3c7acd51e45723c6ccff05583fb829cf7ae` | Odin AP `ustar` archive (`recovery.img` at root) |
| `out/twrp_unofficial_decrypt_dm3q.tar.md5` | `109,056,067` | `34952466f5eaeda0263ba8e5824223ee07b547a44fb6f5ea06081c24861e091c` | Odin AP MD5-verified archive (MD5 `100f39a59b076280cea2ae5ac01f85a6`) |

- Both variants preserved `HEADER_VER=2`, `NAME=SRPVH05C005`, `KERNEL_FMT=raw` (`42,437,120` B), `RAMDISK_FMT=gzip`, `DTB_SZ=1,705,840`, `RECOV_DTBO_SZ=9,960,914`, `SAMSUNG_SEANDROID`, and `VBMETA` (`AVB0` + `AVBf`), leaving ~`20.04–20.09 MiB` free before the `AVBf` footer without requiring kernel recompression.
- Verified with `./scripts/test_dm3q_port.sh`: **`PASS=41 FAIL=0`** (syntax & 25 XML checks, One UI 9 + EvoX AOSP VINTF StrongBox strip tests, `hal_run.sh` mock One UI 9 & EvoX AOSP resolution tests, full `dm3q` image/AVB/ramdisk/multi-fs fstab/ELF audit, `.tar`/`.tar.md5` verification, and `(cd out && sha256sum -c SHA256SUMS.txt)` — Group 3 skipped when no `--dm1q-ref` is passed).
- *(Note: `.tar` / `.tar.md5` hashes include `recovery.img` copy timestamps, whereas `.img` hashes remain deterministic for the same base image and inputs.)*
