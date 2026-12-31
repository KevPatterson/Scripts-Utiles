# descargar-musica

Script de PowerShell para descargar audio (no video) desde YouTube a partir de una lista fija definida dentro del propio script. Está orientado a completar una biblioteca local de canciones de forma repetible.

## Archivos de la carpeta

- `descargar-musica.ps1`: script principal.
- `AGENTS.md`: instrucciones de trabajo para agentes dentro de esta carpeta.

Archivos que se generan al ejecutar (no van en el control de versiones):

- `Musica/`: carpeta de salida de los audios descargados.
- `Musica/_lista-descargada.txt`: listado de nombres descargados generado al final.
- `yt-dlp-archive.txt`: archivo de archivo de `yt-dlp` con IDs de YouTube ya descargados.
- `descargar.log`: registro de la ejecución.

## Requisitos

- Windows con PowerShell 5.1.
- `yt-dlp` (obligatorio). El script intenta localizarlo en este orden:
  1. `yt-dlp` en `PATH`.
  2. `yt-dlp.exe` en la carpeta del script.
  3. `yt-dlp.exe` en rutas comunes de Python (`%APPDATA%\Python\Python*\Scripts`, `Python\Python*\Scripts`, `C:\Python*\Scripts`).
  4. `python -m yt_dlp` (o `py -m yt_dlp`) si Python está instalado.
- `misterdownloadmanager-cli.exe` (MDM, opcional). Búsqueda:
  1. `misterdownloadmanager-cli.exe` / `mdm` en `PATH`.
  2. Rutas comunes (`Program Files`, `LOCALAPPDATA\Programs`, etc.).
  3. Carpeta del script y carpeta padre.
- `ffmpeg` no es necesario. El script descarga el mejor audio disponible (`-f ba`), por lo que la salida puede quedar en `.webm`, `.m4a` u otro contenedor de audio según la fuente.

## Cómo ejecutar

Desde la carpeta del script:

```powershell
powershell -ExecutionPolicy Bypass -File .\descargar-musica.ps1
```

Modos de salida:

```powershell
# Detalle de comandos y salida de herramientas externas
powershell -ExecutionPolicy Bypass -File .\descargar-musica.ps1 -Verbose

# Solo avisos y errores
powershell -ExecutionPolicy Bypass -File .\descargar-musica.ps1 -Quiet
```

Comprobación de sintaxis (no ejecuta la descarga):

```powershell
powershell -Command "$e=$null;$t=$null;[void][System.Management.Automation.Language.Parser]::ParseFile('.\descargar-musica.ps1',[ref]$t,[ref]$e); $e.Count"
```

## Configuración de la lista de descargas

La lista está en la variable `$entradas` dentro de `descargar-musica.ps1`. Cada entrada es un objeto con:

- `Nombre`: nombre base del archivo de salida.
- `Query`: búsqueda que se envía a `ytsearchN:`.
- `Count`: cantidad de resultados a descargar.
  - Para un artista/lista: un número mayor (por ejemplo `20`).
  - Para una canción puntual: `1`.

Ejemplo conceptual:

```powershell
@{ Nombre = '3 Doors Down';      Query = '3 Doors Down songs';             Count = 20 }
@{ Nombre = 'Here Without You';  Query = '3 Doors Down Here Without You';  Count = 1  }
```

## Comportamiento interno

- Crea la carpeta `Musica/` si no existe.
- Normaliza títulos para comparar (minúsculas, sin acentos, sin signos) y evitar duplicados por nombre.
- Mantiene `yt-dlp-archive.txt` para que `yt-dlp` no repita IDs ya descargados.
- Antes de descargar, revisa si ya existe un archivo que coincida con la entrada en `Musica/` (incluye coincidencias por nombre normalizado).
- Por cada entrada usa `yt-dlp` con:
  - búsqueda `ytsearchN:`
  - formato `ba` (mejor audio)
  - plantilla de salida `Musica/<Nombre> - <NN>.%(ext)s`
  - `--no-overwrites` y `--continue`
- Si MDM está disponible, lo configura como descargador externo (`--downloader external:MDM --downloader-args "external:MDM:-d ..."`) y, cuando aplica, usa conexión por archivo (`-s 1`).
- Si MDM falla (instalación dañada, error de descarga, etc.), el script lo marca como no disponible para el resto de la ejecución y reintenta la misma entrada con descarga directa de `yt-dlp`.

## Reejecución segura

Relanzar el script es seguro para completar faltantes: los IDs ya descargados quedan en `yt-dlp-archive.txt` y los nombres existentes en `Musica/` se detectan antes de volver a bajar.

## Solución de problemas

- **`No se encontró yt-dlp`**: instale `yt-dlp` y asegúrese de que esté en `PATH`, o instale Python y el paquete `yt-dlp`.
- **Descargas lentas o fallidas con MDM**: el script reintenta en modo directo; también puede eliminar `misterdownloadmanager-cli.exe` del entorno o no tenerlo instalado.
- **Archivos en `.webm`/`.m4a`**: es esperado porque no se fuerza conversión con `ffmpeg`.
- **Una entrada no descarga nada**: revise `descargar.log` y la `Query` correspondiente en `$entradas`.
