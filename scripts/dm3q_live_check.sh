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

cmd="${1:-}"
case "$cmd" in
    preflight) shift; cmd_preflight "$@" ;;
    backup-metadata) shift; cmd_backup_metadata "$@" ;;
    verify-post-decrypt) shift; cmd_verify_post_decrypt "$@" ;;
    -h|--help|"") usage; [ -n "$cmd" ] || exit 1 ;;
    *) echo "ERROR: unknown command '$cmd'" >&2; usage >&2; exit 1 ;;
esac
