# مقارنة تقنية وتدقيق الترحيل: `dm1q` مقابل `dm3q` مقابل `b0s`

> [!CAUTION]
> **تحذير مهم بشأن الأسماء الرمزية (Codename Warning):**
> - **`dm1q`**: **Galaxy S23 Base (`SM-S911B`)** — الجهاز الأصلي لمشروع `alrigroup/carbon-twrp`.
> - **`dm3q`**: **Galaxy S23 Ultra (`SM-S918B`)** — **الهدف الفعلي لهذا المستودع (`carbon-twrp-dm3q`)**. يطابق `dm1q` في المنصة (`kalama` / Snapdragon 8 Gen 2)، وحجم قسم `recovery`، ونظام التخزين `UFS`، ووحدة تحكم `USB`، وعناوين ترويسة الإقلاع، ومكدس `QSEE`/`KeyMint`/`Weaver`.
> - **`b0s`**: **Galaxy S22 Ultra Exynos (`SM-S908B`)** — **ليس Galaxy S23 Ultra إطلاقًا!** يعمل بمعالج **Exynos 2200 (`s5e9925`)** مع بيئة حماية **TEEGRIS** مختلفة جذريًا، ولا يمكن إعادة استخدام مكدس فك تشفير Qualcomm `QSEE` الخاص بهذا المستودع عليه.

---

## 1. ملخص المتطلبات المرجعية (XDA `#4815024` ومستودع `alrigroup/carbon-twrp`)

### أ. متطلبات خيط XDA `#4815024` (`dm1q`)
- **الرابط المرجعي:** `[RECOVERY][UNOFFICIAL] TWRP for Galaxy S23 (dm1q) [Working /data Decryption | One UI 9 / A17]` (`https://xdaforums.com/t/recovery-unofficial-twrp-for-galaxy-s23-dm1q-working-data-decryption-one-ui-9-a17.4815024/`)
- **صاحب المشروع:** `alexsanderalri` / ALRI Development (بالاستناد إلى شجرة `TeamWin` ومعمارية `naden01` لجهاز `pa1q` / Galaxy S25 وسكربتات `Jrkruse`).
- **ما تم التحقق منه مباشرة من المنشور `#1` في XDA:**
  - **لا يتطلب فورمات `/data` (No Format Data Required):** يبقى التشفير سليمًا بالكامل دون تعديل أي key blobs على القرص.
  - **مشفر ومقفل افتراضيًا (Encrypted/Locked by Default):** عند الإقلاع الطبيعي يبقى `/data` مقفلًا ويبقى `/vendor` و`/system` غير محمّلين (`unmounted`) لتفادي أخطاء `EBUSY` عند التفليش.
  - **فك تشفير عند الطلب في الذاكرة فقط (Ephemeral, Keyring-Only Decrypt):** تشغيل مكدس فك التشفير عند إدخال `PIN` أو `Password` أو `3×3 Pattern` لإضافة المفاتيح مؤقتًا في `kernel keyring` فقط.
  - **واجهتان مع تبديل حي (Live Theme Toggle):** واجهة Full-OLED سوداء بالكامل (`#000000`) مع الحفاظ على ثيم Stock TeamWin الأصلي للتبديل الفوري من قائمة `Advanced`.
  - **الإشادات التقنية:** دعم `HIDL Weaver` لجهاز `dm1q` وتكامل الواجهة الحديثة.
- **معلومات مستخرجة من ملخص المهمة (المنشور `#post-90881051` وتعذر فتح رابط الرد المباشر آليًا) ومتطابقة مع مستودع `alrigroup/carbon-twrp`:**
  - قاعدة البناء: `TWRP 3.7.1_12-0_archer` (قاعدة Android 12.1، `HEADER_VER=2`، `ramdisk` بصيغة `lz4_legacy`) مع إعادة حزم `magiskboot` لحقن مكدس فك التشفير الخاص بـ Android 17 / One UI 9 (`S911BXXSAGZL3`).
  - ملاحظة تحقق إضافية: تتفق شجرتا `TeamWin/android_device_samsung_dm1q` و`TeamWin/android_device_samsung_dm3q` على `TW_DEVICE_VERSION := 0_Archer` (`dmXq-twrp-development` تستخدم `0_archer`) و`BOARD_BOOT_HEADER_VERSION := 2`.

### ب. متطلبات وميزات `alrigroup/carbon-twrp` (`main` / `twrp-plus-v2`)
تمت مطابقة `HEAD` المحلي (`b034099`) مع `origin` (`https://github.com/alrigroup/carbon-twrp.git`) وتأكيد تطابق `docs/ARCHITECTURE.md` و`docs/PHASE0_ANALYSIS.md` و`docs/HOW_TO_BUILD.md` مع فرع `main`.
- **الإصداران المدعومان من نفس مكدس فك التشفير:**
  1. **TWRP Carbon** (`scripts/build_recovery.sh` → `out/recovery_carbon_<device>.img`): موجّه لروم UN1CA Carbon، شعار `TWRP Carbon / By ALRI`، وأداة `/system/bin/carbon_ota_prep`.
  2. **TWRP Unofficial with Decrypt / TWRP+ v2** (`scripts/build_unofficial_recovery.sh` → `out/recovery_twrp_unofficial_decrypt_<device>.img`): عام لأي روم، ترويسة `TWRP +` (في `variants/unofficial/twres/portrait_oled.xml` وملفات اللغة `en_oled.xml`/`pt_BR_oled.xml`)، وأداة `/system/bin/twrp_ota_prep <ZIP_PATH>`.
