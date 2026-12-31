<#
.SYNOPSIS
    Elimina un texto (por defecto "[Audio Latino]") del nombre de archivos en un directorio.

.DESCRIPTION
    Busca archivos cuyo nombre contenga el texto indicado en -Texto y lo elimina del nombre.
    Por defecto quita "[Audio Latino]", pero puedes pasar cualquier otra cadena, por ejemplo:
        -Texto "[Audio Castellano]"
        -Texto "1080p"
        -Texto "(x265)"
    Usa -LiteralPath y escapa automáticamente los caracteres especiales de regex,
    por lo que los corchetes y paréntesis se tratan como texto literal.

.PARAMETER Directorio
    Directorio donde buscar. Por defecto, el directorio actual.

.PARAMETER Texto
    Cadena a eliminar del nombre de los archivos. Por defecto: "[Audio Latino]".
    Se trata como texto literal (se escapan caracteres especiales de regex).

.PARAMETER Recurse
    Si se indica, busca también en subcarpetas.

.PARAMETER WhatIf
    Muestra qué se renombraría sin realizar cambios.

.USAGE
    .\quitar_texto_nombre.ps1
    .\quitar_texto_nombre.ps1 -Texto "[Audio Castellano]"
    .\quitar_texto_nombre.ps1 -Directorio "C:\Ruta\A\Carpeta" -Texto "1080p"
    .\quitar_texto_nombre.ps1 -Recurse -WhatIf
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$Directorio = (Get-Location).Path,

    [string]$Texto = '[Audio Latino]',

    [switch]$Recurse,

    [switch]$Help
)

function Mostrar-Ayuda {
    $ayuda = @"
QUIRAR_TEXTO_NOMBRE.PS1 - Elimina texto de nombres de archivos

SINTAXIS:
    .\quitar_texto_nombre.ps1 [[-Directorio] [string]] [[-Texto] [string]] [-Recurse] [-WhatIf] [-Help]

DESCRIPCION:
    Busca archivos cuyo nombre contenga el texto especificado en -Texto y lo elimina del nombre.
    Por defecto elimina '[Audio Latino]', pero puede especificarse cualquier otra cadena.
    Los caracteres especiales de regex se escapan automaticamente (corchetes, parentesis, etc.).

PARAMETROS:
    -Directorio [string]
        Directorio donde buscar archivos. Por defecto: directorio actual.
        Ejemplo: -Directorio "C:\Series\Temporada 1"

    -Texto [string]
        Texto a eliminar del nombre de los archivos. Por defecto: '[Audio Latino]'
        Se trata como texto literal (se escapan caracteres especiales de regex).
        Ejemplos: -Texto "[Audio Castellano]"  -Texto "1080p"  -Texto "(x265)"

    -Recurse
        Busca tambien en subcarpetas recursivamente.

    -WhatIf
        Muestra que archivos se renombrarian sin realizar cambios reales.

    -Help
        Muestra esta ayuda y sale.

EJEMPLOS:
    # Elimina '[Audio Latino]' por defecto en el directorio actual
    .\quitar_texto_nombre.ps1

    # Elimina '[Audio Castellano]' en el directorio actual
    .\quitar_texto_nombre.ps1 -Texto "[Audio Castellano]"

    # Elimina '1080p' en un directorio especifico
    .\quitar_texto_nombre.ps1 -Directorio "C:\Series" -Texto "1080p"

    # Busca en subcarpetas y muestra que pasaria sin cambios (-WhatIf)
    .\quitar_texto_nombre.ps1 -Recurse -WhatIf

    # Combina opciones: directorio, texto personalizado, recursivo, simulacion
    .\quitar_texto_nombre.ps1 -Directorio "D:\Peliculas" -Texto "[WEBDL]" -Recurse -WhatIf

    # Muestra esta ayuda
    .\quitar_texto_nombre.ps1 -Help

NOTAS:
    - El script usa -LiteralPath internamente, por lo que rutas con caracteres especiales funcionan correctamente.
    - Si el nuevo nombre ya existe, el archivo se omite y se reporta como error.
    - Requiere permisos de escritura en el directorio y archivos.

AYUDA NATIVA DE POWERSHELL:
    Get-Help .\quitar_texto_nombre.ps1 -Full
    .\quitar_texto_nombre.ps1 -?
"@
    Write-Host $ayuda -ForegroundColor Cyan
    exit 0
}

