#!/usr/bin/env bash
# Automated offline verification & regression test suite for the sm8550 (dm1q/dm3q) TWRP decrypt port.
# Usage: ./scripts/test_dm3q_port.sh [--dm1q-ref <path-to-dm1q-twrp.img>]
set -euo pipefail

PROJ="$(cd "$(dirname "$0")/.." && pwd)"
MAGISKBOOT="${MAGISKBOOT:-$PROJ/tools/magiskboot}"
STOCK_DM3Q="${STOCK_DM3Q:-$PROJ/prebuilt/recovery_stock_twrp_dm3q.img}"
DM1Q_REF=""
RECOVERY_LIMIT=109051904

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dm1q-ref)
            DM1Q_REF="${2:-}"; shift 2 ;;
        -h|--help)
            echo "Usage: ./scripts/test_dm3q_port.sh [--dm1q-ref <path-to-dm1q-twrp.img>]"
            exit 0 ;;
        *)
            echo "ERROR: unknown argument: $1" >&2
            exit 1 ;;
    esac
done

if [ -z "$DM1Q_REF" ] && [ -f "$PROJ/prebuilt/recovery_stock_twrp_dm1q.img" ]; then
    DM1Q_REF="$PROJ/prebuilt/recovery_stock_twrp_dm1q.img"
fi

TMPDIR="/tmp/test_dm3q_port_$$"
mkdir -p "$TMPDIR"
trap 'rm -rf "$TMPDIR"' EXIT

PASS=0
FAIL=0

pass() { echo "  [PASS] $1"; PASS=$((PASS + 1)); }
fail() { echo "  [FAIL] $1" >&2; FAIL=$((FAIL + 1)); }

echo "=== Group 1: Syntax & Injected UI XML Validation ==="
BASH_SCRIPTS=(
    "$PROJ/build.sh"
    "$PROJ/scripts/build_recovery.sh"
    "$PROJ/scripts/build_unofficial_recovery.sh"
    "$PROJ/scripts/test_dm3q_port.sh"
    "$PROJ/scripts/dm3q_live_check.sh"
)
for s in "${BASH_SCRIPTS[@]}"; do
    if bash -n "$s"; then
        pass "bash -n $(basename "$s")"
    else
        fail "bash -n $s"
    fi
done

SH_SCRIPTS=(
    "$PROJ/scripts/decrypt.sh"
    "$PROJ/scripts/hal_run.sh"
    "$PROJ/scripts/password"
    "$PROJ/scripts/run_de_keyinstall.sh"
    "$PROJ/scripts/carbon_ota_prep"
    "$PROJ/scripts/carbon_theme"
    "$PROJ/scripts/carbon_teardown_ui"
    "$PROJ/variants/unofficial/scripts/decrypt.sh"
    "$PROJ/variants/unofficial/scripts/hal_run.sh"
    "$PROJ/variants/unofficial/scripts/password"
    "$PROJ/variants/unofficial/scripts/run_de_keyinstall.sh"
    "$PROJ/variants/unofficial/scripts/twrp_ota_prep"
    "$PROJ/variants/unofficial/scripts/twrp_theme"
    "$PROJ/variants/unofficial/scripts/twrp_teardown_ui"
)
for s in "${SH_SCRIPTS[@]}"; do
    if sh -n "$s"; then
        pass "sh -n ${s#$PROJ/}"
    else
        fail "sh -n ${s#$PROJ/}"
    fi
done