- **الثوابت المعمارية (Android 17 / One UI 9 + Vendor VNDK 33):**
  - التقاط واستعادة نسخة `/metadata/_pristine_metakey` بشكل إلزامي قبل وبعد `vdc cryptfs mountFstab`.
  - حماية `/data/misc/keystore/persistent.sqlite` عبر `bind-mount` مؤقت إلى `/tmp/.ks2_snap.db`.
  - تشغيل `hermesd` فقط عند وجود `.weaver_support` أو `.coldboot` لتجنب مسح `eSE`/`Weaver`.
  - إعادة تركيب `/metadata` بوضع `rw` تلقائيًا (إضافة `twrp-plus-v2` في `7e1e6ce`).
  - استخدام `libicu_stub.so` لسد النقص في `ucol_setStrength_android` و`sqlite3_changes64`، و`apexservice_stub` لتوفير خدمة `apexservice` وهمية لـ `keystore2`.
  - فحص الأمان في البناء: إعادة حزم صورة `stock TWRP` عبر `magiskboot` بدون الحاجة لشجرة AOSP/TWRP كاملة، والتحقق من حجم الصورة `<= 109051904` بايت.

---

## 2. جدول التعريف السريع للأجهزة الثلاثة

| الاسم الرمزي | الاسم التجاري | الطراز المرجعي | المعالج / المنصة | الحالة لهذا المشروع |
| :--- | :--- | :--- | :--- | :--- |
| **`dm1q`** | Galaxy S23 (Base) | `SM-S911B` | Snapdragon 8 Gen 2 (`kalama` / `SM8550`) | المرجع الأصلي (`alrigroup/carbon-twrp`) |
| **`dm3q`** | **Galaxy S23 Ultra** | **`SM-S918B`** | **Snapdragon 8 Gen 2 (`kalama` / `SM8550`)** | **الهدف الفعلي لهذا المنفذ (`carbon-twrp-dm3q`)** |
| **`b0s`** | Galaxy S22 Ultra (Exynos) | `SM-S908B` | Exynos 2200 (`s5e9925`) | **غير متوافق!** منصة Exynos مختلفة كليًا |

---

## 3. المقارنة التفصيلية (`dm1q` مقابل `dm3q` مقابل `b0s`)

المصادر المرجعية الخارجية التي جرى التحقق منها بالقراءة فقط:
- `salvogiangri/UN1CA` (`fifteen`): `target/dm1q/config.sh` و`target/dm3q/config.sh`
- `ExtremeXT/ExtremeROM` (`fifteen`): `target/b0s/config.sh`
- `TeamWin/android_device_samsung_dm1q` و`TeamWin/android_device_samsung_dm3q` (`android-12.1`)
- `dmXq-twrp-development/android_device_samsung_dm3q` و`android_device_samsung_sm8550-common` (`android-12.1`)
- `dupazlasu/android_device_samsung_b0s` (`android-12.1`)
- `LineageOS/android_device_samsung_s5e9925-common` (`lineage-24.0`)

