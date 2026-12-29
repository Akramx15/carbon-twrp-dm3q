#!/system/bin/sh
# Carbon Recovery (sm8550: dm1q/dm3q) - Production /data decrypt orchestrator for Galaxy S23 series (A-only).
# Supports One UI 9 (Android 17, S911BXXSAGZL3) and AOSP ROMs (Evolution X / LineageOS sm8550-common);
# live-verified on dm1q (One UI 9), ported to dm3q (SM-S918B, on-device test pending):
#   - Layer 1: Metadata decrypt (/data mounted via dm-default-key)
#   - Layer 2: FBE DE unlock (systemwide + user-0 DE via de_keyinstall, keyring-only)
#   - Layer 3: FBE CE unlock via hermesd (HIDL android.hardware.weaver@1.0) + weaver_hidl_read
#
# Modes:
#   Normal:   setprop twrp.decrypt.run 1
#   Teardown: setprop twrp.decrypt.vendor_teardown 1   (frees /vendor + /decrypt + /decrypt_se + /odm + /tmp/vndk33 + /system_root)

LOG=/tmp/decrypt.log
exec >>"$LOG" 2>&1
DEV_NAME="$(getprop ro.product.device 2>/dev/null)"
[ -n "$DEV_NAME" ] || DEV_NAME="sm8550"
echo "===== Carbon Recovery ($DEV_NAME) decrypt start (uptime $(cat /proc/uptime 2>/dev/null)) ====="

# ---------------------------------------------------------------------------
# UNIFIED VENDOR + SYSTEM TEARDOWN MODE (for flashing vendor/system/OTA)
# ---------------------------------------------------------------------------
if [ "$(getprop twrp.decrypt.vendor_teardown)" = "1" ]; then
    setprop twrp.decrypt.vendor_teardown 0
    rm -f /tmp/.vendor_freed 2>/dev/null
    echo "----- vendor_teardown: releasing /vendor + /decrypt(system) -----"
    for svc in decrypt-hermes decrypt-keymint decrypt-qseecomd decrypt-vold decrypt-keystore2 decrypt-apexservice decrypt-hwservicemanager; do
        [ "$(getprop init.svc.$svc)" = "running" ] && setprop ctl.stop "$svc"
        n=0; while [ "$n" -lt 30 ] && [ "$(getprop init.svc.$svc)" = "running" ]; do
            n=$((n + 1)); sleep 0.1
        done
        echo "  $svc -> $(getprop init.svc.$svc)"
    done
    # Drop nested mounts first using direct toybox (bypasses /sbin wrappers)
    /system/bin/toybox umount /vendor/etc/vintf 2>/dev/null    && echo "  umount /vendor/etc/vintf ok"
    /system/bin/toybox umount /vendor/firmware_mnt 2>/dev/null && echo "  umount /vendor/firmware_mnt ok"
    /system/bin/toybox umount /odm 2>/dev/null                 && echo "  umount /odm ok"
    /system/bin/toybox umount /tmp/vndk33 2>/dev/null          && echo "  umount /tmp/vndk33 ok"
    /system/bin/toybox umount /decrypt_se 2>/dev/null          && echo "  umount /decrypt_se ok"
    if /system/bin/toybox umount /vendor 2>/dev/null; then
        echo "  umount /vendor ok"
    else
        /system/bin/toybox umount -l /vendor 2>/dev/null && echo "  umount -l /vendor (lazy) ok"
    fi
    /system/bin/toybox umount /system_root 2>/dev/null && echo "  umount /system_root ok"
    if /system/bin/toybox umount /decrypt 2>/dev/null; then
        echo "  umount /decrypt ok"
    else
        /system/bin/toybox umount -l /decrypt 2>/dev/null && echo "  umount -l /decrypt (lazy) ok"
    fi
    touch /tmp/.vendor_freed
    echo "----- teardown done: /vendor + /decrypt(system) freed -----"
    exit 0
fi

# Clear log buffers so readiness polls cannot match stale lines from a prior run.
logcat -c -b all 2>/dev/null

# Apply persisted theme preference (Carbon or Stock) if set in /cache/recovery/.carbon_theme
if [ -x /system/bin/carbon_theme ] && [ -s /cache/recovery/.carbon_theme ]; then
    /system/bin/carbon_theme apply 2>/dev/null || true
fi

