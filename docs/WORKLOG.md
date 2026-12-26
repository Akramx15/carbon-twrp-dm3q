# Carbon Recovery (`dm1q`) — Worklog

## Fase 0 — Setup & Estudo (2026-12-25)

### Concluído
- Criada estrutura limpa do projeto em `<repo-root>/`:
  - `scripts/`
  - `src/apexservice_stub/`
  - `src/de_keyinstall/`
  - `src/icu_stub/`
  - `prebuilt/`
  - `docs/reference_pa1q/patches/`
  - `out/`
- Realizado backup intacto do `recovery.img` original (`twrp-12.1` sem decrypt) para `prebuilt/recovery_stock_twrp_dm1q.img`:
  - Tamanho: `109051904` bytes
  - SHA-256: `a0a97376df16201101c11fadccd0ecc54cff6d2c45b5168ecfbf07ba758ef1b2` (verificado)
- Baixados e arquivados os arquivos de referência do `naden01/android_device_samsung_pa1q` (branch `S25`) em `docs/reference_pa1q/`:
  - `decrypt.sh`, `hal_run.sh`, `run_de_keyinstall.sh`, `init.recovery.qcom.rc`
  - `apexservice_stub.cpp`, `apexservice_stub.Android.bp`
  - `de_keyinstall.cpp`, `de_keyinstall.Android.bp`
  - `ucol_stub.c`, `icu_stub_compile.sh`, `icu_stub.Android.bp`
  - `patches/0009-decrypt-data-helper.patch`, `patches/0010-decrypt-data-button.patch`, `patches/0018-crypto-keys-archive.patch`
- Inspecionado o firmware `S911BXXSAGZL3` em `Un1ca_Carbon/out/fw/SM-S911B_OXM/` (somente leitura; `security_keys/` nunca acessado).
- Documentadas todas as diferenças `pa1q` → `dm1q` e Android 16 → Android 17 em [PHASE0_ANALYSIS.md](PHASE0_ANALYSIS.md).

### Próximo Passo
- **Fase 1 (Live em `/tmp/` via `adb` no S23 `<DEVICE_SERIAL>`):** testar Camada 1 (metadata encryption → `/data` montado via `dm-default-key`) sem flashear nada. Aguardando confirmação do usuário antes de executar qualquer comando `adb` no aparelho.

## Build Offline dos Binários Nativos & Scripts da Fase 1 (2026-12-25)

### Inspeção do `recovery_stock_twrp_dm1q.img`
- Desempacotado com `magiskboot` (x86_64):
  - `HEADER_VER=2`, `OS_VERSION=12.0.0`, `OS_PATCH_LEVEL=2029-12`, `PAGESIZE=4096`
  - `KERNEL_FMT=gzip` (`20814995` bytes), `RAMDISK_FMT=lz4_legacy` (`41242710` bytes), `RECOV_DTBO_SZ=10143313`, `DTB_SZ=452803`
  - `cmdline` já inclui `androidboot.selinux=permissive` e `firmware_class.path=/vendor/firmware_mnt/image`
  - `system/bin/resetprop` presente (`10744` bytes)
  - `system/bin/servicemanager` presente (`67632` bytes)
  - `system/etc/recovery.fstab` confirma `/metadata` em `ext4` e `/data` em `f2fs` com `wrappedkey_v0`

### Binários compilados em `out/` (NDK r27c, `aarch64`, API 35, Bionic)
| Binário | Tamanho | `DT_NEEDED` | Observações |
|---------|---------|-------------|-------------|
| `out/libicu_stub.so` | `5.7K` | `libdl.so`, `libc.so` | Exporta `ucol_setStrength_android` e weak `sqlite3_changes64` |
| `out/apexservice_stub` | `436K` | `libbinder_ndk.so`, `liblog.so`, `libm.so`, `libdl.so`, `libc.so` | Static `libc++`, stub `android.apex.IApexService` |
| `out/sockexec` | `11K` | `libdl.so`, `libc.so` | Launcher de sockets `ANDROID_SOCKET_*` + `uid/gid` para testes live em `/tmp/` |
| `out/de_keyinstall` | `829K` | `libbinder_ndk.so`, `libcrypto.so`, `libsqlite.so`, `liblog.so`, `libm.so`, `libdl.so`, `libc.so` | Gerado com `build-tools/34.0.0/aidl` (KeyMint V1 + SecureClock V1) + headers BoringSSL/SQLite3 mínimos; todos os símbolos `UND` verificados em `GZL3` |

### Scripts da Fase 1 criados
- `scripts/phase1_live_test.sh`: teste ao vivo em `/tmp/carbon_test/` sem flash, com snapshot/restore incondicional de `/metadata/_pristine_metakey` via `trap`.
- `scripts/phase1_teardown.sh`: encerra todos os daemons rastreados e desmonta `/vendor/etc/vintf`, `/vendor/firmware_mnt`, `/vendor` e `/decrypt`.

### Pendência
- Aguardando S23 (`<DEVICE_SERIAL>`) conectado via `adb` no TWRP para executar a Fase 1 ao vivo.

## Fase 4 (Build Offline) — Imagem `recovery_carbon_dm1q.img` (2026-12-25)