| الخاصية | `dm1q` (S23 Base / `SM-S911B`) | `dm3q` (S23 Ultra / `SM-S918B`) | `b0s` (S22 Ultra Exynos / `SM-S908B`) |
| :--- | :--- | :--- | :--- |
| **SoC / Board Platform** | Snapdragon 8 Gen 2 (`kalama` / `SM8550`) | Snapdragon 8 Gen 2 (`kalama` / `SM8550`) | Exynos 2200 (`s5e9925`) |
| **GPU** | Adreno 740 | Adreno 740 | Xclipse 920 |
| **CPU ABI (TWRP tree)** | `arm64-v8a` | `arm64-v8a` | `arm64-v9a` (`dupazlasu`) / `arm64-v8a` (`LineageOS`) |
| **Single System Image (SSI)** | `qssi` | `qssi` | `essi` |
| **VNDK Version** | `33` (`com.android.vndk.v33.apex`) | `33` (`com.android.vndk.v33.apex`) | `31` |
| **First API Level** | `33` (Android 13) | `33` (Android 13) | `31` (Android 12) |
| **قسم `system_ext`** | **نعم** (`TARGET_HAS_SYSTEM_EXT=true`) | **نعم** (`TARGET_HAS_SYSTEM_EXT=true`) | **لا** في الستوك (`TARGET_HAS_SYSTEM_EXT=false`؛ ملاحظة: شجرة LineageOS تضيفه صناعيًا) |
| **نظام الملفات / Slots** | `erofs` (ديناميكي)، **A-only** (`AB_OTA_UPDATER=false`) | `erofs` (ديناميكي)، **A-only** (`AB_OTA_UPDATER=false`) | `erofs` (ديناميكي)، **A-only** |
| **حجم قسم `super`** | `12266242048` B (`12.27 GB` / `11.42 GiB`) | `12664700928` B (`12.66 GB` / `11.79 GiB`) | `11744051200` B (`11.74 GB` / `10.94 GiB`) |
| **حجم مجموعة `super`** | `12262047744` B (`samsung_dynamic_partitions`) | `12660506624` B (`samsung_dynamic_partitions`) | `11739856896` B (`group_basic`) |
| **حجم قسم `recovery`** | **`109051904` B (`104 MiB`)** | **`109051904` B (`104 MiB`)** | **`100663296` B (`96 MiB`)** |
| **UFS Controller (`bootdevice`)** | `1d84000.ufshc` | `1d84000.ufshc` | `11100000.ufs` |
| **USB Controller (`dwc3`)** | `a600000.dwc3` | `a600000.dwc3` | `10b00000.dwc3` |
| **Boot Header / Page Size** | `HEADER_VER=2` / `4096` B / `lz4_legacy` | `HEADER_VER=2` / `4096` B / `lz4_legacy` | `HEADER_VER=2` (recovery) / `4096` B / `lz4` |
| **Kernel / Ramdisk / DTB Offsets** | `0x00008000` / **`0x02000000`** / **`0x01f00000`** | `0x00008000` / **`0x02000000`** / **`0x01f00000`** | default / **`0x04000000`** / **`0x0A000000`** |
| **الشاشة الفيزيائية** | `6.1"` **`1080×2340`** FHD+ (19.5:9, ~425 ppi, `HFR_MODE=2`, بدون S-Pen) | `6.8"` **`1440×3088`** WQHD+ LTPO (19.3:9, ~500 ppi, `HFR_MODE=3`, **مع S-Pen**) | `6.8"` **`1440×3088`** WQHD+ (Exynos, `HFR_MODE=3`, **مع S-Pen**) |
| **ثيم TWRP ومقياس الأبعاد** | `portrait_hdpi` (منطقي `1080×1920`)؛ معامل تمدد عمودي نسبي `1.219×` | `portrait_hdpi` (منطقي `1080×1920`)؛ تمدد `1.333×` عرضيًا و`1.608×` طوليًا (تمدد نسبي `1.206×`، شبه مطابق لـ `dm1q`) | `portrait_hdpi` (منطقي `1080×1920`) |
| **مسار السطوع (Sysfs)** | `/sys/class/backlight/panel0-backlight/brightness` (`MAX=510` TeamWin / `200` dmXq) | `/sys/class/backlight/panel0-backlight/brightness` (`MAX=510` TeamWin / `200` dmXq) | `/sys/class/backlight/panel/brightness` (`MAX=510`) |
| **بيئة الأمان (TEE)** | **Qualcomm QSEE** (`qseecomd`) | **Qualcomm QSEE** (`qseecomd`) | **Samsung TEEGRIS** (`BOARD_SEPOLICY_TEE_FLAVOR := teegris`, `/dev/tzdev` + `tzdaemon`) |
| **Firmware Trustlet** | قسم `apnhlos` → `/vendor/firmware_mnt/image/skeymast.mdt` + `.b00..b08` | قسم `apnhlos` → `/vendor/firmware_mnt/image/skeymast.mdt` + `.b00..b08` | لا يوجد `apnhlos` ولا `skeymast.mdt` |
| **ملف VINTF الأساسي** | `/vendor/etc/vintf/manifest_kalama.xml` | `/vendor/etc/vintf/manifest_kalama.xml` | خاص بـ `s5e9925` / TEEGRIS |
| **شريحة eSE وخدمة Weaver** | **NXP `JCOP6.3U`** (`k250a` / `hermesd`)، HIDL `android.hardware.weaver@1.0::IWeaver/default` على `/dev/hwbinder` | **NXP `JCOP6.3U`** (`k250a` / `hermesd`)، HIDL `android.hardware.weaver@1.0::IWeaver/default` على `/dev/hwbinder` | غير معرّف كـ `JCOP6.3U` في ExtremeROM (يظهر `TARGET_NFC_CHIP_VENDOR="NXP"` فقط)؛ دون مكدس Weaver/KeyMint متوافق في شجرة TWRP |

> [!NOTE]
> - **فرق `TeamWin` بين `dm1q` و`dm3q`:** فحص `diff -u` بين `TeamWin/android_device_samsung_dm1q` و`TeamWin/android_device_samsung_dm3q` على فرع `android-12.1` أظهر **تطابقًا كاملًا** في `BoardConfig.mk` باستثناء سطرين فقط (`DEVICE_PATH` و`TARGET_VENDOR_PROP`)، وتطابقًا بايت-ببايت (`0` فروق) في `init.recovery.qcom.rc` و`recovery.fstab` و`twrp.flags`!
> - **ملاحظة حجم `super` في `TeamWin`:** شجرتا `TeamWin` القديمتان تسجلان `BOARD_SUPER_PARTITION_SIZE := 9126805504` بشكل متقادم، بينما القيم الحقيقية المؤكدة من `UN1CA` و`dmXq-twrp-development/android_device_samsung_sm8550-common` هي `12266242048` (`dm1q`) و`12664700928` (`dm3q`). كذلك القيمة `BOARD_BOOTIMAGE_PARTITION_SIZE` تختلف بين شجرة `TeamWin` (`109051904`) و`dmXq` (`100663296`)، لكن **`recovery` هو `109051904` في جميع الشجرات** لـ `dm1q` و`dm3q`.
> - **دقة عرض TWRP وأيقونات `retainaspect="1"`:** في كل من `twres/ui_carbon.xml` و`variants/unofficial/twres/ui_oled.xml` يوجد **38** عنصر `<image ... retainaspect="1"/>`، مما يحافظ على تناسب الشعار والأيقونات (`96×96`) على شاشة `dm3q` (`1440×3088`) بنفس الكفاءة تقريبًا على `dm1q` (`1080×2340`) لأن نسبة التمدد العمودي/الأفقي متقاربة جدًا (`1.206×` مقابل `1.219×`).

