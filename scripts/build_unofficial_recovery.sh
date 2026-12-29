#!/usr/bin/env bash
# TWRP Unofficial with Decrypt (sm8550: dm1q/dm3q) - Repack stock TWRP recovery.img with One UI 9 decrypt stack
# + Full-OLED UI (TeamWin branding, live toggle to Stock TeamWin) + generic OTA prep/overlay.
#
# Optional environment variables:
#   DEVICE                 dm1q | dm3q (default: dm1q)
#   MAGISKBOOT             Path to magiskboot binary (auto-detected if unset)
#   STOCK_IMG              Base stock TWRP recovery.img (default: prebuilt/recovery_stock_twrp_<DEVICE>.img)
#   OUT_IMG                Output image path (default: out/recovery_twrp_unofficial_decrypt_<DEVICE>.img)
#   OUT_TAR                Output Odin AP .tar path (default: out/twrp_unofficial_decrypt_<DEVICE>.tar)
#   DEFAULT_THEME          oled | stock (default: oled)
#   OTA_MODE               generic | carbon | none (default: generic)
#   PACK_TAR               1 to also write Odin AP-slot .tar containing recovery.img (default: 0)
#   ALLOW_DEVICE_MISMATCH  1 to bypass prop.default device check (default: 0)
set -euo pipefail

PROJ="$(cd "$(dirname "$0")/.." && pwd)"
VAR="$PROJ/variants/unofficial"
DEVICE="${DEVICE:-dm1q}"
case "$DEVICE" in
    dm1q|dm3q) RECOVERY_LIMIT=109051904 ;;
    *) echo "FATAL: invalid DEVICE='$DEVICE' (expected: dm1q|dm3q)"; exit 1 ;;
esac

STOCK_IMG="${STOCK_IMG:-$PROJ/prebuilt/recovery_stock_twrp_${DEVICE}.img}"
OUT_IMG="${OUT_IMG:-$PROJ/out/recovery_twrp_unofficial_decrypt_${DEVICE}.img}"
OUT_TAR="${OUT_TAR:-$PROJ/out/twrp_unofficial_decrypt_${DEVICE}.tar}"
DEFAULT_THEME="${DEFAULT_THEME:-oled}"
OTA_MODE="${OTA_MODE:-generic}"
PACK_TAR="${PACK_TAR:-0}"
ALLOW_DEVICE_MISMATCH="${ALLOW_DEVICE_MISMATCH:-0}"
STAGE="/tmp/build_recovery_twrp_unofficial_${DEVICE}"

case "$DEFAULT_THEME" in
    oled|stock) ;;
    *) echo "FATAL: invalid DEFAULT_THEME='$DEFAULT_THEME' (expected: oled|stock)"; exit 1 ;;
esac

case "$OTA_MODE" in
    generic|carbon|none) ;;
    *) echo "FATAL: invalid OTA_MODE='$OTA_MODE' (expected: generic|carbon|none)"; exit 1 ;;
esac

case "$PACK_TAR" in
    0|1) ;;
    *) echo "FATAL: invalid PACK_TAR='$PACK_TAR' (expected: 0|1)"; exit 1 ;;
esac

resolve_magiskboot() {
    if [ -n "${MAGISKBOOT:-}" ] && [ -x "$MAGISKBOOT" ]; then
        echo "$MAGISKBOOT"; return 0
    fi
    if command -v magiskboot >/dev/null 2>&1; then
        command -v magiskboot; return 0
    fi
    if [ -x "$PROJ/tools/magiskboot" ]; then
        echo "$PROJ/tools/magiskboot"; return 0
    fi
    local sibling="$PROJ/../Un1ca_Carbon/carbon_ours/kernel_engine/tools/magiskboot"
    if [ -x "$sibling" ]; then
        echo "$sibling"; return 0
    fi
    echo "FATAL: magiskboot not found. Place it in tools/magiskboot, add to PATH, or pass --magiskboot <path>." >&2
    exit 1
}

resolve_bin() {
    local name="$1"
    if [ -s "$PROJ/out/$name" ]; then
        echo "$PROJ/out/$name"
    elif [ -s "$PROJ/prebuilt/bin/$name" ]; then
        echo "$PROJ/prebuilt/bin/$name"
    else
        echo "FATAL: missing native binary $name (checked out/ and prebuilt/bin/)" >&2
        exit 1
    fi
}

