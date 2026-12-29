# Handoff: Galaxy S23 Ultra (`dm3q` / `SM-S918B`) TWRP Decrypt Port

> [!NOTE]
> **إفصاح / AI-Assisted Port Disclosure:**
> تم تطوير هذا البورت الخاص بجهاز Galaxy S23 Ultra (`dm3q` / `SM-S918B`) وطبقة توافق Evolution X / LineageOS AOSP ومساعد الفحص لـ KernelSU واختبارات التحقق والتوثيق **بمساعدة الذكاء الاصطناعي (AI-assisted)** اعتماداً على المشروع الأصلي [`alrigroup/carbon-twrp`](https://github.com/alrigroup/carbon-twrp) وصورة `twrp-dm3q` الأصلية.
>
> The Galaxy S23 Ultra (`dm3q` / `SM-S918B`) port, Evolution X / LineageOS AOSP compatibility layer, KernelSU probe helper, offline verification suite (`PASS=41 FAIL=0`), and handoff docs were **created with AI assistance** on top of upstream `alrigroup/carbon-twrp` and stock `twrp-dm3q`. Physical `SM-S918B` hardware testing is still pending.

## ملخص سريع (العربية)

هذا المستودع يحتوي على نسخة **TWRP** و**TWRP Carbon** المعدّلة لجهاز **Galaxy S23 Ultra (`dm3q` / `SM-S918B`)** مع دعم فك تشفير `/data` لكلٍّ من **One UI 9 (Android 17)** و**Evolution X / LineageOS AOSP** مع الحفاظ الكامل على روت **KernelSU** (التفليش يخص قسم `recovery` فقط ولا يمس `boot` أو `init_boot`).

- **النسخة الموصى بها لـ Evolution X AOSP + KernelSU:**
  - للتفليش المباشر عبر KernelSU / TWRP: `recovery_twrp_unofficial_decrypt_dm3q.img`
  - للتفليش عبر Odin (خانة AP): `twrp_unofficial_decrypt_dm3q.tar.md5`
- **حالة الاختبار:** اجتاز البناء والفحوصات البرمجية دون اتصال (`PASS=41 FAIL=0`) مع بقاء التجربة الفعلية على جهاز `SM-S918B` حقيقياً قيد الانتظار — خذ نسخة احتياطية لـ `recovery` و`/metadata` قبل التفليش.
- **الخطوة الأولى قبل التفليش:** شغّل `./scripts/dm3q_live_check.sh android-probe` (أو `--print` داخل Termux بصلاحيات روت KernelSU) للتأكد من وجود `hermesd` / Weaver مقابل Gatekeeper في نسختك من EvoX.

---

## 1. Project Overview & Device Matrix

Upstream base: `alrigroup/carbon-twrp` (`b034099`)  
Local/published branch: `feat/dm3q-s23-ultra`

| Codename | Model | SoC / TEE | Partition Layout | Status |
| --- | --- | --- | --- | --- |
| `dm3q` | `SM-S918B` (Galaxy S23 Ultra) | Snapdragon 8 Gen 2 / `kalama` (SM8550, QSEE/KeyMint) | A-only (`recovery` = `109,051,904` B) | **Supported (One UI 9 + EvoX/LineageOS AOSP)**; offline-verified, physical device test pending |
| `dm1q` | `SM-S911B` (Galaxy S23 Base) | Snapdragon 8 Gen 2 / `kalama` (SM8550, QSEE/KeyMint) | A-only (`recovery` = `109,051,904` B) | Supported; upstream live-verified on One UI 9 (`S911BXXSAGZL3`) |
| `b0s` | `SM-S908B` (Galaxy S22 Ultra) | Exynos 2200 / `s5e9925` (TEEGRIS) | Incompatible (`96 MiB` recovery, no `system_ext`, VNDK 31) | **NOT supported** — see [docs/DM1Q_VS_DM3Q_VS_B0S.md](docs/DM1Q_VS_DM3Q_VS_B0S.md) |

---

## 2. Current Status & Validation

- **Base `dm3q` image:** Genuine TWRP 12.1 (`twrp-dm3q-20250421-2216.img.tar`, MD5 `d50b05a12936ca690af4a8398c5c5d6f`; decompressed `recovery.img` `109,051,904` B, SHA-256 `8aae7757700fee8b6e5ae49df581ee622db13b8ccb7feec04c133b9e1a16a1c7`).
- **Kernel & DT verification:** Kept stock `dm3q` `5.15.151-gffbf5283eb06` kernel (`raw`, `42,437,120` B) so `vermagic` matches all 383 `dm3q` `.ko` modules (including `wez02.ko` S-Pen, `uwb.ko`, `stmvl53l8.ko`, `cps4038_charger.ko`). `dtb` (`1,705,840` B) and `recovery_dtbo` (`9,960,914` B) match upstream `TeamWin`, `dmXq-twrp-development`, and `cola2261` bit-for-bit.
- **Offline test suite:** `./scripts/test_dm3q_port.sh` → **`PASS=41 FAIL=0`** (bash/sh syntax, 25 UI XMLs, One UI 9 `manifest_kalama.xml` & EvoX AOSP merged `manifest.xml` StrongBox strip tests, `hal_run.sh` mock One UI 9 / EvoX AOSP resolution tests, full image/AVBf/AVB0/SEANDROIDENFORCE/ramdisk/multi-fs fstab/ELF audit, Odin `.tar`/`.tar.md5`, and `out/SHA256SUMS.txt`).
- **Live physical `SM-S918B` testing:** **Not yet performed** (artifacts are published as a pre-release).

---

## 3. Release Artifacts & Checksums (`v1.0-dm3q-evox`)

| File | Size (bytes) | SHA-256 | Notes |
| --- | --- | --- | --- |
| `recovery_twrp_unofficial_decrypt_dm3q.img` | `109,051,904` | `7536349251452568adcf7918caabe1c7aec873615b4989bf60c73cbbcfc1cc07` | **Recommended for EvoX AOSP + KernelSU** (direct `dd` / TWRP image flash); `20.09 MiB` headroom before `AVBf` |
| `twrp_unofficial_decrypt_dm3q.tar.md5` | `109,056,067` | `34952466f5eaeda0263ba8e5824223ee07b547a44fb6f5ea06081c24861e091c` | **Recommended for Odin AP slot** (MD5 `100f39a59b076280cea2ae5ac01f85a6`) |
| `twrp_unofficial_decrypt_dm3q.tar` | `109,056,000` | `025b29d1f6fbcf14eda7fc0d16aed3c7acd51e45723c6ccff05583fb829cf7ae` | Odin AP `ustar` archive (`recovery.img` at root) |
| `recovery_carbon_dm3q.img` | `109,051,904` | `5caa8d3e1aa0ca451f537cca1a1c663ec5d3cd862b7ef3fec832ca2151dea866` | UN1CA Carbon variant (`20.04 MiB` headroom before `AVBf`) |
| `recovery_carbon_dm3q.tar.md5` | `109,056,059` | `2ee313a953fd8239a938d5b03a48c128dfa218483b24f339ff86bb01fa49fbc2` | Odin AP MD5 archive (MD5 `ebd2a38a09ddfa5b9a6df4f95c48273b`) |
| `recovery_carbon_dm3q.tar` | `109,056,000` | `bc2008d17d61e773a1cda3b314e72359abd8e592536584aa8f9cf35e733770a7` | Odin AP `ustar` archive (`recovery.img` at root) |
| `SHA256SUMS.txt` | — | — | Checksum manifest covering all 6 images/archives |

*(All `.img` outputs preserve `HEADER_VER=2`, `NAME=SRPVH05C005`, `KERNEL_FMT=raw`, `RAMDISK_FMT=gzip`, `SEANDROIDENFORCE`, `AVB0`, and `AVBf` v1.0 at `0x67fffc0`.)*

---

## 4. Key Technical Changes

### Commit `2417233` — `dm3q` Port & Multi-Device Tooling
- `build.sh`: Added `--device <dm1q|dm3q>`, `--tar` (`.tar` + Odin `.tar.md5`), and `out/SHA256SUMS.txt`.
- `scripts/build_recovery.sh` & `scripts/build_unofficial_recovery.sh`: Parameterized `DEVICE`, added pre-pack assertions (`dtb`, `recovery_dtbo`, `prop.default` device match, `toybox`, `resetprop`, fonts), `AVBf`/`AVB0`/`SEANDROIDENFORCE` headroom inspection, and Odin `.tar`/`.tar.md5` packing.
- `scripts/decrypt.sh` & `variants/unofficial/scripts/decrypt.sh`: Dynamic `ro.product.device` banner, `has_skeymast` (`.mdt` + `.mbn`), `/sbin/resetprop` fallback, `ro.build.fingerprint` fallback.
- Added `scripts/test_dm3q_port.sh`, `scripts/dm3q_live_check.sh`, `docs/DM1Q_VS_DM3Q_VS_B0S.md`, and `docs/DM3Q_PORT.md`.

### Commit `0a3ae51` — Dual One UI 9 + Evolution X / LineageOS AOSP Support & KernelSU Probe
Based on `Evolution-X-Devices/device_samsung_sm8550-common` (`bka` / `cnb`):

1. **KeyMint binary auto-resolution (`scripts/hal_run.sh`, `variants/unofficial/scripts/hal_run.sh`):** Falls back automatically from `/vendor/bin/hw/android.hardware.security.keymint-service` (One UI) to `-service-qti` (EvoX/LineageOS) / `.samsung` / `.qti`, and logs the detected binary in `decrypt.sh`.
2. **Dual VINTF StrongBox stripping (`strip_strongbox_xml()` in both `decrypt.sh` files):** Strips HIDL `@4.0::IKeymasterDevice/strongbox` from **either** `manifest_kalama.xml` (One UI) **or** merged `manifest.xml` (EvoX/LineageOS AOSP), plus StrongBox fragments under `manifest/*.xml`, while preserving `IKeyMintDevice/default`, `ISehKeyMintExtension`, `ISehKeyMintFactory`, `IWeaver`, and `IGatekeeper`.
3. **Conditional VNDK 33, `LD_PRELOAD`, and `hwservicemanager` fallback:** Prevents dangling symlinks in `/tmp/km_shims` when `com.android.vndk.v33.apex` is absent on AOSP 15+; appends `keymint-V1-ndk.so` to `LD_PRELOAD` only if present; adds `/decrypt_se/lib64` to `LD_LIBRARY_PATH` (also in `run_de_keyinstall.sh`); auto-resolves `hwservicemanager` under `/decrypt_se/bin/` or `/decrypt/system/bin/`.
4. **Multi-filesystem `recovery.fstab` (`scripts/recovery.fstab.sm8550`):** Injected as `system/etc/recovery.fstab` (`0644`) with `erofs`, `f2fs`, and `ext4` entries for all 7 logical partitions (`system`, `vendor`, `system_ext`, `vendor_dlkm`, `product`, `odm`, `system_dlkm`), paired with `mount_ro_part()` in `decrypt.sh` (EvoX builds `system`/`system_ext`/`product` as `ext4`).
5. **Additional resilience & diagnostics:** Broadened `KM_DONE` + binder `service check` fallback, `vdc_mount_data()` arg-error fallback (`false ""` → `false` → 4-arg), `password` warning when `decrypt-hermes` isn't running, `spblob` extension counts only (never filenames/keys), and `android-probe [--print]` in `scripts/dm3q_live_check.sh`.

---

## 5. Non-Destructive Safety Invariants (DO NOT BREAK)

- **Locked by default on boot:** `/data` is NOT auto-mounted and `/vendor` + `/system` stay free until decrypt is triggered.
- **Unconditional `/metadata` protection:** auto `remount,rw` when needed, captures pristine snapshot (`/metadata/_pristine_metakey`) of primary + backup key dirs before `vdc cryptfs mountFstab`, and restores all files before exiting.
- **Keystore DB shielding:** `/data/misc/keystore/persistent.sqlite` is bind-mounted from `tmpfs` while recovery `keystore2` runs, then unmounted cleanly.
- **Strict `hermesd` eSE gate:** `decrypt-hermes` starts **only** when `/vendor/bin/hermesd` AND (`/data/vendor/gatekeeper/.weaver_support` OR `.coldboot`) exist, preventing accidental eSE Weaver factory resets.
- **Keyring-only FBE unlock:** `de_keyinstall` never persists upgraded KeyMint blobs or decrypted keys to disk.
- **Unified `vendor_teardown`:** Cleanly stops all `decrypt-*` services and unmounts nested mounts (`/vendor/etc/vintf`, `/vendor/firmware_mnt`, `/odm`, `/tmp/vndk33`, `/decrypt_se`, `/vendor`, `/system_root`, `/decrypt`) before flashing.
- **Keep stock `dm3q` `5.15.151` kernel:** Do NOT swap with `dm1q`'s `5.15.184` kernel (`vermagic` mismatch breaks modules).

---

## 6. Evolution X + KernelSU Step-by-Step Guide

### Step A: Run Read-Only Android Probe (Before Flashing)
Never reads or prints key bytes, handles, or PINs:

```sh
# Via PC ADB (booted Android with KernelSU root):
./scripts/dm3q_live_check.sh android-probe

# Or print standalone Termux script and run as root on phone:
./scripts/dm3q_live_check.sh android-probe --print
```

**How to read the result:**
- If `/vendor/bin/hermesd: present`, `init.svc.hermesd=running`, `.weaver_support=present`, and `spblob counts: weaver>=1` → **Weaver-backed CE unlock is supported out of the box.**
- If an unofficial EvoX build stripped `hermesd` (`weaver=0`) → Layer 1+2 (Metadata + DE) will unlock, while Layer 3 (CE PIN/Pattern) will require Gatekeeper support in `de_keyinstall`.

### Step B: Mandatory Backups (via KernelSU `su`)

```sh
su -c "dd if=/dev/block/by-name/recovery of=/sdcard/Download/recovery_backup_dm3q.img bs=4M && sync"
su -c "tar -C /metadata -czf /sdcard/Download/metadata_key_backup_dm3q.tar.gz vold/metadata_encryption/key sec_backup/metadata_encryption/key 2>/dev/null || tar -C /metadata -czf /sdcard/Download/metadata_key_backup_dm3q.tar.gz vold/metadata_encryption/key"
```

*(Copy `metadata_key_backup_dm3q.tar.gz` off the device to private storage; NEVER share or commit it.)*

### Step C: Flash (KernelSU Root Is Preserved)
Flashing `recovery` (`109,051,904` B) does **not** touch `boot` (`100,663,296` B) or `init_boot` (`8,388,608` B):

- **Direct via KernelSU (`su`):**
  ```sh
  su -c "dd if=/sdcard/Download/recovery_twrp_unofficial_decrypt_dm3q.img of=/dev/block/by-name/recovery bs=4M && sync"
  su -c "reboot recovery"
  ```
- **Or Odin (Download Mode → AP slot):** Load `twrp_unofficial_decrypt_dm3q.tar.md5` (disable **Auto Reboot**, then `Power + Vol Down` → immediately `Power + Vol Up` with USB connected).

### Step D: Verify Post-Decrypt & Teardown
- Run `./scripts/dm3q_live_check.sh preflight` and `backup-metadata` on fresh recovery boot.
- Trigger decrypt and inspect `/tmp/decrypt.log` against the checklist in [docs/DM3Q_PORT.md](docs/DM3Q_PORT.md).
- Run `vendor_teardown` and `./scripts/dm3q_live_check.sh verify-post-decrypt <backup_dir>` to confirm `/metadata` SHA-256 hashes are untouched.
- Reboot to **System** and confirm Evolution X + KernelSU boot cleanly.

*(Tip: Disable "Update recovery" in ROM updater settings if you want OTA updates to keep TWRP installed.)*

---

## 7. Rebuilding Locally on PC (Linux / WSL2)

```bash
git clone https://github.com/Akramx15/carbon-twrp-dm3q.git
cd carbon-twrp-dm3q
git checkout feat/dm3q-s23-ultra

# Place Magisk v30.7 magiskboot at tools/magiskboot (chmod +x)
# Place stock dm3q TWRP recovery.img at prebuilt/recovery_stock_twrp_dm3q.img
#   (extracted recovery.img.lz4 from twrp-dm3q-20250421-2216.img.tar,
#    tar MD5: d50b05a12936ca690af4a8398c5c5d6f,
#    img SHA-256: 8aae7757700fee8b6e5ae49df581ee622db13b8ccb7feec04c133b9e1a16a1c7)

./build.sh --device dm3q --variant all --tar
./scripts/test_dm3q_port.sh
(cd out && sha256sum -c SHA256SUMS.txt)
```

---

## 8. Open Items & Notes for Future Sessions

1. **Physical `SM-S918B` validation:** Still pending; paste `/tmp/decrypt.log` and `android-probe` output if troubleshooting anything on hardware.
2. **Gatekeeper-only CE fallback (only if needed):** If the user's specific EvoX ROM stripped `hermesd` (no `.weaver` files), `src/de_keyinstall/de_keyinstall.cpp` will need a Gatekeeper CE unlock path recompiled with the Android NDK (NDK was not preinstalled in the cloud VM).
3. **Pre-existing upstream XML typo:** Stock `dm3q` ramdisk contains `twres/languages/de.xml:706` (`name="install_reboot"version="2"`). It is not injected by our build scripts and was intentionally left untouched.
