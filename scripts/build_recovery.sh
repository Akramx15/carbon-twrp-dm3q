#!/usr/bin/env bash
# TWRP Carbon (dm1q) - Repack stock TWRP recovery.img with GZL3 decrypt stack + Full-OLED Carbon UI.
# Preserves full stock theme (XML + 57 PNGs) alongside Carbon theme for live toggling.
#
# Optional environment variables:
#   MAGISKBOOT     Path to magiskboot binary (auto-detected if unset)
#   STOCK_IMG      Base stock TWRP recovery.img (default: prebuilt/recovery_stock_twrp_dm1q.img)
#   OUT_IMG        Output image path (default: out/recovery_carbon_dm1q.img)
#   DEFAULT_THEME  carbon | stock (default: carbon)
#   OTA_MODE       carbon | generic | none (default: carbon)
set -euo pipefail

PROJ="$(cd "$(dirname "$0")/.." && pwd)"
STOCK_IMG="${STOCK_IMG:-$PROJ/prebuilt/recovery_stock_twrp_dm1q.img}"
OUT_IMG="${OUT_IMG:-$PROJ/out/recovery_carbon_dm1q.img}"
DEFAULT_THEME="${DEFAULT_THEME:-carbon}"
OTA_MODE="${OTA_MODE:-carbon}"
STAGE="/tmp/build_recovery_carbon_dm1q"

case "$DEFAULT_THEME" in
    carbon|stock) ;;
    *) echo "FATAL: invalid DEFAULT_THEME='$DEFAULT_THEME' (expected: carbon|stock)"; exit 1 ;;
esac

case "$OTA_MODE" in
    carbon|generic|none) ;;
    *) echo "FATAL: invalid OTA_MODE='$OTA_MODE' (expected: carbon|generic|none)"; exit 1 ;;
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

MAGISKBOOT="$(resolve_magiskboot)"
BIN_ICU="$(resolve_bin libicu_stub.so)"
BIN_APEX="$(resolve_bin apexservice_stub)"
BIN_DE="$(resolve_bin de_keyinstall)"
BIN_WEAVER="$(resolve_bin weaver_hidl_read)"

echo "=== TWRP Carbon Build ==="
echo "  PROJ:          $PROJ"
echo "  MAGISKBOOT:    $MAGISKBOOT"
echo "  STOCK_IMG:     $STOCK_IMG"
echo "  OUT_IMG:       $OUT_IMG"
echo "  DEFAULT_THEME: $DEFAULT_THEME"
echo "  OTA_MODE:      $OTA_MODE"

for f in \
    "$STOCK_IMG" \
    "$PROJ/scripts/hal_run.sh" \
    "$PROJ/scripts/decrypt.sh" \
    "$PROJ/scripts/run_de_keyinstall.sh" \
    "$PROJ/scripts/password" \
    "$PROJ/scripts/carbon_theme" \
    "$PROJ/scripts/carbon_teardown_ui" \
    "$PROJ/scripts/init.recovery.carbon_decrypt.rc" \
    "$PROJ/scripts/init.recovery.qcom.rc" \
    "$PROJ/twres/ui_carbon.xml" \
    "$PROJ/twres/ui_stock.xml" \
    "$PROJ/twres/splash_carbon.xml" \
    "$PROJ/twres/splash_stock.xml" \
    "$PROJ/twres/portrait_carbon.xml" \
    "$PROJ/twres/portrait_stock.xml" \
    "$PROJ/twres/languages/en_carbon.xml" \
    "$PROJ/twres/languages/en_stock.xml" \
    "$PROJ/twres/languages/pt_BR_carbon.xml" \
    "$PROJ/twres/languages/pt_BR_stock.xml"; do
    test -s "$f" || { echo "FATAL: missing or empty $f"; exit 1; }
done

mkdir -p "$(dirname "$OUT_IMG")"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cd "$STAGE"

echo "=== 1. Unpack stock recovery.img ==="
"$MAGISKBOOT" unpack "$STOCK_IMG"