check_avb_footer() {
    local img="$1"
    local limit="$2"
    if ! command -v python3 >/dev/null 2>&1; then
        echo "WARN: python3 not available; skipping AVBf footer inspection"
        return 0
    fi
    python3 - "$img" "$limit" <<'PY'
import struct, sys

path = sys.argv[1]
limit = int(sys.argv[2])
with open(path, "rb") as f:
    data = f.read()

sz = len(data)
if sz < 64:
    print("FATAL: output image smaller than 64 bytes", file=sys.stderr)
    sys.exit(1)

footer_off = sz - 64
magic, maj, min_, orig_sz, vb_off, vb_sz = struct.unpack(">4sIIQQQ", data[footer_off:footer_off + 36])
if magic != b"AVBf":
    print(f"WARN: AVBf footer not found at 0x{footer_off:x} (found {magic!r})")
    sys.exit(0)

vb_end = vb_off + vb_sz
headroom = footer_off - vb_end
has_avb0 = vb_off + 4 <= sz and data[vb_off:vb_off + 4] == b"AVB0"
has_se = b"SEANDROIDENFORCE" in data[:vb_off]
print(f"AVBf v{maj}.{min_} at 0x{footer_off:x}: orig_sz=0x{orig_sz:x} ({orig_sz}), vb_off=0x{vb_off:x}, vb_sz=0x{vb_sz:x}, vb_end=0x{vb_end:x}, AVB0={'yes' if has_avb0 else 'NO'}, SEANDROIDENFORCE={'yes' if has_se else 'no'}")
print(f"Headroom before AVBf: {headroom} bytes ({headroom / (1024 * 1024):.2f} MiB) within limit {limit} bytes")
if vb_end > footer_off:
    print("FATAL: vbmeta overlaps AVBf footer!", file=sys.stderr)
    sys.exit(1)
if not has_avb0:
    print("WARN: AVB0 magic not found at vb_off", file=sys.stderr)
PY
}

MAGISKBOOT="$(resolve_magiskboot)"
BIN_ICU="$(resolve_bin libicu_stub.so)"
BIN_APEX="$(resolve_bin apexservice_stub)"
BIN_DE="$(resolve_bin de_keyinstall)"
BIN_WEAVER="$(resolve_bin weaver_hidl_read)"

echo "=== TWRP Unofficial with Decrypt Build ==="
echo "  PROJ:          $PROJ"
echo "  DEVICE:        $DEVICE"
echo "  RECOVERY_LIMIT:$RECOVERY_LIMIT"
echo "  MAGISKBOOT:    $MAGISKBOOT"
echo "  STOCK_IMG:     $STOCK_IMG"
echo "  OUT_IMG:       $OUT_IMG"
echo "  DEFAULT_THEME: $DEFAULT_THEME"
echo "  OTA_MODE:      $OTA_MODE"
echo "  PACK_TAR:      $PACK_TAR"

for f in \
    "$STOCK_IMG" \
    "$VAR/scripts/hal_run.sh" \
    "$VAR/scripts/decrypt.sh" \
    "$VAR/scripts/run_de_keyinstall.sh" \
    "$VAR/scripts/password" \
    "$VAR/scripts/twrp_theme" \
    "$VAR/scripts/twrp_teardown_ui" \
    "$VAR/scripts/init.recovery.twrp_decrypt.rc" \
    "$VAR/scripts/init.recovery.qcom.rc" \
    "$PROJ/scripts/recovery.fstab.sm8550" \
    "$VAR/twres/ui_oled.xml" \
    "$VAR/twres/ui_stock.xml" \
    "$VAR/twres/splash_oled.xml" \
    "$VAR/twres/splash_stock.xml" \
    "$VAR/twres/portrait_oled.xml" \
    "$VAR/twres/portrait_stock.xml" \
    "$VAR/twres/languages/en_oled.xml" \
    "$VAR/twres/languages/en_stock.xml" \
    "$VAR/twres/languages/pt_BR_oled.xml" \
    "$VAR/twres/languages/pt_BR_stock.xml"; do
    test -s "$f" || { echo "FATAL: missing or empty $f"; exit 1; }