# Si se pasa -Help, mostrar ayuda y salir
if ($Help) {
    Mostrar-Ayuda
}

# Validar que el texto no esté vacío
if ([string]::IsNullOrWhiteSpace($Texto)) {
    Write-Host "ERROR: El parámetro -Texto no puede estar vacío." -ForegroundColor Red
    exit 1
}

# Validar directorio
try {
    $directorioInfo = Get-Item -Path $Directorio -ErrorAction Stop
}
catch [System.Management.Automation.ItemNotFoundException] {
    Write-Host "ERROR: El directorio no existe: '$Directorio'" -ForegroundColor Red
    exit 1
}
catch [System.UnauthorizedAccessException] {
    Write-Host "ERROR: Sin permisos para acceder al directorio: '$Directorio'" -ForegroundColor Red
    exit 1
}
catch {
    Write-Host "ERROR: No se puede acceder al directorio '$Directorio': $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

if (-not $directorioInfo.PSIsContainer) {
    Write-Host "ERROR: La ruta no es un directorio: '$Directorio'" -ForegroundColor Red
    exit 1
}

# Escapar el texto para usarlo como patrón literal en regex
$textoEscapado = [regex]::Escape($Texto)

# Buscar archivos
try {
    if ($Recurse) {
        $archivos = Get-ChildItem -LiteralPath $Directorio -Recurse -File -ErrorAction Stop |
            Where-Object { $_.Name -match $textoEscapado }
    }
    else {
        $archivos = Get-ChildItem -LiteralPath $Directorio -File -ErrorAction Stop |
            Where-Object { $_.Name -match $textoEscapado }
    }
}
catch [System.UnauthorizedAccessException] {
    Write-Host "ERROR: Sin permisos para leer el directorio: '$Directorio'" -ForegroundColor Red
    exit 1
}
catch {
    Write-Host "ERROR: No se pueden listar los archivos: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

if (-not $archivos -or $archivos.Count -eq 0) {
    Write-Host "No se encontraron archivos que contengan el texto '$Texto'." -ForegroundColor Yellow
    exit 0
}

Write-Host "Se encontraron $($archivos.Count) archivo(s) para renombrar (texto a quitar: '$Texto'):" -ForegroundColor Cyan

$renombrados = 0
$errores = 0

foreach ($archivo in $archivos) {
    $nombreOriginal = $archivo.Name
    $nuevoNombre = $nombreOriginal -replace $textoEscapado, ''

    # Eliminar espacios dobles que puedan quedar
    $nuevoNombre = $nuevoNombre -replace '\s{2,}', ' '
    # Eliminar espacios al inicio/fin
    $nuevoNombre = $nuevoNombre.Trim()

    if ($nombreOriginal -eq $nuevoNombre) {
        Write-Host "  (sin cambios) $nombreOriginal" -ForegroundColor Gray
        continue
    }

    $rutaNueva = Join-Path $archivo.DirectoryName $nuevoNombre

    if (Test-Path -LiteralPath $rutaNueva) {
        Write-Host "  ERROR: Ya existe '$nuevoNombre' - se omite: $nombreOriginal" -ForegroundColor Red
        $errores++
        continue
    }

    try {
        if ($PSCmdlet.ShouldProcess($nombreOriginal, "Renombrar a '$nuevoNombre'")) {
            Rename-Item -LiteralPath $archivo.FullName -NewName $nuevoNombre -ErrorAction Stop
            Write-Host "  OK: '$nombreOriginal' -> '$nuevoNombre'" -ForegroundColor Green
            $renombrados++
        }
    }
    catch {
        Write-Host "  ERROR al renombrar '$nombreOriginal': $($_.Exception.Message)" -ForegroundColor Red
        $errores++
    }
}

Write-Host "`nResumen:" -ForegroundColor Cyan
Write-Host "  Renombrados correctamente: $renombrados" -ForegroundColor Green
if ($errores -gt 0) {
    Write-Host "  Errores: $errores" -ForegroundColor Red
}
else {
    Write-Host "  Completado sin errores." -ForegroundColor Green
}