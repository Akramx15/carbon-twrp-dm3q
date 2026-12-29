#!/system/bin/sh
# Carbon Recovery (sm8550: dm1q/dm3q) - Service wrapper for GZL3 (Android 17 / One UI 9) security HALs.
# Ensures A-only /dev/block/mapper/{system,system_ext,vendor,odm} are mounted, then execs
# the target binary via GZL3 bootstrap linker64 with exact per-service libs verified live:
#   - keymint-service: km_shims (VNDK 33 + vendor keymaster libs) + preload keymint-V1-ndk.so
#   - hermesd:         km_shims (VNDK 33 + vendor libs)
#   - system daemons:  GZL3 system + system_ext + vendor libs + libicu_stub.so

SYS=/decrypt
SE=/decrypt_se
VNDK=/tmp/vndk33
SHIMS=/tmp/km_shims

if [ ! -e /vendor/bin/qseecomd ]; then
    /system/bin/toybox umount /vendor/firmware_mnt 2>/dev/null || true
    mount -o ro /dev/block/mapper/vendor /vendor 2>/dev/null
fi
if [ ! -e "$SYS/system/bin/bootstrap/linker64" ]; then
    mkdir -p "$SYS" 2>/dev/null
    mount -o ro /dev/block/mapper/system "$SYS" 2>/dev/null
fi
if [ ! -e "$SE/bin/hwservicemanager" ] && [ -e /dev/block/mapper/system_ext ]; then
    mkdir -p "$SE" 2>/dev/null
    mount -o ro /dev/block/mapper/system_ext "$SE" 2>/dev/null
fi

export ANDROID_DATA=/data
export ANDROID_ROOT=/system

case "${1:-}" in
    /vendor/bin/hw/android.hardware.security.keymint-service)
        export LD_LIBRARY_PATH="$SHIMS:$SYS/system/lib64/bootstrap:$SYS/system/lib64:/vendor/lib64:/vendor/lib64/hw:$VNDK/lib64"
        export LD_PRELOAD="/system/lib64/libicu_stub.so:/vendor/lib64/android.hardware.security.keymint-V1-ndk.so"
        ;;
    /vendor/bin/hermesd)
        export LD_LIBRARY_PATH="$SHIMS:$SYS/system/lib64/bootstrap:$SYS/system/lib64:/vendor/lib64:/vendor/lib64/hw:$VNDK/lib64"
        export LD_PRELOAD="/system/lib64/libicu_stub.so"
        ;;
    *)
        export LD_LIBRARY_PATH="$SYS/system/lib64/bootstrap:$SYS/system/lib64:$SE/lib64:/vendor/lib64:/vendor/lib64/hw"
        export LD_PRELOAD="/system/lib64/libicu_stub.so"
        ;;
esac

exec "$SYS/system/bin/bootstrap/linker64" "$@"
