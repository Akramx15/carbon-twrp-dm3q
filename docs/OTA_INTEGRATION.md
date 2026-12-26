# OTA Integration & Live Theme Switching

Both **TWRP Carbon** and **TWRP Unofficial with Decrypt** support:
1. Automated on-demand decrypt + `vendor_teardown` before flashing an OTA `.zip` via OpenRecoveryScript.
2. A localized Full-OLED progress overlay on `action_page` (with a **Show Logs / Hide Logs** button).
3. Live theme toggling between **Full OLED** and **Stock TeamWin** without rebooting.

---

## 1. TWRP Carbon — OpenRecoveryScript Contract

Used with `--variant carbon --ota carbon`:

```text
set carbon_ota_mode 1
set carbon_ota_show_logs 0
cmd /system/bin/carbon_ota_prep /data/misc/unica_ota/staged/update.zip
install /data/misc/unica_ota/staged/update.zip
wipe cache
cmd rm -f /data/misc/unica_ota/staged/update.zip
reboot system
```

What `/system/bin/carbon_ota_prep` does:
1. Defaults to `/data/misc/unica_ota/staged/update.zip` if no argument is passed.
2. Triggers `twrp.decrypt.run=1` if `/tmp/.decrypt_done` does not exist and waits up to 30 seconds.
3. Verifies the target `.zip` exists and is non-empty.
4. Triggers `twrp.decrypt.vendor_teardown=1` and waits up to 15 seconds for `/tmp/.vendor_freed`, freeing `/vendor` and `/system` while keeping `/data` mounted and DE keys in the kernel keyring.

---

## 2. TWRP Unofficial with Decrypt — Generic OpenRecoveryScript Contract

Used with `--variant unofficial --ota generic`:

```text
set twrp_ota_mode 1
set twrp_ota_show_logs 0
cmd /system/bin/twrp_ota_prep /path/to/update.zip
install /path/to/update.zip
wipe cache
reboot system
```

What `/system/bin/twrp_ota_prep` does:
- Same 3-step flow as `carbon_ota_prep`, except it **requires** the `<ZIP_PATH>` argument (no ROM-specific default path).

---

## 3. Overlay Variables

| Variant | Enable Overlay | Toggle Logs | Auto-reset |
| --- | --- | --- | --- |
| **TWRP Carbon** | `carbon_ota_mode=1` | `carbon_ota_show_logs=0\|1` | Reset to `0` on `action_complete` |
| **TWRP Unofficial** | `twrp_ota_mode=1` | `twrp_ota_show_logs=0\|1` | Reset to `0` on `action_complete` |

Localized strings are included for **English (`en`)** and **Portuguese — Brazil (`pt_BR`)**:
- `Installing Update` / `Instalando Atualização`
- `Do not turn off your device` / `Não desligue o aparelho`
- `Show Logs` / `Ver Logs`
- `Hide Logs` / `Ocultar Logs`

---

## 4. Live Theme Switching

Both variants ship **all** XMLs, language files, and PNG sets for both themes inside the ramdisk:

- **TWRP Carbon:**
  ```bash
  /system/bin/carbon_theme toggle   # carbon <-> stock
  /system/bin/carbon_theme carbon   # force Carbon Full OLED
  /system/bin/carbon_theme stock    # force Stock TeamWin
  /system/bin/carbon_theme apply    # restore persisted choice
  ```
  Persisted in `/cache/recovery/.carbon_theme` when `/cache` is mounted.

- **TWRP Unofficial with Decrypt:**
  ```bash
  /system/bin/twrp_theme toggle     # oled <-> stock
  /system/bin/twrp_theme oled       # force Full OLED
  /system/bin/twrp_theme stock      # force Stock TeamWin
  /system/bin/twrp_theme apply      # restore persisted choice
  ```
  Persisted in `/cache/recovery/.twrp_theme` when `/cache` is mounted.

From the TWRP GUI, go to **Advanced → Toggle Theme** (triggers the script followed by `<action function="reload"/>`).