# Install /sbin/{mount,umount} wrappers for single-arg `/vendor` convenience.
if [ -d /sbin ] && [ ! -e /sbin/.vendor_wrappers ]; then
    mkdir -p /tmp 2>/dev/null
    { [ -n "${TMPDIR:-}" ] && [ -d "$TMPDIR" ]; } || export TMPDIR=/tmp
    cat > /sbin/umount <<'WRAP_U'
#!/system/bin/sh
if [ "$#" = 1 ] && { [ "$1" = "/vendor" ] || [ "$1" = "vendor" ]; } && [ -e /vendor/bin/qseecomd ]; then
    echo "vendor held by decrypt - tearing down..."
    rm -f /tmp/.vendor_freed 2>/dev/null
    setprop twrp.decrypt.vendor_teardown 1
    n=0
    while [ "$n" -lt 300 ] && [ ! -e /tmp/.vendor_freed ]; do sleep 0.1; n=$((n + 1)); done
    [ -e /tmp/.vendor_freed ] && echo "/vendor unmounted" || echo "timeout - see /tmp/decrypt.log"
    exit 0
fi
exec /system/bin/toybox umount "$@"
WRAP_U
    cat > /sbin/mount <<'WRAP_M'
#!/system/bin/sh
if [ "$#" = 1 ] && { [ "$1" = "/vendor" ] || [ "$1" = "vendor" ]; }; then
    if grep -q " /vendor " /proc/mounts 2>/dev/null; then echo "/vendor already mounted"; exit 0; fi
    if [ -e /dev/block/mapper/vendor ]; then
        /system/bin/toybox mount /dev/block/mapper/vendor /vendor 2>/dev/null && { echo "/vendor mounted"; exit 0; }
    fi
    echo "could not mount /vendor"
    exit 1
fi
exec /system/bin/toybox mount "$@"
WRAP_M
    if [ -s /sbin/umount ] && [ -s /sbin/mount ]; then
        chmod 0755 /sbin/umount /sbin/mount 2>/dev/null
        touch /sbin/.vendor_wrappers 2>/dev/null
        echo "installed /sbin/{mount,umount} vendor wrappers"
    else
        rm -f /sbin/umount /sbin/mount 2>/dev/null
    fi
fi

# /metadata mount (sm8550: dm1q/dm3q uses ext4!)
if ! grep -qE " /metadata " /proc/mounts 2>/dev/null; then
    MD=$(ls /dev/block/by-name/metadata /dev/block/bootdevice/by-name/metadata 2>/dev/null | head -1)
    [ -n "$MD" ] && mount -t ext4 "$MD" /metadata 2>/dev/null
    grep -qE " /metadata " /proc/mounts 2>/dev/null && echo "/metadata mounted ($MD, ext4)" \
        || echo "WARN: /metadata NOT mounted"
fi
if grep -qE " /metadata [^ ]+ [^ ]*ro(,| )" /proc/mounts 2>/dev/null; then
    /system/bin/toybox mount -o remount,rw /metadata 2>/dev/null \
        && echo "/metadata remounted rw" \
        || echo "WARN: failed to remount /metadata rw"
fi

SYS=/decrypt
SE=/decrypt_se
VNDK_DIR=/tmp/vndk33
SHIMS=/tmp/km_shims
LK="$SYS/system/bin/bootstrap/linker64"
LIBS="$SYS/system/lib64/bootstrap:$SYS/system/lib64:$SE/lib64:/vendor/lib64:/vendor/lib64/hw"
mount_ro_part() {
    dev="$1"
    mp="$2"
    /system/bin/toybox mount -o ro "$dev" "$mp" 2>/dev/null && return 0
    /system/bin/toybox mount -t erofs -o ro "$dev" "$mp" 2>/dev/null && return 0
    /system/bin/toybox mount -t ext4 -o ro "$dev" "$mp" 2>/dev/null && return 0
    return 1
}
lrun() {
    (
        if [ -e /system/lib64/libicu_stub.so ]; then
            export LD_PRELOAD=/system/lib64/libicu_stub.so
        else
            unset LD_PRELOAD
        fi
        export LD_LIBRARY_PATH="$LIBS"
        export ANDROID_DATA=/data
        export ANDROID_ROOT=/system
        exec "$LK" "$@"
    )
}
prop_from() { grep -m1 "^$2=" "$1" 2>/dev/null | cut -d= -f2-; }

# 0. Wait (bounded) for TWRP to map A-only super partitions
n=0
while [ "$n" -lt 80 ]; do
    [ -e /dev/block/mapper/system ] && [ -e /dev/block/mapper/vendor ] && break
    n=$((n + 1)); sleep 0.5