done

test -d "$VAR/twres/images_oled" || { echo "FATAL: missing $VAR/twres/images_oled"; exit 1; }
test -d "$PROJ/twres/images_stock" || { echo "FATAL: missing $PROJ/twres/images_stock"; exit 1; }

mkdir -p "$(dirname "$OUT_IMG")"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cd "$STAGE"

echo "=== 1. Unpack stock recovery.img ==="
"$MAGISKBOOT" unpack "$STOCK_IMG"

echo "=== 1b. Pre-pack safety assertions ($DEVICE) ==="
test -s "$STAGE/dtb" || { echo "FATAL: unpacked dtb missing or empty"; exit 1; }
test -s "$STAGE/recovery_dtbo" || { echo "FATAL: unpacked recovery_dtbo missing or empty"; exit 1; }
echo "  OK: dtb ($(stat -c%s "$STAGE/dtb") bytes), recovery_dtbo ($(stat -c%s "$STAGE/recovery_dtbo") bytes)"

# Work on a copy so ramdisk.cpio is not rewritten before packing.
CHECK_CPIO="$STAGE/ramdisk_check.cpio"
cp "$STAGE/ramdisk.cpio" "$CHECK_CPIO"

rm -f "$STAGE/prop.default"
if "$MAGISKBOOT" cpio "$CHECK_CPIO" "exists prop.default" >/dev/null 2>&1; then
    "$MAGISKBOOT" cpio "$CHECK_CPIO" "extract prop.default $STAGE/prop.default" >/dev/null
elif "$MAGISKBOOT" cpio "$CHECK_CPIO" "exists default.prop" >/dev/null 2>&1; then
    "$MAGISKBOOT" cpio "$CHECK_CPIO" "extract default.prop $STAGE/prop.default" >/dev/null
fi

if [ -s "$STAGE/prop.default" ]; then
    if grep -qE "^(ro\.product\..*device|ro\.build\.product)=${DEVICE}$" "$STAGE/prop.default"; then
        echo "  OK: base image prop.default matches device '$DEVICE'"
    elif [ "$ALLOW_DEVICE_MISMATCH" = "1" ]; then
        echo "  WARN: prop.default does not match '$DEVICE', continuing (ALLOW_DEVICE_MISMATCH=1)"
    else
        echo "FATAL: base image device mismatch (expected '$DEVICE'):" >&2
        grep -E "^(ro\.product\..*device|ro\.build\.product)=" "$STAGE/prop.default" >&2 || true
        exit 1
    fi
elif [ "$ALLOW_DEVICE_MISMATCH" = "1" ]; then
    echo "  WARN: prop.default/default.prop missing, continuing (ALLOW_DEVICE_MISMATCH=1)"
else
    echo "FATAL: could not extract prop.default or default.prop from stock ramdisk" >&2
    exit 1
fi

for req in system/bin/toybox twres/fonts/RobotoCondensed-Regular.ttf twres/fonts/DroidSansMono.ttf; do
    "$MAGISKBOOT" cpio "$CHECK_CPIO" "exists $req" >/dev/null 2>&1 \
        && echo "  OK: base $req" \
        || { echo "FATAL: missing required base entry '$req' in stock ramdisk" >&2; exit 1; }
done
if "$MAGISKBOOT" cpio "$CHECK_CPIO" "exists system/bin/resetprop" >/dev/null 2>&1; then
    echo "  OK: base system/bin/resetprop"
elif "$MAGISKBOOT" cpio "$CHECK_CPIO" "exists sbin/resetprop" >/dev/null 2>&1; then
    echo "  OK: base sbin/resetprop"
else
    echo "FATAL: missing required resetprop (checked system/bin/resetprop and sbin/resetprop)" >&2
    exit 1
fi
rm -f "$CHECK_CPIO" "$STAGE/prop.default"