if python3 - "$PROJ" <<'PY'
import sys, pathlib, xml.etree.ElementTree as ET
proj = pathlib.Path(sys.argv[1])
xmls = [
    proj / "twres/ui_carbon.xml",
    proj / "twres/ui_stock.xml",
    proj / "twres/splash_carbon.xml",
    proj / "twres/splash_stock.xml",
    proj / "twres/portrait_carbon.xml",
    proj / "twres/portrait_stock.xml",
    proj / "twres/languages/en_carbon.xml",
    proj / "twres/languages/en_stock.xml",
    proj / "twres/languages/pt_BR_carbon.xml",
    proj / "twres/languages/pt_BR_stock.xml",
    proj / "twres/ui.xml",
    proj / "twres/splash.xml",
    proj / "twres/portrait.xml",
    proj / "twres/languages/en.xml",
    proj / "twres/languages/pt_BR.xml",
    proj / "variants/unofficial/twres/ui_oled.xml",
    proj / "variants/unofficial/twres/ui_stock.xml",
    proj / "variants/unofficial/twres/splash_oled.xml",
    proj / "variants/unofficial/twres/splash_stock.xml",
    proj / "variants/unofficial/twres/portrait_oled.xml",
    proj / "variants/unofficial/twres/portrait_stock.xml",
    proj / "variants/unofficial/twres/languages/en_oled.xml",
    proj / "variants/unofficial/twres/languages/en_stock.xml",
    proj / "variants/unofficial/twres/languages/pt_BR_oled.xml",
    proj / "variants/unofficial/twres/languages/pt_BR_stock.xml",
]
# Ensure exactly the 15 injected Carbon + 15 injected Unofficial entries (mapped default copies checked too)
missing = [str(p) for p in xmls if not p.is_file()]
if missing:
    # Fallback: check the 10 distinct source files per variant if ui.xml etc. aren't separate
    distinct = [
        "twres/ui_carbon.xml", "twres/ui_stock.xml",
        "twres/splash_carbon.xml", "twres/splash_stock.xml",
        "twres/portrait_carbon.xml", "twres/portrait_stock.xml",
        "twres/languages/en_carbon.xml", "twres/languages/en_stock.xml",
        "twres/languages/pt_BR_carbon.xml", "twres/languages/pt_BR_stock.xml",
        "variants/unofficial/twres/ui_oled.xml", "variants/unofficial/twres/ui_stock.xml",
        "variants/unofficial/twres/splash_oled.xml", "variants/unofficial/twres/splash_stock.xml",
        "variants/unofficial/twres/portrait_oled.xml", "variants/unofficial/twres/portrait_stock.xml",
        "variants/unofficial/twres/languages/en_oled.xml", "variants/unofficial/twres/languages/en_stock.xml",
        "variants/unofficial/twres/languages/pt_BR_oled.xml", "variants/unofficial/twres/languages/pt_BR_stock.xml",
    ]
    xmls = [proj / rel for rel in distinct]
for p in xmls:
    ET.parse(p)
print(f"    parsed {len(xmls)} XML files cleanly")
PY
then
    pass "UI XML parse check"
else
    fail "UI XML parse check"
fi

echo "=== Group 2: dm3q VINTF StrongBox-Stripping Unit Test (One UI 9 + EvoX AOSP) ==="
cat > "$TMPDIR/manifest_kalama.xml" <<'EOF'
<manifest version="5.0" type="device" target-level="7">
    <hal format="hidl" override="true">
        <name>android.hardware.keymaster</name>
        <transport>hwbinder</transport>
        <version>4.0</version>
        <interface>
            <name>IKeymasterDevice</name>
            <instance>strongbox</instance>
        </interface>
        <fqname>@4.0::IKeymasterDevice/strongbox</fqname>
    </hal>
    <hal format="aidl" override="true">
        <name>android.hardware.security.keymint</name>
        <version>2</version>
        <interface>
            <name>IKeyMintDevice</name>
            <instance>default</instance>
        </interface>
        <interface>
            <name>IRemotelyProvisionedComponent</name>
            <instance>default</instance>
        </interface>
        <fqname>IKeyMintDevice/default</fqname>
        <fqname>IRemotelyProvisionedComponent/default</fqname>
    </hal>
    <hal format="aidl">
        <name>vendor.samsung.hardware.keymint</name>
        <version>2</version>
        <interface>
            <name>ISehKeyMintExtension</name>
            <instance>default</instance>
        </interface>
        <fqname>ISehKeyMintExtension/default</fqname>
    </hal>
    <hal format="aidl">
        <name>vendor.samsung.hardware.keymint</name>
        <version>2</version>
        <interface>
            <name>ISehKeyMintFactory</name>
            <instance>default</instance>
        </interface>
        <fqname>ISehKeyMintFactory/default</fqname>
    </hal>
    <hal format="hidl" override="true">
        <name>android.hardware.weaver</name>
        <transport>hwbinder</transport>
        <version>1.0</version>
        <interface>
            <name>IWeaver</name>
            <instance>default</instance>
        </interface>
        <fqname>@1.0::IWeaver/default</fqname>
    </hal>
</manifest>
EOF

