#!/usr/bin/env bash
# Non-destructive PC-side ADB diagnostic & /metadata backup helper for Galaxy S23 Ultra (dm3q / SM-S918B).
# Never modifies device partitions, keys, or recovery state.
set -euo pipefail

PROJ="$(cd "$(dirname "$0")/.." && pwd)"

usage() {
    cat <<'EOF'
Usage: ./scripts/dm3q_live_check.sh <command> [args]

Commands:
  preflight                     Verify device is in dm3q TWRP recovery and inspect kernel/nodes/modules
  backup-metadata [out_dir]     Read-only pull of /metadata key dirs + SHA256SUMS.txt
                                (default: prebuilt/metadata_backup_pc/dm3q_<timestamp>)
  verify-post-decrypt <dir>     Pull /tmp/decrypt.log, inspect fscrypt keys, /data/media/0,
                                compare live /metadata hashes vs <dir>/SHA256SUMS.txt,
                                and check vendor_teardown mount/service state
  android-probe [--print]       Read-only KernelSU/root Android probe (KeyMint, VINTF,
                                VNDK, hwservicemanager, hermesd/Weaver vs spblob counts);
                                use --print to output the standalone Termux script
  -h, --help                    Show this help message and exit
EOF
}

require_recovery() {
    command -v adb >/dev/null 2>&1 || { echo "ERROR: adb not found in PATH" >&2; exit 1; }
    local state
    state="$(adb get-state 2>/dev/null || true)"
    if [ "$state" != "recovery" ]; then
        echo "ERROR: expected adb state 'recovery', got '${state:-disconnected}'" >&2
        exit 1
    fi
}

cmd_preflight() {
    require_recovery
    local dev model
    dev="$(adb shell getprop ro.product.device | tr -d '\r')"
    model="$(adb shell getprop ro.product.model | tr -d '\r')"
    echo "Device: $dev ($model)"
    if [ "$dev" != "dm3q" ]; then
        echo "ERROR: expected ro.product.device=dm3q, got '$dev'" >&2
        exit 1
    fi
    echo "Kernel: $(adb shell uname -a | tr -d '\r')"

    echo "--- Required device nodes & block paths ---"
    for p in \
        /dev/qseecom \
        /dev/k250a \
        /dev/block/bootdevice/by-name/apnhlos \
        /dev/block/by-name/metadata \
        /dev/block/mapper/system \
        /dev/block/mapper/vendor \
        /dev/block/mapper/odm \
        /dev/block/mapper/system_ext; do
        adb shell "[ -e '$p' ] && echo '  OK: $p' || echo '  MISS: $p'" | tr -d '\r'
    done

    echo "--- Loaded kernel modules (subset) ---"
    for m in qseecom_proxy crypto_qti_hwkm ufshcd_crypto_qti smcinvoke_dlkm wez02; do
        adb shell "grep -q '^${m} ' /proc/modules && echo '  LOADED: $m' || echo '  NOT_LOADED: $m'" | tr -d '\r'
    done

    echo "--- Initial /data mount state (should be locked/unmounted on fresh boot) ---"
    adb shell "grep -E ' /data ' /proc/mounts || echo '  OK: /data is not mounted (locked by default)'" | tr -d '\r'
}

cmd_backup_metadata() {
    require_recovery
    local ts out_dir
    ts="$(date +%Y%m%d_%H%M%S)"
    out_dir="${1:-$PROJ/prebuilt/metadata_backup_pc/dm3q_${ts}}"
    mkdir -p "$out_dir/vold_metadata_encryption" "$out_dir/sec_backup_metadata_encryption"

    echo "Ensuring /metadata is mounted read-only if not already mounted..."
    adb shell "grep -q ' /metadata ' /proc/mounts || mount -t ext4 -o ro /dev/block/by-name/metadata /metadata"

    echo "Pulling key directories into $out_dir (read-only)..."
    adb pull /metadata/vold/metadata_encryption/key/. "$out_dir/vold_metadata_encryption/" >/dev/null
    adb shell "[ -d /metadata/sec_backup/metadata_encryption/key ]" >/dev/null 2>&1 \
        && adb pull /metadata/sec_backup/metadata_encryption/key/. "$out_dir/sec_backup_metadata_encryption/" >/dev/null \
        || echo "WARN: /metadata/sec_backup/metadata_encryption/key not present"

    (
        cd "$out_dir"
        find vold_metadata_encryption sec_backup_metadata_encryption -type f | sort | xargs -r sha256sum > SHA256SUMS.txt
    )
    echo "Backup complete: $out_dir"
    echo "Checksums saved: $out_dir/SHA256SUMS.txt (keep private; do NOT commit)"
    cat "$out_dir/SHA256SUMS.txt"
}

