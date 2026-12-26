#!/system/bin/sh
# Carbon Recovery (dm1q) - Phase 1 Live /tmp Test (Layer 1: Metadata Encryption)
# Runs strictly from /tmp/carbon_test/ inside the stock A12 TWRP without flashing anything.
# MANDATORY SAFETY: Captures pristine /metadata key snapshot BEFORE touching vold and
# ALWAYS restores it via trap on exit/error so normal Android boot is never corrupted.

set -u
WORK=/tmp/carbon_test
LOG="$WORK/phase1.log"
PIDS="$WORK/pids"
SYS=/decrypt
LK="$SYS/system/bin/bootstrap/linker64"
LIBS="$SYS/system/lib64/bootstrap:$SYS/system/lib64:/vendor/lib64:/vendor/lib64/hw"
VNDK_DIR="$WORK/vndk33"
VLIBS="/vendor/lib64:/vendor/lib64/hw:$VNDK_DIR/lib64:$SYS/system/lib64/bootstrap:$SYS/system/lib64"
STUB="$WORK/libicu_stub.so"
SOCKEXEC="$WORK/sockexec"
APEXSTUB="$WORK/apexservice_stub"

mkdir -p "$WORK"
: > "$PIDS"
exec >>"$LOG" 2>&1

echo "===== Carbon Recovery (dm1q) Phase 1 start (uptime $(cat /proc/uptime 2>/dev/null)) ====="

KDIR=/metadata/vold/metadata_encryption/key
BDIR=/metadata/sec_backup/metadata_encryption/key
PSNAP=/metadata/_pristine_metakey
SNAP_TAKEN=0

restore_pristine_metakey() {
    if [ "$SNAP_TAKEN" = "1" ] && [ -e "$PSNAP/.captured" ]; then
        for f in keymaster_key_blob rot secdiscardable encrypted_key version encrypt_done; do
            [ -e "$PSNAP/primary/$f" ] && cp -a "$PSNAP/primary/$f" "$KDIR/$f" 2>/dev/null
        done
        for f in keymaster_key_blob rot integrity secdiscardable encrypted_key version encrypt_done; do
            [ -e "$PSNAP/backup/$f" ] && cp -a "$PSNAP/backup/$f" "$BDIR/$f" 2>/dev/null
        done
        rm -f "$KDIR/rot.orig" "$BDIR/rot.orig" 2>/dev/null
        sync
        echo "[SAFETY] pristine metadata key restored (rot=$(od -An -tx1 "$KDIR/rot" 2>/dev/null | tr -d ' \n'))"
    fi
}
trap restore_pristine_metakey EXIT INT TERM

lrun() {
    (
        export LD_PRELOAD="$STUB"
        export LD_LIBRARY_PATH="$LIBS"
        export ANDROID_DATA=/data
        export ANDROID_ROOT=/system
        exec "$LK" "$@"
    )
}

start_bg() {
    local name="$1"; shift
    "$@" >>"$WORK/${name}.log" 2>&1 &
    local pid=$!
    echo "$pid $name" >> "$PIDS"
    echo "started $name (pid=$pid)"
}

prop_from() { grep -m1 "^$2=" "$1" 2>/dev/null | cut -d= -f2-; }

# Pre-flight checks
for f in "$STUB" "$SOCKEXEC" "$APEXSTUB"; do
    if [ ! -e "$f" ]; then
        echo "FATAL: missing $f"
        exit 1
    fi
done
chmod 0755 "$SOCKEXEC" "$APEXSTUB" "$STUB"

# Clear log buffers for clean readiness polls
logcat -c -b all 2>/dev/null

# 1. Mount /metadata (dm1q uses ext4!)
if ! grep -qE " /metadata " /proc/mounts 2>/dev/null; then
    MD=$(ls /dev/block/by-name/metadata /dev/block/bootdevice/by-name/metadata 2>/dev/null | head -1)
    [ -n "$MD" ] && mount -t ext4 "$MD" /metadata 2>/dev/null
fi
if grep -qE " /metadata " /proc/mounts 2>/dev/null; then
    echo "/metadata mounted (ext4)"
