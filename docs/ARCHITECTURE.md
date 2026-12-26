# Architecture — Android 17 / One UI 9 Decryption on `dm1q`

This document summarizes how the 3-layer decryption stack works on the **Samsung Galaxy S23 Base (`dm1q` / `SM-S911B`, A-only, `S911BXXSAGZL3`)** inside a TWRP 12.1 base ramdisk.

---

## Boot Flow (Locked by Default)

`init.recovery.qcom.rc` imports `init.recovery.{carbon,twrp}_decrypt.rc`. On boot, **`twrp.decrypt.run` is NOT set**, so:
- `/data` stays encrypted.
- `/vendor`, `/system`, `/system_ext`, and `/odm` remain unmounted and free for flashing or backups.

Decrypt starts **on demand** only when triggered by:
- The user via **Decrypt Data** (`/system/bin/password "<credential>"`), or
- An OTA script via `/system/bin/{carbon,twrp}_ota_prep`.

---

## The 3 Decryption Layers

### Layer 0 — Environment Bootstrap (`decrypt.sh` + `hal_run.sh`)
1. Mounts `/metadata` (`ext4`), `/vendor` (`ro`), `/decrypt` (`system`, `ro`), `/odm` (`ro` — breaks the `/odm/etc/vintf/manifest.xml` symlink loop), and `/decrypt_se` (`system_ext`, `ro`).
2. Extracts and loop-mounts `com.android.vndk.v33.apex` into `/tmp/vndk33`, populating 10 version-matched symlinks in `/tmp/km_shims` (`chmod 0755` because `init` runs with `umask 0077`).
3. Unmounts any shadowed `/vendor/firmware_mnt`, then mounts `apnhlos` (`vfat`, `uid=0,gid=1000,fmask=337,dmask=227`) to expose the split trustlet `skeymast.mdt` + `.b00..b08`.
4. Builds a VINTF overlay in `/tmp/vintf_src` bound over `/vendor/etc/vintf`:
   - Promotes `manifest_kalama.xml` → `manifest.xml`.
   - Strips HIDL StrongBox (`@4.0::IKeymasterDevice/strongbox`) so `keystore2` does not hang/abort waiting for StrongBox in recovery.
5. Hands `/dev/binder` and `/dev/hwbinder` to `GZL3`'s own `servicemanager` and `hwservicemanager`.
6. Starts `apexservice_stub`, `qseecomd`, `android.hardware.security.keymint-service` (with `LD_PRELOAD` of `libicu_stub.so` and `android.hardware.security.keymint-V1-ndk.so`), `keystore2`, and `vold`.
   - Note: `dm1q` is **A-only**, so `decrypt-bootctl` is omitted.

### Layer 1 — Metadata Encryption (`dm-default-key`)
1. **Before** calling `vdc cryptfs mountFstab`, captures an exact snapshot of:
   - `/metadata/vold/metadata_encryption/key`
   - `/metadata/sec_backup/metadata_encryption/key`
   into `/metadata/_pristine_metakey`.
2. Mounts `/data` (`f2fs`, `inlinecrypt`, `wrappedkey_v0`).
3. **Always** restores `/metadata/_pristine_metakey` before `decrypt.sh` exits so upgraded blobs or changed ROT values can never cause an Android bootloop.

### Layer 2 — FBE Device-Encrypted (DE) Keys (`de_keyinstall`, Pass 1)
1. Connects to `IKeyMintDevice/default` (V1 NDK AIDL stub, wire-compatible with the device's KeyMint service).
2. Unwraps the systemwide DE key (`/data/unencrypted/key`) and user-0 DE key (`/data/misc/vold/user_keys/de/0`), performing `upgradeKey` **in-memory only** (never persisted to disk).
3. Installs ephemeral hardware-wrapped keys via `FS_IOC_ADD_ENCRYPTION_KEY` (`ADD_KEY_FLAG_HW_WRAPPED`).
4. Bind-mounts `/data/misc/keystore/persistent.sqlite` to a `tmpfs` copy while recovery `keystore2` runs.
5. Checks `/data/vendor/gatekeeper/.weaver_support` / `.coldboot`: **only if present**, starts `hermesd` (preventing accidental eSE Weaver factory reset).

### Layer 3 — FBE Credential-Encrypted (CE) Key (`de_keyinstall`, Pass 2 + `weaver_hidl_read`)
1. On `dm1q`, `hermesd` registers **HIDL `android.hardware.weaver@1.0::IWeaver/default`** on `/dev/hwbinder` (unlike `pa1q`, which uses AIDL).
2. `de_keyinstall` falls back to the pure-C helper `weaver_hidl_read` (no C++ ABI dependency) to read the protector's Weaver slot using `personalizedHash("weaver-key", stretchedLskf)`.
3. Supports empty LSKF, **PIN**, **Password**, and **3×3 Pattern** (via `scryptStretch`).
4. Unwraps the Synthetic Password (outer KeyMint GCM + inner software GCM), derives `fbe-key` via NIST SP800-108 HMAC-SHA256, decrypts `ce/0/current/encrypted_key`, converts to an ephemeral wrapped key, and installs it into the kernel keyring.
5. Caches the SP in `/tmp/.ce_sp` (`tmpfs`, `0600`, wiped on reboot) for fast remounts during the same recovery session.
6. Bind-mounts `/data/media/0` to `/sdcard` and `"/Internal Storage"`.

---

## Unified Teardown (`vendor_teardown`)

Setting `twrp.decrypt.vendor_teardown=1` cleanly stops all 7 decrypt daemons (`decrypt-hermes`, `decrypt-keymint`, `decrypt-qseecomd`, `decrypt-vold`, `decrypt-keystore2`, `decrypt-apexservice`, `decrypt-hwservicemanager`) and unmounts nested mounts in order (`/vendor/etc/vintf`, `/vendor/firmware_mnt`, `/odm`, `/tmp/vndk33`, `/decrypt_se`, `/vendor`, `/system_root`, `/decrypt`) while leaving `/data` mounted and keys active in the keyring.