### Arquivos injetados no ramdisk (`lz4_legacy`, `HEADER_VER=2`)
- `init.recovery.qcom.rc` (`0750`): importa `/init.recovery.carbon_decrypt.rc` e monta `apnhlos` em `/vendor/firmware_mnt` com `ro uid=0,gid=1000,fmask=337,dmask=227,context=u:object_r:firmware_file:s0,shortname=lower`.
- `init.recovery.carbon_decrypt.rc` (`0750`): serviços `decrypt`, `decrypt-servicemanager`, `decrypt-apexservice`, `decrypt-qseecomd`, `decrypt-keymint`, `decrypt-keystore2`, `decrypt-vold`, `decrypt-hermes` (sem `decrypt-bootctl` pois `dm1q` é A-only) + trigger `twrp.decrypt.vendor_teardown=1`.
- `system/bin/hal_run.sh` (`0755`): wrapper com `linker64` + `LD_PRELOAD=/system/lib64/libicu_stub.so`.
- `system/bin/decrypt.sh` (`0755`): orquestrador completo `dm1q` A-only + `GZL3` A17 com overlay `manifest_kalama.xml` → `manifest.xml` (sem StrongBox), snapshot/restauração incondicional de `/metadata/_pristine_metakey`, blindagem de `persistent.sqlite`, DE pass 1 → `hermesd` condicionado a `.weaver_support`/`.coldboot` → CE pass 2, e `vendor_teardown` unificado.
- `system/bin/run_de_keyinstall.sh` (`0755`) e `system/bin/password` (`0755`): helper de desbloqueio CE via PIN/senha no terminal/ADB.
- `system/bin/apexservice_stub` (`0755`), `system/bin/de_keyinstall` (`0755`), `system/lib64/libicu_stub.so` (`0644`).

### Artefato Final Gerado
- `out/recovery_carbon_dm1q.img`
  - Tamanho: `104M` (`109051904` bytes)
  - SHA-256: `456fd08ea17f57dc7bc1099288ae0c733504762e04e5c946a6ff51d94359a345`
  - Verificado via `magiskboot unpack` + `magiskboot cpio exists` para todos os 9 arquivos injetados.
- `scripts/build_recovery.sh`: build reproduzível com `magiskboot`.

### Status de Validação
- Build offline **100% concluído e verificado**.
- **Pendente (requer aparelho conectado via USB/ADB):** validação ao vivo em `/tmp/` (Fases 1–3) e teste de boot/decrypt/teardown do `recovery_carbon_dm1q.img` no S23 `<DEVICE_SERIAL>`.

## Fase 1 & Fase 2 AO VIVO no S23 (`<DEVICE_SERIAL>`) — SUCESSO TOTAL (2026-12-26)

### Backup de segurança prévio no PC
- Salvo em `prebuilt/metadata_backup_pc/` (`vold_metadata_encryption`: 6 arquivos, `sec_backup`: 7 arquivos) com hashes em `SHA256SUMS.txt`.

### Descobertas críticas do `dm1q` (`GZL3` A17 system + VNDK 33 vendor)
1. **Loop de symlink `/odm/etc/vintf/manifest.xml`:** montar `/dev/block/mapper/odm` (`ro`) em `/odm` elimina o erro VINTF do `servicemanager`.
2. **Trustlet dividido no `dm1q`:** `skeymast.mdt` + `.b00..b08` (não `.mbn`). Desmontar `/vendor/firmware_mnt` **antes** de montar `/vendor` evita `EBUSY` no `apnhlos` e expõe `skeymast.mdt` como `-r--r----- root:system`.
3. **VNDK 33 + shims do `keymint-service`:** os HALs vendor do `dm1q` foram compilados contra VNDK 33 (`system_ext/apex/com.android.vndk.v33.apex`). Solução verificada ao vivo:
   - Extrair `apex_payload.img` e montar via loop em `vndk33/`.
   - Manter LL-NDK da `GZL3` (`libbinder_ndk.so`, `libbinder.so`, `liblog.so`) casada e shimar **10 libs** em `km_shims/`:
     - `vndk33/lib64/{libbase.so,libcrypto.so}`
     - `vendor/lib64/{libcppbor_external.so,libcppcose_rkp.so,libkeymaster_messages.so,libkeymaster_portable.so,libpuresoftkeymasterdevice.so,libsoft_attestation_cert.so,libkeymaster4support.so,libkeymaster4_1support.so}`
   - `LD_PRELOAD` de `/vendor/lib64/android.hardware.security.keymint-V1-ndk.so` (fornece `IRemotelyProvisionedComponent::descriptor`).
   - Resultado: `Adding SKeymint 2.0 services is done` e `SKeymint initialization is completed` em **~50 ms**!
4. **`hwservicemanager` da `GZL3` obrigatório para `keystore2`:**
   - Com o `hwservicemanager` A12 do TWRP, `keystore2` ficava travado esperando `@4.0::IKeymasterDevice/strongbox` (`ENFORCE_VINTF_MANIFEST=false`).
   - Sem `hwservicemanager`, `keystore2` abortava (`SIGABRT`) por `DEAD_OBJECT` em `HidlStatus`.
   - Com o **`/system_ext/bin/hwservicemanager` da própria `GZL3`**, `keystore2` conclui `computeSharedSecret: ret 0` + `Shared secret negotiation concluded successfully` + `No StrongBox Keymint available, so no RoT transfer` + `Successfully registered Keystore 2.0 service` em milissegundos!

### Resultado Fase 1 (Metadata Encryption) — PASS
- `/dev/block/dm-7 on /data type f2fs (rw,...,inlinecrypt,...)`
- `/data/unencrypted/key/` legível (`encrypted_key` 672B, `keymaster_key_blob` 542B, `secdiscardable` 16384B, `version` 1B).
- **Integridade `/metadata` verificada pós-restore:**
  - `keymaster_key_blob`: `<REDACTED_SHA256>` (idêntico ao backup no PC)
  - `rot`: `<REDACTED_SHA256>` (idêntico ao backup no PC)
  - `encrypted_key`: `<REDACTED_SHA256>` (idêntico ao backup no PC)

### Resultado Fase 2 (`de_keyinstall`, DE Layer) — PASS
- **KeyMint V1 conectado**, upgrade in-memory (não persistido em disco).
- Systemwide DE instalado: kernel id `<REDACTED_KEY_ID>` (`id == ref`).
- User-0 DE instalado: kernel id `<REDACTED_KEY_ID>`.
- `/proc/keys`: `4` entradas `fscrypt`.
- `/data/misc/unica_ota/staged/` legível em texto claro: `lock`, `response`, `update.zip` (`68695` bytes).
- `persistent.sqlite` blindado e intacto: `md5 real=<REDACTED_MD5> snap=<REDACTED_MD5>`.
- Marcadores da Fase 3 presentes: `/data/vendor/gatekeeper/.coldboot` e `/data/vendor/gatekeeper/.weaver_support`.
- CE protegido por **PIN** (`<REDACTED_HANDLE>.pwd`, Weaver slot `5`).