cat > "$TMPDIR/manifest_evox.xml" <<'EOF'
<manifest version="5.0" type="device" target-level="7">
    <hal format="hidl">
        <name>android.hardware.gatekeeper</name>
        <transport>hwbinder</transport>
        <impl level="generic"></impl>
        <version>1.0</version>
        <interface>
            <name>IGatekeeper</name>
            <instance>default</instance>
        </interface>
    </hal>
    <hal format="hidl" override="true">
        <name>android.hardware.keymaster</name>
        <transport>hwbinder</transport>
        <version>4.0</version>
        <interface>
            <name>IKeymasterDevice</name>
            <instance>strongbox</instance>
        </interface>
        <fqname>@4.0::IKeymasterDevice/strongbox</fqname>
    </hal>
    <hal format="aidl" override="true">
        <name>android.hardware.security.keymint</name>
        <version>2</version>
        <interface>
            <name>IKeyMintDevice</name>
            <instance>default</instance>
        </interface>
        <interface>
            <name>IRemotelyProvisionedComponent</name>
            <instance>default</instance>
        </interface>
        <fqname>IKeyMintDevice/default</fqname>
        <fqname>IRemotelyProvisionedComponent/default</fqname>
    </hal>
    <hal format="aidl">
        <name>vendor.samsung.hardware.keymint</name>
        <version>2</version>
        <interface>
            <name>ISehKeyMintExtension</name>
            <instance>default</instance>
        </interface>
        <fqname>ISehKeyMintExtension/default</fqname>
    </hal>
    <hal format="aidl">
        <name>vendor.samsung.hardware.keymint</name>
        <version>2</version>
        <interface>
            <name>ISehKeyMintFactory</name>
            <instance>default</instance>
        </interface>
        <fqname>ISehKeyMintFactory/default</fqname>
    </hal>
    <hal format="hidl" override="true">
        <name>android.hardware.weaver</name>
        <transport>hwbinder</transport>
        <version>1.0</version>
        <interface>
            <name>IWeaver</name>
            <instance>default</instance>
        </interface>
        <fqname>@1.0::IWeaver/default</fqname>
    </hal>
</manifest>
EOF

for variant_script in "$PROJ/scripts/decrypt.sh" "$PROJ/variants/unofficial/scripts/decrypt.sh"; do
    label="${variant_script#$PROJ/}"
    awk_file="$TMPDIR/strip_$(echo "$label" | tr '/' '_').awk"
    python3 - "$variant_script" "$awk_file" <<'PY'
import sys, re, pathlib
text = pathlib.Path(sys.argv[1]).read_text()
m = re.search(r"strip_strongbox_xml\(\)\s*\{\s*awk '\n(.*?)\n\s*' \"\$1\" > \"\$2\"", text, re.S)
assert m, f"strip_strongbox_xml awk block not found in {sys.argv[1]}"
pathlib.Path(sys.argv[2]).write_text(m.group(1) + "\n")
PY
    for fixture in manifest_kalama.xml manifest_evox.xml; do
        out_xml="$TMPDIR/out_${fixture}_$(echo "$label" | tr '/' '_').xml"
        awk -f "$awk_file" "$TMPDIR/$fixture" > "$out_xml"
        if python3 - "$out_xml" "$fixture" <<'PY'
import sys, xml.etree.ElementTree as ET, pathlib
raw = pathlib.Path(sys.argv[1]).read_text()
fixture = sys.argv[2]
assert "strongbox" not in raw.lower(), "strongbox survived stripping"
assert "android.hardware.keymaster" not in raw, "HIDL keymaster survived stripping"
root = ET.fromstring(raw)
names = set()
ifaces = set()
for hal in root.findall("hal"):
    n = hal.find("name")
    if n is not None and n.text:
        names.add(n.text.strip())
    for iface in hal.findall("interface"):
        iname = iface.find("name")
        if iname is not None and iname.text:
            ifaces.add(iname.text.strip())
req_names = ["android.hardware.security.keymint", "vendor.samsung.hardware.keymint", "android.hardware.weaver"]
req_ifaces = ["IKeyMintDevice", "IRemotelyProvisionedComponent", "ISehKeyMintExtension", "ISehKeyMintFactory", "IWeaver"]
if fixture == "manifest_evox.xml":
    req_names.append("android.hardware.gatekeeper")
    req_ifaces.append("IGatekeeper")
