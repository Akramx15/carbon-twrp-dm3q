# How to Build & Implement on a Stock TWRP `.img`

This guide walks through turning a **stock TWRP `recovery.img`** for Samsung Galaxy S23 Base (`dm1q` / `SM-S911B`) into a modded **TWRP Carbon** or **TWRP Unofficial with Decrypt** image.

---

## 1. Prerequisites

### Required
- Linux (or WSL2) with `bash`
- **`magiskboot`** (from Magisk) — either in `PATH`, placed at `tools/magiskboot`, or passed with `--magiskboot <path>`

### Optional
- **Python 3 + Pillow (`pip install pillow`)** — only needed if you regenerate the Full-OLED PNGs with `--regen-images`
- **Android NDK r27c** — only needed if you recompile the native binaries in `src/` (ready-to-use `aarch64` binaries are already included in `prebuilt/bin/`)

---

## 2. Place the Base Stock TWRP Image

Put your original `dm1q` TWRP `recovery.img` (without decrypt) at:

```text
prebuilt/recovery_stock_twrp_dm1q.img
```

*(Or leave it anywhere and pass `--stock-img /path/to/your/recovery.img`.)*

> **Note:** `prebuilt/*.img` and `out/` are git-ignored so large binary images are never committed.

---

## 3. Native Binaries (`prebuilt/bin/` vs compiling `src/`)

Both build scripts automatically look for each native binary in `out/<name>` first, falling back to `prebuilt/bin/<name>`:

| Binary | Purpose |
| --- | --- |
| `libicu_stub.so` | Exports `ucol_setStrength_android` + weak `sqlite3_changes64` for Android 17 `libsqlite.so` / `keystore2` |
| `apexservice_stub` | Minimal `android.apex.IApexService` stub for `vold` / `keystore2` |
| `de_keyinstall` | Keyring-only DE + CE key installer (PIN / Password / 3×3 Pattern) |
| `weaver_hidl_read` | Pure-C `/dev/hwbinder` client for `android.hardware.weaver@1.0::IWeaver/default` |

If you modify any file under `src/`, compile the updated binary with Android NDK r27c (`aarch64-linux-android35-clang`) and drop it into `out/` (or update `prebuilt/bin/`).

---

## 4. Regenerate Full-OLED Assets (Optional)

Pre-generated PNGs are already committed in `twres/images_carbon/`, `twres/images_stock/`, and `variants/unofficial/twres/images_oled/`. To regenerate them:

```bash
python3 scripts/gen_carbon_images.py       # Carbon OLED set (66 PNGs)
python3 scripts/gen_unofficial_images.py   # Unofficial OLED set (66 PNGs)
```

Or simply pass `--regen-images` to `./build.sh`.

---

## 5. Build the Modded Recovery Image

Use `./build.sh` from the repository root:

```bash
# 1) Build BOTH images with default settings
./build.sh

# 2) Build TWRP Carbon (Full OLED + Carbon OTA)
./build.sh --variant carbon --theme carbon --ota carbon

# 3) Build TWRP Carbon booting into Stock TeamWin theme by default
./build.sh --variant carbon --theme stock --ota carbon

# 4) Build TWRP Unofficial with Decrypt (Full OLED + Generic OTA)
./build.sh --variant unofficial --theme oled --ota generic

# 5) Build TWRP Unofficial booting into Stock TeamWin theme, without OTA script
./build.sh --variant unofficial --theme stock --ota none

# 6) Custom stock image and magiskboot location
./build.sh --variant all \
  --stock-img /path/to/twrp_stock_dm1q.img \
  --magiskboot /path/to/magiskboot
```

### What happens under the hood (`magiskboot` repack)
1. Unpacks the stock `recovery.img` (`HEADER_VER=2`, `lz4_legacy` ramdisk).
2. Injects `init.recovery.qcom.rc` + `init.recovery.{carbon,twrp}_decrypt.rc` (`0750`).
3. Injects shell scripts + native binaries into `system/bin/` (`0755`) and `libicu_stub.so` into `system/lib64/` (`0644`).
4. Injects UI XMLs (`ui.xml`, `portrait.xml`, `splash.xml`), languages (`en.xml`, `pt_BR.xml`), and both theme variants (`*_carbon`/`*_oled` + `*_stock`) into `twres/`.
5. Sets the active `twres/images/` folder to match `--theme`, while keeping both PNG directories for live toggling.
6. Injects `carbon_ota_prep`, `twrp_ota_prep`, or neither according to `--ota`.
7. Repacks to `out/recovery_carbon_dm1q.img` or `out/recovery_twrp_unofficial_decrypt_dm1q.img`.
8. Verifies the image fits within the `dm1q` recovery partition (`<= 109051904` bytes) and confirms all critical entries exist inside `ramdisk.cpio`.

---

## 6. Offline Verification

Before flashing, `./build.sh` automatically prints the output SHA-256 and runs `magiskboot cpio exists` on every critical entry. You can also run extra checks:

```bash
# Check shell scripts syntax
bash -n build.sh scripts/build_recovery.sh scripts/build_unofficial_recovery.sh
sh -n scripts/decrypt.sh scripts/hal_run.sh scripts/password scripts/carbon_ota_prep
sh -n variants/unofficial/scripts/decrypt.sh variants/unofficial/scripts/twrp_ota_prep

# Check image size <= 109051904 bytes
stat -c%s out/recovery_carbon_dm1q.img
stat -c%s out/recovery_twrp_unofficial_decrypt_dm1q.img
```

---

## 7. Flashing Safely & First-Boot Verification

> **Safety First:** Keep a copy of your stock TWRP image (`recovery_stock_twrp_dm1q.img`) handy before flashing.

### Option A — Flash inside existing TWRP
1. Push the `.img` to `/tmp/` or Internal Storage.
2. Go to **Install → Install Image → select the `.img` → Recovery → Swipe to confirm Flash**.
3. Reboot to Recovery.

### Option B — Flash via `adb` inside Recovery
```bash
adb push out/recovery_twrp_unofficial_decrypt_dm1q.img /tmp/recovery.img
adb shell "dd if=/tmp/recovery.img of=/dev/block/bootdevice/by-name/recovery bs=4M && sync"
adb reboot recovery
```

### Option C — Flash via Odin (`.tar`)
```bash
cp out/recovery_twrp_unofficial_decrypt_dm1q.img recovery.img
tar -H ustar -c recovery.img > twrp_unofficial_decrypt_dm1q.tar
rm recovery.img
```
Flash the `.tar` in Odin's **AP** slot.

### Expected Behavior on First Boot
- Boots **locked by default** (`/vendor` and `/system` stay free, `/data` stays encrypted).
- Manual decrypt: **Mount → Decrypt Data** (or **Advanced → Decrypt Data (PIN / Password)**), enter your PIN/Password or switch to **Pattern** (3×3), wait a few seconds until the console prints `UNLOCKED! /data and /sdcard are ready. Tap Done.`.
- Before flashing `/vendor` or `/system` manually after decrypting, run **Advanced → Teardown Vendor (Before Flash)** to release all mounts cleanly (zero `EBUSY`).
- Reboot to Android normally to verify `/metadata` integrity is untouched.
