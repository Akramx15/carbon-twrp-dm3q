# Phase 0 — Análise Técnica e Mapeamento `pa1q` (S25) → `dm1q` (S23)

**Projeto:** Carbon Recovery (`dm1q` / `SM-S911B`)  
**Firmware base de referência (somente leitura):** `S911BXXSAGZL3` (One UI 9.0 / Android 17 / SDK 37)  
**Blueprint de referência:** `naden01/android_device_samsung_pa1q` (branch `S25`)  
**Backup do TWRP original:** `prebuilt/recovery_stock_twrp_dm1q.img`  
- Tamanho: `109051904` bytes  
- SHA-256: `a0a97376df16201101c11fadccd0ecc54cff6d2c45b5168ecfbf07ba758ef1b2`

---

## 1. Esquema de Partições e Slots (A/B → A-only)

| Item | `pa1q` (Galaxy S25 / `sun`) | `dm1q` (Galaxy S23 / `kalama`) | Impacto no port |
|------|-----------------------------|--------------------------------|-----------------|
| Esquema de slots | A/B (`_a`/`_b`) | **A-only** (sem sufixo) | Usar `/dev/block/mapper/system`, `/dev/block/mapper/vendor` e `/dev/block/bootdevice/by-name/apnhlos` |
| `/metadata` | `f2fs` | **`ext4`** (`/dev/block/by-name/metadata`, verificado em `vendor/etc/fstab.qcom`) | Montar `/metadata` como **`ext4`** (não `f2fs`) |
| `/data` | `f2fs`, `inlinecrypt`, `wrappedkey_v0` | `/dev/block/bootdevice/by-name/userdata` (`sda41`), `f2fs`, `inlinecrypt`, `fileencryption=aes-256-xts:aes-256-cts:v2+inlinecrypt_optimized+wrappedkey_v0`, `metadata_encryption=aes-256-xts:wrappedkey_v0`, `keydirectory=/metadata/vold/metadata_encryption` | Mesma política criptográfica v2 com hardware-wrapped key |
| `IBootControl` (`decrypt-bootctl`) | Necessário (`android.hardware.boot-service.qti`) para slots A/B | **Ausente** (sem binário nem declaração VINTF de `android.hardware.boot`) | **Omitir `decrypt-bootctl`** no `dm1q` (validar ao vivo na Fase 1 se `vold` não bloqueia nisso) |

---

## 2. Overlay VINTF (Diferença CRÍTICA no `dm1q`)

- No **`pa1q`**, `decrypt.sh` remove `manifest_sun.xml` e cria um `<manifest version="4.0" type="device" />` vazio porque o KeyMint está em um fragmento separado dentro de `/vendor/etc/vintf/manifest/`.
- No **`dm1q` (`GZL3`)**, o `IKeyMintDevice/default` (AIDL v2), `ISecureClock/default`, `ISharedSecret/default`, `ISehKeyMintExtension/default` e `ISehKeyMintFactory/default` estão **TODOS declarados dentro de `/vendor/etc/vintf/manifest_kalama.xml`** (não em `manifest/`).
- **Regra obrigatória no overlay VINTF do `dm1q`:**
  1. Copiar `/vendor/etc/vintf/.` para `/tmp/vintf_src/`.
  2. Promover `/tmp/vintf_src/manifest_kalama.xml` → `/tmp/vintf_src/manifest.xml` (removendo `manifest_kalama.xml` para evitar especificações duplicadas).
  3. **Remover o bloco HIDL StrongBox** (`android.hardware.keymaster`, `@4.0::IKeymasterDevice/strongbox`) de `/tmp/vintf_src/manifest.xml` para que o `keystore2` não aborte ou bloqueie esperando StrongBox (que não está disponível no recovery).
  4. Manter intactos em `/tmp/vintf_src/manifest/`:
     - `iweaver_v1_manifest.xml` (`android.hardware.weaver::IWeaver/default`)
     - `vendor.samsung.hardware.security.hermes.xml` (`vendor.samsung.hardware.security.hermes::ISehHermesCommand/default`)

---

## 3. Compatibilidade de Símbolos Android 17 / One UI 9 (`GZL3` / SDK 37)

Verificado com `readelf -Ws` em `out/fw/SM-S911B_OXM`:

| Binário / Lib | Símbolo | Estado em `GZL3` |
|---------------|---------|------------------|
| `system/bin/keystore2` | `sqlite3_changes64` | **`UND`** (importado) |
| `system/lib64/libsqlite.so` | `sqlite3_changes` e `sqlite3_changes64` | Definidos |
| `system/lib64/libsqlite.so` | `ucol_setStrength_android@LIBANDROIDICU_EXTERNAL_1` | **`UND`** (importado) |
| `system/lib64/libandroidicu.so` | `ucol_setStrength_android` | **Ausente** (em boot normal vem do APEX `i18n`) |