## Fase 3 AO VIVO no S23 (`<DEVICE_SERIAL>`) — SUCESSO TOTAL (2026-12-26)

### Diferença crítica `pa1q` (S25) → `dm1q` (S23) no Weaver
- `hermesd` subiu limpo na primeira tentativa (sem `FACTORY_RESET`, `k250a` ligou, `HV_TZ_CMD_KV1_GET_CRED ret 0, throttled=0`).
- Ao contrário do `pa1q` (AIDL `IWeaver/default` em `/dev/binder`), o `dm1q` registra **HIDL `android.hardware.weaver@1.0::IWeaver/default`** em **`/dev/hwbinder`** (via `hwservicemanager`).
- Criado o helper puro em C **`src/weaver_hidl_read/weaver_hidl_read.c` → `out/weaver_hidl_read`** (`11.9K`, NDK r27c, `libc.so` apenas, zero ABI C++), falando diretamente com `/dev/hwbinder` (`BC_INCREFS`/`BC_ACQUIRE` antes de `BC_FREE_BUFFER`).
  - Teste somente leitura `--get-config`: `status=0 slots=16 keySize=32 valueSize=32`.
- Integrado fallback HIDL em `src/de_keyinstall/de_keyinstall.cpp::readWeaverSlot()` e recompilado `out/de_keyinstall` (`832K`).

### Resultado Fase 3 (CE Layer + PIN do usuário; PIN não registrado em disco) — PASS
- `weaver(HIDL): slot 5 read OK (32B)`
- `SYNTHETIC PASSWORD recovered: 128B`
- `CE KEY INSTALLED, kernel id=<REDACTED_KEY_ID>`
- `CE DONE: user-0 CE key installed; /data/data opens - CE LAYER UNLOCKED`
- `/proc/keys`: **`6` entradas `fscrypt`** (DK + DE0 + CE0).
- `/data/media/0` (`/sdcard`) legível em texto claro (`Alarms`, `Android`, `DCIM`, `Documents`, `Download`, `Movies`, `Music`, `Pictures`, etc.).
- `/data/data`: `594` diretórios legíveis.
- **Integridade `/metadata` pós-Fase 3:** SHA-256 de `keymaster_key_blob`, `rot` e `encrypted_key` **100% idêntico** ao backup no PC (`prebuilt/metadata_backup_pc/SHA256SUMS.txt`).

### Resultado Teardown ao Vivo — PASS
- `phase1_teardown.sh` encerrou todos os 7 daemons (`hwservicemanager`, `hermesd`, `vold`, `keymint`, `qseecomd`, `apexservice_stub`, `servicemanager`) sem `kill -9`.
- Desmontou limpo `/vendor/etc/vintf`, `/vendor/firmware_mnt`, `/odm`, `vndk33`, `system_ext`, `/vendor` e `/decrypt` (**zero `EBUSY`**).

## Fase 4 (Reempacotamento Validado ao Vivo) — `out/recovery_carbon_dm1q.img` (2026-12-26)
- Atualizados `scripts/hal_run.sh`, `scripts/init.recovery.carbon_decrypt.rc`, `scripts/decrypt.sh` e `scripts/build_recovery.sh` com **todas** as correções validadas ao vivo no `dm1q` (`odm`, `decrypt_se`/`hwservicemanager`, `vndk33` + 10 `km_shims`, `skeymast.mdt`, `weaver_hidl_read`).
- Imagem gerada e verificada (todos os **10 arquivos injetados** confirmados via `magiskboot cpio exists`):
  - **`out/recovery_carbon_dm1q.img`** (`104M`)
  - SHA-256: `96363530772440822888812efc176e00b17effed1e681e46b2cef28ad5788ba7`
- **Próximo passo:** aguardando confirmação explícita do usuário antes de flashear `out/recovery_carbon_dm1q.img` (ou reiniciar para o Android primeiro para confirmar boot normal).

## Fase 4 — Flash & Boot Direto no Carbon Recovery v3 (`<DEVICE_SERIAL>`) — SUCESSO TOTAL (2026-12-26)

### Iterações de boot real
- **v1 (`96363530...`):** bootou em ~14s, disparou `decrypt.sh` automaticamente em `uptime 4.22s`, mas bateu corrida de boot (`vendor=MISS` enquanto TWRP fazia scan inicial de fstab).
- **v2 (`4ce35b09...`):** corrigida corrida (`sleep 4`, retry com `toybox mount`, guarda por `manifest_kalama.xml`); `linker=ok vendor=ok trustlet=ok`, overlay VINTF ok, mas `/tmp/km_shims` foi criado `0700 root:root` pelo `umask 0077` do `init`, impedindo `decrypt-keymint` (`user system`) de ler.
- **v3 (`4dbab7a150e058962a036b4fa9996e41f679dac926c3d23d441a4253baefba9a`):** adicionado `chmod 0755` em `/tmp/km_shims`, `/tmp/vndk33`, `/decrypt`, `/decrypt_se` e `/tmp/vintf_src`.

### Resultados verificados ponta a ponta no Carbon Recovery v3
- **Boot direto:** `~28s` até `adb recovery`.
- **Auto-decrypt (Layers 1 + 2):** concluído em **`~4s`** sem nenhum comando manual:
  - `sm ready=true (~100ms)`
  - `qseecomd: TEE up (~250ms)`
  - `keymint registered on attempt 1`
  - `keymint TA warm after ~0s (handshake seen)`
  - `SUCCESS: /data mounted` (`/dev/block/dm-7`, `f2fs`, `inlinecrypt`)
  - `VERIFY: /data/misc READABLE (DE unlocked)` (`<REDACTED_KEY_ID>`)
  - `VERIFY: /data/system_de/0 READABLE (user-0 DE unlocked)` (`<REDACTED_KEY_ID>`)
  - `/data/misc/unica_ota/staged/` legível em texto claro (`lock`, `response`, `update.zip`)
  - `ks2-db-protected: bind-mount active` → `keystore2 stopped` → `ks2-db shield removed`
  - `decrypt-hermes = running` (seguro: `.weaver_support` presente)
  - `pristine metadata key restored -> Android boot safe`