done
echo "mapper wait ~$((n * 500))ms (system=$([ -e /dev/block/mapper/system ] && echo y || echo n) vendor=$([ -e /dev/block/mapper/vendor ] && echo y || echo n))"
# Wait for TWRP's own initial fstab scan to settle so it doesn't race/unmount /vendor or /odm.
sleep 4

# 1. Mount A-only vendor, system, odm, system_ext (use toybox directly to bypass /sbin wrappers).
#    Unmount any pre-existing /vendor/firmware_mnt BEFORE mounting /vendor so it is not
#    shadowed underneath /vendor (which would cause EBUSY when remounting apnhlos).
if [ ! -e /vendor/bin/qseecomd ]; then
    /system/bin/toybox umount /vendor/firmware_mnt 2>/dev/null || true
    v=0
    while [ "$v" -lt 10 ] && [ ! -e /vendor/bin/qseecomd ]; do
        [ -e /dev/block/mapper/vendor ] && mount_ro_part /dev/block/mapper/vendor /vendor && break
        v=$((v + 1)); sleep 0.5
    done
fi
if [ ! -e "$LK" ]; then
    mkdir -p "$SYS" 2>/dev/null
    [ -e /dev/block/mapper/system ] && mount_ro_part /dev/block/mapper/system "$SYS" || true
fi
if [ -e /dev/block/mapper/odm ] && ! grep -qE " /odm " /proc/mounts 2>/dev/null; then
    mount_ro_part /dev/block/mapper/odm /odm && echo "/odm mounted (breaks /odm/etc symlink loop)"
fi
if [ -e /dev/block/mapper/system_ext ] && ! grep -qE " $SE " /proc/mounts 2>/dev/null; then
    mkdir -p "$SE" 2>/dev/null
    mount_ro_part /dev/block/mapper/system_ext "$SE" && echo "$SE mounted"
fi

# 1b. Extract & loop-mount com.android.vndk.v33.apex (if present) and populate verified /tmp/km_shims
#     CRITICAL: init runs decrypt.sh with umask 0077, so explicitly chmod 0755 so user=system
#     (decrypt-keymint) can traverse /tmp/km_shims, /tmp/vndk33, /decrypt_se, and /decrypt!
mkdir -p "$VNDK_DIR" "$SHIMS" 2>/dev/null
chmod 0755 "$VNDK_DIR" "$SHIMS" "$SYS" "$SE" 2>/dev/null || true
VNDK_APEX=""
if [ -e "$SE/apex/com.android.vndk.v33.apex" ]; then
    VNDK_APEX="$SE/apex/com.android.vndk.v33.apex"
elif [ -e "$SYS/system/apex/com.android.vndk.v33.apex" ]; then
    VNDK_APEX="$SYS/system/apex/com.android.vndk.v33.apex"
fi
if [ -n "$VNDK_APEX" ]; then
    if [ ! -e "$VNDK_DIR/lib64/libbase.so" ]; then
        if [ ! -s /tmp/vndk33.img ]; then
            unzip -p "$VNDK_APEX" apex_payload.img > /tmp/vndk33.img 2>/dev/null
        fi
        mount -o loop,ro /tmp/vndk33.img "$VNDK_DIR" 2>/dev/null \
            && echo "vndk33 apex mounted ($VNDK_APEX)" \
            || echo "WARN: failed to loop-mount vndk33.img"
    fi
else
    echo "vndk33 apex absent (AOSP 15+ / patched vendor libs mode)"
fi
rm -f "$SHIMS/"*
[ -e "$VNDK_DIR/lib64/libbase.so" ]   && ln -sf "$VNDK_DIR/lib64/libbase.so"   "$SHIMS/libbase.so"
[ -e "$VNDK_DIR/lib64/libcrypto.so" ] && ln -sf "$VNDK_DIR/lib64/libcrypto.so" "$SHIMS/libcrypto.so"
for l in libcppbor_external.so libcppcose_rkp.so libkeymaster_messages.so \
         libkeymaster_portable.so libpuresoftkeymasterdevice.so \
         libsoft_attestation_cert.so libkeymaster4support.so libkeymaster4_1support.so; do
    [ -e "/vendor/lib64/$l" ] && ln -sf "/vendor/lib64/$l" "$SHIMS/$l"
done