echo "=== 2. Build magiskboot cpio command list ==="
CMDS=(
    "add 0750 init.recovery.qcom.rc $VAR/scripts/init.recovery.qcom.rc"
    "add 0750 init.recovery.twrp_decrypt.rc $VAR/scripts/init.recovery.twrp_decrypt.rc"
    "add 0644 system/etc/recovery.fstab $PROJ/scripts/recovery.fstab.sm8550"
    "add 0755 system/bin/hal_run.sh $VAR/scripts/hal_run.sh"
    "add 0755 system/bin/decrypt.sh $VAR/scripts/decrypt.sh"
    "add 0755 system/bin/run_de_keyinstall.sh $VAR/scripts/run_de_keyinstall.sh"
    "add 0755 system/bin/password $VAR/scripts/password"
    "add 0755 system/bin/twrp_theme $VAR/scripts/twrp_theme"
    "add 0755 system/bin/twrp_teardown_ui $VAR/scripts/twrp_teardown_ui"
    "add 0755 system/bin/apexservice_stub $BIN_APEX"
    "add 0755 system/bin/de_keyinstall $BIN_DE"
    "add 0755 system/bin/weaver_hidl_read $BIN_WEAVER"
    "add 0644 system/lib64/libicu_stub.so $BIN_ICU"
    "add 0644 twres/ui.xml $VAR/twres/ui_${DEFAULT_THEME}.xml"
    "add 0644 twres/ui_oled.xml $VAR/twres/ui_oled.xml"
    "add 0644 twres/ui_stock.xml $VAR/twres/ui_stock.xml"
    "add 0644 twres/splash.xml $VAR/twres/splash_${DEFAULT_THEME}.xml"
    "add 0644 twres/splash_oled.xml $VAR/twres/splash_oled.xml"
    "add 0644 twres/splash_stock.xml $VAR/twres/splash_stock.xml"
    "add 0644 twres/portrait.xml $VAR/twres/portrait_${DEFAULT_THEME}.xml"
    "add 0644 twres/portrait_oled.xml $VAR/twres/portrait_oled.xml"
    "add 0644 twres/portrait_stock.xml $VAR/twres/portrait_stock.xml"
    "add 0644 twres/languages/en.xml $VAR/twres/languages/en_${DEFAULT_THEME}.xml"
    "add 0644 twres/languages/en_oled.xml $VAR/twres/languages/en_oled.xml"
    "add 0644 twres/languages/en_stock.xml $VAR/twres/languages/en_stock.xml"
    "add 0644 twres/languages/pt_BR.xml $VAR/twres/languages/pt_BR_${DEFAULT_THEME}.xml"
    "add 0644 twres/languages/pt_BR_oled.xml $VAR/twres/languages/pt_BR_oled.xml"
    "add 0644 twres/languages/pt_BR_stock.xml $VAR/twres/languages/pt_BR_stock.xml"
    "mkdir 0755 twres/images_oled"
    "mkdir 0755 twres/images_stock"
)

if [ "$OTA_MODE" = "generic" ]; then
    test -s "$VAR/scripts/twrp_ota_prep" || { echo "FATAL: missing variants/unofficial/scripts/twrp_ota_prep"; exit 1; }
    CMDS+=("add 0755 system/bin/twrp_ota_prep $VAR/scripts/twrp_ota_prep")
elif [ "$OTA_MODE" = "carbon" ]; then
    test -s "$PROJ/scripts/carbon_ota_prep" || { echo "FATAL: missing scripts/carbon_ota_prep"; exit 1; }
    CMDS+=("add 0755 system/bin/carbon_ota_prep $PROJ/scripts/carbon_ota_prep")
fi

# Live twres/images/ matches DEFAULT_THEME; both images_oled/ and images_stock/ are always kept for live toggling.
LIVE_IMG_DIR="$VAR/twres/images_oled"
[ "$DEFAULT_THEME" = "stock" ] && LIVE_IMG_DIR="$PROJ/twres/images_stock"
for img in "$LIVE_IMG_DIR/"*; do
    [ -f "$img" ] || continue
    base="$(basename "$img")"
    CMDS+=("add 0644 twres/images/$base $img")
done

for img in "$VAR/twres/images_oled/"*; do
    [ -f "$img" ] || continue
    base="$(basename "$img")"
    CMDS+=("add 0644 twres/images_oled/$base $img")
done

for img in "$PROJ/twres/images_stock/"*; do
    [ -f "$img" ] || continue
    base="$(basename "$img")"
    CMDS+=("add 0644 twres/images_stock/$base $img")
done