- **CE unlock (`/system/bin/password <PIN>`, PIN não gravado em disco):**
  - `weaver(HIDL): slot 5 read OK (32B)`
  - `CE KEY INSTALLED, kernel id=<REDACTED_KEY_ID>`
  - `/proc/keys`: **`6` chaves `fscrypt`**
  - `/data/media/0` (`/sdcard`) legível em texto claro
- **Teardown unificado (`setprop twrp.decrypt.vendor_teardown 1`):**
  - `/tmp/.vendor_freed` em **`~2s`**
  - `(ALL CLEAN - ZERO EBUSY!)` em `/vendor`, `/decrypt`, `/decrypt_se`, `/odm`, `/tmp/vndk33`, `/system_root`
  - `/data` permaneceu montado
- **Integridade `/metadata`:** SHA-256 de `keymaster_key_blob`, `rot` e `encrypted_key` **100% idêntico** ao backup no PC (`prebuilt/metadata_backup_pc/SHA256SUMS.txt`).

### Artefatos finais prontos para importação na ROM UN1CA Carbon IX
- **Imagem final:** `out/recovery_carbon_dm1q.img` (`109051904` bytes, SHA-256 `4dbab7a150e058962a036b4fa9996e41f679dac926c3d23d441a4253baefba9a`)
- **Backup original:** `prebuilt/recovery_stock_twrp_dm1q.img` (`109051904` bytes, SHA-256 `a0a97376df16201101c11fadccd0ecc54cff6d2c45b5168ecfbf07ba758ef1b2`)
- **Backup `/metadata`:** `prebuilt/metadata_backup_pc/`

## Carbon Recovery v4 — `/sdcard` Auto-Bind & Auto-Restart (2026-12-26)
- `scripts/password`: religa automaticamente o stack (`twrp.decrypt.run=1`) se `vendor_teardown` tiver parado os daemons; logo após `run_de_keyinstall.sh`, garante bind-mount de `/data/media/0` em `/sdcard` e `"/Internal Storage"`.
- `scripts/decrypt.sh`: garante bind-mount de `/data/media/0` em `/sdcard` e `"/Internal Storage"`.
- **Imagem v4:** `out/recovery_carbon_dm1q.img` (`109051904` bytes, SHA-256 `abbe42ec96e10ff35bdfcd6dd3e24308ca5d503672b109cf56df390f5b57f55d`).
- **Verificado ao vivo:** `/tmp/.decrypt_done` em `~4s`, `/system/bin/password <PIN>` → `/sdcard ready (/data/media/0 bound)`, `ls -la /sdcard/` e `ls -la "/Internal Storage/"` legíveis em texto claro, `/metadata` SHA-256 intacto.

## Verificação de Boot Normal no Android (Pós-Carbon Recovery v4) — PASS (2026-12-26)
- `df -h /data /sdcard` no TWRP: `223G` total, `97G` usado, `126G` disponível (`44%`).
- `adb reboot` → **`sys.boot_completed=1` em `~42s`**!
- `release=17`, `fingerprint=samsung/dm1qxxx/dm1q:17/CP2A.260605.016/S911BXXSAGZL3:user/release-keys`, zero bootloop.

## Carbon Recovery v5 — Identidade Visual Carbon + Alternância Stock + UI Nativa (2026-12-26)
- **Temas (`twres/`):**
  - `ui_carbon.xml` (padrão AMOLED: fundo `#0B0D10`, destaque Carbon Blue `#1E88E5`, texto `#F2F4F8`, sucesso `#00E676`, erro `#FF5252`) e backup intacto `ui_stock.xml`.
  - Variantes de idioma: `languages/{en,pt_BR}_{carbon,stock}.xml` (`Carbon Recovery (dm1q)` / `Carbon %tw_version%`).
  - `splash.xml` atualizado com paleta Carbon + backup `splash_stock.xml`.
- **Alternância ao vivo de tema (`scripts/carbon_theme`):**
  - `toggle`, `carbon`, `stock`, `apply` (persiste preferência em `/cache/recovery/.carbon_theme` e recarrega via `<action function="reload"/>`).
- **Botões e telas nativas em `twres/portrait.xml`:**
  - `Mount` → botão **Decrypt Data** sempre disponível abrindo `carbon_decrypt_pin`.
  - `Advanced` → **Decrypt Data (PIN / Password)**, **Teardown Vendor (Before Flash)** (`scripts/carbon_teardown_ui`), **Toggle Theme (Carbon / Stock)**.
  - Tela `carbon_decrypt_pin` com `<input>` mascarado (`*`) + teclado nativo (`keyboardtemplate`), executando `/system/bin/password "%carbon_pin%"` em `carbon_decrypt_run` e limpando `carbon_pin`/`carbon_pin_display` imediatamente.
- **Validação offline:** 12 XMLs validados com `xml.etree.ElementTree.parse`; `sh -n` OK; **24 entradas** verificadas no ramdisk reempacotado.
- **Imagem v5:** `out/recovery_carbon_dm1q.img` (`104M`, SHA-256 `88ff689b10313eec52527d17b6e199bb73492b7f9595ae275dff0bf3117e9b00`).
- **Pendente:** aguardando confirmação do usuário para flashear a v5 e validar visualmente a UI no S23.