else
    echo "FATAL: /metadata not mounted"
    exit 1
fi

# 2. Mount A-only logical system -> /decrypt, vendor -> /vendor, odm -> /odm
#    Unmount any pre-existing /vendor/firmware_mnt BEFORE mounting /vendor so it is not
#    shadowed underneath /vendor (which would cause EBUSY when remounting apnhlos).
if [ ! -e /vendor/bin/qseecomd ]; then
    /system/bin/toybox umount /vendor/firmware_mnt 2>/dev/null || true
    mount -o ro /dev/block/mapper/vendor /vendor 2>/dev/null || {
        echo "FATAL: failed to mount /dev/block/mapper/vendor at /vendor"
        exit 1
    }
fi
if [ ! -e "$LK" ]; then
    mkdir -p "$SYS" 2>/dev/null
    mount -o ro /dev/block/mapper/system "$SYS" 2>/dev/null || {
        echo "FATAL: failed to mount /dev/block/mapper/system at $SYS"
        exit 1
    }
fi
if [ -e /dev/block/mapper/odm ] && ! grep -qE " /odm " /proc/mounts 2>/dev/null; then
    mount -o ro /dev/block/mapper/odm /odm 2>/dev/null && echo "/odm mounted (breaks /odm/etc symlink loop)"
fi

# 2b. Mount system_ext and extract/loop-mount com.android.vndk.v33.apex (vendor HALs need VNDK 33 libs!)
mkdir -p "$WORK/system_ext" "$VNDK_DIR" 2>/dev/null
if [ -e /dev/block/mapper/system_ext ] && ! grep -qE " $WORK/system_ext " /proc/mounts 2>/dev/null; then
    mount -o ro /dev/block/mapper/system_ext "$WORK/system_ext" 2>/dev/null && echo "system_ext mounted"
fi
if [ ! -e "$VNDK_DIR/lib64/libbase.so" ] && [ -e "$WORK/system_ext/apex/com.android.vndk.v33.apex" ]; then
    if [ ! -s "$WORK/vndk33.img" ]; then
        unzip -p "$WORK/system_ext/apex/com.android.vndk.v33.apex" apex_payload.img > "$WORK/vndk33.img" 2>/dev/null
    fi
    mount -o loop,ro "$WORK/vndk33.img" "$VNDK_DIR" 2>/dev/null \
        && echo "vndk33 apex mounted ($VNDK_DIR/lib64/libbase.so=$([ -e "$VNDK_DIR/lib64/libbase.so" ] && echo ok || echo MISS))" \
        || echo "WARN: failed to loop-mount vndk33.img"
fi
mkdir -p "$WORK/km_shims"
rm -f "$WORK/km_shims/"*
# VNDK 33 + vendor shims verified live on dm1q (GZL3 A17 system + VNDK 33 vendor)
ln -sf "$VNDK_DIR/lib64/libbase.so" "$WORK/km_shims/libbase.so"
ln -sf "$VNDK_DIR/lib64/libcrypto.so" "$WORK/km_shims/libcrypto.so"
for l in libcppbor_external.so libcppcose_rkp.so libkeymaster_messages.so \
         libkeymaster_portable.so libpuresoftkeymasterdevice.so \
         libsoft_attestation_cert.so libkeymaster4support.so libkeymaster4_1support.so; do
    [ -e "/vendor/lib64/$l" ] && ln -sf "/vendor/lib64/$l" "$WORK/km_shims/$l"
done
KMLIBS="$WORK/km_shims:$SYS/system/lib64/bootstrap:$SYS/system/lib64:/vendor/lib64:/vendor/lib64/hw:$VNDK_DIR/lib64"

# 3. Mount apnhlos -> /vendor/firmware_mnt (on dm1q, split skeymast.mdt + .b00..b08).
mkdir -p /vendor/firmware_mnt 2>/dev/null
if [ ! -e /vendor/firmware_mnt/image/skeymast.mdt ]; then
    FWOPTS="ro,uid=0,gid=1000,fmask=337,dmask=227,shortname=lower"
    APNHLOS=$(ls /dev/block/bootdevice/by-name/apnhlos /dev/block/by-name/apnhlos /dev/block/platform/soc/1d84000.ufshc/by-name/apnhlos 2>/dev/null | head -1)
    if [ -n "$APNHLOS" ]; then
        mount -t vfat -o "$FWOPTS" "$APNHLOS" /vendor/firmware_mnt 2>/dev/null \
            || mount -t vfat -o ro "$APNHLOS" /vendor/firmware_mnt 2>/dev/null || true
    fi