### استنتاجات الترحيل (Porting Implications)
- **لماذا ينجح ترحيل `dm1q` → `dm3q` عبر `magiskboot` repack:**
  - كلا الجهازين يستخدمان نفس المعالج (`kalama`)، نفس `qssi`، نفس `VNDK 33`، نفس بنية `system_ext`، نفس `1d84000.ufshc` و`a600000.dwc3`، نفس حجم `recovery` (`109051904` B)، نفس ترويسة الإقلاع والعناوين (`0x02000000` / `0x01f00000`)، نفس مسار السطوع `panel0-backlight`، ونفس مكدس الأمان `QSEE` (`qseecomd` + `skeymast.mdt` + `manifest_kalama.xml` + `JCOP6.3U` / `hermesd`).
  - **ملاحظة حاسمة:** يجب استخدام **صورة TWRP الأساسية الخاصة بـ `dm3q`** (`prebuilt/recovery_stock_twrp_dm3q.img`) وعدم إعادة استخدام صورة `dm1q`، لأن **الـ `kernel` و`dtb` و`recovery_dtbo`** خاصة بلوحة `dm3q` (الشاشة LTPO `1440×3088`، محوّل لمس S-Pen، الكاميرات، إلخ). بعد ذلك يُحقَن نفس الـ decrypt stack عبر `magiskboot`.
- **لماذا لا يمكن إعادة استخدام هذا المكدس على `b0s`:**
  - معالج `s5e9925` يعتمد `TEEGRIS` (`/dev/tzdev` + `tzdaemon`) بدلًا من `qseecomd`، و`essi` بدلًا من `qssi`، و`VNDK 31` بدلًا من `VNDK 33`، ويفتقر لقسم `system_ext` في الستوك ولملفات `apnhlos`/`skeymast.mdt`/`manifest_kalama.xml`. إضافةً إلى اختلاف عناوين `ramdisk`/`dtb` وحجم قسم `recovery` الأصغر (`100663296` B) ومسارات `UFS`/`USB`/`backlight`.

---

## 4. تدقيق الشيفرة المصدرية والملفات التنفيذية الأصلية (`src/` و`prebuilt/bin/`)

### أ. تفاصيل ملفات `prebuilt/bin/*` (ELF / الحجم / SHA-256 / الاعتمادات)

| الملف | الحجم (بايت) | المعمارية والنوع | `DT_NEEDED` / `SONAME` | SHA-256 |
| :--- | ---: | :--- | :--- | :--- |
| `apexservice_stub` | `446288` | ELF 64-bit LSB pie, ARM `aarch64`, dynamic (`/system/bin/linker64`), **not stripped** | `libbinder_ndk.so`, `liblog.so`, `libm.so`, `libdl.so`, `libc.so` | `63bdf45d20e1f8a4f76d669fceaf4c21f42c7a6f4c3e5b04a5503028610604f9` |
| `de_keyinstall` | `851736` | ELF 64-bit LSB pie, ARM `aarch64`, dynamic (`/system/bin/linker64`), **not stripped** | `libbinder_ndk.so`, `libcrypto.so`, `libsqlite.so`, `liblog.so`, `libm.so`, `libdl.so`, `libc.so` | `471ab3ce0b29e6494938e174c9764949202c4949c49e8647f77b6bb2d7597845` |
| `libicu_stub.so` | `5768` | ELF 64-bit LSB shared object, ARM `aarch64`, dynamic, **not stripped** | `SONAME: libicu_stub.so`؛ `libdl.so`, `libc.so` | `196d9178d387f354c764e64b8977840671fef6cfb9c3e8309906d5671304130a` |
| `weaver_hidl_read` | `11968` | ELF 64-bit LSB pie, ARM `aarch64`, dynamic (`/system/bin/linker64`), **not stripped** | `libdl.so`, `libc.so` | `f36217144eb29892df8ee8e7df2be511e4a21cb5fac9cd02d669fbb0bd7b45c2` |

### ب. تدقيق ملفات C/C++ في `src/`

> [!TIP]
> **النتيجة: لا حاجة إطلاقًا لإعادة تجميع (NDK Recompilation) لأي ملف ثنائي لدعم `dm3q` (`SM-S918B`).**
> لا يوجد أي كود تنفيذي مرتبط بـ `dm1q` أو `SM-S911B` أو `GZL3` أو دقة الشاشة أو أرقام/إزاحات الأقسام في أي ملف C/C++ أو header.

- **`src/de_keyinstall/de_keyinstall.cpp`** (1091 سطرًا):
  - **ثوابت عامة فقط:** يستخدم `IKeyMintDevice/default` عبر `libbinder_ndk` (السطر `964`)، ويحاول أولًا `android.hardware.weaver.IWeaver/default` عبر AIDL (السطر `512`) ثم يتراجع إلى `/system/bin/weaver_hidl_read` (أو `/tmp/carbon_test/weaver_hidl_read`) إذا لم تتوفر خدمة AIDL (الأسطر `517-521`).
  - **إشارات نصية تجميلية فقط (غير مؤثرة تنفيذيًا):**
    - السطر `138-140`: اسم الماكرو `FSCRYPT_POLICY_FLAGS_PA1Q 0x0a` (موروث من `pa1q`؛ يمثل الأعلام القياسية `PAD_16=0x2 | IV_INO_LBLK_OPTIMIZED=0x8` للسياسة `v2+inlinecrypt_optimized+wrappedkey_v0`، ويجب التحقق على `dm3q` من مطابقة `/data/unencrypted/mode` إن لزم).
    - السطر `515`: تعليق `// dm1q (S23) exposes HIDL android.hardware.weaver@1.0::IWeaver/default on /dev/hwbinder`.
  - **ملاحظة `strings` على `prebuilt/bin/de_keyinstall`:** التطابق الوحيد مع `dm1q` هو مسار البناء القديم داخل رموز التصحيح لأن الملف `not stripped` (`/home/alexsanderalri/Documentos/ALRIGROUP/ANDROID/Carbon_Recovery_dm1q/src/de_keyinstall/gen/...`)، ولا يؤثر على التنفيذ نهائيًا.