echo "=== 3. Inject ${#CMDS[@]} entries into ramdisk.cpio ==="
"$MAGISKBOOT" cpio ramdisk.cpio "${CMDS[@]}"

echo "=== 4. Repack -> $OUT_IMG ==="
"$MAGISKBOOT" repack "$STOCK_IMG" "$OUT_IMG"
IMG_SZ=$(stat -c%s "$OUT_IMG")
echo "Repacked size: $IMG_SZ bytes (limit: $RECOVERY_LIMIT bytes)"
test "$IMG_SZ" -le "$RECOVERY_LIMIT" || { echo "FATAL: image exceeds recovery partition size!"; exit 1; }
[ "$IMG_SZ" -eq "$RECOVERY_LIMIT" ] || echo "WARN: output size ($IMG_SZ) is not padded to RECOVERY_LIMIT ($RECOVERY_LIMIT)"
check_avb_footer "$OUT_IMG" "$RECOVERY_LIMIT"
sha256sum "$OUT_IMG"

echo "=== 5. Verify repacked image ==="
VDIR="$STAGE/verify"
mkdir -p "$VDIR"
cd "$VDIR"
"$MAGISKBOOT" unpack "$OUT_IMG" >/dev/null
VERIFY_LIST=(
    init.recovery.qcom.rc
    init.recovery.twrp_decrypt.rc
    system/etc/recovery.fstab
    system/bin/hal_run.sh
    system/bin/decrypt.sh
    system/bin/run_de_keyinstall.sh
    system/bin/twrp_theme
    system/bin/twrp_teardown_ui
    system/bin/password
    system/bin/apexservice_stub
    system/bin/de_keyinstall
    system/bin/weaver_hidl_read
    system/lib64/libicu_stub.so
    twres/ui.xml
    twres/ui_oled.xml
    twres/ui_stock.xml
    twres/splash.xml
    twres/splash_oled.xml
    twres/splash_stock.xml
    twres/portrait.xml
    twres/portrait_oled.xml
    twres/portrait_stock.xml
    twres/languages/en.xml
    twres/languages/en_oled.xml
    twres/languages/en_stock.xml
    twres/languages/pt_BR.xml
    twres/languages/pt_BR_oled.xml
    twres/languages/pt_BR_stock.xml
    twres/images/main_button.png
    twres/images/logo.png
    twres/images/splashlogo.png
    twres/images/splashteamwin.png
    twres/images_oled/main_button.png
    twres/images_stock/main_button.png
)
if [ "$OTA_MODE" = "generic" ]; then
    VERIFY_LIST+=(system/bin/twrp_ota_prep)
elif [ "$OTA_MODE" = "carbon" ]; then
    VERIFY_LIST+=(system/bin/carbon_ota_prep)
fi
if [ "$DEFAULT_THEME" = "oled" ]; then
    VERIFY_LIST+=(twres/images/icon_install.png twres/images/icon_ota.png)
fi

for entry in "${VERIFY_LIST[@]}"; do
    "$MAGISKBOOT" cpio ramdisk.cpio "exists $entry" && echo "  OK: $entry" || { echo "  MISSING: $entry"; exit 1; }
done

if [ "$PACK_TAR" = "1" ]; then
    echo "=== 6. Pack Odin AP tar & tar.md5 -> $OUT_TAR ==="
    mkdir -p "$(dirname "$OUT_TAR")"
    rm -rf "$STAGE/tar"
    mkdir -p "$STAGE/tar"
    cp "$OUT_IMG" "$STAGE/tar/recovery.img"
    tar -H ustar -C "$STAGE/tar" -cf "$OUT_TAR" recovery.img
    rm -rf "$STAGE/tar"
    echo "Packed tar: $(stat -c%s "$OUT_TAR") bytes"
    sha256sum "$OUT_TAR"

    OUT_TAR_MD5="${OUT_TAR}.md5"
    cp "$OUT_TAR" "$OUT_TAR_MD5"
    (cd "$(dirname "$OUT_TAR")" && md5sum "$(basename "$OUT_TAR")") >> "$OUT_TAR_MD5"
    echo "Packed tar.md5: $(stat -c%s "$OUT_TAR_MD5") bytes"
    sha256sum "$OUT_TAR_MD5"
fi

echo "=== BUILD COMPLETE: $OUT_IMG ==="