# Mount apnhlos over /vendor/firmware_mnt (sm8550: dm1q/dm3q split skeymast.mdt + .b00..b08, or monolithic skeymast.mbn)
FWOPTS="ro,uid=0,gid=1000,fmask=337,dmask=227,shortname=lower"
mkdir -p /vendor/firmware_mnt 2>/dev/null
has_skeymast() {
    [ -e /vendor/firmware_mnt/image/skeymast.mdt ] || [ -e /vendor/firmware_mnt/image/skeymast.mbn ]
}
n=0
while ! has_skeymast && [ "$n" -lt 40 ]; do
    for fw in /dev/block/bootdevice/by-name/apnhlos \
              /dev/block/by-name/apnhlos \
              /dev/block/platform/soc/1d84000.ufshc/by-name/apnhlos; do
        [ -e "$fw" ] && mount -t vfat -o "$FWOPTS" "$fw" /vendor/firmware_mnt 2>/dev/null && break
    done
    has_skeymast && break
    n=$((n + 1)); sleep 0.25
done
echo "linker=$([ -e "$LK" ] && echo ok || echo MISS) vendor=$([ -e /vendor/bin/qseecomd ] && echo ok || echo MISS) trustlet=$(has_skeymast && echo ok || echo MISS)"

# 2. sm8550 (dm1q/dm3q) VINTF overlay: handle One UI manifest_kalama.xml AND AOSP manifest.xml + fragments; strip StrongBox HAL.
strip_strongbox_xml() {
    awk '
        /<hal[ >]/ { buf=""; inhal=1 }
        inhal {
            buf = buf $0 "\n"
            if ($0 ~ /<\/hal>/) {
                inhal=0
                if (buf ~ /android\.hardware\.(keymaster|security\.keymint)/ && buf ~ /strongbox/ && buf !~ />default</ && buf !~ /\/default</) {
                    next
                }
                printf "%s", buf
            }
            next
        }
        { print }
    ' "$1" > "$2"
}
if ! grep -qE " /vendor/etc/vintf " /proc/mounts 2>/dev/null \
   && { [ -e /vendor/etc/vintf/manifest_kalama.xml ] || [ -e /vendor/etc/vintf/manifest.xml ]; }; then
    rm -rf /tmp/vintf_src
    mkdir -p /tmp/vintf_src
    chmod 0755 /tmp/vintf_src 2>/dev/null || true
    cp -a /vendor/etc/vintf/. /tmp/vintf_src/ 2>/dev/null
    vintf_mode=""
    if [ -e /tmp/vintf_src/manifest_kalama.xml ]; then
        strip_strongbox_xml /tmp/vintf_src/manifest_kalama.xml /tmp/vintf_src/manifest.xml
        rm -f /tmp/vintf_src/manifest_kalama.xml
        vintf_mode="manifest_kalama -> manifest.xml"
    elif [ -e /tmp/vintf_src/manifest.xml ]; then
        strip_strongbox_xml /tmp/vintf_src/manifest.xml /tmp/vintf_src/manifest.xml.stripped
        mv /tmp/vintf_src/manifest.xml.stripped /tmp/vintf_src/manifest.xml
        vintf_mode="manifest.xml in-place (AOSP)"
    fi
    if [ -d /tmp/vintf_src/manifest ]; then
        for frag in /tmp/vintf_src/manifest/*.xml; do
            [ -f "$frag" ] || continue
            if grep -qi "strongbox" "$frag" 2>/dev/null; then
                strip_strongbox_xml "$frag" "${frag}.stripped" && mv "${frag}.stripped" "$frag"
            fi
        done
    fi
    mount --bind /tmp/vintf_src /vendor/etc/vintf && echo "vintf overlay bound ($vintf_mode, strongbox stripped)"
fi

# 3. keystore2 prereqs + mount efs/persist RO for fast KeyMint TA load
mkdir -p /tmp/misc/keystore /metadata/keystore /data/vendor/keymaster 2>/dev/null
for spec in efs:/mnt/vendor/efs persist:/mnt/vendor/persist; do
    name=${spec%%:*}; mp=${spec##*:}
    mkdir -p "$mp" 2>/dev/null
    if ! grep -q " $mp " /proc/mounts 2>/dev/null; then
        dev=$(ls /dev/block/by-name/$name /dev/block/bootdevice/by-name/$name 2>/dev/null | head -1)
        [ -n "$dev" ] && mount -t ext4 -o ro "$dev" "$mp" 2>/dev/null \
            && echo "efs-prov: mounted $name ($dev) ro -> $mp"
    fi
done
mkdir -p /mnt/vendor/efs/DAK 2>/dev/null
setprop sys.boot_completed 1
setprop apexd.status activated

# 3a. Set identity/crypto props from the mounted system/vendor build.prop (sm8550: dm1q/dm3q)
RP=/system/bin/resetprop
[ -x "$RP" ] || [ ! -x /sbin/resetprop ] || RP=/sbin/resetprop
SYS_BP=/decrypt/system/build.prop
VEN_BP=/vendor/build.prop
REL=$(prop_from "$SYS_BP" ro.build.version.release)
SDK=$(prop_from "$SYS_BP" ro.build.version.sdk)
FP=$(prop_from "$SYS_BP" ro.system.build.fingerprint)
[ -n "$FP" ] || FP=$(prop_from "$SYS_BP" ro.build.fingerprint)
BTYPE=$(prop_from "$SYS_BP" ro.system.build.type)
[ -n "$BTYPE" ] || BTYPE=$(prop_from "$SYS_BP" ro.build.type)
BTAGS=$(prop_from "$SYS_BP" ro.system.build.tags)
[ -n "$BTAGS" ] || BTAGS=$(prop_from "$SYS_BP" ro.build.tags)
SPATCH=$(prop_from "$SYS_BP" ro.build.version.security_patch)
VPATCH=$(prop_from "$VEN_BP" ro.vendor.build.security_patch)
[ -n "$REL" ]    && "$RP" ro.build.version.release "$REL" 2>/dev/null
[ -n "$FP" ]     && "$RP" ro.build.fingerprint "$FP" 2>/dev/null
[ -n "$BTYPE" ]  && "$RP" ro.build.type "$BTYPE" 2>/dev/null
[ -n "$BTAGS" ]  && "$RP" ro.build.tags "$BTAGS" 2>/dev/null
[ -n "$SPATCH" ] && "$RP" ro.build.version.security_patch "$SPATCH" 2>/dev/null
[ -n "$VPATCH" ] && "$RP" ro.vendor.build.security_patch "$VPATCH" 2>/dev/null
"$RP" ro.crypto.dm_default_key.options_format.version 2 2>/dev/null || setprop ro.crypto.dm_default_key.options_format.version 2
"$RP" ro.crypto.set_dun true 2>/dev/null || setprop ro.crypto.set_dun true
echo "props: rel=$(getprop ro.build.version.release) sdk=${SDK:-?} vpatch=$(getprop ro.vendor.build.security_patch) dm_fmt=$(getprop ro.crypto.dm_default_key.options_format.version) fp=$(getprop ro.build.fingerprint)"

# 4. Hand /dev/binder and /dev/hwbinder to Android 17 / One UI 9 servicemanager + hwservicemanager
setprop ctl.stop keystore2 2>/dev/null || true
setprop ctl.stop hwservicemanager 2>/dev/null || true
setprop ctl.stop servicemanager 2>/dev/null || true
n=0; while [ "$n" -lt 30 ] && [ "$(getprop init.svc.servicemanager)" = "running" ]; do
    n=$((n + 1)); sleep 0.1
done

start_svc() { setprop ctl.start "$1"; echo "ctl.start $1"; }
wait_run() {
    n=0; while [ "$n" -lt 80 ] && [ "$(getprop init.svc.$1)" != "running" ]; do
        n=$((n + 1)); sleep 0.1
    done
}

# Also ensure /odm stays mounted (in case TWRP unmounted it after step 1)
if [ -e /dev/block/mapper/odm ] && ! grep -qE " /odm " /proc/mounts 2>/dev/null; then
    /system/bin/toybox mount -o ro /dev/block/mapper/odm /odm 2>/dev/null && echo "/odm re-mounted before servicemanager"
fi
# 5. Bring up security stack (NO decrypt-bootctl needed on A-only sm8550: dm1q/dm3q)
start_svc decrypt-servicemanager
n=0; while [ "$n" -lt 60 ] && [ "$(getprop servicemanager.ready)" != "true" ]; do
    n=$((n + 1)); sleep 0.1
done
echo "sm ready=$(getprop servicemanager.ready) (~$((n * 100))ms)"

start_svc decrypt-hwservicemanager
wait_run decrypt-hwservicemanager

start_svc decrypt-apexservice
wait_run decrypt-apexservice

start_svc decrypt-qseecomd
n=0; while [ "$n" -lt 48 ]; do
    logcat -d -b all 2>/dev/null | grep -q "QSEECOM DAEMON RUNNING" && { echo "qseecomd: TEE up (~$((n * 250))ms)"; break; }
    n=$((n + 1)); sleep 0.25
done
[ "$n" -ge 48 ] && echo "qseecomd: poll TIMEOUT (proceeding)"

# Defer hermesd until AFTER DE pass 1 unlocks /data/vendor/gatekeeper/.weaver_support
mkdir -p /tmp/hermes_gk /mnt/vendor/efs/hermes 2>/dev/null
setprop ctl.stop decrypt-hermes 2>/dev/null || true

# KeyMint startup with VINTF-ready backoff
sleep 1.5
KM_BIN_FOUND="MISS"
for kb in \
    /vendor/bin/hw/android.hardware.security.keymint-service \
    /vendor/bin/hw/android.hardware.security.keymint-service-qti \
    /vendor/bin/hw/android.hardware.security.keymint-service.samsung \
    /vendor/bin/hw/android.hardware.security.keymint-service.qti; do
    if [ -e "$kb" ]; then
        KM_BIN_FOUND="$kb"
        break
    fi
done
echo "keymint binary: $KM_BIN_FOUND"
KM_DONE="Adding SKeymint.*services is done|SKeymint initialization is completed|IKeyMintDevice/default.*registered|KeyMint.*registered"
km_base=$(logcat -d -b all 2>/dev/null | grep -cE "$KM_DONE")
km_ok=0
for attempt in 1 2 3 4 5 6 7 8; do
    start_svc decrypt-keymint
    j=0
    while [ "$j" -lt 32 ]; do
        [ "$(logcat -d -b all 2>/dev/null | grep -cE "$KM_DONE")" -gt "$km_base" ] && { km_ok=1; break; }
        [ "$(getprop init.svc.decrypt-keymint)" = "stopped" ] && break
        j=$((j + 1)); sleep 0.05
    done
    if [ "$km_ok" = 0 ] && [ "$(getprop init.svc.decrypt-keymint)" = "running" ] && [ -x "$SYS/system/bin/service" ]; then
        svc_out=$(lrun "$SYS/system/bin/service" check android.hardware.security.keymint.IKeyMintDevice/default 2>/dev/null)
        case "$svc_out" in
            *"not found"*) ;;
            *found*) km_ok=1; echo "keymint verified via binder service check on attempt $attempt" ;;
        esac
    fi
    [ "$km_ok" = 1 ] && { echo "keymint registered on attempt $attempt"; break; }
    km_ms=$((attempt * 400))
    setprop ctl.stop decrypt-keymint 2>/dev/null
    sleep $((km_ms / 1000)).$(printf '%03d' $((km_ms % 1000)))
done
[ "$km_ok" = 1 ] || echo "WARN: keymint did not register after 8 attempts"

HS_RE="computeSharedSecret: ret 0|Shared secret negotiation concluded"
hs_base=$(logcat -d -b all 2>/dev/null | grep -cE "$HS_RE")
start_svc decrypt-keystore2

echo "waiting for KeyMint TA warm-up..."
w=0
while [ "$w" -lt 300 ]; do
    [ "$(logcat -d -b all 2>/dev/null | grep -cE "$HS_RE")" -gt "$hs_base" ] && break
    w=$((w + 1)); sleep 0.2
done
echo "keymint TA warm after ~$((w / 5))s (handshake $([ "$w" -lt 300 ] && echo seen || echo TIMEOUT))"

start_svc decrypt-vold
wait_run decrypt-vold
sleep 1

# 6. Metadata decrypt via Android 17 / One UI 9 / AOSP vdc (WITH MANDATORY PRISTINE SNAPSHOT & RESTORE)
USERDATA=$(ls /dev/block/by-name/userdata /dev/block/bootdevice/by-name/userdata \
              /dev/block/platform/soc/1d84000.ufshc/by-name/userdata 2>/dev/null | head -1)
KDIR=/metadata/vold/metadata_encryption/key
BDIR=/metadata/sec_backup/metadata_encryption/key
PSNAP=/metadata/_pristine_metakey

vdc_mount_data() {
    mode="${1:-}"
    out=$(lrun "$SYS/system/bin/vdc" cryptfs mountFstab "$USERDATA" /data false "" 2>&1)
    rc=$?
    [ "$mode" != "quiet" ] && [ -n "$out" ] && printf '%s\n' "$out"
    if ! grep -qE " /data " /proc/mounts 2>/dev/null \
       && printf '%s\n' "$out" | grep -qiE "usage|wrong number|unknown command|invalid arg"; then
        out2=$(lrun "$SYS/system/bin/vdc" cryptfs mountFstab "$USERDATA" /data false 2>&1)
        rc=$?
        [ "$mode" != "quiet" ] && [ -n "$out2" ] && printf '%s\n' "$out2"
        if ! grep -qE " /data " /proc/mounts 2>/dev/null \
           && printf '%s\n' "$out2" | grep -qiE "usage|wrong number|unknown command|invalid arg"; then
            out3=$(lrun "$SYS/system/bin/vdc" cryptfs mountFstab "$USERDATA" /data 2>&1)
            rc=$?
            [ "$mode" != "quiet" ] && [ -n "$out3" ] && printf '%s\n' "$out3"
        fi
    fi
    return "$rc"
}

if [ ! -e "$PSNAP/.captured" ] && ! grep -qE " /data " /proc/mounts 2>/dev/null; then
    rm -rf "$PSNAP" 2>/dev/null; mkdir -p "$PSNAP"
    cp -a "$KDIR" "$PSNAP/primary" 2>/dev/null
    cp -a "$BDIR" "$PSNAP/backup"  2>/dev/null
    touch "$PSNAP/.captured"
    sync
    echo "[pristine key snapshot captured -> $PSNAP]"
fi

ROTCACHE=/metadata/_rot_cache
if [ -e "$KDIR/rot" ] && ! grep -qE " /data " /proc/mounts 2>/dev/null; then
    cur=""
    if [ -s "$ROTCACHE" ]; then
        c=$(tr -dc '0-9a-fA-F' < "$ROTCACHE" 2>/dev/null)
        [ "${#c}" = "32" ] && cur="$c" && echo "[ROT sync: cached $cur]"
    fi
    if [ -z "$cur" ]; then
        echo "[ROT sync: probing current ROT]"
        vdc_mount_data quiet >/dev/null 2>&1
        if ! grep -qE " /data " /proc/mounts 2>/dev/null; then
            cur=$(logcat -d -b all 2>/dev/null | grep "getRotStr rot value" | tail -1 | sed 's/.*value : *//' | tr -dc '0-9a-fA-F')
            [ "${#cur}" = "32" ] && printf '%s' "$cur" > "$ROTCACHE"
        fi
    fi
    if [ "${#cur}" = "32" ]; then
        esc=$(echo "$cur" | sed 's/\(..\)/\\x\1/g')
        [ -e "$KDIR/rot.orig" ] || cp -a "$KDIR/rot" "$KDIR/rot.orig" 2>/dev/null
        [ -e "$BDIR/rot.orig" ] || cp -a "$BDIR/rot" "$BDIR/rot.orig" 2>/dev/null
        printf "$esc" > "$KDIR/rot"
        [ -d "$BDIR" ] && printf "$esc" > "$BDIR/rot"
        echo "ROT synced temporarily: $cur"
    fi
