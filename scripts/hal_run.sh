#!/system/bin/sh
# Carbon Recovery (sm8550: dm1q/dm3q) - Service wrapper for One UI 9 (Android 17) and AOSP (Evolution X / LineageOS) security HALs.
# Ensures A-only /dev/block/mapper/{system,system_ext,vendor,odm} are mounted, then execs
# the target binary via bootstrap linker64 with per-service libs:
#   - keymint-service(-qti): km_shims + system/vendor/system_ext (+ VNDK 33 if present) + optional keymint-V1-ndk.so preload
#   - hermesd:               km_shims + system/vendor/system_ext (+ VNDK 33 if present)
#   - system daemons:        system + system_ext + vendor libs + libicu_stub.so

SYS="${HAL_SYS:-/decrypt}"
SE="${HAL_SE:-/decrypt_se}"
VNDK="${HAL_VNDK:-/tmp/vndk33}"
SHIMS="${HAL_SHIMS:-/tmp/km_shims}"
VENDOR_ROOT="${HAL_VENDOR:-/vendor}"
SYS_ROOT="${HAL_SYS_ROOT:-/system}"
DRY_RUN="${HAL_DRY_RUN:-0}"

mount_ro_fallback() {
    dev="$1"
    mp="$2"
    mount -o ro "$dev" "$mp" 2>/dev/null && return 0
    mount -t erofs -o ro "$dev" "$mp" 2>/dev/null && return 0
    mount -t ext4 -o ro "$dev" "$mp" 2>/dev/null && return 0
    return 1
}

if [ "$DRY_RUN" != "1" ]; then
    if [ ! -e "$VENDOR_ROOT/bin/qseecomd" ]; then
        /system/bin/toybox umount "$VENDOR_ROOT/firmware_mnt" 2>/dev/null || true
        mount_ro_fallback /dev/block/mapper/vendor "$VENDOR_ROOT" || true
    fi
    if [ ! -e "$SYS/system/bin/bootstrap/linker64" ]; then
        mkdir -p "$SYS" 2>/dev/null
        mount_ro_fallback /dev/block/mapper/system "$SYS" || true
    fi
    if ! grep -qE " $SE " /proc/mounts 2>/dev/null && [ -e /dev/block/mapper/system_ext ]; then
        mkdir -p "$SE" 2>/dev/null
        mount_ro_fallback /dev/block/mapper/system_ext "$SE" || true
    fi
fi

TARGET="${1:-}"
[ "$#" -gt 0 ] && shift

# Auto-resolve KeyMint binary (One UI: -service; EvoX/LineageOS AOSP: -service-qti)
if { [ "$TARGET" = "$VENDOR_ROOT/bin/hw/android.hardware.security.keymint-service" ] \
     || [ "$TARGET" = "/vendor/bin/hw/android.hardware.security.keymint-service" ]; } \
   && [ ! -e "$TARGET" ]; then
    for cand in \
        "$VENDOR_ROOT/bin/hw/android.hardware.security.keymint-service-qti" \
        "$VENDOR_ROOT/bin/hw/android.hardware.security.keymint-service.samsung" \
        "$VENDOR_ROOT/bin/hw/android.hardware.security.keymint-service.qti"; do
        if [ -e "$cand" ]; then
            TARGET="$cand"
            break
        fi
    done
fi

# Auto-resolve hwservicemanager (system_ext vs system)
if { [ "$TARGET" = "$SE/bin/hwservicemanager" ] \
     || [ "$TARGET" = "/decrypt_se/bin/hwservicemanager" ]; } \
   && [ ! -e "$TARGET" ]; then
    for cand in \
        "$SYS/system/bin/hwservicemanager" \
        "$SYS/system/system_ext/bin/hwservicemanager"; do
        if [ -e "$cand" ]; then
            TARGET="$cand"
            break
        fi
    done
fi

LP=""
add_libpath() {
    if [ -d "$1" ]; then
        if [ -n "$LP" ]; then
            LP="$LP:$1"
        else
            LP="$1"
        fi
    fi
}

PRELOAD=""
if [ -e "$SYS_ROOT/lib64/libicu_stub.so" ]; then
    PRELOAD="$SYS_ROOT/lib64/libicu_stub.so"
fi

case "$TARGET" in
    */bin/hw/android.hardware.security.keymint-service*)
        add_libpath "$SHIMS"
        add_libpath "$SYS/system/lib64/bootstrap"
        add_libpath "$SYS/system/lib64"
        add_libpath "$VENDOR_ROOT/lib64"
        add_libpath "$VENDOR_ROOT/lib64/hw"
        add_libpath "$SE/lib64"
        add_libpath "$VNDK/lib64"
        if [ -e "$VENDOR_ROOT/lib64/android.hardware.security.keymint-V1-ndk.so" ]; then
            if [ -n "$PRELOAD" ]; then
                PRELOAD="$PRELOAD:$VENDOR_ROOT/lib64/android.hardware.security.keymint-V1-ndk.so"
            else
                PRELOAD="$VENDOR_ROOT/lib64/android.hardware.security.keymint-V1-ndk.so"
            fi
        fi
        ;;
    */bin/hermesd)
        add_libpath "$SHIMS"
        add_libpath "$SYS/system/lib64/bootstrap"
        add_libpath "$SYS/system/lib64"
        add_libpath "$VENDOR_ROOT/lib64"
        add_libpath "$VENDOR_ROOT/lib64/hw"
        add_libpath "$SE/lib64"
        add_libpath "$VNDK/lib64"
        ;;
    *)
        add_libpath "$SYS/system/lib64/bootstrap"
        add_libpath "$SYS/system/lib64"
        add_libpath "$SE/lib64"
        add_libpath "$VENDOR_ROOT/lib64"
        add_libpath "$VENDOR_ROOT/lib64/hw"
        ;;
esac

export ANDROID_DATA=/data
export ANDROID_ROOT=/system
export LD_LIBRARY_PATH="$LP"
if [ -n "$PRELOAD" ]; then
    export LD_PRELOAD="$PRELOAD"
else
    unset LD_PRELOAD
fi

if [ "$DRY_RUN" = "1" ]; then
    printf 'TARGET=%s\nLD_LIBRARY_PATH=%s\nLD_PRELOAD=%s\n' "$TARGET" "${LD_LIBRARY_PATH:-}" "${LD_PRELOAD:-}"
    exit 0
fi

exec "$SYS/system/bin/bootstrap/linker64" "$TARGET" "$@"