- **`src/weaver_hidl_read/weaver_hidl_read.c`** (441 سطرًا): عميل C خالص يتصل بـ `/dev/hwbinder` (السطر `13`) والخدمة `android.hardware.weaver@1.0::IWeaver/default` (السطر `299`). خالٍ من أي اعتماد على الجهاز.
- **`src/apexservice_stub/apexservice_stub.cpp`** (91 سطرًا): خادم `libbinder_ndk` بسيط يسجل `"apexservice"` (السطر `79`) ويعيد مصفوفة فارغة. خالٍ من أي اعتماد على الجهاز.
- **`src/icu_stub/ucol_stub.c`** (49 سطرًا — ملاحظة: الاسم الفعلي `ucol_stub.c` وليس `icu_stub.c`): دوال بديلة لـ `ucol_setStrength_android` وweak `sqlite3_changes64`. خالٍ من أي اعتماد على الجهاز.
- **`src/sockexec/sockexec.c`** (163 سطرًا): أداة مساعدة لتجارب `/tmp/` فقط (إنشاء `ANDROID_SOCKET_*` وتغيير `uid`/`gid`)، ولا تُحقَن في صور `recovery.img`.
- **`src/include/` و`src/de_keyinstall/gen/` و`src/de_keyinstall/third_party_inc/`:** صفر تطابقات مع `dm1q` أو `S911` أو `GZL3` أو `1080` أو `1440` أو `2340` أو `3088` أو `109051904`.

---

## 5. تدقيق السكربتات وملفات `.rc` و`XML` (مع أرقام الأسطر الدقيقة)

### أ. مراجع `dm1q` / `S911` / `GZL3` / `S23 Base` / `109051904`

| الملف | أرقام الأسطر | المحتوى / الملاحظة | التصنيف |
| :--- | :--- | :--- | :--- |
| `build.sh` | `2`, `39` | تعليق `Galaxy S23 Base (dm1q)` ومثال `--stock-img /path/to/twrp-dm1q.img` | نصي/توثيقي |
| `scripts/build_recovery.sh` | `2`, `7-8`, `14-15`, `18` | `STOCK_IMG`, `OUT_IMG`, `STAGE` مثبّتة افتراضيًا على `dm1q` (`recovery_stock_twrp_dm1q.img`, `recovery_carbon_dm1q.img`, `/tmp/build_recovery_carbon_dm1q`) | **يُحدَّث لـ `dm3q`** |
| `scripts/build_recovery.sh` | `166-167` | حد الحجم `109051904` بايت (مطابق لـ `dm3q`، يُبقى كما هو) | متطابق مع `dm3q` |
| `scripts/build_unofficial_recovery.sh` | `2`, `7-8`, `15-16`, `19` | `STOCK_IMG`, `OUT_IMG`, `STAGE` مثبّتة افتراضيًا على `dm1q` (`recovery_stock_twrp_dm1q.img`, `recovery_twrp_unofficial_decrypt_dm1q.img`, `/tmp/build_recovery_twrp_unofficial_dm1q`) | **يُحدَّث لـ `dm3q`** |
| `scripts/build_unofficial_recovery.sh` | `177-178` | حد الحجم `109051904` بايت (مطابق لـ `dm3q`، يُبقى كما هو) | متطابق مع `dm3q` |
| `scripts/decrypt.sh` | `2-3`, `14`, `98`, `183`, `198`, `242`, `262`, `281`, `341` | تعليقات + سطر السجل `echo "===== Carbon Recovery (dm1q) decrypt start ..."` (السطر `14`)؛ مراجع `GZL3` و`SM-S911B` في التعليقات فقط | تعليقات / نص سجل |
| `variants/unofficial/scripts/decrypt.sh` | `2-3`, `14`, `98`, `183`, `198`, `242`, `262`, `281`, `341` | نفس `scripts/decrypt.sh` مع `TWRP Unofficial (dm1q)` في السطر `2` والسطر `14` | تعليقات / نص سجل |
| `scripts/init.recovery.qcom.rc` | `1` | تعليق `Carbon Recovery (dm1q) ... Galaxy S23 Base (A-only)` | تعليق |
| `variants/unofficial/scripts/init.recovery.qcom.rc` | `1` | تعليق `TWRP Unofficial (dm1q) ... Galaxy S23 Base (A-only)` | تعليق |
| `scripts/init.recovery.carbon_decrypt.rc` | `1` | تعليق `Carbon Recovery (dm1q) - ... (GZL3) ... S23 Base` | تعليق |
| `variants/unofficial/scripts/init.recovery.twrp_decrypt.rc` | `1` | تعليق `TWRP Unofficial (dm1q) - ... (GZL3) ... S23 Base` | تعليق |
| `scripts/hal_run.sh` | `2`, `4`, `7` | تعليقات `(dm1q)` و`GZL3` | تعليقات |
| `variants/unofficial/scripts/hal_run.sh` | `2`, `4`, `7` | تعليقات `(dm1q)` و`GZL3` | تعليقات |
| `scripts/run_de_keyinstall.sh` | `2` | تعليق `(dm1q)` و`GZL3` | تعليق |
| `variants/unofficial/scripts/run_de_keyinstall.sh` | `2` | تعليق `(dm1q)` و`GZL3` | تعليق |
| `scripts/carbon_ota_prep`, `carbon_theme`, `carbon_teardown_ui`, `password` | `2` | تعليق `(dm1q)` فقط | تعليق |
| `variants/unofficial/scripts/twrp_ota_prep`, `twrp_theme`, `twrp_teardown_ui`, `password` | `2` | تعليق `(dm1q)` فقط | تعليق |
| `scripts/phase1_live_test.sh` | `2`, `24`, `78`, `126`, `136`, `149`, `196`, `228`, `234`, `256` | سكربت اختبار `/tmp/` يحتوي `dm1q` و`GZL3` في التعليقات ورسالة `echo` (السطر `24`) | تعليقات / نص سجل |
| `scripts/phase1_teardown.sh` | `2`, `7` | تعليق ورسالة `echo` بـ `dm1q` | تعليقات / نص سجل |