fi

mt=0
while [ "$mt" -lt 5 ]; do
    grep -qE " /data " /proc/mounts 2>/dev/null && break
    vdc_mount_data 2>&1
    m=0; while [ "$m" -lt 30 ]; do grep -qE " /data " /proc/mounts 2>/dev/null && break; m=$((m + 1)); sleep 0.1; done
    grep -qE " /data " /proc/mounts 2>/dev/null && break
    mt=$((mt + 1)); [ "$mt" -lt 5 ] && sleep 3
done

KS2_DB=/data/misc/keystore/persistent.sqlite
KS2_SNAP=/tmp/.ks2_snap.db
rm -f "$KS2_SNAP" 2>/dev/null

if grep -qE " /data " /proc/mounts 2>/dev/null; then
    echo "SUCCESS: /data mounted"
    "$RP" ro.crypto.fs_crypto_blkdev /dev/block/mapper/userdata 2>/dev/null \
        || setprop ro.crypto.fs_crypto_blkdev /dev/block/mapper/userdata

    mkdir -p /sdcard "/Internal Storage" 2>/dev/null
    if [ -d /data/media/0 ]; then
        mountpoint -q /sdcard 2>/dev/null \
            || /system/bin/toybox mount --bind /data/media/0 /sdcard 2>/dev/null || true
        mountpoint -q "/Internal Storage" 2>/dev/null \
            || /system/bin/toybox mount --bind /data/media/0 "/Internal Storage" 2>/dev/null || true
    fi