## Carbon Recovery v5 — Boot & Auto-Decrypt ao Vivo (`<DEVICE_SERIAL>`) — PASS (2026-12-26)
- Flasheada `88ff689b10313eec52527d17b6e199bb73492b7f9595ae275dff0bf3117e9b00` (SHA-256 conferido no aparelho).
- Boot em `~28s`, `/tmp/.decrypt_done` em `~4s`, `/data` montado (`dm-7`), `/data/misc/unica_ota/staged/` legível, `decrypt-hermes = running`.
- Tema Carbon ativo (`/twres/ui.xml` com `background_color="#0B0D10"`), scripts `/system/bin/carbon_theme` e `/system/bin/carbon_teardown_ui` presentes, `/twres/ui_stock.xml` e `/twres/ui_carbon.xml` confirmados.
- `/metadata` SHA-256 idêntico ao backup no PC.

## TWRP Carbon v6 — Full OLED (`#000000`), `By ALRI`, 57 PNGs Recriados (2026-12-26)
- **Branding:** `TWRP Carbon` (cabeçalhos/splash) e `By ALRI` (substituindo `Collab with Jrkruse`).
- **Paleta Full OLED (zero azul):** fundo `#000000`, header `#0D0F14`, texto `#F5F6F8`, destaque prata `#E5E7EB`, sucesso `#22C55E`, erro `#EF4444`.
- **Assets recriados (`scripts/gen_carbon_images.py`):** 57 PNGs em `twres/images_carbon/` (botões arredondados OLED com borda sutil `#2A303C`, nova logo hexagonal com `C`, wordmark `TWRP CARBON`, sliders/progress/checkboxes/radios/FAB/tabs, neutralização de pixels azuis em ícones utilitários). Originais intactos preservados em `twres/images_stock/`.
- **Alternância completa (`scripts/carbon_theme`):** troca `ui.xml`, `splash.xml`, `languages/{en,pt_BR}.xml` **e** todos os PNGs (`images_carbon/` ↔ `images_stock/`).
- **Imagem v6:** `out/recovery_carbon_dm1q.img` (`109051904` bytes exatos, **198 entradas** injetadas, SHA-256 `b1c82b3e168d1cc9910aca65712adb4e48fc1381cff79637adb01b72d7e6fae6`).
- **Flash & verificação ao vivo (`<DEVICE_SERIAL>`):**
  - Push + checksum on-device confirmado (`b1c82b3e168d1cc9910aca65712adb4e48fc1381cff79637adb01b72d7e6fae6`), gravado em `/dev/block/bootdevice/by-name/recovery` (`0.34s`).
  - Boot direto em recovery + `/tmp/.decrypt_done` criado automaticamente.
  - `/data`: `/dev/block/dm-7` montado (`f2fs`, `inlinecrypt`).
  - `/data/misc/unica_ota/staged/`: legível em texto claro (`lock`, `response`, `update.zip`).
  - `init.svc.decrypt-hermes`: `running`.
  - Tema ativo: `/twres/ui.xml` com `background_color="#000000"` (Full OLED).
  - Imagens: `images=57`, `images_carbon=57`, `images_stock=57`.
  - Branding: `TWRP Carbon`, `By ALRI`, `TWRP Carbon • By ALRI`.
  - Integridade `/metadata`: `keymaster_key_blob` (`<REDACTED_SHA256>`), `rot` (`<REDACTED_SHA256>`), `encrypted_key` (`<REDACTED_SHA256>`) idênticos ao backup no PC.

## TWRP Carbon v7 — Cards com ícones, logo alinhada e contraste corrigido
- **Logo (`scripts/gen_carbon_images.py`):** emblema Carbon em `logo.png` (`184x256`) reposicionado de `cy=128` para `cy=164` (`outer_r=58`) para ficar centralizado abaixo da barra de status (`y=72..256`).
- **8 cards com ícones minimalistas (`504x288`, `#0F1115`, borda `#262A33`, ícone `#D8DCE3`):** `main_btn_install.png`, `main_btn_wipe.png`, `main_btn_backup.png`, `main_btn_restore.png`, `main_btn_mount.png`, `main_btn_settings.png`, `main_btn_advanced.png`, `main_btn_reboot.png`.
- **Contraste (`twres/ui_carbon.xml`):**
  - Nova variável `header_bg_color="#0D0F14"` usada apenas nas barras de cabeçalho/abas (`page`, `tabs_backup`, `tabs_settings`), com linha divisória de `2px` (`#22262F`) em `y=254`.
  - `accent_color` alterado de `#0D0F14` para **`#D1D5DB`** (corrigindo textos escuros ilegíveis como `Select partitions to backup:`, `text_m_accent`, headers de lista, separadores e cursor).
  - `fileselector_linecolor="#262A33"`, `fileselector_highlight_color="#1A1E26"`, `fileselector_highlight_font_color="#FFFFFF"`.
- **Troca de tema (`portrait_carbon.xml` / `portrait_stock.xml`):** `scripts/carbon_theme` atualizado para alternar também `portrait.xml` (cards com ícones no Carbon ↔ botões de texto no Stock).
- **Build v7 (`out/recovery_carbon_dm1q.img`):** **216 entradas** injetadas, `109051904` bytes exatos, SHA-256 `3407f24886bcd4c2b6b035952ec2ba70fe1238c4019fe23a80f53d51435a8bbe`.
- **Flash & verificação ao vivo (`<DEVICE_SERIAL>`):**
  - Push + checksum confirmado on-device, gravado em `/dev/block/bootdevice/by-name/recovery` (`0.34s`).
  - Boot direto em recovery + `/tmp/.decrypt_done` criado automaticamente.
  - `/data`: `/dev/block/dm-7` montado (`f2fs`, `inlinecrypt`), `/data/misc/unica_ota/staged/` legível, `init.svc.decrypt-hermes=running`.
  - `/twres/ui.xml`: `background_color="#000000"`, `header_bg_color="#0D0F14"`, `accent_color="#D1D5DB"`.
  - Imagens: `images=65`, `images_carbon=65`, `images_stock=57`, `main_btn_*.png=8`.
  - Integridade `/metadata`: `keymaster_key_blob` (`<REDACTED_SHA256>`), `rot` (`<REDACTED_SHA256>`), `encrypted_key` (`<REDACTED_SHA256>`) idênticos ao backup no PC.