### ب. مراجع العتاد والأدوات والخصائص (`skeymast`, `manifest_kalama.xml`, `resetprop`, `fingerprint`, `unzip`, `awk`, `mountpoint`, `logcat`)

| العنصر | المواضع الدقيقة (المسار والسطر) | التوافق مع `dm3q` والاحتياط المطلوب |
| :--- | :--- | :--- |
| **`skeymast`** | `scripts/decrypt.sh`: `183`, `187`, `193`, `196`<br>`variants/unofficial/scripts/decrypt.sh`: `183`, `187`, `193`, `196`<br>`scripts/phase1_live_test.sh`: `136`, `138`, `146`, `147`<br>`scripts/init.recovery.qcom.rc`: `14` (تعليق قديم يذكر `skeymast.mbn`)<br>`variants/unofficial/scripts/init.recovery.qcom.rc`: `14` (نفس التعليق) | متوافق (`kalama` تستخدم `skeymast.mdt` + `.b00..b08`). يُفضَّل تحديث تعليق `.mbn` إلى `.mdt`. |
| **`manifest_kalama.xml`** | `scripts/decrypt.sh`: `198-200`, `204`, `219-220`, `224`<br>`variants/unofficial/scripts/decrypt.sh`: `198-200`, `204`, `219-220`, `224`<br>`scripts/phase1_live_test.sh`: `149`, `154`, `169-170`, `172`, `176` | متوافق (`dm3q` = `kalama`). يجب التحقق حيًا من `vendor` في فيرموير `dm3q` A17/One UI 9 عند الاختبار. |
| **`1d84000.ufshc`** | `scripts/decrypt.sh`: `190`, `343`<br>`variants/unofficial/scripts/decrypt.sh`: `190`, `343` | متطابق بين `dm1q` و`dm3q` (مؤكد من `TeamWin` `system.prop` و`vendor.prop`). |
| **`resetprop`** | `scripts/decrypt.sh`: `243`, `252-259`, `397`<br>`variants/unofficial/scripts/decrypt.sh`: `243`, `252-259`, `397`<br>`scripts/phase1_live_test.sh`: `197` | **شرط أساسي في صورة TWRP الأساسية لـ `dm3q`:** يجب تأكيد وجود `/system/bin/resetprop` (إلا فستفشل خصائص الهوية بصمت مع `2>/dev/null`). |
| **`ro.system.build.fingerprint` / `ro.build.fingerprint`** | `scripts/decrypt.sh`: `247`, `253`, `260`<br>`variants/unofficial/scripts/decrypt.sh`: `247`, `253`, `260`<br>`scripts/phase1_live_test.sh`: `204`, `211`, `218` | **ديناميكي بالكامل:** يُقرأ من `/decrypt/system/build.prop` أثناء التشغيل؛ لا توجد أي بصمة `S911B`/`dm1q` مثبّتة. |
| **`unzip`** | `scripts/decrypt.sh`: `168`<br>`variants/unofficial/scripts/decrypt.sh`: `168`<br>`scripts/phase1_live_test.sh`: `118` | يستخرج `apex_payload.img` من `com.android.vndk.v33.apex`. **يجب تأكيد وجود `unzip` في ramdisk `dm3q`**. |
| **`awk`** | `scripts/decrypt.sh`: `205-219`<br>`variants/unofficial/scripts/decrypt.sh`: `205-219`<br>`scripts/phase1_live_test.sh`: `155-169` | يحذف مدخل HIDL StrongBox من `manifest_kalama.xml`. **يجب تأكيد وجود `awk` في ramdisk `dm3q`**. |
| **`mountpoint` / `logcat`** | `scripts/decrypt.sh`: `53`, `296`, `308`, `314`, `326`, `332`, `368`, `402`, `404` (ونفس الأسطر في `variants/unofficial/scripts/decrypt.sh`) | يُستخدمان في استطلاع جاهزية `qseecomd`/`keymint`/المصافحة المشتركة وفحص `/sdcard`. يجب تأكيد توفرهما في ramdisk `dm3q`. |

### ج. مراجع الدقة (`1080`, `1920`, `2340`, `1440`, `3088`) و`twrp_header` في `twres/` و`variants/unofficial/twres/`

- **دقة الواجهة المنطقية (`portrait_hdpi` = `1080×1920`) — لا توجد أي قيمة `2340` أو `3088` في ملفات XML:**
  - `twres/ui.xml` و`twres/ui_carbon.xml`: `<resolution width="1080" height="1920"/>` (`4`)، `screen_width="1080"` (`86`)، `screen_height="1920"` (`87`)، `row19a_y="1440"` (`173` — **إحداثي Y لصف داخل ارتفاع `1920` وليس عرض شاشة!**)، ولوحة المفاتيح `w="1080" h="644"` (`668`, `721`).
  - `twres/ui_stock.xml`: السطور `4`, `77`, `78`, `164` (`row19a_y="1440"`), `652`, `705`.
  - `variants/unofficial/twres/ui_oled.xml`: السطور `4`, `86`, `87`, `173` (`row19a_y="1440"`), `668`, `721`.
  - `variants/unofficial/twres/ui_stock.xml`: السطور `4`, `77`, `78`, `164` (`row19a_y="1440"`), `654`, `707`.
  - `twres/splash.xml`, `twres/splash_carbon.xml`, `twres/splash_stock.xml`, `variants/unofficial/twres/splash_oled.xml`, `variants/unofficial/twres/splash_stock.xml`: السطور `4`, `18`, `19` (`1080×1920`).
  - (تطابق `twres/fonts/DroidSansMono.ttf` في `grep` كان تطابقًا ثنائيًا عشوائيًا داخل ملف الخط وليس إعداد دقة.)