for req_name in req_names:
    assert req_name in names, f"missing HAL {req_name} in {fixture}"
for req_iface in req_ifaces:
    assert req_iface in ifaces, f"missing interface {req_iface} in {fixture}"
PY
        then
            pass "VINTF StrongBox strip ($label / $fixture)"
        else
            fail "VINTF StrongBox strip ($label / $fixture)"
        fi
    done
done

echo "=== Group 2b: hal_run.sh Dual One UI 9 + EvoX AOSP Unit Test ==="
# Mock One UI 9 layout
MOCK_OUI="$TMPDIR/mock_oneui"
mkdir -p \
    "$MOCK_OUI/vendor/bin/hw" \
    "$MOCK_OUI/vendor/lib64/hw" \
    "$MOCK_OUI/decrypt/system/lib64/bootstrap" \
    "$MOCK_OUI/decrypt_se/bin" \
    "$MOCK_OUI/decrypt_se/lib64" \
    "$MOCK_OUI/vndk33/lib64" \
    "$MOCK_OUI/km_shims" \
    "$MOCK_OUI/system/lib64"
touch \
    "$MOCK_OUI/vendor/bin/hw/android.hardware.security.keymint-service" \
    "$MOCK_OUI/vendor/lib64/android.hardware.security.keymint-V1-ndk.so" \
    "$MOCK_OUI/decrypt_se/bin/hwservicemanager" \
    "$MOCK_OUI/system/lib64/libicu_stub.so"

# Mock Evolution X AOSP layout (no -service, no keymint-V1-ndk.so, no vndk33, hwservicemanager in /decrypt/system/bin)
MOCK_EVOX="$TMPDIR/mock_evox"
mkdir -p \
    "$MOCK_EVOX/vendor/bin/hw" \
    "$MOCK_EVOX/vendor/lib64/hw" \
    "$MOCK_EVOX/decrypt/system/bin" \
    "$MOCK_EVOX/decrypt/system/lib64/bootstrap" \
    "$MOCK_EVOX/decrypt_se/lib64" \
    "$MOCK_EVOX/km_shims" \
    "$MOCK_EVOX/system/lib64"
touch \
    "$MOCK_EVOX/vendor/bin/hw/android.hardware.security.keymint-service-qti" \
    "$MOCK_EVOX/decrypt/system/bin/hwservicemanager" \
    "$MOCK_EVOX/system/lib64/libicu_stub.so"

for hal_script in "$PROJ/scripts/hal_run.sh" "$PROJ/variants/unofficial/scripts/hal_run.sh"; do
    label="${hal_script#$PROJ/}"
    if HAL_DRY_RUN=1 \
       HAL_SYS="$MOCK_OUI/decrypt" HAL_SE="$MOCK_OUI/decrypt_se" \
       HAL_VNDK="$MOCK_OUI/vndk33" HAL_SHIMS="$MOCK_OUI/km_shims" \
       HAL_VENDOR="$MOCK_OUI/vendor" HAL_SYS_ROOT="$MOCK_OUI/system" \
       sh "$hal_script" "$MOCK_OUI/vendor/bin/hw/android.hardware.security.keymint-service" > "$TMPDIR/hal_oui_km.out" \
    && HAL_DRY_RUN=1 \
       HAL_SYS="$MOCK_OUI/decrypt" HAL_SE="$MOCK_OUI/decrypt_se" \
       HAL_VNDK="$MOCK_OUI/vndk33" HAL_SHIMS="$MOCK_OUI/km_shims" \
       HAL_VENDOR="$MOCK_OUI/vendor" HAL_SYS_ROOT="$MOCK_OUI/system" \
       sh "$hal_script" "$MOCK_OUI/decrypt_se/bin/hwservicemanager" > "$TMPDIR/hal_oui_hwsm.out" \
    && HAL_DRY_RUN=1 \
       HAL_SYS="$MOCK_EVOX/decrypt" HAL_SE="$MOCK_EVOX/decrypt_se" \
       HAL_VNDK="$MOCK_EVOX/vndk33" HAL_SHIMS="$MOCK_EVOX/km_shims" \
       HAL_VENDOR="$MOCK_EVOX/vendor" HAL_SYS_ROOT="$MOCK_EVOX/system" \
       sh "$hal_script" "$MOCK_EVOX/vendor/bin/hw/android.hardware.security.keymint-service" > "$TMPDIR/hal_evox_km.out" \
    && HAL_DRY_RUN=1 \
       HAL_SYS="$MOCK_EVOX/decrypt" HAL_SE="$MOCK_EVOX/decrypt_se" \
       HAL_VNDK="$MOCK_EVOX/vndk33" HAL_SHIMS="$MOCK_EVOX/km_shims" \
       HAL_VENDOR="$MOCK_EVOX/vendor" HAL_SYS_ROOT="$MOCK_EVOX/system" \
       sh "$hal_script" "$MOCK_EVOX/decrypt_se/bin/hwservicemanager" > "$TMPDIR/hal_evox_hwsm.out" \
    && python3 - "$MOCK_OUI" "$MOCK_EVOX" \
       "$TMPDIR/hal_oui_km.out" "$TMPDIR/hal_oui_hwsm.out" \
       "$TMPDIR/hal_evox_km.out" "$TMPDIR/hal_evox_hwsm.out" <<'PY'