## TWRP Carbon v8 — Logo Carbon original, ícones `retainaspect="1"` e fix do `Done`/navbar
- **Logo original (`scripts/gen_carbon_images.py`):** `draw_carbon_emblem()` recriado em vetor fiel à referência anexada (`C` hexagonal vazado + tríade de 3 hexágonos no canto superior direito), aplicado em `logo.png` (`184x256`, `cy=164`) e `splashlogo.png` (`500x500`).
- **Ícones proporcionais (`96x96`, `retainaspect="1"`):** 8 PNGs quadrados transparentes (`icon_install.png` … `icon_reboot.png`) declarados com `retainaspect="1"` em `twres/ui_carbon.xml` e sobrepostos centralizados nos cards `main_button` em `twres/portrait_carbon.xml` (corrigindo o esticamento vertical `1080x1920` → `1080x2340`). Removidos `main_btn_*.png`.
- **Correção da barra inferior & `Done` (`portrait_carbon.xml`, `portrait_stock.xml`, `portrait.xml`):**
  - `carbon_decrypt_run` e `carbon_teardown_run` agora resetam `tw_busy=0` após `function="cmd"`.
  - Botão `Done` condicionado a `tw_operation_state=1`, limpa `tw_operation_state=0` e `tw_busy=0`, e retorna para `advanced` com a barra inferior intacta.
- **Build v8 (`out/recovery_carbon_dm1q.img`):** **216 entradas** injetadas, `109051904` bytes exatos, SHA-256 `720aa8ee11a74a97987b093b542edf4207ae6aacee6759710b4508ac60d141d2`.
- **Flash & verificação ao vivo (`<DEVICE_SERIAL>`):**
  - Push + checksum confirmado on-device, gravado em `/dev/block/bootdevice/by-name/recovery` (`0.34s`).
  - Boot direto em recovery + `/tmp/.decrypt_done` criado automaticamente.
  - `/data`: `/dev/block/dm-7` montado (`f2fs`, `inlinecrypt`), `/data/misc/unica_ota/staged/` legível, `init.svc.decrypt-hermes=running`.
  - Assets ativos: `icon_*.png=8`, `stale_main_btn=0`, `images=65`, `images_carbon=65`, `images_stock=57`.
  - `/twres/ui.xml`: `background_color="#000000"`, `header_bg_color="#0D0F14"`, `accent_color="#D1D5DB"`.
  - Integridade `/metadata`: `keymaster_key_blob` (`<REDACTED_SHA256>`), `rot` (`<REDACTED_SHA256>`), `encrypted_key` (`<REDACTED_SHA256>`) idênticos ao backup no PC.

## TWRP Carbon v9 — Modo OTA (`carbon_ota_prep` + tela OLED localizada)
- **Script `/system/bin/carbon_ota_prep` (`scripts/carbon_ota_prep`):**
  1. Aguarda `/tmp/.decrypt_done` (timeout `30s`, religa `twrp.decrypt.run=1` se necessário).
  2. Valida que o pacote alvo (default `/data/misc/unica_ota/staged/update.zip`) existe e não está vazio.
  3. Executa `vendor_teardown` (`twrp.decrypt.vendor_teardown=1`, timeout `15s` em `/tmp/.vendor_freed`) mantendo `/data` montado e chaves DE no keyring.
- **Ícone `icon_ota.png` (`160x160`, `retainaspect="1"`):** 2 arcos curvos com setas + seta de instalação central (`#E5E7EB`). Total: `66` PNGs Carbon (`57` Stock preservados).
- **Tela de OTA em `action_page` (`portrait_carbon.xml`, `ui_carbon.xml`, `en_carbon.xml`, `pt_BR_carbon.xml`):**
  - Ativada por `carbon_ota_mode=1`; overlay `#000000` cobre o console mantendo gravação por trás.
  - Idioma automático: `Installing Update` / `Do not turn off your device` (`en`) ou `Instalando Atualização` / `Não desligue o aparelho` (`pt_BR`).
  - Barra de progresso nativa + botão central **Ver Logs / Ocultar Logs** (`carbon_ota_show_logs`).
  - Reseta `carbon_ota_mode=0` e `carbon_ota_show_logs=0` ao ir para `action_complete`.
- **Contrato `/cache/recovery/openrecoveryscript` para o `Un1ca_Carbon`:**
  ```text
  set carbon_ota_mode 1
  set carbon_ota_show_logs 0
  cmd /system/bin/carbon_ota_prep /data/misc/unica_ota/staged/update.zip
  install /data/misc/unica_ota/staged/update.zip
  wipe cache
  cmd rm -f /data/misc/unica_ota/staged/update.zip
  reboot system
  ```
- **Build v9 (`out/recovery_carbon_dm1q.img`):** **219 entradas** injetadas, `109051904` bytes exatos, SHA-256 `ffc421d3d19c694506baaa0130b2f6bce40a772a0f4f6b56982113bd1ba31e21`.
- **Flash & verificação ao vivo (`<DEVICE_SERIAL>`):**
  - Push + checksum confirmado on-device, gravado em `/dev/block/bootdevice/by-name/recovery` (`0.33s`).
  - Boot direto em recovery + `/tmp/.decrypt_done` automático.
  - Assets ativos: `images=66`, `images_carbon=66`, `images_stock=57`, `/system/bin/carbon_ota_prep` (`2014B`), `/twres/images/icon_ota.png` (`8874B`).
  - Teste ao vivo não-destrutivo de `/system/bin/carbon_ota_prep /data/misc/unica_ota/staged/update.zip`: `PREP_RC=0`, `VENDOR_AND_DECRYPT_FREE`, `/data` permaneceu montado em `/dev/block/dm-7`.
  - Restart do decrypt stack OK (`RESTART_DONE`).
  - Integridade `/metadata`: `keymaster_key_blob` (`<REDACTED_SHA256>`), `rot` (`<REDACTED_SHA256>`), `encrypted_key` (`<REDACTED_SHA256>`) idênticos ao backup no PC.

