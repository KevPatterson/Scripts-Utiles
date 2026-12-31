# optimizacion

Conjunto de scripts de PowerShell para aplicar, verificar y revertir ajustes de energía, sistema, juegos, red y seguridad en Windows 11.

Los scripts fueron escritos para un equipo específico: **HP EliteBook 845 G7 (Ryzen 7 PRO 4750U)**. Contienen rutas y valores pensados para ese entorno (`C:\Me\Optimizacion`). Antes de usarlos en otro equipo, revise el código y adapte rutas/valores.

## Requisitos

- Windows 11.
- PowerShell 5.1.
- Ejecutar como Administrador para los scripts que aplican o revierten cambios (`Assert-Admin` lo exige).
- Algunos cambios requieren reinicio del equipo (HAGS, propiedades de adaptadores de red, inicio rápido).

## Estructura de la carpeta

| Archivo | Rol |
|---|---|
| `aplicar-todo.ps1` | Punto de entrada principal. Orquesta la aplicación completa. |
| `aplicar-energia.ps1` | Crea/aplica el plan de energía personalizado. |
| `datos-energia.ps1` | Tabla de ajustes de energía (AC/DC) consumida por energía y verificación. |
| `aplicar-general.ps1` | Ajustes generales del sistema. |
| `aplicar-juegos.ps1` | Ajustes de juego (Modo Juego, HAGS, GameDVR, ReLive). |
| `aplicar-red.ps1` | Ajustes de red (Wi-Fi/Ethernet, energía de NIC, TCP/DoH). |
| `aplicar-seguridad.ps1` | Endurecimiento defensivo conservador. |
| `verificar.ps1` | Verificación de solo lectura del estado real. |
| `verificar-hotkeys.ps1` | Diagnóstico de solo lectura de hotkeys ELAN/HP. |
| `revertir.ps1` | Revierte cambios usando la línea base guardada. |
| `lib-comun.ps1` | Biblioteca compartida: log, estado JSON, línea base de registro/servicios, utilidades. |
| `aplicar-ac.ps1` | Contenedor obsoleto (compatibilidad). |
| `aplicar-bateria.ps1` | Contenedor obsoleto (compatibilidad). |

## Flujo recomendado

### 1) Aplicar todo

```powershell
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','C:\Me\Optimizacion\aplicar-todo.ps1'
```

`aplicar-todo.ps1` hace lo siguiente:

1. Crea una carpeta de instantánea en `backup\snapshots\<fecha-hora>\`.
2. Exporta estado de energía (`powercfg /list`, `/getactivescheme`, `/q`).
3. Exporta claves de registro relevantes a `.reg` (energía, Run, efectos visuales, GameDVR/Bar, políticas, red, etc.).
4. Guarda una instantánea de adaptadores de red (propiedades avanzadas y administración de energía) en `nic-snapshot.json`.
5. Intenta crear un punto de restauración del sistema (`Antes optimizacion EliteBook 845 G7`). Si falla (por ejemplo, protección del sistema desactivada), lo registra como aviso y continúa.
6. Ejecuta en orden: `aplicar-energia.ps1`, `aplicar-general.ps1`, `aplicar-juegos.ps1`, `aplicar-red.ps1`, `aplicar-seguridad.ps1`.
7. Guarda el resultado en `estado.json` y escribe el resumen en `log.txt`.
8. Informa si hubo errores y recuerda reiniciar cuando corresponde.

### 2) Verificar

```powershell
powershell -ExecutionPolicy Bypass -File .\verificar.ps1
```

`verificar.ps1` es de solo lectura (requiere Administrador para consultar algunos estados). Comprueba:

- Energía: plan activo, valores AC/DC efectivos (`powercfg /q`) y visibilidad (`Attributes=2`) frente a `datos-energia.ps1`.
- Registro: valores esperados de los ajustes aplicados.
- Servicios e inicio: estado de servicios ajustados y entradas de inicio.
- Defender: preferencias y reglas ASR.
- Red: propiedades de adaptadores y configuración relacionada.
- Postura/pendientes: señales de seguridad/estado general.

Genera un reporte en `docs\verificacion-<fecha>.txt`.

### 3) Revertir

```powershell
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','C:\Me\Optimizacion\revertir.ps1'
```

`revertir.ps1` restaura usando la línea base guardada en `backup\baseline\` y el estado en `estado.json`:

- Energía: vuelve al plan original y elimina el plan duplicado creado por la optimización.
- Servicios: restaura modo de inicio y estado original.
- Defender: restaura preferencias y reglas ASR.
- SMB: restaura configuración original.
- Red: restaura propiedades de adaptadores, energía y plantillas DoH agregadas.
- Registro: restaura todos los valores registrados en la línea base (o elimina los que no existían antes).

## Detalle por script

### `aplicar-energia.ps1`

- Crea o reutiliza un plan llamado `Elitebook - Maximo rendimiento` (duplica Ultimate Performance o Equilibrado, según disponibilidad).
- Hace visibles en el Panel de control los ajustes usados (`Attributes = 2`).
- Aplica valores AC (enchufado) y DC (batería) para cada ajuste definido en `datos-energia.ps1`.
- Activa el plan y verifica que los valores efectivos coincidan con lo esperado.
- Registra/actualiza `estado.json`.

### `datos-energia.ps1`

Contiene el arreglo `$AjustesEnergia` con los ajustes a aplicar. Cada elemento define:

- `S`: GUID del subgrupo.
- `Sub`: nombre legible del subgrupo.
- `G`: GUID del ajuste.
- `N`: descripción.
- `AC`: valor con corriente alterna.
- `DC`: valor con batería.

Categorías incluidas (según el script): procesador (mínimo/máximo, boost, EPP, refrigeración, core parking), pantalla, disco, suspensión/hibernación/temporizadores, USB, Wi-Fi, PCI Express (ASPM), botones/tapa, multimedia, batería y ajustes AMD (Power Slider / PowerPlay).

### `aplicar-general.ps1`

Aplica ajustes generales (con respaldo de línea base para revertir):

- Servicios a inicio manual (y detención si estaban en ejecución): `DiagTrack`, `HP Comm Recover`, `HPAudioAnalytics`, `LanWlanWwanSwitchingServiceUWP`.
- Elimina entradas de inicio en `HKCU\...\Run`: Proton VPN y `MicrosoftEdgeAutoLaunch_*` (no toca OneDrive).
- Telemetría: `AllowTelemetry = 0` (política).
- Efectos visuales: rendimiento y sin transparencias.
- Widgets/noticias: desactivados por política.
- Rutas largas de Windows habilitadas (`LongPathsEnabled`).
- Modo desarrollador habilitado (`AllowDevelopmentWithoutDevLicense`).
- Inicio rápido desactivado (`HiberbootEnabled = 0`), manteniendo hibernación.

### `aplicar-juegos.ps1`

- Activa Modo Juego de Windows.
- Activa HAGS (`HwSchMode = 2`); requiere reinicio.
- Desactiva GameDVR/captura en segundo plano (`GameDVR`, `AppCaptureEnabled`, `HistoricalCaptureEnabled`, política `AllowGameDVR`).
- Desactiva AMD ReLive (`HKCU\Software\AMD\DVR\DvrEnabled`).

No desactiva virtualización, VBS/HVCI ni componentes de seguridad.

### `aplicar-red.ps1`

- Ajusta propiedades avanzadas de adaptadores (por ejemplo roaming de Wi-Fi, WoWLAN/Wake on Magic Packet/Pattern según adaptador) sin reiniciar el adaptador (`-NoRestart`).
- Desactiva la opción de permitir que el equipo apague el adaptador para ahorrar energía mediante `PnPCapabilities = 24` en la clave de clase del dispositivo.
- Gestiona armado de reactivación (`wake_armed`) con `powercfg /devicedisablewake` cuando corresponde.
- Aplica ajustes TCP/DoH definidos en el script.
- No cambia direcciones IP ni servidores DNS configurados.

Guarda línea base de red en `backup\baseline\red.json`.

### `aplicar-seguridad.ps1`

Endurecimiento conservador (no desactiva Defender, firewall, VBS/HVCI, TPM ni virtualización):

- Guarda línea base de preferencias de Defender en `backup\baseline\defender.json`.
- Defender: protección de red en bloqueo, PUA en bloqueo, análisis de unidades extraíbles habilitado, análisis de correo habilitado.
- Reglas ASR en modo bloqueo (conjunto conservador): correo ejecutable, procesos secundarios de Office, contenido ejecutable de Office, inyección en Office, Win32 desde macros, procesos hijos de Adobe Reader, JS/VBS descargados que lanzan ejecutables, robo de credenciales de LSASS, procesos no confiables desde USB, protección contra ransomware y controladores firmados vulnerables.
- SmartScreen habilitado.
- AutoRun/AutoPlay desactivados.
- LLMNR desactivado.
- SMB: firma requerida/activada y acceso de invitado inseguro desactivado (cliente y servidor); guarda línea base en `backup\baseline\smb.json`.
- Registro de PowerShell: ScriptBlockLogging y ModuleLogging.
- Registra postura de seguridad (Secure Boot, BitLocker) como informe.

### `verificar.ps1`

Script de solo lectura para comparar el estado real con lo esperado. Útil después de aplicar cambios o después de reiniciar. Guarda salida en `docs\verificacion-<fecha>.txt`.

### `verificar-hotkeys.ps1`

Script de diagnóstico de solo lectura para comprobar si el dispositivo ELAN2513 (hotkeys) y componentes HP relacionados se recuperaron tras un apagado completo.

### `lib-comun.ps1`

Biblioteca compartida cargada por punto (`. "$PSScriptRoot\lib-comun.ps1"`). Proporciona:

- Rutas base (`C:\Me\Optimizacion`), log, backup, baseline y `estado.json`.
- `Write-Log`: escribe en consola y en `log.txt`.
- `Assert-Admin`: exige ejecución como Administrador.
- Lectura/escritura JSON compatible con PowerShell 5.1.
- Línea base de registro: guarda el valor original antes del primer cambio y permite restaurarlo.
- `Set-RegValor` / `Remove-RegValor`: aplican cambios de registro con respaldo.
- `Set-ServicioManual`: guarda estado original del servicio y lo pasa a Manual.
- Utilidades de red (resolución de clave de clase del adaptador).

### `aplicar-ac.ps1` y `aplicar-bateria.ps1`

Scripts obsoletos mantenidos por compatibilidad. Los perfiles de CA y batería se aplican juntos en `aplicar-energia.ps1`.

## Archivos locales generados durante la ejecución

- `log.txt`: registro detallado con fecha, componente y mensaje.
- `estado.json`: estado de la última ejecución (GUID del plan, resultados por componente, etc.).
- `backup\baseline\`: línea base para revertir (registro, servicios, Defender, SMB, red, exportaciones `.reg`).
- `backup\snapshots\<fecha-hora>\`: instantáneas previas a `aplicar-todo.ps1`.
- `docs\verificacion-<fecha>.txt`: reportes generados por `verificar.ps1`.

Estos archivos son específicos del equipo donde se ejecutan los scripts.

## Advertencias

- Los cambios afectan configuración del sistema. Revise cada script antes de ejecutarlo.
- No use estos scripts en otro equipo sin adaptarlos.
- `aplicar-todo.ps1` y `revertir.ps1` requieren Administrador.
- Si la protección del sistema está desactivada, el punto de restauración puede no crearse.
- La reversión depende de que exista la línea base en `backup\baseline\`.
- Algunos cambios (HAGS, red, inicio rápido) solo se completan tras reiniciar.