echo "=== 2. Build magiskboot cpio command list ==="
CMDS=(
    "add 0750 init.recovery.qcom.rc $PROJ/scripts/init.recovery.qcom.rc"
    "add 0750 init.recovery.carbon_decrypt.rc $PROJ/scripts/init.recovery.carbon_decrypt.rc"
    "add 0755 system/bin/hal_run.sh $PROJ/scripts/hal_run.sh"
    "add 0755 system/bin/decrypt.sh $PROJ/scripts/decrypt.sh"
    "add 0755 system/bin/run_de_keyinstall.sh $PROJ/scripts/run_de_keyinstall.sh"
    "add 0755 system/bin/password $PROJ/scripts/password"
    "add 0755 system/bin/carbon_theme $PROJ/scripts/carbon_theme"
    "add 0755 system/bin/carbon_teardown_ui $PROJ/scripts/carbon_teardown_ui"
    "add 0755 system/bin/apexservice_stub $BIN_APEX"
    "add 0755 system/bin/de_keyinstall $BIN_DE"
    "add 0755 system/bin/weaver_hidl_read $BIN_WEAVER"
    "add 0644 system/lib64/libicu_stub.so $BIN_ICU"
    "add 0644 twres/ui.xml $PROJ/twres/ui_${DEFAULT_THEME}.xml"
    "add 0644 twres/ui_carbon.xml $PROJ/twres/ui_carbon.xml"
    "add 0644 twres/ui_stock.xml $PROJ/twres/ui_stock.xml"
    "add 0644 twres/splash.xml $PROJ/twres/splash_${DEFAULT_THEME}.xml"
    "add 0644 twres/splash_carbon.xml $PROJ/twres/splash_carbon.xml"
    "add 0644 twres/splash_stock.xml $PROJ/twres/splash_stock.xml"
    "add 0644 twres/portrait.xml $PROJ/twres/portrait_${DEFAULT_THEME}.xml"
    "add 0644 twres/portrait_carbon.xml $PROJ/twres/portrait_carbon.xml"
    "add 0644 twres/portrait_stock.xml $PROJ/twres/portrait_stock.xml"
    "add 0644 twres/languages/en.xml $PROJ/twres/languages/en_${DEFAULT_THEME}.xml"
    "add 0644 twres/languages/en_carbon.xml $PROJ/twres/languages/en_carbon.xml"
    "add 0644 twres/languages/en_stock.xml $PROJ/twres/languages/en_stock.xml"
    "add 0644 twres/languages/pt_BR.xml $PROJ/twres/languages/pt_BR_${DEFAULT_THEME}.xml"
    "add 0644 twres/languages/pt_BR_carbon.xml $PROJ/twres/languages/pt_BR_carbon.xml"
    "add 0644 twres/languages/pt_BR_stock.xml $PROJ/twres/languages/pt_BR_stock.xml"
    "mkdir 0755 twres/images_carbon"
    "mkdir 0755 twres/images_stock"
)

if [ "$OTA_MODE" = "carbon" ]; then
    test -s "$PROJ/scripts/carbon_ota_prep" || { echo "FATAL: missing scripts/carbon_ota_prep"; exit 1; }
    CMDS+=("add 0755 system/bin/carbon_ota_prep $PROJ/scripts/carbon_ota_prep")
elif [ "$OTA_MODE" = "generic" ]; then
    test -s "$PROJ/variants/unofficial/scripts/twrp_ota_prep" || { echo "FATAL: missing variants/unofficial/scripts/twrp_ota_prep"; exit 1; }
    CMDS+=("add 0755 system/bin/twrp_ota_prep $PROJ/variants/unofficial/scripts/twrp_ota_prep")
fi

# Live twres/images/ matches DEFAULT_THEME; both images_carbon/ and images_stock/ are always kept for live toggling.
for img in "$PROJ/twres/images_${DEFAULT_THEME}/"*; do
    [ -f "$img" ] || continue
    base="$(basename "$img")"
    CMDS+=("add 0644 twres/images/$base $img")
done
for dir in images_carbon images_stock; do
    for img in "$PROJ/twres/$dir/"*; do
        [ -f "$img" ] || continue
        base="$(basename "$img")"
        CMDS+=("add 0644 twres/$dir/$base $img")
    done
done

echo "=== 3. Inject ${#CMDS[@]} entries into ramdisk.cpio ==="
"$MAGISKBOOT" cpio ramdisk.cpio "${CMDS[@]}"

echo "=== 4. Repack -> $OUT_IMG ==="
"$MAGISKBOOT" repack "$STOCK_IMG" "$OUT_IMG"
IMG_SZ=$(stat -c%s "$OUT_IMG")
echo "Repacked size: $IMG_SZ bytes (limit: 109051904 bytes)"
test "$IMG_SZ" -le 109051904 || { echo "FATAL: image exceeds recovery partition size!"; exit 1; }
sha256sum "$OUT_IMG"

echo "=== 5. Verify repacked image ==="
VDIR="$STAGE/verify"
mkdir -p "$VDIR"
cd "$VDIR"
"$MAGISKBOOT" unpack "$OUT_IMG" >/dev/null
VERIFY_LIST=(
    init.recovery.qcom.rc
    init.recovery.carbon_decrypt.rc
    system/bin/carbon_theme
    system/bin/carbon_teardown_ui
    system/bin/password
    system/bin/de_keyinstall
    system/bin/weaver_hidl_read
    twres/ui.xml
    twres/ui_carbon.xml
    twres/ui_stock.xml
    twres/splash.xml
    twres/splash_carbon.xml
    twres/splash_stock.xml
    twres/portrait.xml
    twres/portrait_carbon.xml
    twres/portrait_stock.xml
    twres/images/main_button.png
    twres/images/logo.png
    twres/images/splashlogo.png
    twres/images/splashteamwin.png
    twres/images_carbon/main_button.png
    twres/images_stock/main_button.png
)
if [ "$OTA_MODE" = "carbon" ]; then
    VERIFY_LIST+=(system/bin/carbon_ota_prep)
elif [ "$OTA_MODE" = "generic" ]; then
    VERIFY_LIST+=(system/bin/twrp_ota_prep)
fi
if [ "$DEFAULT_THEME" = "carbon" ]; then
    VERIFY_LIST+=(twres/images/icon_install.png twres/images/icon_ota.png)
fi

for entry in "${VERIFY_LIST[@]}"; do
    "$MAGISKBOOT" cpio ramdisk.cpio "exists $entry" && echo "  OK: $entry" || { echo "  MISSING: $entry"; exit 1; }
done
echo "=== BUILD COMPLETE: $OUT_IMG ==="