## TWRP Carbon v10 — Fix do travamento em `Unlocking Internal Storage` e botão `Done`
- **Causa-raiz encontrada nos logs da v9:**
  1. `carbon_decrypt_run` chamava `refreshsizes` (escaneando 71 GB de `/data` por ~25s) enquanto o botão `Done` estava condicionado a `tw_operation_state=1`.
  2. Após o teste ao vivo de `carbon_ota_prep` (teardown + restart na mesma sessão de recovery), `hermesd` falhou ao reinicializar (`strongbox_unwrap err -10007`) e não registrou `android.hardware.weaver@1.0::IWeaver/default`, causando falha de CE unlock (`rc=256`). Em boot limpo, funciona normalmente.
  3. `scripts/password` imprimia `/sdcard ready` mesmo quando `rc != 0`.
- **Correções:**
  - `portrait_carbon.xml`, `portrait_stock.xml`, `portrait.xml`: removido `<action function="refreshsizes"/>` de `carbon_decrypt_run` e removida a condição `<condition var1="tw_operation_state" var2="1"/>` do botão `Done` (em `carbon_decrypt_run` e `carbon_teardown_run`).
  - `scripts/password`: só imprime `/sdcard ready (/data/media/0 bound)` quando `rc == 0`; caso contrário imprime `ERROR: CE unlock failed (rc=$rc)`.
- **Build v10 (`out/recovery_carbon_dm1q.img`):** **219 entradas** injetadas, `109051904` bytes exatos, SHA-256 `a7919d16852a52a12c218d8f0a87dc08d623f3835775419c4b5d177c2abf689f`.
- **Flash & verificação ao vivo em boot limpo (`<DEVICE_SERIAL>`):**
  - Push + checksum confirmado on-device, gravado em `/dev/block/bootdevice/by-name/recovery` (`0.33s`).
  - `/data`: `/dev/block/dm-7` montado (`f2fs`, `inlinecrypt`), `/data/misc/unica_ota/staged/` legível, `init.svc.decrypt-hermes=running`.
  - `/system/bin/weaver_hidl_read --get-config`: `got IWeaver handle=1`, `status=0 slots=16 keySize=32 valueSize=32` (`WEAVER_RC=0`).
  - Integridade `/metadata`: `keymaster_key_blob` (`<REDACTED_SHA256>`), `rot` (`<REDACTED_SHA256>`), `encrypted_key` (`<REDACTED_SHA256>`) idênticos ao backup no PC.

## TWRP Carbon v11 — Locked by Default + Suporte a Padrão (3x3)
- **Locked by Default (`scripts/init.recovery.carbon_decrypt.rc` & `scripts/carbon_ota_prep`):**
  - Removido `setprop twrp.decrypt.run 1` do `on boot` — `/data` permanece criptografado e `/vendor` + `/system` ficam livres por padrão.
  - `carbon_ota_prep` agora dispara `twrp.decrypt.run=1` imediatamente sob demanda quando `/tmp/.decrypt_done` não existe.
  - Manual: `Advanced → Decrypt Data` (ou `Mount → Decrypt Data`) inicia o stack sob demanda via `/system/bin/password`.
- **Suporte a Padrão 3x3 (`de_keyinstall.cpp`, `portrait_carbon.xml`, `portrait_stock.xml`, `en_carbon.xml`, `pt_BR_carbon.xml`):**
  - Removido o bloqueio de `CRED_PATTERN` em `src/de_keyinstall/de_keyinstall.cpp` e recompilado `out/de_keyinstall` (`832K`, NDK r27c API 35, mesmas 7 `DT_NEEDED`).
  - Botão **Pattern / Padrão** adicionado em `carbon_decrypt_pin` (layout 3 colunas: Cancel / Pattern / Unlock).
  - Nova página `carbon_decrypt_pattern` com `<patternpassword>` 3x3 gravando em `carbon_pin` → `carbon_decrypt_run`, com botões Cancel / PIN / Password.
- **Build v11 (`out/recovery_carbon_dm1q.img`):** **219 entradas** injetadas, `109051904` bytes exatos, SHA-256 `280bc168cd3998f398a138eddb6ce38ae8520706a1afb8194e611825cfa01b75`.
- **Flash & verificação ao vivo (`<DEVICE_SERIAL>`):**
  - Push + checksum confirmado on-device, gravado em `/dev/block/bootdevice/by-name/recovery` (`0.35s`).
  - Boot travado por padrão: `DECRYPT_DONE=ABSENT`, `VENDOR_AND_DECRYPT_FREE`, `DATA_NOT_MOUNTED`, `twrp.decrypt.run=""`.
  - Teste ao vivo de `carbon_ota_prep /data/misc/unica_ota/staged/update.zip` sob demanda: iniciou decrypt, validou `68695` bytes, liberou `/vendor` + `/decrypt` (`PREP_RC=0`, `VENDOR_AND_DECRYPT_FREE`), `/data` montado em `/dev/block/dm-7`.
  - Integridade `/metadata`: `keymaster_key_blob` (`<REDACTED_SHA256>`), `rot` (`<REDACTED_SHA256>`), `encrypted_key` (`<REDACTED_SHA256>`) idênticos ao backup no PC.
  - Reboot final limpo enviado (aparelho deixado em estado travado por padrão pronto para uso).

## TWRP Carbon v12 — Aviso imediato de espera no desbloqueio
- **`scripts/password`:** imprime imediatamente `Unlocking /data... This may take a few seconds. / Please wait until unlock finishes before tapping Done.` antes de iniciar o decrypt, e `UNLOCKED! /data and /sdcard are ready. Tap Done.` quando `rc == 0`.
- **Subtítulo localizado (`en_carbon.xml`, `pt_BR_carbon.xml`, `portrait_carbon.xml`, `portrait_stock.xml`):**
  - `en`: `Unlocking... Please wait a few seconds`
  - `pt_BR`: `Desbloqueando... Aguarde alguns segundos`
