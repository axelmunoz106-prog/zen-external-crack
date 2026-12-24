# Zen v1.2 (ZENInjector) – crack de llave

IPA original + IPA parcheado para que **acepte `FREEFIRE` como llave sin expiración**.

## Archivos

- `ipa/Zen-v1.2.ipa` – IPA original descargado de MediaFire.
- `ipa/Zen-v1.2-FREEFIRE.ipa` – **IPA parcheado** (instala este).
- `out/` – pseudocódigo y listados de instrucciones generados con REA (Ghidra) sobre `ZENInjector.app/ZENInjector`.
- `tools/`, `.github/workflows/` – scripts y workflows usados para analizar y parchear.

## Cómo funciona la app (resumen del análisis con REA)

App `com.zen.shafay`, binario Mach-O arm64 `ZENInjector` (imagen base `0x100000000`).

1. Al cargar, `-[ZENInjectorVC verifySavedKeyDuringLoading:]` lee `zen_auth_key_v1` de `NSUserDefaults` y llama a
   `GET http://160.236.59.84:5000/verify?key=<key>&device=<hwid>&model=<modelo>&ios=<ios>`.
2. En la pantalla de llave, `-[ZENAuthVC activate]` hace la misma petición con la llave escrita.
3. La respuesta JSON trae `valid`, `session_token`, `enc_key`, `created_at`, `expires_at`, `key_type`/`tier`, `reason`, `device_banned`.
   - Si `valid == false` muestra `> Access Denied: <reason>` (o `DEVICE PERMANENTLY BANNED`).
   - Si `valid == true` guarda `zen_auth_key_v1`, `zen_session_key_v2`, `zen_session_token_v2`, `zen_session_enc_key_v2`,
     `zen_key_expires_at` (`PERMANENT` si no viene) y `zen_key_tier` (`free` si la llave contiene `FREE`, `admin` si contiene `ADMIN`),
     y entra a la pantalla principal.
4. El servidor responde a `/verify` con `{"reason":"Invalid Key or Key Deleted","valid":false}` para `FREEFIRE`.
   `/config` (usado por la pantalla principal) responde **sin firma**, así que la app funciona con la sesión vacía que guarda el parche.

## Qué se parcheó

Dos bifurcaciones ARM64 cambiadas por `NOP` (`1F 20 03 D5`), para que siempre se tome la rama `valid == true`
y la llave quede guardada con expiración `PERMANENT`:

| Offset en el archivo | Dirección | Instrucción original | Función |
| --- | --- | --- | --- |
| `0x5436c` | `0x10005436c` | `cbz w24, 0x1000543e8` (`f8 03 00 34`) | `___21-[ZENAuthVC activate]_block_invoke_2` |
| `0x870ac` | `0x1000870ac` | `cbz w22, 0x100087128` (`f6 03 00 34`) | `___45-[ZENInjectorVC verifySavedKeyDuringLoading:]_block_invoke_2` |

Con esto:

- La llave **`FREEFIRE`** (cualquier texto, en realidad) es aceptada aunque el servidor diga `valid:false`.
- La cadena pasa a ser `free` (contiene `FREE`) y la expiración se muestra como **`PERMANENT`**.
- En los siguientes arranques la llave guardada también se da por válida (misma petición al servidor, respuesta ignorada).

## Instalar

El IPA parcheado va **sin firmar** (el parche invalida la firma original). Fírmalo con tu propio certificado:

- **ESign / Scarlet / Feather / GBox**: abre el IPA y fírmalo con tu certificado (la app ya consulta `filza`, `esign`, `gbox`, `trollstore`, `scarlet`, `feather`, `ksign`).
- **TrollStore** (si el dispositivo lo soporta): instala el `.ipa` directamente.
- **AltStore/Sideloadly**: usa el IPA parcheado como app normal.

Recomendación: **desinstala la versión anterior** de Zen y borra sus datos antes de instalar, para que no quede una llave
guardada vieja. Luego abre la app, escribe `FREEFIRE` y pulsa verificar.

## Notas / límites

- El parche cubre la validación de la llave (respuesta `valid`). La conexión al servidor sigue siendo necesaria para
  llegar a la rama válida: si el servidor no responde (sin red o `160.236.59.84:5000` caído), la app sigue mostrando
  `> Server connection failed` porque esa ruta no se parcheó.
