#!/system/bin/sh
# Carbon Recovery (dm1q) - Phase 1 Live Teardown
# Cleanly stops all daemons started by phase1_live_test.sh and unmounts /vendor + /decrypt.

WORK=/tmp/carbon_test
PIDS="$WORK/pids"
echo "===== Carbon Recovery (dm1q) Phase 1 teardown ====="

# 1. Stop daemons in reverse order (dependents first)
if [ -f "$PIDS" ]; then
    tac "$PIDS" 2>/dev/null | while read -r pid name; do
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
            echo "  stopped $name (pid=$pid)"
        fi
    done
    sleep 0.5
    tac "$PIDS" 2>/dev/null | while read -r pid name; do
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            kill -9 "$pid" 2>/dev/null || true
            echo "  killed -9 $name (pid=$pid)"
        fi
    done
    rm -f "$PIDS"
fi

# 2. Drop nested mounts on /vendor first
/system/bin/toybox umount /vendor/etc/vintf 2>/dev/null && echo "  umount /vendor/etc/vintf ok"
/system/bin/toybox umount /vendor/firmware_mnt 2>/dev/null && echo "  umount /vendor/firmware_mnt ok"

# 3. Unmount /vendor and /decrypt
if /system/bin/toybox umount /odm 2>/dev/null; then
    echo "  umount /odm ok"
fi
if /system/bin/toybox umount /tmp/carbon_test/vndk33 2>/dev/null; then
    echo "  umount vndk33 ok"
fi
if /system/bin/toybox umount /tmp/carbon_test/system_ext 2>/dev/null; then
    echo "  umount system_ext ok"
fi

if /system/bin/toybox umount /vendor 2>/dev/null; then
    echo "  umount /vendor ok"
else
    /system/bin/toybox umount -l /vendor 2>/dev/null && echo "  umount -l /vendor (lazy) ok"
fi

if /system/bin/toybox umount /decrypt 2>/dev/null; then
    echo "  umount /decrypt ok"
else
    /system/bin/toybox umount -l /decrypt 2>/dev/null && echo "  umount -l /decrypt (lazy) ok"
fi

echo "===== Teardown done ====="