- **مراجع `twrp_header`:**
  - `twres/portrait.xml`, `twres/portrait_carbon.xml`, `twres/portrait_stock.xml`: السطر `191` (`{@twrp_header=Team Win Recovery Project}`).
  - `variants/unofficial/twres/portrait_oled.xml`: السطور `191`, `5167`, `5227`, `5274`, `5309` (`{@twrp_header=TWRP +}`).
  - `variants/unofficial/twres/portrait_stock.xml`: السطور `191`, `5059`, `5119`, `5166`, `5201` (`{@twrp_header=Team Win Recovery Project}`).
  - `twres/languages/en.xml`, `en_carbon.xml` (`36`) و`pt_BR.xml`, `pt_BR_carbon.xml` (`29`): `TWRP Carbon`.
  - `twres/languages/en_stock.xml` (`36`) و`pt_BR_stock.xml` (`29`): `Team Win Recovery Project` (إضافةً لباقي ملفات اللغة الـ 21 في `twres/languages/`).
  - `variants/unofficial/twres/languages/en_oled.xml` (`36`) و`pt_BR_oled.xml` (`29`): `TWRP +`.
  - `variants/unofficial/twres/languages/en_stock.xml` (`36`) و`pt_BR_stock.xml` (`29`): `Team Win Recovery Project`.

---

## 6. قائمة التحقق الدقيقة للتغييرات المطلوبة لدعم `dm3q` (`SM-S918B`)

### أ. تغييرات لازمة في البناء والملفات (بدون أي إعادة تجميع NDK)
1. **إضافة قاعدة TWRP الخاصة بـ `dm3q` والأداة:**
   - وضع `prebuilt/recovery_stock_twrp_dm3q.img` (أصلية لجهاز `dm3q` / `SM-S918B`، **ليست** `dm1q` ولا `b0s`).
   - توفير `tools/magiskboot` (أو تمرير `--magiskboot`).
2. **`scripts/build_recovery.sh`:**
   - الأسطر `2`, `7-8`, `14-15`, `18`: تحديث المسارات الافتراضية واسم مجلد `STAGE` من `dm1q` إلى `dm3q` (`recovery_stock_twrp_dm3q.img`, `recovery_carbon_dm3q.img`, `/tmp/build_recovery_carbon_dm3q`).
   - الأسطر `166-167`: الإبقاء على حد الحجم `109051904` بايت (مطابق لـ `dm3q`).
3. **`scripts/build_unofficial_recovery.sh`:**
   - الأسطر `2`, `7-8`, `15-16`, `19`: تحديث المسارات الافتراضية واسم مجلد `STAGE` من `dm1q` إلى `dm3q` (`recovery_stock_twrp_dm3q.img`, `recovery_twrp_unofficial_decrypt_dm3q.img`, `/tmp/build_recovery_twrp_unofficial_dm3q`).
   - الأسطر `177-178`: الإبقاء على حد الحجم `109051904` بايت.
4. **`build.sh`:**
   - الأسطر `2`, `39`: تحديث وصف الجهاز من `Galaxy S23 Base (dm1q)` إلى `Galaxy S23 Ultra (dm3q)` والمثال من `twrp-dm1q.img` إلى `twrp-dm3q.img`.
5. **`scripts/decrypt.sh` و`variants/unofficial/scripts/decrypt.sh`:**
   - الأسطر `2-3`, `14`, `98`, `183`, `198`, `281`: تحديث النصوص والتعليقات ورسالة السجل (`echo ... (dm3q)`) إلى `dm3q` / `SM-S918B` (مع إبقاء المنطق والـ `1d84000.ufshc` و`skeymast.mdt` و`manifest_kalama.xml` و`vndk33` كما هي).
6. **تحديث تعليقات التوافق (اختياري لكن موصى به لنظافة المستودع):**
   - `scripts/init.recovery.qcom.rc` (`1`, `14`) و`variants/unofficial/scripts/init.recovery.qcom.rc` (`1`, `14`): تحديث `dm1q`/`S23 Base` → `dm3q`/`S23 Ultra` و`skeymast.mbn` → `skeymast.mdt`.
   - `scripts/init.recovery.carbon_decrypt.rc` (`1`) و`variants/unofficial/scripts/init.recovery.twrp_decrypt.rc` (`1`).
   - `scripts/hal_run.sh` (`2`, `4`, `7`) و`variants/unofficial/scripts/hal_run.sh` (`2`, `4`, `7`).
   - `scripts/run_de_keyinstall.sh` (`2`), `scripts/password` (`2`), `scripts/carbon_ota_prep` (`2`), `scripts/carbon_theme` (`2`), `scripts/carbon_teardown_ui` (`2`) ونظائرها تحت `variants/unofficial/scripts/`.
   - `scripts/phase1_live_test.sh` (`2`, `24`, `78`, `126`, `136`, `149`, `196`, `228`, `234`, `256`) و`scripts/phase1_teardown.sh` (`2`, `7`).
   - `src/de_keyinstall/de_keyinstall.cpp` (`515`): اختياري (تعليق فقط؛ **لا يُعاد التجميع** بسببه).
