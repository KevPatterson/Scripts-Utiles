# AGENTS.md

## Alcance
- Repositorio de un solo script: `descargar-musica.ps1` (PowerShell 5.1). Descarga audio (no video) desde YouTube para una lista fija; no hay build, tests ni lint configurados.

## Comandos
- Ejecutar desde la raíz del repo: `powershell -ExecutionPolicy Bypass -File .\descargar-musica.ps1`
- Opciones: `-Verbose` (detalle de comandos/salida) y `-Quiet` (solo avisos/errores).
- Comprobación de sintaxis (sin ejecutar): `powershell -Command "$e=$null;$t=$null;[void][System.Management.Automation.Language.Parser]::ParseFile('.\descargar-musica.ps1',[ref]$t,[ref]$e); $e.Count"`

## Dependencias y comportamiento
- Requiere `yt-dlp` (se resuelve por PATH, rutas comunes de Python Scripts o `python -m yt_dlp`) y preferentemente `misterdownloadmanager-cli.exe` (MDM). No instalar dependencias sin confirmación.
- `ffmpeg` no es necesario: la descarga usa mejor audio (`-f ba`); los archivos pueden quedar como `.webm`/`.m4a`.
- Si MDM falla, el script reintenta y luego cae a descarga directa con `yt-dlp`.
- La lista a descargar está en `$entradas` dentro de `descargar-musica.ps1` (objetos `Nombre`, `Query`, `Count`); una canción puntual usa `Count = 1`.

## Estado y reejecución
- Salida: `Musica/` (no borrar). Estado: `yt-dlp-archive.txt` (IDs de YouTube descargados) y `descargar.log`. Al finalizar genera `Musica/_lista-descargada.txt`.
- La deduplicación es por ID en el archive y por coincidencia normalizada de título contra archivos existentes en `Musica/`; relanzar el script es seguro para completar faltantes.
- `Musica/` y los logs contienen artefactos de ejecución local; no los sobrescribas ni los "limpies" salvo petición explícita.

## Instrucciones globales
- Seguir también `C:\Users\Patterson\.config\opencode\AGENTS.md` (idioma español, reglas ISO, confirmación ante cambios destructivos, sin documentación innecesaria).