cmd_verify_post_decrypt() {
    require_recovery
    local backup_dir="${1:-}"
    if [ -z "$backup_dir" ] || [ ! -f "$backup_dir/SHA256SUMS.txt" ]; then
        echo "ERROR: provide backup_dir containing SHA256SUMS.txt" >&2
        exit 1
    fi

    echo "--- Pulling /tmp/decrypt.log ---"
    adb pull /tmp/decrypt.log "$backup_dir/decrypt.log" >/dev/null && echo "  Saved: $backup_dir/decrypt.log" || echo "  WARN: /tmp/decrypt.log missing"

    echo "--- fscrypt keys in /proc/keys ---"
    adb shell "grep -c fscrypt /proc/keys 2>/dev/null || echo 0" | tr -d '\r' | xargs -I{} echo "  fscrypt key count: {}"

    echo "--- /data/media/0 visibility ---"
    adb shell "[ -d /data/media/0 ] && ls -1 /data/media/0 | head -n 20 || echo '  /data/media/0 not accessible'" | tr -d '\r'

    echo "--- Comparing live /metadata key SHA-256 against backup ---"
    local rc=0
    while read -r expected rel; do
        [ -n "$expected" ] || continue
        local dev_path=""
        case "$rel" in
            vold_metadata_encryption/*)
                dev_path="/metadata/vold/metadata_encryption/key/${rel#vold_metadata_encryption/}" ;;
            sec_backup_metadata_encryption/*)
                dev_path="/metadata/sec_backup/metadata_encryption/key/${rel#sec_backup_metadata_encryption/}" ;;
            *) continue ;;
        esac
        local actual
        actual="$(adb shell "sha256sum '$dev_path' 2>/dev/null | cut -d' ' -f1" | tr -d '\r')"
        if [ "$actual" = "$expected" ]; then
            echo "  OK: $rel ($actual)"
        else
            echo "  MISMATCH: $rel expected=$expected actual=${actual:-MISSING}" >&2
            rc=1
        fi
    done < "$backup_dir/SHA256SUMS.txt"

    echo "--- vendor_teardown state (running decrypt services & mounts) ---"
    for svc in decrypt-hermes decrypt-keymint decrypt-qseecomd decrypt-vold decrypt-keystore2 decrypt-apexservice decrypt-hwservicemanager decrypt-servicemanager; do
        local st
        st="$(adb shell "getprop init.svc.$svc" | tr -d '\r')"
        [ -n "$st" ] && echo "  $svc: $st"
    done
    adb shell "grep -E ' (/vendor|/decrypt|/decrypt_se|/odm|/tmp/vndk33|/system_root|/vendor/firmware_mnt|/vendor/etc/vintf) ' /proc/mounts || echo '  OK: no decrypt/vendor mounts active'" | tr -d '\r'

    if [ "$rc" -ne 0 ]; then
        echo "ERROR: /metadata hash mismatch detected! Do NOT reboot to Android before inspecting." >&2
        exit 1
    fi
    echo "PASS: /metadata integrity matches backup."
}

emit_android_probe_script() {
    cat <<'PROBE'
#!/system/bin/sh
# Non-destructive, read-only dm3q Evolution X / AOSP / One UI Android probe.
# Run as root (KernelSU su / Termux / adb shell su). NEVER reads key bytes, handles, or PINs.
echo "=== Device & ROM ==="
for p in ro.product.device ro.product.model ro.build.version.release ro.build.version.sdk \
         ro.build.fingerprint ro.build.version.security_patch ro.vendor.build.security_patch \
         ro.hardware.keystore ro.security.keystore.keytype ro.crypto.state ro.crypto.type; do
    echo "  $p=$(getprop "$p")"
done
echo "  kernel=$(uname -r)"
if command -v ksud >/dev/null 2>&1; then
    echo "  ksud=$(ksud -V 2>/dev/null || echo present)"
else
    echo "  ksud=not-in-PATH"
fi
echo "  /data/adb/ksu=$([ -d /data/adb/ksu ] && echo present || echo absent)"
echo "  su_ver=$(su -v 2>/dev/null || echo unknown)"

echo "=== Partition sizes (bytes) ==="
for part in recovery boot init_boot metadata; do
    dev=""
    for cand in "/dev/block/by-name/$part" "/dev/block/bootdevice/by-name/$part"; do
        [ -e "$cand" ] && { dev="$cand"; break; }
    done
    if [ -n "$dev" ]; then
        real="$(readlink -f "$dev" 2>/dev/null || echo "$dev")"
        sz="$(blockdev --getsize64 "$dev" 2>/dev/null || echo unknown)"
        note=""
        [ "$part" = "recovery" ] && [ "$sz" = "109051904" ] && note=" (OK: 104 MiB dm3q)"
        echo "  $part: $real size=$sz$note"
    else
        echo "  $part: MISSING"
    fi
done

echo "=== Mount filesystem types ==="
for mp in / /system /system_ext /vendor /product /odm /metadata /data; do
    line="$(awk -v m="$mp" '$2==m {print $1" fstype="$3" opts="$4}' /proc/mounts 2>/dev/null | head -n 1)"
    if [ -n "$line" ]; then
        echo "  $mp: $line"
    else
        echo "  $mp: not-mounted"
    fi
done

echo "=== KeyMint binaries & vendor crypto libs ==="
ls -1 /vendor/bin/hw/*keymint* /vendor/bin/hw/*keymaster* 2>/dev/null | sed 's/^/  bin: /' || echo "  bin: none"
ls -1 /vendor/lib64/*keymint* /vendor/lib64/*libcrypto* /vendor/lib64/*libcppbor* 2>/dev/null | sed 's/^/  lib: /' || echo "  lib: none"

echo "=== VINTF manifests & declared security HALs ==="
for vf in /vendor/etc/vintf/*.xml /vendor/etc/vintf/manifest/*.xml; do
    [ -f "$vf" ] || continue
    flags=""
    grep -qi "strongbox" "$vf" 2>/dev/null && flags="$flags strongbox"
    grep -q "IKeyMintDevice" "$vf" 2>/dev/null && flags="$flags IKeyMintDevice"
    grep -q "IWeaver" "$vf" 2>/dev/null && flags="$flags IWeaver"
    grep -q "IGatekeeper" "$vf" 2>/dev/null && flags="$flags IGatekeeper"
    if [ -n "$flags" ]; then
        echo "  $vf:$flags"
    else
        echo "  $vf"
    fi
done

echo "=== hwservicemanager & VNDK 33 APEX ==="
for hm in /system_ext/bin/hwservicemanager /system/bin/hwservicemanager; do
    echo "  $hm: $([ -e "$hm" ] && echo present || echo absent)"
done
for vx in /system_ext/apex/com.android.vndk.v33.apex /system/apex/com.android.vndk.v33.apex; do
    echo "  $vx: $([ -e "$vx" ] && echo present || echo absent)"
done

echo "=== hermesd / Weaver vs Gatekeeper (existence & counts ONLY) ==="
echo "  /vendor/bin/hermesd: $([ -e /vendor/bin/hermesd ] && echo present || echo absent)"
echo "  init.svc.hermesd=$(getprop init.svc.hermesd)"
echo "  pidof hermesd=$(pidof hermesd 2>/dev/null || echo none)"
echo "  .weaver_support=$([ -e /data/vendor/gatekeeper/.weaver_support ] && echo present || echo absent)"
echo "  .coldboot=$([ -e /data/vendor/gatekeeper/.coldboot ] && echo present || echo absent)"
if [ -d /data/system_de/0/spblob ]; then
    c_weaver=0; c_pwd=0; c_spblob=0
    for f in /data/system_de/0/spblob/*.weaver; do [ -f "$f" ] && c_weaver=$((c_weaver + 1)); done
    for f in /data/system_de/0/spblob/*.pwd; do [ -f "$f" ] && c_pwd=$((c_pwd + 1)); done
    for f in /data/system_de/0/spblob/*.spblob; do [ -f "$f" ] && c_spblob=$((c_spblob + 1)); done
    echo "  spblob counts: weaver=$c_weaver pwd=$c_pwd spblob=$c_spblob"
else
    echo "  /data/system_de/0/spblob: absent or unreadable"
fi

echo "=== /metadata key dirs (existence ONLY) ==="
for kd in /metadata/vold/metadata_encryption/key /metadata/sec_backup/metadata_encryption/key; do
    if [ -d "$kd" ]; then
        echo "  $kd: present (rot=$([ -e "$kd/rot" ] && echo yes || echo no), keymaster_key_blob=$([ -e "$kd/keymaster_key_blob" ] && echo yes || echo no))"
    else
        echo "  $kd: absent"
    fi
done
echo "=== Probe complete ==="
PROBE
}

cmd_android_probe() {
    if [ "${1:-}" = "--print" ]; then
        emit_android_probe_script
        return 0
    fi
    command -v adb >/dev/null 2>&1 || { echo "ERROR: adb not found in PATH" >&2; exit 1; }
    local state
    state="$(adb get-state 2>/dev/null || true)"
    if [ "$state" != "device" ]; then
        echo "ERROR: expected adb state 'device' (booted Android), got '${state:-disconnected}'" >&2
        exit 1
    fi
    local uid_out
    uid_out="$(adb shell "su -c id" 2>/dev/null | tr -d '\r' || true)"
    case "$uid_out" in
        *uid=0*) ;;
        *)
            echo "ERROR: root check failed (expected uid=0 from 'adb shell su -c id', got '${uid_out:-empty}')" >&2
            exit 1 ;;
    esac
    emit_android_probe_script | adb shell "su -c sh" | tr -d '\r'
}

cmd="${1:-}"
case "$cmd" in
    preflight) shift; cmd_preflight "$@" ;;
    backup-metadata) shift; cmd_backup_metadata "$@" ;;
    verify-post-decrypt) shift; cmd_verify_post_decrypt "$@" ;;
    android-probe) shift; cmd_android_probe "$@" ;;
    -h|--help|"") usage; [ -n "$cmd" ] || exit 1 ;;
    *) echo "ERROR: unknown command '$cmd'" >&2; usage >&2; exit 1 ;;
esac