else
    echo "FAIL: /data not mounted"
    rm -f "$ROTCACHE" 2>/dev/null
fi

# 6a. FBE layer (Pass 1: DE -> shield persistent.sqlite -> hermesd gated -> Pass 2: CE)
if grep -qE " /data " /proc/mounts 2>/dev/null \
   && [ -e /data/unencrypted/key/keymaster_key_blob ] \
   && [ -x /system/bin/de_keyinstall ]; then
    echo "----- FBE pass 1: install DE keys -----"
    lrun /system/bin/de_keyinstall 2>&1
    echo "fscrypt keyring now: $(cat /proc/keys 2>/dev/null | grep -c fscrypt) key(s)"

    # Shield persistent.sqlite from recovery keystore2
    if [ -f "$KS2_DB" ] && cp -a "$KS2_DB" "$KS2_SNAP" 2>/dev/null; then
        mount --bind "$KS2_SNAP" "$KS2_DB" 2>/dev/null \
            && echo "ks2-db-protected: bind-mount active"
    fi

    # Start hermesd ONLY if binary exists AND gatekeeper markers resolve post-DE (prevents Weaver wipe)
    km_hermes_up=0
    if [ -e /vendor/bin/hermesd ] && { [ -e /data/vendor/gatekeeper/.weaver_support ] || [ -e /data/vendor/gatekeeper/.coldboot ]; }; then
        start_svc decrypt-hermes
        km_hermes_up=1
        echo "hermes/Weaver started (marker present -> eSE safe)"
    else
        if [ ! -e /vendor/bin/hermesd ]; then
            echo "hermes/Weaver SKIPPED (hermesd binary missing)"
        else
            echo "hermes/Weaver SKIPPED (gatekeeper markers absent -> avoiding eSE wipe)"
        fi
        if [ -d /data/system_de/0/spblob ]; then
            wc_weaver=0
            wc_pwd=0
            for sf in /data/system_de/0/spblob/*.weaver; do
                [ -f "$sf" ] && wc_weaver=$((wc_weaver + 1))
            done
            for sf in /data/system_de/0/spblob/*.pwd; do
                [ -f "$sf" ] && wc_pwd=$((wc_pwd + 1))
            done
            echo "spblob summary: weaver_files=$wc_weaver pwd_files=$wc_pwd"
        fi
    fi

    if [ "$km_hermes_up" = 1 ]; then
        n=0; while [ "$n" -lt 30 ] && [ "$(getprop init.svc.decrypt-hermes)" != "running" ]; do
            n=$((n + 1)); sleep 0.1
        done
        sleep 1
        echo "----- FBE pass 2: CE unlock (no PIN / empty-LSKF) -----"
        lrun /system/bin/de_keyinstall 2>&1
        echo "fscrypt keyring now: $(cat /proc/keys 2>/dev/null | grep -c fscrypt) key(s)"
    fi
fi

# Stop keystore2 to release /data and remove persistent.sqlite shield
if [ "$(getprop init.svc.decrypt-keystore2)" = "running" ]; then
    setprop ctl.stop decrypt-keystore2
    echo "keystore2 stopped"
fi
if [ -f "$KS2_SNAP" ]; then
    /system/bin/toybox umount "$KS2_DB" 2>/dev/null || true
    rm -f "$KS2_SNAP" 2>/dev/null
    echo "ks2-db shield removed"
fi

# CRITICAL SAFETY: ALWAYS restore pristine /metadata key dir before exit
if [ -e "$PSNAP/.captured" ]; then
    for f in keymaster_key_blob rot secdiscardable encrypted_key version encrypt_done; do
        [ -e "$PSNAP/primary/$f" ] && cp -a "$PSNAP/primary/$f" "$KDIR/$f" 2>/dev/null
    done
    for f in keymaster_key_blob rot integrity secdiscardable encrypted_key version encrypt_done; do
        [ -e "$PSNAP/backup/$f" ] && cp -a "$PSNAP/backup/$f" "$BDIR/$f" 2>/dev/null
    done
    rm -f "$KDIR/rot.orig" "$BDIR/rot.orig" 2>/dev/null
    sync
    echo "pristine metadata key restored -> Android boot safe"
fi

# Optional display mount of /system_root
if ! grep -qE " /system_root " /proc/mounts 2>/dev/null && [ -e /dev/block/mapper/system ]; then
    mkdir -p /system_root 2>/dev/null
    mount -o ro /dev/block/mapper/system /system_root 2>/dev/null || true
fi

touch /tmp/.decrypt_done
echo "===== decrypt done ====="
