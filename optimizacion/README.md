# optimizacion

Conjunto de scripts de PowerShell para aplicar, verificar y revertir ajustes de optimización en Windows 11 para un HP EliteBook 845 G7 (Ryzen 7 PRO 4750U).

Los scripts están pensados para este equipo y flujo de trabajo concreto. Antes de usarlos en otro equipo, revise rutas, valores y efectos.

## Requisitos

- Windows 11.
- PowerShell 5.1.
- Ejecutar como Administrador (los scripts que modifican el sistema lo validan).

## Uso principal

Aplicar toda la optimización (punto de entrada recomendado):

```powershell
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','C:\Me\Optimizacion\aplicar-todo.ps1'
```

Verificar el estado real frente a lo planificado (solo lectura):

```powershell
powershell -ExecutionPolicy Bypass -File .\verificar.ps1
```

Revertir los cambios aplicados:

```powershell
Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','C:\Me\Optimizacion\revertir.ps1'
```

## Scripts

| Script | Función |
|---|---|
| `aplicar-todo.ps1` | Orquestador principal. Crea una instantánea previa (`powercfg` y exportaciones `.reg`), intenta crear un punto de restauración y ejecuta los componentes en orden: energía, general, juegos, red y seguridad. |
| `aplicar-energia.ps1` | Crea/reutiliza el plan de energía "Elitebook - Maximo rendimiento", hace visibles los ajustes usados y aplica valores de CA/CC según `datos-energia.ps1`. |
| `datos-energia.ps1` | Tabla de datos de los ajustes de energía (subgrupo, GUID, valores de CA y batería). La consumen `aplicar-energia.ps1` y `verificar.ps1`. |
| `aplicar-general.ps1` | Ajustes generales: servicios de fondo a manual (DiagTrack, servicios HP seleccionados), limpieza de entradas de inicio (Proton VPN y autoarranque de Edge), telemetría básica, efectos visuales, widgets, rutas largas, modo desarrollador e inicio rápido. |
| `aplicar-juegos.ps1` | Ajustes de juego: Modo Juego, HAGS (requiere reinicio), desactivación de GameDVR/captura en segundo plano y desactivación de AMD ReLive. |
| `aplicar-red.ps1` | Ajustes de red para Wi-Fi/Ethernet: propiedades del adaptador, energía de NIC y opciones TCP/DoH. No cambia direcciones IP ni servidores DNS configurados. Algunos cambios requieren reinicio. |
| `aplicar-seguridad.ps1` | Endurecimiento defensivo conservador: preferencias de Microsoft Defender, reglas ASR en bloqueo, SmartScreen, AutoRun/AutoPlay, LLMNR, firma SMB y registro de PowerShell. No desactiva Defender, firewall, VBS/HVCI, TPM ni virtualización. |
| `verificar.ps1` | Comprobación de solo lectura del estado real (energía, registro, servicios, Defender, red y postura). Guarda un reporte en `docs\verificacion-<fecha>.txt`. |
| `verificar-hotkeys.ps1` | Diagnóstico de solo lectura para el dispositivo ELAN2513 (hotkeys) y componentes HP relacionados, útil tras un apagado completo. |
| `revertir.ps1` | Revierte los cambios usando la línea base guardada en `backup\`: plan de energía original, servicios, Defender, SMB, red y valores de registro. |
| `lib-comun.ps1` | Biblioteca compartida (registro, línea base, estado JSON, utilidades de red/servicios). La cargan los demás scripts. |
| `aplicar-ac.ps1` | Contenedor obsoleto de compatibilidad; la lógica real está en `aplicar-energia.ps1`. |
| `aplicar-bateria.ps1` | Contenedor obsoleto de compatibilidad; la lógica real está en `aplicar-energia.ps1`. |

## Archivos locales generados en ejecución

Estos archivos se crean/actualizan al ejecutar los scripts en el equipo y no forman parte de los scripts en sí:

- `log.txt`: registro de ejecución.
- `estado.json`: estado de la última aplicación (plan activo, resultados, etc.).
- `backup/`: instantáneas y línea base para reversión.

## Notas de seguridad y operación

- Revise el contenido antes de ejecutar: varios cambios modifican registro, servicios, energía y configuración de red/Defender.
- Algunos cambios requieren reiniciar el equipo (por ejemplo HAGS y ajustes de adaptadores).
- `aplicar-todo.ps1` intenta crear un punto de restauración; puede fallar si la protección del sistema está desactivada.
- La reversión depende de la línea base guardada en `backup\baseline\`.
