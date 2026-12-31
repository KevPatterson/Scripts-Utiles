# descargar-musica

Script de PowerShell para descargar audio (no video) desde YouTube a partir de una lista fija definida dentro del propio script.

## Archivos

- `descargar-musica.ps1`: script principal.
- `AGENTS.md`: instrucciones de trabajo para agentes en esta carpeta.

## Requisitos

- Windows con PowerShell 5.1.
- `yt-dlp` (obligatorio). El script lo busca en `PATH`, en rutas comunes de Python (`Scripts`) o como `python -m yt_dlp`.
- `misterdownloadmanager-cli.exe` (MDM, opcional). Si está disponible se usa como descargador externo; si falla, el script reintenta y luego cae a descarga directa con `yt-dlp`.
- `ffmpeg` no es necesario: se descarga el mejor audio disponible (`-f ba`) y el archivo puede quedar como `.webm` o `.m4a`.

## Uso

Desde la carpeta del script:

```powershell
powershell -ExecutionPolicy Bypass -File .\descargar-musica.ps1
```

Opciones:

```powershell
# Muestra detalle de comandos y salida
powershell -ExecutionPolicy Bypass -File .\descargar-musica.ps1 -Verbose

# Muestra solo avisos y errores
powershell -ExecutionPolicy Bypass -File .\descargar-musica.ps1 -Quiet
```

Comprobación de sintaxis (sin ejecutar):

```powershell
powershell -Command "$e=$null;$t=$null;[void][System.Management.Automation.Language.Parser]::ParseFile('.\descargar-musica.ps1',[ref]$t,[ref]$e); $e.Count"
```

## Configuración de la lista

La lista a descargar está en la variable `$entradas` dentro de `descargar-musica.ps1`. Cada entrada define:

- `Nombre`: nombre base del archivo de salida.
- `Query`: búsqueda en YouTube.
- `Count`: cantidad de resultados a descargar (usar `1` para una canción puntual).

## Salida y estado

- `Musica/`: carpeta de salida (se crea si no existe).
- `yt-dlp-archive.txt`: registro de IDs de YouTube ya descargados (evita repetir descargas).
- `descargar.log`: registro de ejecución.
- `Musica/_lista-descargada.txt`: listado generado al finalizar.

La deduplicación también compara el título normalizado contra archivos ya existentes en `Musica/`. Relanzar el script es seguro para completar faltantes.