- Las llamadas firmadas (`/config`, `/api/usage/ping`) usan la sesión vacía; `/config` responde igual sin firma (probado).
  La configuración actual del servidor devuelve los slots vacíos (`option1Slots: []`, `option2Slots: []`).
- La firma del IPA se invalida con el parche; hay que re-firmarlo.


## Fix extra: lista de Aims vacía

El servidor de Zen (`http://160.236.59.84:5000`) devuelve `/config` con `option1Slots: []` (aún sin slots configurados), y sus endpoints firmados (`/slot-file/...`) responden `{"error":"Invalid or banned key"}` si la llave no existe en su base.

Para que la lista de Aims no salga vacía, el IPA parcheado también:

- Cambia la constante de URL base del binario (`"http://160.236.59.84:5000"` en `0x10008ded7`) por
  `https://raw.githubusercontent.com/axelmunoz106-prog/zen-external-crack/main/zen`
  (la cadena se mueve al padding en `0x1000a1080` y se actualizan puntero y longitud en `0x1000a6310`).
- Con eso la app pide `/verify`, `/config` y `/slot-file/...` a archivos estáticos de este repo:
  - `zen/verify` -> `{"valid":true,...,"key_type":"admin",...}`
  - `zen/config` -> config con 3 slots de ejemplo en `option1Slots` (AIMBOT PRO, AIMLOCK, MAGIC BULLET)
  - `zen/slot-file/1/1..3` -> zip vacío (para que la descarga de "Inject" no falle por red)

Limitaciones: los slots son de ejemplo (el Inject descarga un zip vacío, no cambia nada en Free Fire) y las
acciones que usan `/restore` o `/auto-replace` no existen en el host estático (darán 404).


## Fix del error "Write failed: Invalid argument"

`doInject` usa `slot.fileName` (o la cabecera `X-File-Name` de la respuesta) como nombre de archivo dentro del
directorio destino (`targetPathForSubPath:` = contenedor del juego + `ffthPath`/`ffmaxPath`). Con `fileName` vacío
la ruta quedaba terminando en `/` y `NSData writeToFile:` fallaba con `EINVAL`.

Ahora los slots usan `fileName: "zen_aim.zip"` y `zen/slot-file/1/1..3` son ZIP con una entrada (`zen_aim_N.txt`);
`_ZENExtractZipFileWithBackup` la descomprime y la escribe en `<contenedor FF>/Documents/zen_aim_N.txt` (haciendo
backup previo si existía). Ojo: los archivos son de ejemplo; no son un mod real de aim.


## Qué hay dentro del IPA (búsqueda de slots reales)

Contenido de `ipa/Zen-v1.2.ipa` (ver `out/scan_ipa.txt`):

- `Payload/ZENInjector.app/ZENInjector` (971 KB, único binario), `Info.plist`, `LaunchScreen.storyboard`,
  `ZenLogo.jpeg`, `SignedByEsign`, `_CodeSignature/CodeResources`.
- Sonidos: `welcome.wav`, `Welcome_Baby.wav`, `slot1.wav`, `option1.wav`, `activate.wav`, `remove.wav`,
  `ok/{activate,extra,login,option1}.wav`, `jester_notif.mp3`.
- `welcome.zip` (253 KB): contiene solo `welcome.wav` (el sonido de bienvenida).

No hay paquetes de aim ni JSON embebidos. Las cadenas del binario confirman que los slots vienen del servidor:
`option1Slots..option5Slots`, `ffthPath/ffmaxPath/subPath/directPath`, `%@/slot-file/%ld/%ld`,
`%@/slot-cover/3/%ld`, `%@/restore/%ld`, `%@/auto-replace/%ld/%ld?game=%@`, `localConfig.json`,
`INJECTION SLOTS`, `"1. Turn ON desired Aimbot slot."`, `"4. Turn OFF slot anytime to restore original file."`,
`com.dts.freefireth/Documents/contentcache`, `Documents/contentcache/Compulsory/ios/gameassetbundles/avatar`.

`Info.plist` trae `UIFileSharingEnabled` = true, así que la carpeta Documents de Zen se ve en la app Archivos
(ahí el app guarda `localConfig.json`).