import sys, pathlib

def parse(p):
    d = {}
    for line in pathlib.Path(p).read_text().splitlines():
        k, v = line.split("=", 1)
        d[k] = v
    return d

oui, evox = sys.argv[1], sys.argv[2]
oui_km = parse(sys.argv[3])
oui_hw = parse(sys.argv[4])
evox_km = parse(sys.argv[5])
evox_hw = parse(sys.argv[6])

assert oui_km["TARGET"] == f"{oui}/vendor/bin/hw/android.hardware.security.keymint-service", oui_km
assert f"{oui}/system/lib64/libicu_stub.so" in oui_km["LD_PRELOAD"].split(":"), oui_km
assert f"{oui}/vendor/lib64/android.hardware.security.keymint-V1-ndk.so" in oui_km["LD_PRELOAD"].split(":"), oui_km
oui_lp = oui_km["LD_LIBRARY_PATH"].split(":")
for req in (f"{oui}/km_shims", f"{oui}/decrypt_se/lib64", f"{oui}/vndk33/lib64"):
    assert req in oui_lp, f"missing {req} in {oui_lp}"
assert oui_hw["TARGET"] == f"{oui}/decrypt_se/bin/hwservicemanager", oui_hw

assert evox_km["TARGET"] == f"{evox}/vendor/bin/hw/android.hardware.security.keymint-service-qti", evox_km
assert evox_km["LD_PRELOAD"] == f"{evox}/system/lib64/libicu_stub.so", evox_km
assert "keymint-V1-ndk.so" not in evox_km["LD_PRELOAD"], evox_km
evox_lp = evox_km["LD_LIBRARY_PATH"].split(":")
assert f"{evox}/decrypt_se/lib64" in evox_lp, evox_lp
assert f"{evox}/vndk33/lib64" not in evox_lp, evox_lp
assert evox_hw["TARGET"] == f"{evox}/decrypt/system/bin/hwservicemanager", evox_hw
PY
    then
        pass "hal_run.sh One UI 9 + EvoX AOSP mock resolution ($label)"
    else
        fail "hal_run.sh One UI 9 + EvoX AOSP mock resolution ($label)"
    fi
done

echo "=== Group 3: Cross-Device Guard & dm1q Regression ==="
if [ -n "$DM1Q_REF" ] && [ -f "$DM1Q_REF" ]; then
    should_fail="$TMPDIR/should_fail.img"
    if DEVICE=dm3q STOCK_IMG="$DM1Q_REF" OUT_IMG="$should_fail" MAGISKBOOT="$MAGISKBOOT" \
        "$PROJ/scripts/build_unofficial_recovery.sh" >"$TMPDIR/neg_test.log" 2>&1; then
        fail "cross-device guard allowed dm1q base for DEVICE=dm3q"
    elif [ -e "$should_fail" ]; then
        fail "cross-device guard created $should_fail"
    else
        pass "cross-device guard rejected dm1q base when DEVICE=dm3q"
    fi

    dm1q_reg="$TMPDIR/dm1q_reg.img"
    if DEVICE=dm1q STOCK_IMG="$DM1Q_REF" OUT_IMG="$dm1q_reg" MAGISKBOOT="$MAGISKBOOT" \
        "$PROJ/scripts/build_unofficial_recovery.sh" >"$TMPDIR/pos_dm1q.log" 2>&1; then
        sz=$(stat -c%s "$dm1q_reg")
        if [ "$sz" -le "$RECOVERY_LIMIT" ] && [ "$sz" -gt 50000000 ]; then
            pass "dm1q regression build OK ($sz bytes)"
        else
            fail "dm1q regression build bad size ($sz bytes)"
        fi
    else
        cat "$TMPDIR/pos_dm1q.log" >&2
        fail "dm1q regression build failed"
    fi