7. **التوثيق (`README.md` و`docs/`):**
   - تحديث `README.md` (الأسطر `1`, `3`, `9`, `11`, `21`, `33`, `75`, `93`, `95`), `docs/ARCHITECTURE.md` (`1`, `3`, `30`, `48`), و`docs/HOW_TO_BUILD.md` (`3`, `21`, `24`, `83`, `94-95`, `110-111`, `118`, `127`, `134-135`) لإبراز `dm3q` (`SM-S918B`) والتحذير الصريح من الخلط مع `b0s`.

### ب. فحوصات إلزامية على صورة `dm3q` الأساسية قبل/أثناء الاختبار الحي
- [ ] التحقق من وجود الأدوات في `ramdisk.cpio` الخاص بـ `recovery_stock_twrp_dm3q.img`: `system/bin/resetprop`، `unzip`، `awk`، `mountpoint`، `logcat`، `system/bin/toybox`.
- [ ] التحقق من أن شجرة `dm3q` الأساسية مبنية على **TWRP** `portrait_hdpi` (وليس OrangeFox) وتحتوي `twres/ui.xml` بدقة منطقية `1080×1920`.
- [ ] التحقق حيًا على جهاز `SM-S918B` (`dm3q`) من:
  - وجود `/vendor/firmware_mnt/image/skeymast.mdt` + `.b00..b08`.
  - وجود `/vendor/etc/vintf/manifest_kalama.xml` (أو عدم تغيّر اسمه في فيرموير `dm3q` One UI 9 / A17).
  - وجود `/system_ext/apex/com.android.vndk.v33.apex` وتوافق مكتبات `km_shims` الـ 10.
  - وجود `.weaver_support` / `.coldboot` وأن `hermesd` يقدّم `android.hardware.weaver@1.0::IWeaver/default` على `/dev/hwbinder`.
  - تطابق `/data/unencrypted/mode` مع `flags=0x0a` (`v2+inlinecrypt_optimized+wrappedkey_v0`).
  - عمل اللمس وS-Pen وإضاءة الشاشة (`panel0-backlight`) على شاشة `1440×3088` بعد الإقلاع.

---

## 7. تدقيق توافق النواة (`IKCFG`) والوحدات (`.ko`) — `dm3q` (`5.15.151`) مقابل `dm1q` (`5.15.184`)

تم استخراج ومقارنة `IKCFG` ووحدات النواة (`.ko`) داخل `ramdisk.cpio` بين صورة `dm3q` الأصلية (`twrp-dm3q-20250421-2216`) والصورة المرجعية `dm1q` (`twrp-plus-v2`):

- **نفس المصدر:** كلتا النواتين مبنيتان من `edgars@arch` (`sm8550-common`) مع فرق إصدار طفيف فقط (`5.15.151-gffbf5283eb06` مقابل `5.15.184-g7100b59a`).
- **تطابق تام لإعدادات التشفير وفك التشفير (`IKCFG`):**
  - `CONFIG_DM_DEFAULT_KEY=y`
  - `CONFIG_FS_ENCRYPTION=y` و `CONFIG_FS_ENCRYPTION_INLINE_CRYPT=y`
  - `CONFIG_BLK_INLINE_ENCRYPTION=y` و `CONFIG_BLK_INLINE_ENCRYPTION_FALLBACK=y`
  - `CONFIG_F2FS_FS=y`، `CONFIG_EROFS_FS=y`، `CONFIG_EROFS_FS_ZIP=y`، `CONFIG_EXT4_FS=y`، `CONFIG_VFAT_FS=y`، `CONFIG_BLK_DEV_LOOP=y`
  - `CONFIG_ANDROID_BINDER_IPC=y` و `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`
  - `CONFIG_KEYS=y`، `CONFIG_CRYPTO_AES=y`، `CONFIG_CRYPTO_XTS=y`، `CONFIG_SECURITY_SELINUX=y`، `CONFIG_HID_WACOM=y`
- **تطابق وحدات الحماية والتشفير والـ TEE (10/10 متطابقة في الجهازين):**
  - `crypto-qti-common.ko`، `crypto-qti-hwkm.ko`، `ufshcd-crypto-qti.ko`، `hwkm.ko`
  - `qseecom_proxy.ko`، `qsee_ipc_irq_bridge.ko`، `hdcp_qseecom_dlkm.ko`
  - `mz_tee_driver_qc.ko`، `nfc_sec.ko`، `sec_qc_user_reset.ko`
  - إضافةً إلى `smcinvoke_dlkm.ko`، `tz_log_dlkm.ko`، ووحدات `panel`/`drm`/`touch`/`sec_ts`.
- **وحدات خاصة بعتاد `dm3q` (`SM-S918B`):** `wez02.ko` (قلم Wacom S-Pen)، `uwb.ko`، `stmvl53l8.ko`، `cps4038_charger.ko`، مع إدخالات `vendor/etc/ueventd.rc` لـ `/dev/qseecom` و `/dev/k250a` و `# WACOM` (`sec_epen`).
- **قاعدة عدم استبدال النواة:** يجب **إبقاء نواة `dm3q` الأصلية `5.15.151` كما هي** وعدم استبدالها بنواة `dm1q` (`5.15.184`) لضمان تطابق `vermagic` مع جميع وحدات `dm3q` الـ `383` داخل `ramdisk.cpio`.