- **Build v12 (`out/recovery_carbon_dm1q.img`):** **219 entradas** injetadas, `109051904` bytes exatos, SHA-256 `fc9e8fbc872210caec22d439bbfbc650c382f2fb911a2cc310d028e5608454da`.
- **Flash & verificação ao vivo (`<DEVICE_SERIAL>`):**
  - Push + checksum confirmado on-device, gravado em `/dev/block/bootdevice/by-name/recovery` (`0.35s`).
  - Boot travado por padrão: `DECRYPT_DONE=ABSENT`, `VENDOR_AND_DECRYPT_FREE`.
  - `/system/bin/password` confirmado com as duas mensagens.
  - Integridade `/metadata` (read-only): `keymaster_key_blob` (`<REDACTED_SHA256>`), `rot` (`<REDACTED_SHA256>`), `encrypted_key` (`<REDACTED_SHA256>`) idênticos ao backup no PC.

## Próximo Passo (Anotado): Build Dual de Imagens
Gerar futuramente **2 variantes** a partir da mesma base de scripts/binários (`out/recovery_carbon_dm1q.img` v12):

1. **`TWRP Carbon` (`out/recovery_carbon_dm1q.img`)** — voltado para a **ROM UN1CA Carbon**
   - Tema Full OLED `#000000`, logo original Carbon, branding `By ALRI`, ícones `retainaspect="1"`, troca de tema Carbon ↔ Stock.
   - Locked by default + Decrypt manual (PIN / Senha / Padrão 3x3) + aviso imediato de espera.
   - **Modo OTA completo:** `/system/bin/carbon_ota_prep` + `icon_ota.png` + overlay localizado em `action_page` (**Ver Logs / Ocultar Logs**) + contrato `/cache/recovery/openrecoveryscript`.

2. **`TWRP Unofficial with Decrypt` (`out/recovery_twrp_unofficial_decrypt_dm1q.img`)** — genérico para o **Samsung Galaxy S23 (`dm1q`)**
   - Mantém a **interface nova Full OLED** (ícones `retainaspect="1"`, contraste corrigido e troca de tema para o Stock TeamWin salva via `carbon_theme`), apenas **sem** os nomes/branding/logo da `Carbon`.
   - Apenas o sistema de descriptografia: Locked by default + `decrypt.sh` / `hal_run.sh` / `de_keyinstall` (PIN / Senha / Padrão 3x3) / `weaver_hidl_read` / `apexservice_stub` / `libicu_stub.so` / `password` + `vendor_teardown`.
   - **Sem** lógica de OTA da ROM Carbon (`carbon_ota_prep`, `icon_ota.png`, overlay `carbon_ota_mode`).

## TWRP Unofficial with Decrypt v1 (Genérico `dm1q`, Full OLED + Modo OTA Genérico) — 2026-12-26
- **Isolamento:** todos os arquivos específicos da variante ficam em `variants/unofficial/` + `scripts/gen_unofficial_images.py` + `scripts/build_unofficial_recovery.sh`. `TWRP Carbon` (`twres/`, `scripts/build_recovery.sh`, `out/recovery_carbon_dm1q.img`), `prebuilt/` e `Un1ca_Carbon` permaneceram 100% intactos.
- **UI & Branding (`variants/unofficial/twres/`):**
  - Full OLED `#000000` (`ui_oled.xml`, `portrait_oled.xml`, `splash_oled.xml`, `languages/{en,pt_BR}_oled.xml`) com `66` PNGs gerados em `images_oled/` (57 stock-matched + 8 `icon_*.png` `96x96` + `icon_ota.png` `160x160`), mantendo `logo.png`, `splashlogo.png` e `splashteamwin.png` como versões monocromáticas OLED dos originais da TeamWin.
  - Alternância ao vivo OLED ↔ Stock TeamWin (`57` PNGs de `twres/images_stock/`) via `/system/bin/twrp_theme` (`/cache/recovery/.twrp_theme`).
  - Zero referências a `Carbon`, `ALRI` ou `UN1CA` em `variants/unofficial/` (validado por `grep -rniE`). Cabeçalho `Team Win Recovery Project` / subtítulo `Unofficial • Decrypt`.
- **Decrypt & Modo OTA Genérico (`variants/unofficial/scripts/`):**
  - Base v12 locked by default (`init.recovery.twrp_decrypt.rc`, `decrypt.sh`, `hal_run.sh`, `password` com aviso imediato de espera, `de_keyinstall` com PIN / Senha / Padrão 3x3, `weaver_hidl_read`, `apexservice_stub`, `libicu_stub.so`).
  - `/system/bin/twrp_ota_prep <ZIP_PATH>` (exige argumento explícito, zero path fixo da ROM) + overlay em `action_page` (`twrp_ota_mode` / `twrp_ota_show_logs`).
  - Contrato genérico `/cache/recovery/openrecoveryscript`:
    ```text
    set twrp_ota_mode 1
    set twrp_ota_show_logs 0
    cmd /system/bin/twrp_ota_prep /caminho/para/update.zip
    install /caminho/para/update.zip
    wipe cache
    reboot system
    ```
- **Build & Verificação Offline (`out/recovery_twrp_unofficial_decrypt_dm1q.img`):**
  - `219` entradas injetadas no ramdisk, `109051904` bytes exatos (limite da partição).
  - SHA-256: `7765f48403767cf205827211256fc637f16dceea9408b16c872c5e3faf992708`
  - 36 entradas críticas verificadas via `magiskboot cpio exists`, 10 XMLs validados (`ElementTree.parse`), 8 scripts validados (`sh -n` / `bash -n`).
  - Hashes preservados: `out/recovery_carbon_dm1q.img` (`fc9e8fbc872210caec22d439bbfbc650c382f2fb911a2cc310d028e5608454da`) e `prebuilt/recovery_stock_twrp_dm1q.img` (`a0a97376df16201101c11fadccd0ecc54cff6d2c45b5168ecfbf07ba758ef1b2`).
  - **Pendente:** aguardando autorização do usuário para flash/validação ao vivo no S23 (`dm1q`).