fi
echo "linker=$([ -e "$LK" ] && echo ok || echo MISS) vendor=$([ -e /vendor/bin/qseecomd ] && echo ok || echo MISS) trustlet=$([ -e /vendor/firmware_mnt/image/skeymast.mdt ] && echo ok || echo MISS)"
ls -la /vendor/firmware_mnt/image/skeymast.mdt 2>/dev/null || echo "WARN: skeymast.mdt missing"

# 4. dm1q VINTF overlay: promote manifest_kalama.xml -> manifest.xml & strip HIDL StrongBox
if [ ! -e /vendor/etc/vintf/manifest.xml ]; then
    rm -rf /tmp/vintf_src
    mkdir -p /tmp/vintf_src
    cp -a /vendor/etc/vintf/. /tmp/vintf_src/ 2>/dev/null
    if [ -e /tmp/vintf_src/manifest_kalama.xml ]; then
        awk '
            /<hal[ >]/ { buf=""; inhal=1 }
            inhal {
                buf = buf $0 "\n"
                if ($0 ~ /<\/hal>/) {
                    inhal=0
                    if (buf ~ /android\.hardware\.keymaster/ && buf ~ /strongbox/) {
                        next
                    }
                    printf "%s", buf
                }
                next
            }
            { print }
        ' /tmp/vintf_src/manifest_kalama.xml > /tmp/vintf_src/manifest.xml
        rm -f /tmp/vintf_src/manifest_kalama.xml
    else
        echo "FATAL: manifest_kalama.xml not found in /vendor/etc/vintf/"
        exit 1
    fi
    mount --bind /tmp/vintf_src /vendor/etc/vintf
    echo "vintf overlay bound (manifest_kalama.xml -> manifest.xml, strongbox stripped)"
    echo "  keymint entries in manifest.xml: $(grep -c 'IKeyMintDevice' /vendor/etc/vintf/manifest.xml 2>/dev/null)"
    echo "  strongbox entries remaining: $(grep -c 'strongbox' /vendor/etc/vintf/manifest.xml 2>/dev/null)"
fi