else
    echo "  [SKIP] No dm1q reference image supplied (pass --dm1q-ref <path> to enable Group 3)"
fi

echo "=== Group 4: Full dm3q Artifact Integrity Check ==="
test -x "$MAGISKBOOT" || { echo "FATAL: missing magiskboot at $MAGISKBOOT" >&2; exit 1; }
test -f "$STOCK_DM3Q" || { echo "FATAL: missing stock dm3q image at $STOCK_DM3Q" >&2; exit 1; }

mkdir -p "$TMPDIR/stock"
(cd "$TMPDIR/stock" && "$MAGISKBOOT" unpack "$STOCK_DM3Q" >/dev/null 2>&1)

for spec in \
    "unofficial:$PROJ/out/recovery_twrp_unofficial_decrypt_dm3q.img:init.recovery.twrp_decrypt.rc:twrp_theme:twrp_teardown_ui:twrp_ota_prep" \
    "carbon:$PROJ/out/recovery_carbon_dm3q.img:init.recovery.carbon_decrypt.rc:carbon_theme:carbon_teardown_ui:carbon_ota_prep"
do
    IFS=':' read -r variant img_path rc_name theme_bin teardown_bin ota_bin <<< "$spec"
    if [ ! -f "$img_path" ]; then
        fail "missing built image $img_path"
        continue
    fi
    sz=$(stat -c%s "$img_path")
    if [ "$sz" -gt 50000000 ] && [ "$sz" -le "$RECOVERY_LIMIT" ]; then
        pass "$variant size bounds ($sz bytes)"
    else
        fail "$variant size bounds ($sz bytes)"
    fi

    vdir="$TMPDIR/unpack_$variant"
    mkdir -p "$vdir"
    (cd "$vdir" && "$MAGISKBOOT" unpack "$img_path" >/dev/null 2>&1)

    for comp in kernel dtb recovery_dtbo; do
        s_hash=$(sha256sum "$TMPDIR/stock/$comp" | awk '{print $1}')
        v_hash=$(sha256sum "$vdir/$comp" | awk '{print $1}')
        if [ "$s_hash" = "$v_hash" ]; then
            pass "$variant $comp matches stock dm3q ($v_hash)"
        else
            fail "$variant $comp mismatch: stock=$s_hash got=$v_hash"
        fi
    done

    if python3 - "$img_path" "$RECOVERY_LIMIT" <<'PY'
import sys, struct, pathlib
data = pathlib.Path(sys.argv[1]).read_bytes()
limit = int(sys.argv[2])
assert len(data) == limit, f"len={len(data)} != {limit}"
footer_off = limit - 64
magic = data[footer_off:footer_off+4]
assert magic == b'AVBf', f"bad AVBf magic: {magic!r}"
ver_maj, ver_min, orig_sz, vb_off, vb_sz = struct.unpack('>IIQQQ', data[footer_off+4:footer_off+36])
assert (ver_maj, ver_min) == (1, 0), f"bad AVBf version {ver_maj}.{ver_min}"
assert data[vb_off:vb_off+4] == b'AVB0', "AVB0 header missing at vb_off"
se_off = orig_sz - 16
assert data[se_off:orig_sz] == b'SEANDROIDENFORCE', "SEANDROIDENFORCE missing"
gap = data[vb_off+vb_sz:footer_off]
assert not any(gap), "non-zero bytes in padding between AVB0 and AVBf"
headroom = footer_off - (vb_off + vb_sz)
assert headroom > 15 * 1024 * 1024, f"headroom too low: {headroom} bytes"
print(f"    AVBf v{ver_maj}.{ver_min} headroom={headroom} B ({headroom/1048576:.2f} MiB)")
PY
    then
        pass "$variant AVBf/AVB0/SEANDROIDENFORCE & headroom"
    else
        fail "$variant AVBf/AVB0/SEANDROIDENFORCE & headroom"
    fi

    if python3 - "$vdir/ramdisk.cpio" "$rc_name" "$theme_bin" "$teardown_bin" "$ota_bin" "$variant" "$vdir/extracted_bins" <<'PY'
