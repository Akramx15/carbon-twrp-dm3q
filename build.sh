#!/usr/bin/env bash
# Unified builder for Samsung Galaxy S23 series (sm8550: dm1q / dm3q) TWRP with Decrypt.
# Builds TWRP Carbon, TWRP Unofficial with Decrypt, or both from a stock TWRP recovery.img.
set -euo pipefail

PROJ="$(cd "$(dirname "$0")" && pwd)"

DEVICE="dm1q"
VARIANT="all"
THEME="oled"
OTA=""
REGEN_IMAGES=0
PACK_TAR=0
STOCK_IMG=""
MAGISKBOOT=""

usage() {
    cat <<'EOF'
Usage: ./build.sh [OPTIONS]

Options:
  --device <dm1q|dm3q>               Target device codename (default: dm1q)
                                       dm1q - Galaxy S23 Base (SM-S911B)
                                       dm3q - Galaxy S23 Ultra (SM-S918B)
  --variant <carbon|unofficial|all>  Target variant to build (default: all)
  --theme <oled|carbon|stock>        Default boot theme (default: oled)
                                     Note: both OLED and Stock assets are always included
                                     so themes can be toggled live inside TWRP.
  --ota <carbon|generic|none>        OTA pre-flash script mode:
                                       carbon  - carbon_ota_prep (UN1CA Carbon default path)
                                       generic - twrp_ota_prep <ZIP_PATH> (any ROM)
                                       none    - omit *_ota_prep script
                                     (default: carbon for carbon, generic for unofficial)
  --regen-images                     Regenerate Full-OLED PNG assets before packing
  --tar                              Also package each output image as an Odin AP-slot .tar
                                     and MD5-verified .tar.md5 (recovery.img at root, ustar)
  --stock-img <path>                 Path to base stock TWRP recovery.img
                                     (default: prebuilt/recovery_stock_twrp_<device>.img)
  --magiskboot <path>                Path to magiskboot binary
  -h, --help                         Show this help message and exit

Examples:
  ./build.sh
  ./build.sh --device dm3q --variant all --tar
  ./build.sh --device dm1q --variant carbon --theme carbon --ota carbon
  ./build.sh --device dm3q --variant unofficial --theme oled --ota generic --tar
  ./build.sh --device dm1q --variant unofficial --theme stock --ota none
  ./build.sh --device dm3q --variant all --stock-img /path/to/twrp-dm3q.img --magiskboot /path/to/magiskboot
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --device)
            DEVICE="${2:-}"; shift 2 ;;
        --variant)
            VARIANT="${2:-}"; shift 2 ;;
        --theme)
            THEME="${2:-}"; shift 2 ;;
        --ota)
            OTA="${2:-}"; shift 2 ;;
        --regen-images)
            REGEN_IMAGES=1; shift ;;
        --tar)
            PACK_TAR=1; shift ;;
        --stock-img)
            STOCK_IMG="${2:-}"; shift 2 ;;
        --magiskboot)
            MAGISKBOOT="${2:-}"; shift 2 ;;
        -h|--help)
            usage; exit 0 ;;
        *)
            echo "ERROR: unknown option: $1" >&2
            usage >&2
            exit 1 ;;
    esac
done

case "$DEVICE" in
    dm1q|dm3q) ;;
    *) echo "ERROR: invalid --device '$DEVICE' (expected: dm1q|dm3q)" >&2; exit 1 ;;
esac

case "$VARIANT" in
    carbon|unofficial|all) ;;
    *) echo "ERROR: invalid --variant '$VARIANT' (expected: carbon|unofficial|all)" >&2; exit 1 ;;
esac

case "$THEME" in
    oled|carbon|stock) ;;
    *) echo "ERROR: invalid --theme '$THEME' (expected: oled|carbon|stock)" >&2; exit 1 ;;
esac

if [ -n "$OTA" ]; then
    case "$OTA" in
        carbon|generic|none) ;;
        *) echo "ERROR: invalid --ota '$OTA' (expected: carbon|generic|none)" >&2; exit 1 ;;
    esac
fi

build_carbon() {
    local t="carbon"
    [ "$THEME" = "stock" ] && t="stock"
    local o="${OTA:-carbon}"

    if [ "$REGEN_IMAGES" -eq 1 ]; then
        echo ">>> Regenerating Carbon OLED images..."
        python3 "$PROJ/scripts/gen_carbon_images.py"
    fi

    DEVICE="$DEVICE" \
    PACK_TAR="$PACK_TAR" \
    DEFAULT_THEME="$t" \
    OTA_MODE="$o" \
    STOCK_IMG="${STOCK_IMG:-}" \
    MAGISKBOOT="${MAGISKBOOT:-}" \
        "$PROJ/scripts/build_recovery.sh"
}

build_unofficial() {
    local t="oled"
    [ "$THEME" = "stock" ] && t="stock"
    local o="${OTA:-generic}"

    if [ "$REGEN_IMAGES" -eq 1 ]; then
        echo ">>> Regenerating Unofficial OLED images..."
        python3 "$PROJ/scripts/gen_unofficial_images.py"
    fi

    DEVICE="$DEVICE" \
    PACK_TAR="$PACK_TAR" \
    DEFAULT_THEME="$t" \
    OTA_MODE="$o" \
    STOCK_IMG="${STOCK_IMG:-}" \
    MAGISKBOOT="${MAGISKBOOT:-}" \
        "$PROJ/scripts/build_unofficial_recovery.sh"
}

if [ "$VARIANT" = "carbon" ] || [ "$VARIANT" = "all" ]; then
    build_carbon
fi

if [ "$VARIANT" = "unofficial" ] || [ "$VARIANT" = "all" ]; then
    build_unofficial
fi

if [ -d "$PROJ/out" ]; then
    SUM_FILES=()
    for f in "$PROJ/out/"*"_${DEVICE}.img" "$PROJ/out/"*"_${DEVICE}.tar" "$PROJ/out/"*"_${DEVICE}.tar.md5"; do
        [ -f "$f" ] && SUM_FILES+=("$(basename "$f")")
    done
    if [ "${#SUM_FILES[@]}" -gt 0 ]; then
        echo "=== Writing out/SHA256SUMS.txt (${#SUM_FILES[@]} files for ${DEVICE}) ==="
        (cd "$PROJ/out" && sha256sum "${SUM_FILES[@]}" > SHA256SUMS.txt)
        cat "$PROJ/out/SHA256SUMS.txt"
    fi
fi