# 5. Mount efs + persist RO for fast KeyMint TA load
for spec in efs:/mnt/vendor/efs persist:/mnt/vendor/persist; do
    name=${spec%%:*}; mp=${spec##*:}
    mkdir -p "$mp" 2>/dev/null
    if ! grep -q " $mp " /proc/mounts 2>/dev/null; then
        dev=$(ls /dev/block/by-name/$name /dev/block/bootdevice/by-name/$name 2>/dev/null | head -1)
        [ -n "$dev" ] && mount -t ext4 -o ro "$dev" "$mp" 2>/dev/null \
            && echo "efs-prov: mounted $name ($dev) ro -> $mp" \
            || echo "efs-prov: skipped/failed $name"
    fi
done

mkdir -p /tmp/misc/keystore /metadata/keystore /data/vendor/keymaster /mnt/vendor/efs/DAK 2>/dev/null
chmod 0775 /data/vendor/keymaster 2>/dev/null || true

# 6. Set props from mounted GZL3 system/vendor
RP=/system/bin/resetprop
setprop sys.boot_completed 1
setprop apexd.status activated

SYS_BP=/decrypt/system/build.prop
VEN_BP=/vendor/build.prop
REL=$(prop_from "$SYS_BP" ro.build.version.release)
FP=$(prop_from "$SYS_BP" ro.system.build.fingerprint)
BTYPE=$(prop_from "$SYS_BP" ro.system.build.type)
BTAGS=$(prop_from "$SYS_BP" ro.system.build.tags)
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
echo "props: rel=$(getprop ro.build.version.release) fp=$(getprop ro.build.fingerprint) dm_fmt=$(getprop ro.crypto.dm_default_key.options_format.version)"

# 7. Stop A12 keystore2 + servicemanager
setprop ctl.stop keystore2 2>/dev/null || true
setprop ctl.stop servicemanager 2>/dev/null || true
n=0; while [ "$n" -lt 30 ] && [ "$(getprop init.svc.servicemanager)" = "running" ]; do
    n=$((n + 1)); sleep 0.1
done
echo "A12 servicemanager state=$(getprop init.svc.servicemanager)"

# 8. Start GZL3 servicemanager as root
start_bg servicemanager env LD_PRELOAD="$STUB" LD_LIBRARY_PATH="$LIBS" ANDROID_DATA=/data ANDROID_ROOT=/system \
    "$LK" "$SYS/system/bin/servicemanager"
n=0; while [ "$n" -lt 60 ] && [ "$(getprop servicemanager.ready)" != "true" ]; do
    n=$((n + 1)); sleep 0.1
done
echo "GZL3 servicemanager.ready=$(getprop servicemanager.ready) (~$((n * 100))ms)"

# 9. Start apexservice_stub
start_bg apexservice_stub env LD_PRELOAD="$STUB" LD_LIBRARY_PATH="$LIBS" ANDROID_DATA=/data ANDROID_ROOT=/system \
    "$LK" "$APEXSTUB"
sleep 0.3

# 10. Start qseecomd via sockexec (notify-topology socket, root + drmrpc=3031)
start_bg qseecomd env LD_PRELOAD="$STUB" LD_LIBRARY_PATH="$LIBS" ANDROID_DATA=/data ANDROID_ROOT=/system \
    "$SOCKEXEC" -u 0 -g 0 -G 3031 -s notify-topology:0660:1000:3031 -- \
    "$LK" /vendor/bin/qseecomd
n=0; while [ "$n" -lt 48 ]; do
    logcat -d -b all 2>/dev/null | grep -q "QSEECOM DAEMON RUNNING" && { echo "qseecomd: TEE up (~$((n * 250))ms)"; break; }
    n=$((n + 1)); sleep 0.25
done
[ "$n" -ge 48 ] && echo "WARN: qseecomd poll timeout"

# 11. Wait 1.5s for SM VINTF commit, then start KeyMint with backoff
sleep 1.5
KM_DONE="Adding SKeymint.*services is done"
km_ok=0
for attempt in 1 2 3 4 5 6 7 8; do
    # Keep GZL3 LL-NDK (libbinder_ndk/libbinder/liblog) matched, shim ONLY vndk33 libbase.so,
    # and preload vendor keymint-V1-ndk.so for IRemotelyProvisionedComponent::descriptor.
    env LD_PRELOAD="$STUB:/vendor/lib64/android.hardware.security.keymint-V1-ndk.so" LD_LIBRARY_PATH="$KMLIBS" ANDROID_DATA=/data ANDROID_ROOT=/system \
        "$SOCKEXEC" -u 1000 -g 1000 -G 3031 -- \
        "$LK" /vendor/bin/hw/android.hardware.security.keymint-service >>"$WORK/keymint.log" 2>&1 &
    km_pid=$!
    j=0
    while [ "$j" -lt 32 ]; do
        if logcat -d -b all 2>/dev/null | grep -qE "$KM_DONE"; then
            km_ok=1
            echo "$km_pid keymint" >> "$PIDS"
            break
        fi
        kill -0 "$km_pid" 2>/dev/null || break
        j=$((j + 1)); sleep 0.05
    done
    [ "$km_ok" = "1" ] && { echo "keymint registered on attempt $attempt (pid=$km_pid)"; break; }
    kill "$km_pid" 2>/dev/null || true
    echo "keymint attempt $attempt failed, backing off..."
    sleep 1
done
[ "$km_ok" = "1" ] || echo "WARN: keymint did not register after 8 attempts"

# 12. Start keystore2 and wait for KeyMint TA shared-secret handshake
HS_RE="computeSharedSecret: ret 0|Shared secret negotiation concluded"
start_bg keystore2 env LD_PRELOAD="$STUB" LD_LIBRARY_PATH="$LIBS" ANDROID_DATA=/data ANDROID_ROOT=/system \
    "$LK" "$SYS/system/bin/keystore2" /tmp/misc/keystore
echo "waiting for KeyMint TA warm-up..."
w=0
while [ "$w" -lt 300 ]; do
    logcat -d -b all 2>/dev/null | grep -qE "$HS_RE" && break
    w=$((w + 1)); sleep 0.2
done
echo "keymint TA warm after ~$((w / 5))s (handshake $([ "$w" -lt 300 ] && echo seen || echo TIMEOUT))"

# 13. Start vold via sockexec (vold, cryptd, knoxnative sockets)
start_bg vold env LD_PRELOAD="$STUB" LD_LIBRARY_PATH="$LIBS" ANDROID_DATA=/data ANDROID_ROOT=/system \
    "$SOCKEXEC" -u 0 -g 0 -G 1009 -s vold:0660:0:1009 -s cryptd:0660:0:1009 -s knoxnative:0660:0:0 -- \
    "$LK" "$SYS/system/bin/vold" \
    --blkid_context=u:r:recovery:s0 --blkid_untrusted_context=u:r:recovery:s0 \
    --fsck_context=u:r:recovery:s0 --fsck_untrusted_context=u:r:recovery:s0
sleep 1.5

# 14. MANDATORY SAFETY: capture pristine /metadata key snapshot BEFORE calling vdc
USERDATA=$(ls /dev/block/by-name/userdata /dev/block/bootdevice/by-name/userdata /dev/block/platform/soc/1d84000.ufshc/by-name/userdata 2>/dev/null | head -1)
echo "userdata=$USERDATA"
if [ ! -e "$PSNAP/.captured" ] && ! grep -qE " /data " /proc/mounts 2>/dev/null; then
    rm -rf "$PSNAP" 2>/dev/null; mkdir -p "$PSNAP"
    cp -a "$KDIR" "$PSNAP/primary" 2>/dev/null
    cp -a "$BDIR" "$PSNAP/backup"  2>/dev/null
    touch "$PSNAP/.captured"
    sync
    echo "[SAFETY] pristine metadata key snapshot captured -> $PSNAP"
fi
SNAP_TAKEN=1

# 15. ROT sync + vdc cryptfs mountFstab
if [ -e "$KDIR/rot" ] && ! grep -qE " /data " /proc/mounts 2>/dev/null; then
    echo "[ROT sync] probing current ROT via mountFstab..."
    lrun "$SYS/system/bin/vdc" cryptfs mountFstab "$USERDATA" /data false "" >/dev/null 2>&1
    if ! grep -qE " /data " /proc/mounts 2>/dev/null; then
        cur=$(logcat -d -b all 2>/dev/null | grep "getRotStr rot value" | tail -1 | sed 's/.*value : *//' | tr -dc '0-9a-fA-F')
        if [ "${#cur}" = "32" ]; then
            esc=$(echo "$cur" | sed 's/\(..\)/\\x\1/g')
            printf "$esc" > "$KDIR/rot"
            [ -d "$BDIR" ] && printf "$esc" > "$BDIR/rot"
            echo "ROT synced temporarily to: $cur"
        else
            echo "ROT sync: no ROT value logged (proceeding)"
        fi
    fi
fi

mt=0
while [ "$mt" -lt 5 ]; do
    grep -qE " /data " /proc/mounts 2>/dev/null && break
    echo "[vdc cryptfs mountFstab attempt $((mt + 1))/5]"
    lrun "$SYS/system/bin/vdc" cryptfs mountFstab "$USERDATA" /data false "" 2>&1
    sleep 1
    grep -qE " /data " /proc/mounts 2>/dev/null && break
    mt=$((mt + 1)); [ "$mt" -lt 5 ] && sleep 2
done

if grep -qE " /data " /proc/mounts 2>/dev/null; then
    echo "SUCCESS: /data mounted!"
    grep -E " /data " /proc/mounts
    ls -la /data/unencrypted/key/ 2>&1 || true
else
    echo "FAIL: /data not mounted"
fi

echo "===== Phase 1 done ====="