import sys, pathlib, re, subprocess, xml.etree.ElementTree as ET
cpio_path, rc_name, theme_bin, teardown_bin, ota_bin, variant, bin_out = sys.argv[1:8]
bin_dir = pathlib.Path(bin_out)
bin_dir.mkdir(parents=True, exist_ok=True)
data = pathlib.Path(cpio_path).read_bytes()
pos = 0
entries = {}
while pos + 110 <= len(data):
    assert data[pos:pos+6] == b'070701', f"bad cpio magic at {pos}"
    fields = [int(data[pos+6+i*8:pos+14+i*8], 16) for i in range(13)]
    mode, fs, ns = fields[1], fields[6], fields[11]
    name = data[pos+110:pos+110+ns-1].decode('utf-8', 'replace')
    if name == 'TRAILER!!!':
        break
    ds = (pos + 110 + ns + 3) & ~3
    entries[name] = (mode & 0o7777, data[ds:ds+fs])
    pos = (ds + fs + 3) & ~3

# prop.default checks
prop = entries['prop.default'][1].decode('utf-8', 'replace')
assert 'dm3q' in prop and 'SM-S918B' in prop, "prop.default missing dm3q/SM-S918B"
assert re.search(r'=dm1q\b', prop) is None, "prop.default contains dm1q"
assert 'SM-S911B' not in prop, "prop.default contains SM-S911B"

# ELF binaries
for rel, exp_mode in [
    ('system/bin/apexservice_stub', 0o755),
    ('system/bin/de_keyinstall', 0o755),
    ('system/bin/weaver_hidl_read', 0o755),
    ('system/lib64/libicu_stub.so', 0o644),
]:
    mode, content = entries[rel]
    assert mode == exp_mode, f"{rel} mode {oct(mode)} != {oct(exp_mode)}"
    outp = bin_dir / pathlib.Path(rel).name
    outp.write_bytes(content)
    ftype = subprocess.check_output(['file', '-b', str(outp)], text=True).strip()
    assert 'ELF 64-bit LSB' in ftype and 'ARM aarch64' in ftype, f"unexpected ELF for {rel}: {ftype}"

# init .rc checks
for rc in ('init.recovery.qcom.rc', rc_name):
    mode, content = entries[rc]
    assert mode == 0o750, f"{rc} mode {oct(mode)} != 0o750"
qcom_rc = entries['init.recovery.qcom.rc'][1].decode('utf-8', 'replace')
assert 'qcom_decrypt.rc' not in qcom_rc, "init.recovery.qcom.rc references qcom_decrypt.rc"
assert 'uid=0,gid=1000,fmask=337,dmask=227' in qcom_rc, "apnhlos mount perms missing"
assert 'init.recovery.qcom_decrypt.rc' not in entries, "stock qcom_decrypt.rc should not be present"

# recovery.fstab multi-fs checks (One UI erofs + EvoX/AOSP ext4/f2fs)
fstab_mode, fstab_bytes = entries['system/etc/recovery.fstab']
assert fstab_mode == 0o644, f"system/etc/recovery.fstab mode {oct(fstab_mode)} != 0o644"
fstab = fstab_bytes.decode('utf-8', 'replace')
for part in ('system', 'vendor', 'system_ext', 'vendor_dlkm', 'product', 'odm', 'system_dlkm'):
    for fs in ('erofs', 'f2fs', 'ext4'):
        assert re.search(rf'^{part}\s+/{part}\s+{fs}\s+ro\s+wait,logical,first_stage_mount$', fstab, re.M), (
            f"recovery.fstab missing {part} ({fs})"
        )
assert 'metadata_encryption=aes-256-xts:wrappedkey_v0' in fstab, "recovery.fstab missing metadata_encryption"
assert re.search(r'^/dev/block/by-name/metadata\s+/metadata\s+ext4\s+', fstab, re.M), "recovery.fstab missing /metadata"