**Solução (adaptada de `naden01` WIP175–177):**
- Compilar `libicu_stub.so` com o **Android NDK r27c** (`aarch64-linux-android35-clang -shared -fPIC`) para linkar contra **Bionic** (nunca glibc/system gcc).
- Exportar:
  - `ucol_setStrength_android` (no-op stub)
  - `sqlite3_changes64` (weak symbol encaminhando para `sqlite3_changes` via `dlsym(RTLD_DEFAULT, ...)`)
- Injetar via `LD_PRELOAD=/system/lib64/libicu_stub.so` (ou `/tmp/...` durante o protótipo da Fase 1) em `hal_run.sh` e `lrun`.

---

## 4. HALs, Serviços e Propriedades (`dm1q` `GZL3`)

| Componente | Caminho / Config verificada |
|------------|-----------------------------|
| `qseecomd` | `/vendor/bin/qseecomd`, `socket notify-topology stream 660 system drmrpc`, `user root`, `group root drmrpc` |
| `keymint` | `/vendor/bin/hw/android.hardware.security.keymint-service` (AIDL KeyMint V2, `libskeymint10device.so`, `user system`, `group system drmrpc`). Requer `apnhlos` montado em `/vendor/firmware_mnt` com `ro,uid=0,gid=1000,fmask=337,dmask=227,shortname=lower` para que o usuário `system` consiga ler `skeymast.mbn`, além de `/mnt/vendor/efs` e `/mnt/vendor/persist` montados em `ext4 ro` para carga rápida do TA. |
| `vold` | `/decrypt/system/bin/vold`. Requer sockets `vold`, `cryptd` e `knoxnative` (string `"fail to get knoxnative socket"` confirmada no binário `vold` da `GZL3`). Requer `ro.crypto.dm_default_key.options_format.version=2` e `ro.crypto.set_dun=true`. |
| `build.prop` (`GZL3`) | `ro.build.version.release=17`<br>`ro.build.version.sdk=37`<br>`ro.system.build.fingerprint=samsung/dm1qxxx/qssi:17/CP2A.260605.016/S911BXXSAGZL3:user/release-keys`<br>`ro.build.version.security_patch=2026-12-05`<br>`ro.vendor.build.security_patch=2026-12-05`<br>`ro.board.platform=kalama` |
| `hermesd` (Fase 3) | `/vendor/bin/hermesd`, `socket hermes_secnvm stream 660 system system`, `/dev/k250a`, `iweaver_v1_manifest.xml` (`IWeaver/default`). **REGRA:** só iniciar **APÓS** o `de_keyinstall` pass 1 desbloquear `/data/vendor/gatekeeper/.weaver_support`, evitando que o `hermesd` dispare `HV_TZ_CMD_KV1_FACTORY_RESET` e apague o slot Weaver no eSE. |
| `thermal-engine-v2` | Presente em `/vendor/bin/thermal-engine-v2` (uso opcional no empacotamento final). |

---

## 5. Invariantes de Segurança (Não-Destrutivo)

1. **Snapshot e restauração do metadata key:** capturar snapshot íntegro de `/metadata/vold/metadata_encryption/key` e `/metadata/sec_backup/metadata_encryption/key` **ANTES** de `vdc cryptfs mountFstab`, e restaurar incondicionalmente logo após o mount para impedir bootloop no Android causado por blobs atualizados (`upgraded`) ou ROT alterado.
2. **Blindagem de `persistent.sqlite`:** imediatamente após o `de_keyinstall` pass 1 (quando `/data/misc/keystore/persistent.sqlite` fica legível), copiar para `tmpfs` e fazer `mount --bind` sobre o arquivo real enquanto o `keystore2` roda; ao parar o `keystore2`, desfazer o bind-mount para preservar o DB original intacto.
3. **`de_keyinstall` keyring-only:** usa `FS_IOC_ADD_ENCRYPTION_KEY` com chave ephemeral por boot, sem qualquer escrita em disco.
4. **`vendor_teardown` unificado:** antes de qualquer flash/OTA ou unmount, parar todos os daemons que seguram `/vendor` e `/decrypt` (mmap de `.so`) e desmontar `/vendor/etc/vintf`, `/vendor/firmware_mnt`, `/vendor`, `/system_root` e `/decrypt`.

---

## 6. Estratégia de Build Standalone (Sem tree AOSP/TWRP completa)

- **`libicu_stub.so`** e **`apexservice_stub`**: compilação direta com **Android NDK r27c** (`aarch64-linux-android35-clang`, linkando apenas `libbinder_ndk` e `liblog`, com ABI congelada do NDK).
- **`de_keyinstall`** (Fase 2): compilação com NDK r27c linkando contra `android.hardware.security.keymint-V1-ndk.so` (já presente em `GZL3` `/vendor/lib64/`) ou stubs AIDL NDK V1 gerados via `aidl` do SDK build-tools 36.0.0.