# 7 injected scripts
for s in ('hal_run.sh', 'decrypt.sh', 'run_de_keyinstall.sh', 'password', theme_bin, teardown_bin, ota_bin):
    rel = f'system/bin/{s}'
    assert entries[rel][0] == 0o755, f"{rel} mode {oct(entries[rel][0])} != 0o755"

# 15 UI XMLs
suffix = 'oled' if variant == 'unofficial' else 'carbon'
xml_list = [
    'twres/ui.xml', f'twres/ui_{suffix}.xml', 'twres/ui_stock.xml',
    'twres/splash.xml', f'twres/splash_{suffix}.xml', 'twres/splash_stock.xml',
    'twres/portrait.xml', f'twres/portrait_{suffix}.xml', 'twres/portrait_stock.xml',
    'twres/languages/en.xml', f'twres/languages/en_{suffix}.xml', 'twres/languages/en_stock.xml',
    'twres/languages/pt_BR.xml', f'twres/languages/pt_BR_{suffix}.xml', 'twres/languages/pt_BR_stock.xml',
]
for rel in xml_list:
    mode, content = entries[rel]
    assert mode == 0o644, f"{rel} mode {oct(mode)} != 0o644"
    ET.fromstring(content)
print(f"    ramdisk OK: {len(entries)} entries, prop=dm3q/SM-S918B, 4 ELF aarch64, 2 rc, multi-fs fstab, 7 scripts, 15 XMLs")
PY
    then
        pass "$variant ramdisk.cpio contents & modes"
    else
        fail "$variant ramdisk.cpio contents & modes"
    fi
done

echo "=== Group 5: Odin .tar, .tar.md5 & SHA256SUMS.txt Verification ==="
for spec in \
    "$PROJ/out/recovery_twrp_unofficial_decrypt_dm3q.img:$PROJ/out/twrp_unofficial_decrypt_dm3q.tar" \
    "$PROJ/out/recovery_carbon_dm3q.img:$PROJ/out/recovery_carbon_dm3q.tar"
do
    IFS=':' read -r img_path tar_path <<< "$spec"
    md5_path="${tar_path}.md5"
    if [ ! -f "$tar_path" ] || [ ! -f "$md5_path" ]; then
        fail "missing tar or tar.md5 for $(basename "$tar_path")"
        continue
    fi
    if python3 - "$img_path" "$tar_path" "$md5_path" <<'PY'
import sys, pathlib, hashlib, tarfile
img_p, tar_p, md5_p = map(pathlib.Path, sys.argv[1:4])
img_sha = hashlib.sha256(img_p.read_bytes()).hexdigest()
tar_bytes = tar_p.read_bytes()
assert tar_bytes[257:263] == b'ustar\x00' and tar_bytes[263:265] == b'00', "tar is not POSIX ustar"
with tarfile.open(tar_p, 'r:') as tf:
    members = tf.getmembers()
    assert len(members) == 1 and members[0].name == 'recovery.img', f"bad tar members: {[m.name for m in members]}"
    extracted_sha = hashlib.sha256(tf.extractfile(members[0]).read()).hexdigest()
    assert extracted_sha == img_sha, f"tar recovery.img sha mismatch: {extracted_sha} != {img_sha}"
tar_sha = hashlib.sha256(tar_bytes).hexdigest()
tar_md5 = hashlib.md5(tar_bytes).hexdigest()

md5_bytes = md5_p.read_bytes()
expected_trailer = f"{tar_md5}  {tar_p.name}\n".encode('ascii')
assert md5_bytes.endswith(expected_trailer), (
    f"tar.md5 trailer mismatch: got {md5_bytes[-len(expected_trailer):]!r} != {expected_trailer!r}"
)
body = md5_bytes[:-len(expected_trailer)]
assert hashlib.sha256(body).hexdigest() == tar_sha, "tar.md5 body SHA-256 mismatch with .tar"
print(f"    {tar_p.name} + .md5 OK (md5={tar_md5})")
PY
    then
        pass "Odin archive $(basename "$tar_path") + .md5"
    else
        fail "Odin archive $(basename "$tar_path") + .md5"
    fi
done

if [ -f "$PROJ/out/SHA256SUMS.txt" ] && (cd "$PROJ/out" && sha256sum -c SHA256SUMS.txt); then
    pass "out/SHA256SUMS.txt verification"
else
    fail "out/SHA256SUMS.txt verification"
fi

echo "=== SUMMARY: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
