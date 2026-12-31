#Requires -Version 5.1
<#
.SYNOPSIS
    Descargador masivo de musica para la coleccion del papa.
.DESCRIPTION
    Busca canciones en YouTube con yt-dlp y las descarga con Mister Download Manager (MDM).
    Si MDM falla, intenta la descarga directa con yt-dlp.
    Evita redescargas usando un archivo de archivo (IDs) y deteccion por titulo.
#>
param(
    [switch]$Verbose,
    [switch]$Quiet
)

$ErrorActionPreference = "Continue"
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
try { $OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

# ============== CONFIGURACION ==============
$CantidadPorDefecto  = 5
$MaxReintentos       = 2
$DelayReintento      = 2
$MdmCliCustomPath    = ""
$TimeoutBusqueda     = 120
$TimeoutDescarga     = 900
$TimeoutInstalacion  = 900

$scriptDir     = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$CarpetaSalida = Join-Path $scriptDir "Musica"
$ArchiveFile   = Join-Path $scriptDir "yt-dlp-archive.txt"
$LogFile       = Join-Path $scriptDir "descargar.log"
$ManifestFile  = Join-Path $scriptDir "Musica\_lista-descargada.txt"

# Lista solicitada. Cada entrada: Nombre (carpeta/etiqueta), Query (busqueda), Count (cantidad).
$entradas = @(
    @{ Nombre = "Willy Chirino";       Query = "Willy Chirino exitos";              Count = $CantidadPorDefecto }
    @{ Nombre = "Boney M.";            Query = "Boney M greatest hits";             Count = $CantidadPorDefecto }
    @{ Nombre = "Queen";               Query = "Queen greatest hits";               Count = $CantidadPorDefecto }
    @{ Nombre = "Charly y Johayron";   Query = "Charly y Johayron";                 Count = $CantidadPorDefecto }
    @{ Nombre = "Bebeshito";           Query = "Bebeshito reparto";                 Count = $CantidadPorDefecto }
    @{ Nombre = "El Taiger";           Query = "El Taiger canciones";               Count = $CantidadPorDefecto }
    @{ Nombre = "Braulio";             Query = "Braulio canciones romanticas";      Count = $CantidadPorDefecto }
    @{ Nombre = "Los Van Van";         Query = "Los Van Van exitos";                Count = $CantidadPorDefecto }
    @{ Nombre = "Adalberto Alvarez";   Query = "Adalberto Alvarez y su Son exitos"; Count = $CantidadPorDefecto }
    @{ Nombre = "Isaac Delgado";       Query = "Isaac Delgado salsa exitos";        Count = $CantidadPorDefecto }
    @{ Nombre = "Vico C";              Query = "Vico C exitos";                     Count = $CantidadPorDefecto }
    @{ Nombre = "Donna Summer";        Query = "Donna Summer greatest hits";        Count = $CantidadPorDefecto }
    @{ Nombre = "Irakere";             Query = "Irakere canciones";                 Count = $CantidadPorDefecto }
    @{ Nombre = "Remix Variado";       Query = "mix variado salsa merengue clasicos"; Count = $CantidadPorDefecto }
    @{ Nombre = "Gilberto Santa Rosa"; Query = "Gilberto Santa Rosa salsa exitos";  Count = $CantidadPorDefecto }
    @{ Nombre = "Ruben Blades";        Query = "Ruben Blades exitos";               Count = $CantidadPorDefecto }
    @{ Nombre = "Oscar D'Leon";        Query = "Oscar D Leon salsa exitos";         Count = $CantidadPorDefecto }
    @{ Nombre = "Mana";                Query = "Mana exitos";                       Count = $CantidadPorDefecto }
    @{ Nombre = "Ozuna";               Query = "Ozuna exitos";                      Count = $CantidadPorDefecto }
    @{ Nombre = "Anuel AA";            Query = "Anuel AA exitos";                   Count = $CantidadPorDefecto }
    @{ Nombre = "Ricardo Arjona";      Query = "Ricardo Arjona exitos";             Count = $CantidadPorDefecto }
    @{ Nombre = "Hotel California";    Query = "Eagles Hotel California";           Count = 1 }
)
# ===========================================

$ScriptStart = Get-Date

# ============== HELPERS DE VISUAL ==============
function Write-Log {
    param(
        [Parameter(Mandatory, Position=0)] [string]$Message,
        [Parameter(Position=1)] [ValidateSet("DEBUG","INFO","WARN","ERROR","SKIP","OK")] [string]$Level = "INFO"
    )
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts] [$Level] $Message"
    try { Add-Content -Path $LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue } catch {}

    if ($Quiet -and $Level -notin @("ERROR","WARN")) { return }
    if ($Level -eq "DEBUG" -and -not $Verbose) { return }

    switch ($Level) {
        "ERROR" { Write-Host $line -ForegroundColor Red }
        "WARN"  { Write-Host $line -ForegroundColor Yellow }
        "SKIP"  { Write-Host $line -ForegroundColor DarkGray }
        "OK"    { Write-Host $line -ForegroundColor Green }
        "DEBUG" { Write-Host $line -ForegroundColor DarkGray }
        default { Write-Host $line }
    }
}

function Format-Duration {
    param([TimeSpan]$Span)
    if ($Span.TotalSeconds -lt 60) { return "{0:n1}s" -f $Span.TotalSeconds }
    if ($Span.TotalMinutes -lt 60) { return "{0}m {1}s" -f [int]$Span.TotalMinutes, $Span.Seconds }
    return "{0}h {1}m" -f [int]$Span.TotalHours, $Span.Minutes
}

function Write-Banner {
    param([string]$Title, [hashtable[]]$Lines = @())
    $bar = "=" * 60
    Write-Host ""
    Write-Host $bar -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host $bar -ForegroundColor Cyan
    foreach ($l in $Lines) {
        $label = $l.Keys | Select-Object -First 1
        $value = $l[$label]
        Write-Host ("  {0,-22}: " -f $label) -NoNewline -ForegroundColor DarkCyan
        Write-Host $value
    }
    Write-Host $bar -ForegroundColor Cyan
}

function Write-Section {
    param([string]$Text)
    if ($Quiet) { return }
    Write-Host ""
    Write-Host ("--- {0} ---" -f $Text) -ForegroundColor Cyan
}

function Show-Countdown {
    param([int]$Seconds, [string]$Message = "Reintentando")
    if ($Quiet) { Start-Sleep -Seconds $Seconds; return }
    $width = 60
    for ($s = $Seconds; $s -gt 0; $s--) {
        $line = "  $Message en ${s}s...".PadRight($width)
        Write-Host -NoNewline "`r$line" -ForegroundColor Yellow
        Start-Sleep -Seconds 1
    }
    Write-Host -NoNewline ("`r" + (" " * $width) + "`r")
}

# ============== EJECUCION CON SPINNER ==============
function Invoke-NativeWithSpinner {
    param(
        [Parameter(Mandatory)] [string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$Activity = "Ejecutando",
        [int]$TimeoutSeconds = 300
    )

    Write-Log "CMD: $FilePath $($Arguments -join ' ')" "DEBUG"

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $FilePath
    $psi.Arguments = ($Arguments | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"','\"') + '"' } else { $_ }
    }) -join ' '
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.UseShellExecute        = $false
    $psi.CreateNoWindow         = $true

    $start = Get-Date
    try {
        $proc = [System.Diagnostics.Process]::Start($psi)
    } catch {
        return [pscustomobject]@{
            ExitCode = -1
            Output   = @()
            Error    = @($_.Exception.Message)
            Duration = (Get-Date) - $start
        }
    }

    $stdoutTask = $proc.StandardOutput.ReadToEndAsync()
    $stderrTask = $proc.StandardError.ReadToEndAsync()

    $spinner = @('|','/','-','\')
    $idx = 0
    $showSpinner = -not $Quiet
    $width = 60

    $oldCursor = $true
    try { $oldCursor = [Console]::CursorVisible; [Console]::CursorVisible = $false } catch {}

    $killed = $false
    while (-not $proc.WaitForExit(120)) {
        $elapsed = [int]((Get-Date) - $start).TotalSeconds
        if ($elapsed -gt $TimeoutSeconds) {
            try { $proc.Kill() } catch {}
            $killed = $true
            break
        }
        if ($showSpinner) {
            $line = ("  {0} {1} [{2}s]" -f $Activity, $spinner[$idx % 4], $elapsed).PadRight($width)
            Write-Host -NoNewline "`r$line" -ForegroundColor DarkGray
            $idx++
        }
    }
    try { $proc.WaitForExit() } catch {}
    try { [Console]::CursorVisible = $oldCursor } catch {}

    $duration = (Get-Date) - $start

    if ($showSpinner) {
        Write-Host -NoNewline ("`r" + (" " * $width) + "`r")
    }

    if ($killed) {
        $result = [pscustomobject]@{
            ExitCode = -2
            Output   = @()
            Error    = @("Timeout tras ${TimeoutSeconds}s")
            Duration = $duration
        }
        if ($showSpinner) {
            Write-Host ("  {0} ... TIMEOUT ({1})" -f $Activity, (Format-Duration $duration)) -ForegroundColor Red
        }
        return $result
    }

    $outText = ""
    $errText = ""
    try { $outText = $stdoutTask.Result } catch {}
    try { $errText = $stderrTask.Result } catch {}

    $outputLines = if ($outText) { @($outText -split "`r?`n" | Where-Object { $_ }) } else { @() }
    $errorLines  = if ($errText) { @($errText -split "`r?`n" | Where-Object { $_ }) } else { @() }

    if ($showSpinner) {
        if ($proc.ExitCode -eq 0) {
            Write-Host ("  {0} ... " -f $Activity) -NoNewline
            Write-Host "OK" -ForegroundColor Green -NoNewline
            Write-Host (" ({0})" -f (Format-Duration $duration)) -ForegroundColor DarkGray
        } else {
            Write-Host ("  {0} ... " -f $Activity) -NoNewline
            Write-Host "FALLO" -ForegroundColor Red -NoNewline
            Write-Host (" (exit $($proc.ExitCode), {0})" -f (Format-Duration $duration)) -ForegroundColor DarkGray
        }
    }

    if ($Verbose) {
        foreach ($l in $outputLines) { Write-Host "      | $l" -ForegroundColor DarkGray }
        foreach ($l in $errorLines)  { Write-Host "      ! $l" -ForegroundColor DarkYellow }
    }

    return [pscustomobject]@{
        ExitCode = $proc.ExitCode
        Output   = $outputLines
        Error    = $errorLines
        Duration = $duration
    }
}

function Invoke-WithRetry {
    param(
        [Parameter(Mandatory)] [string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$Activity = "Ejecutando",
        [int]$MaxRetries = 2,
        [int]$DelaySeconds = 2,
        [int]$TimeoutSeconds = 300
    )
    $last = $null
    for ($attempt = 1; $attempt -le $MaxRetries; $attempt++) {
        $label = if ($MaxRetries -gt 1) { "$Activity (intento $attempt/$MaxRetries)" } else { $Activity }
        $last = Invoke-NativeWithSpinner -FilePath $FilePath -Arguments $Arguments `
                    -Activity $label -TimeoutSeconds $TimeoutSeconds
        if ($last.ExitCode -eq 0) { return $last }
        if ($attempt -lt $MaxRetries) {
            Write-Log "Fallo intento $attempt para '$Activity' (exit $($last.ExitCode)). Reintentando..." "WARN"
            Show-Countdown -Seconds $DelaySeconds -Message "Reintentando"
        }
    }
    return $last
}

# ============== RESOLUCION DE YT-DLP ==============
$script:YtDlpCmd = $null  # @{ FilePath=...; PrefixArgs=@(...) }

function Resolve-YtDlp {
    # 1) yt-dlp en PATH
    $cmd = Get-Command yt-dlp -ErrorAction SilentlyContinue
    if ($cmd) {
        return @{ FilePath = $cmd.Source; PrefixArgs = @(); Display = $cmd.Source }
    }
    # 2) yt-dlp.exe en ubicaciones comunes de Python
    $candidates = @(
        "$env:APPDATA\Python\Python315\Scripts\yt-dlp.exe",
        "$env:APPDATA\Python\Python314\Scripts\yt-dlp.exe",
        "$env:APPDATA\Python\Python313\Scripts\yt-dlp.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python315\Scripts\yt-dlp.exe",
        "$env:LOCALAPPDATA\Programs\Python\Python314\Scripts\yt-dlp.exe",
        "C:\Python315\Scripts\yt-dlp.exe",
        "C:\Python314\Scripts\yt-dlp.exe"
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) {
            return @{ FilePath = $c; PrefixArgs = @(); Display = $c }
        }
    }
    # 3) python -m yt_dlp
    if (Get-Command python -ErrorAction SilentlyContinue) {
        try {
            $v = & python -m yt_dlp --version 2>$null
            if ($LASTEXITCODE -eq 0 -and $v) {
                return @{ FilePath = "python"; PrefixArgs = @("-m","yt_dlp"); Display = "python -m yt_dlp ($($v.Trim()))" }
            }
        } catch {}
    }
    return $null
}

function Invoke-YtDlp {
    param(
        [string[]]$Arguments = @(),
        [string]$Activity = "yt-dlp",
        [int]$TimeoutSeconds = 300
    )
    $allArgs = @($script:YtDlpCmd.PrefixArgs) + $Arguments
    return Invoke-NativeWithSpinner -FilePath $script:YtDlpCmd.FilePath -Arguments $allArgs `
                -Activity $Activity -TimeoutSeconds $TimeoutSeconds
}

function Invoke-YtDlpRetry {
    param(
        [string[]]$Arguments = @(),
        [string]$Activity = "yt-dlp",
        [int]$MaxRetries = 2,
        [int]$DelaySeconds = 2,
        [int]$TimeoutSeconds = 300
    )
    $allArgs = @($script:YtDlpCmd.PrefixArgs) + $Arguments
    return Invoke-WithRetry -FilePath $script:YtDlpCmd.FilePath -Arguments $allArgs `
                -Activity $Activity -MaxRetries $MaxRetries -DelaySeconds $DelaySeconds `
                -TimeoutSeconds $TimeoutSeconds
}

# ============== ARCHIVE DE VIDEO IDS ==============
function Get-VideoIdFromUrl {
    param([string]$Url)
    if ($Url -match '[?&]v=([A-Za-z0-9_-]{11})') { return $Matches[1] }
    if ($Url -match 'youtu\.be/([A-Za-z0-9_-]{11})') { return $Matches[1] }
    return $null
}

function Load-Archive {
    $set = @{}
    if (Test-Path $ArchiveFile) {
        Get-Content $ArchiveFile -ErrorAction SilentlyContinue | ForEach-Object {
            $line = $_.Trim()
            if ($line -match '^[A-Za-z0-9_-]{11}$') { $set[$line] = $true }
        }
    }
    return $set
}

function Save-ToArchive {
    param([string]$VideoId)
    if ($VideoId -and $VideoId -match '^[A-Za-z0-9_-]{11}$') {
        try { Add-Content -Path $ArchiveFile -Value $VideoId -Encoding UTF8 -ErrorAction SilentlyContinue } catch {}
    }
}

# ============== NORMALIZACION Y DETECCION POR TITULO ==============
function Convert-ToNormalizedText {
    param([string]$Text)
    if (-not $Text) { return "" }
    $s = $Text.ToLowerInvariant()
    $s = $s -replace '[áàäâ]','a' -replace '[éèëê]','e' -replace '[íìïî]','i' `
            -replace '[óòöô]','o' -replace '[úùüû]','u' -replace 'ñ','n'
    $s = $s -replace '[^\w\s]',' '
    $s = $s -replace '\s+',' '
    return $s.Trim()
}

function Get-ExistingFilesIndex {
    if (-not (Test-Path $CarpetaSalida)) { return @() }
    $files = Get-ChildItem -Path $CarpetaSalida -File -ErrorAction SilentlyContinue |
             Where-Object { $_.Length -gt 0 }
    $result = @()
    foreach ($f in $files) {
        $result += (Convert-ToNormalizedText $f.BaseName)
    }
    return $result
}

function Test-SongExistsByTitle {
    param([string]$Title, [string[]]$ExistingFilesIndex)
    $norm = Convert-ToNormalizedText $Title
    if ($norm.Length -lt 3) { return $false }
    foreach ($f in $ExistingFilesIndex) {
        if ($f.Length -lt 3) { continue }
        if ($f -eq $norm) { return $true }
        if ($f.Length -ge 10 -and $f -like "*$norm*") { return $true }
        if ($norm.Length -ge 10 -and $norm -like "*$f*") { return $true }
    }
    return $false
}

# ============== DEPENDENCIAS ==============
function Refresh-Path {
    try {
        $m = [Environment]::GetEnvironmentVariable("Path","Machine")
        $u = [Environment]::GetEnvironmentVariable("Path","User")
        $env:Path = (@($m, $u) | Where-Object { $_ }) -join ";"
    } catch {}
}

function Find-MdmCli {
    if ($MdmCliCustomPath -and (Test-Path $MdmCliCustomPath)) { return $MdmCliCustomPath }
    $cmd = Get-Command "misterdownloadmanager-cli.exe" -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
    $candidates = @(
        "$env:ProgramFiles\Mister Download Manager\misterdownloadmanager-cli.exe",
        "${env:ProgramFiles(x86)}\Mister Download Manager\misterdownloadmanager-cli.exe",
        "$env:LOCALAPPDATA\Programs\Mister Download Manager\misterdownloadmanager-cli.exe",
        "$env:LOCALAPPDATA\Mister Download Manager\misterdownloadmanager-cli.exe",
        "$env:ProgramData\Mister Download Manager\misterdownloadmanager-cli.exe"
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) { return $c }
    }
    return $null
}

function Install-YtDlp {
    Write-Log "yt-dlp no encontrado. Intentando instalacion automatica..." "WARN"
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        $null = Invoke-NativeWithSpinner -FilePath "winget" -Activity "Instalando yt-dlp via winget" `
                -Arguments @("install","--id","yt-dlp.yt-dlp","-e",
                             "--accept-source-agreements","--accept-package-agreements","--silent") `
                -TimeoutSeconds $TimeoutInstalacion
        Refresh-Path
        $r = Resolve-YtDlp
        if ($r) { Write-Log "yt-dlp instalado via winget" "OK"; return $r }
    }
    if (Get-Command pip -ErrorAction SilentlyContinue) {
        $null = Invoke-NativeWithSpinner -FilePath "pip" -Activity "Instalando yt-dlp via pip" `
                -Arguments @("install","--quiet","--upgrade","yt-dlp") `
                -TimeoutSeconds $TimeoutInstalacion
        Refresh-Path
        $r = Resolve-YtDlp
        if ($r) { Write-Log "yt-dlp instalado via pip" "OK"; return $r }
    }
    if (Get-Command python -ErrorAction SilentlyContinue) {
        $null = Invoke-NativeWithSpinner -FilePath "python" -Activity "Instalando yt-dlp via python -m pip" `
                -Arguments @("-m","pip","install","--quiet","--upgrade","yt-dlp") `
                -TimeoutSeconds $TimeoutInstalacion
        Refresh-Path
        $r = Resolve-YtDlp
        if ($r) { Write-Log "yt-dlp instalado via python -m pip" "OK"; return $r }
    }
    return $null
}

# ============== DESCARGA (MDM + FALLBACK YT-DLP) ==============
function Invoke-Download {
    param(
        [string]$Url,
        [string]$Title,
        [string]$MdmCliPath,
        [int]$AttemptNumber,
        [int]$TotalForEntry
    )

    $label = "Descargando $AttemptNumber/$TotalForEntry"

    # Intento 1: MDM (preferido por el usuario)
    if ($MdmCliPath) {
        $dr = Invoke-WithRetry -FilePath $MdmCliPath `
                -Arguments @("video-get",$Url,"-f","ba","-o",$CarpetaSalida) `
                -Activity $label `
                -MaxRetries $MaxReintentos -DelaySeconds $DelayReintento `
                -TimeoutSeconds $TimeoutDescarga
        if ($dr.ExitCode -eq 0) { return $dr }
        Write-Log "MDM fallo para '$Title' (exit $($dr.ExitCode)). Intentando descarga directa con yt-dlp..." "WARN"
    }

    # Intento 2 (respaldo): yt-dlp directo a la carpeta destino
    $outTpl = Join-Path $CarpetaSalida "%(title)s [%(id)s].%(ext)s"
    $dr2 = Invoke-YtDlpRetry -Arguments @(
        "-f","ba",
        "--no-playlist",
        "--no-overwrites",
        "--restrict-filenames",
        "-o",$outTpl,
        $Url
    ) -Activity "$label (yt-dlp directo)" -MaxRetries 1 -DelaySeconds 2 -TimeoutSeconds $TimeoutDescarga

    return $dr2
}

# ============== BUSQUEDA ==============
function Search-YouTube {
    param(
        [string]$Query,
        [int]$DesiredCount
    )
    $searchCount = [Math]::Max($DesiredCount * 3, 15)
    $r = Invoke-YtDlp -Arguments @(
        "ytsearch${searchCount}:$Query",
        "--flat-playlist",
        "--print","%(id)s|%(title)s",
        "--no-warnings"
    ) -Activity "Buscando en YouTube" -TimeoutSeconds $TimeoutBusqueda

    $items = @()
    if ($r.ExitCode -eq 0) {
        foreach ($line in $r.Output) {
            if ($line -match '^([A-Za-z0-9_-]{11})\|(.+)$') {
                $items += [pscustomobject]@{
                    Id    = $Matches[1]
                    Title = $Matches[2].Trim()
                }
            }
        }
    }
    return ,@($items | Sort-Object Id -Unique)
}

# ============== BANNER INICIAL ==============
Write-Banner -Title "Descargador de Musica v4.2" -Lines @(
    @{ "Script dir"     = $scriptDir },
    @{ "Carpeta salida" = $CarpetaSalida },
    @{ "Archive"        = $ArchiveFile },
    @{ "Entradas"       = "$($entradas.Count) en la lista" },
    @{ "Por artista"    = "$CantidadPorDefecto canciones (salvo canciones puntuales)" },
    @{ "Reintentos"     = "$MaxReintentos" },
    @{ "Timeout desc."  = "${TimeoutDescarga}s" },
    @{ "Modo"           = $(if ($Verbose) { "Verbose" } elseif ($Quiet) { "Quiet" } else { "Normal" }) },
    @{ "Log"            = $LogFile }
)

# ============== SETUP: yt-dlp ==============
Write-Section "Verificando dependencias"
Write-Log "Verificando yt-dlp..." "INFO"
$script:YtDlpCmd = Resolve-YtDlp
if (-not $script:YtDlpCmd) {
    $script:YtDlpCmd = Install-YtDlp
}
if (-not $script:YtDlpCmd) {
    Write-Log "No se pudo localizar ni instalar yt-dlp." "ERROR"
    exit 2
}
Write-Log "yt-dlp: $($script:YtDlpCmd.Display)" "OK"

# Mostrar version
$ver = Invoke-YtDlp -Arguments @("--version") -Activity "Obteniendo version yt-dlp" -TimeoutSeconds 30
if ($ver.ExitCode -eq 0 -and $ver.Output.Count -gt 0) {
    Write-Log "Version yt-dlp: $($ver.Output[0])" "INFO"
}

# ============== SETUP: MDM ==============
Write-Log "Buscando Mister Download Manager CLI..." "INFO"
$MdmCli = Find-MdmCli
if (-not $MdmCli) {
    Write-Log "No se encontro misterdownloadmanager-cli.exe. Se usara yt-dlp directo como metodo de descarga." "WARN"
} else {
    Write-Log "MDM CLI: $MdmCli" "OK"
}

# ============== SETUP: ffmpeg (informativo) ==============
$ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
if ($ffmpeg) {
    Write-Log "ffmpeg: $($ffmpeg.Source)" "OK"
} else {
    Write-Log "ffmpeg no encontrado en PATH. Las descargas se guardaran en el formato de audio disponible (normalmente webm/m4a)." "WARN"
}

# ============== SETUP: carpeta ==============
try {
    if (-not (Test-Path $CarpetaSalida)) {
        New-Item -ItemType Directory -Force -Path $CarpetaSalida | Out-Null
        Write-Log "Carpeta creada: $CarpetaSalida" "OK"
    } else {
        $existing = @(Get-ChildItem -Path $CarpetaSalida -File -ErrorAction SilentlyContinue)
        Write-Log "Carpeta existente (NO se modifica): $CarpetaSalida [$($existing.Count) archivos]" "OK"
    }
} catch {
    Write-Log "No se pudo preparar la carpeta de salida: $_" "ERROR"
    exit 4
}

# ============== SETUP: archive ==============
$archiveSet = Load-Archive
if (Test-Path $ArchiveFile) {
    Write-Log "Archive existente: $ArchiveFile [$($archiveSet.Count) IDs]" "OK"
} else {
    New-Item -ItemType File -Path $ArchiveFile -Force | Out-Null
    Write-Log "Archive creado (vacio): $ArchiveFile" "OK"
}

$existingIndex = Get-ExistingFilesIndex
if ($existingIndex.Count -gt 0) {
    Write-Log "Indice de archivos existentes: $($existingIndex.Count) entradas" "INFO"
    if ($archiveSet.Count -eq 0) {
        Write-Log "Archive vacio -> se usara deteccion por titulo para evitar redescargas" "INFO"
    }
}

# ============== ESTADISTICAS ==============
$stats = [ordered]@{
    EntradasCompletas  = 0
    EntradasParciales  = 0
    EntradasSinResult  = 0
    Exitosos           = 0
    Saltados           = 0
    SaltadosPorTitulo  = 0
    Fallidos           = 0
    Errores            = New-Object System.Collections.Generic.List[string]
}

# ============== LOOP PRINCIPAL ==============
$total = $entradas.Count
$i = 0
foreach ($entrada in $entradas) {
    $i++
    $nombre = [string]$entrada.Nombre
    $query  = [string]$entrada.Query
    $count  = [int]$entrada.Count
    if ($count -lt 1) { $count = $CantidadPorDefecto }

    Write-Section "[$i/$total] $nombre"
    Write-Progress -Activity "Descargando musica" `
        -Status "[$i/$total] $nombre  |  OK: $($stats.Exitosos)  Skip: $($stats.Saltados)  Fail: $($stats.Fallidos)" `
        -PercentComplete ([int](($i - 1) / $total * 100)) `
        -CurrentOperation "Buscando en YouTube..."

    try {
        $items = Search-YouTube -Query $query -DesiredCount $count

        if ($items.Count -eq 0) {
            # Segundo intento con consulta simplificada
            $querySimple = ($nombre -replace "[^A-Za-z0-9 ]"," ").Trim()
            if ($querySimple -and $querySimple -ne $query) {
                Write-Log "Sin resultados para '$query'. Reintentando con '$querySimple'..." "WARN"
                $items = Search-YouTube -Query $querySimple -DesiredCount $count
            }
        }

        if ($items.Count -eq 0) {
            Write-Log "Sin resultados para: $nombre" "WARN"
            $stats.EntradasSinResult++
            $stats.Errores.Add("$nombre | sin resultados en busqueda")
            continue
        }

        # Seleccionar hasta $count que no esten ya en archive ni existan por titulo
        $selected = @()
        $skippedArchive = 0
        $skippedTitle = 0
        foreach ($it in $items) {
            if ($archiveSet.ContainsKey($it.Id)) {
                $skippedArchive++
                continue
            }
            if (Test-SongExistsByTitle -Title $it.Title -ExistingFilesIndex $existingIndex) {
                $skippedTitle++
                Save-ToArchive $it.Id
                $archiveSet[$it.Id] = $true
                continue
            }
            $selected += $it
            if ($selected.Count -ge $count) { break }
        }

        $skippedTotal = $skippedArchive + $skippedTitle
        if ($skippedArchive -gt 0) {
            Write-Log "Saltadas (ya en archive): $skippedArchive" "SKIP"
            $stats.Saltados += $skippedArchive
        }
        if ($skippedTitle -gt 0) {
            Write-Log "Saltadas (archivo ya existe por titulo): $skippedTitle" "SKIP"
            $stats.Saltados += $skippedTitle
            $stats.SaltadosPorTitulo += $skippedTitle
        }

        Write-Log "Nuevas a descargar para '$nombre': $($selected.Count)" "INFO"

        $okEntrada = 0
        $c = 1
        foreach ($it in $selected) {
            Write-Progress -Activity "Descargando musica" `
                -Status "[$i/$total] $nombre  |  OK: $($stats.Exitosos)  Skip: $($stats.Saltados)  Fail: $($stats.Fallidos)" `
                -PercentComplete ([int](($i - 1) / $total * 100)) `
                -CurrentOperation "Descargando $c/$($selected.Count): $($it.Title)"

            # Chequeo final por titulo (por si se descargo en esta misma corrida)
            if (Test-SongExistsByTitle -Title $it.Title -ExistingFilesIndex $existingIndex) {
                Write-Log "Saltada (archivo ya existe): $($it.Title)" "SKIP"
                Save-ToArchive $it.Id
                $archiveSet[$it.Id] = $true
                $stats.Saltados++
                $stats.SaltadosPorTitulo++
                $c++
                continue
            }

            $url = "https://www.youtube.com/watch?v=$($it.Id)"
            $dr = Invoke-Download -Url $url -Title $it.Title -MdmCliPath $MdmCli `
                    -AttemptNumber $c -TotalForEntry $selected.Count

            if ($dr.ExitCode -eq 0) {
                Save-ToArchive $it.Id
                $archiveSet[$it.Id] = $true
                $stats.Exitosos++
                $okEntrada++
                $existingIndex += (Convert-ToNormalizedText $it.Title)
                Write-Log "OK: $($it.Title)" "OK"
            } else {
                $stats.Fallidos++
                $lastErr = ($dr.Error | Select-Object -Last 2) -join " | "
                $stats.Errores.Add("$nombre | $url | exit=$($dr.ExitCode)" +
                                   $(if ($lastErr) { " | $lastErr" } else { "" }))
                Write-Log "Fallo definitivo: $($it.Title) ($url)" "ERROR"
            }
            $c++
        }

        if ($selected.Count -eq 0 -and $skippedTotal -gt 0) {
            $stats.EntradasCompletas++
            Write-Log "Entrada completa (ya disponible): $nombre" "OK"
        } elseif ($okEntrada -gt 0 -or $skippedTotal -gt 0) {
            $stats.EntradasParciales++
            Write-Log "Entrada procesada: $okEntrada nuevas para '$nombre'" "OK"
        } else {
            $stats.EntradasSinResult++
        }
    } catch {
        Write-Log "Error procesando '$nombre': $_" "ERROR"
        $stats.Errores.Add("$nombre | $($_.Exception.Message)")
    }
}

Write-Progress -Activity "Descargando musica" -Completed

# ============== RESUMEN ==============
$totalTime = (Get-Date) - $ScriptStart

# Conteo final de archivos en carpeta
$finalFiles = @()
try { $finalFiles = @(Get-ChildItem -Path $CarpetaSalida -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne '_lista-descargada.txt' }) } catch {}
$finalSizeMB = 0
if ($finalFiles.Count -gt 0) { $finalSizeMB = [math]::Round((($finalFiles | Measure-Object Length -Sum).Sum / 1MB), 1) }

# Manifesto simple para entrega
try {
    $manifestLines = @()
    $manifestLines += "Musica descargada - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    $manifestLines += "Carpeta: $CarpetaSalida"
    $manifestLines += "Total archivos: $($finalFiles.Count) ($finalSizeMB MB)"
    $manifestLines += ""
    $manifestLines += "Archivos:"
    $finalFiles | Sort-Object Name | ForEach-Object { $manifestLines += " - $($_.Name)" }
    Set-Content -Path $ManifestFile -Value $manifestLines -Encoding UTF8
    Write-Log "Lista guardada en: $ManifestFile" "INFO"
} catch {
    Write-Log "No se pudo escribir la lista: $_" "WARN"
}

Write-Banner -Title "RESUMEN" -Lines @(
    @{ "Entradas completas"        = $stats.EntradasCompletas },
    @{ "Entradas procesadas"       = $stats.EntradasParciales },
    @{ "Entradas sin resultados"   = $stats.EntradasSinResult },
    @{ "Descargas exitosas"        = $stats.Exitosos },
    @{ "Saltadas (ya existian)"    = $stats.Saltados },
    @{ "  de las cuales, por titulo" = $stats.SaltadosPorTitulo },
    @{ "Descargas fallidas"        = $stats.Fallidos },
    @{ "Archive total IDs"         = $archiveSet.Count },
    @{ "Archivos en carpeta"       = "$($finalFiles.Count) ($finalSizeMB MB)" },
    @{ "Tiempo total"              = (Format-Duration $totalTime) }
)

if ($stats.Errores.Count -gt 0) {
    Write-Host ""
    Write-Host "Errores detallados (tambien en $LogFile):" -ForegroundColor Yellow
    foreach ($e in $stats.Errores) { Write-Host "  - $e" -ForegroundColor Yellow }
}

Write-Host ""
if ($stats.Fallidos -eq 0 -and $stats.EntradasSinResult -eq 0) {
    Write-Log "Todo listo. La musica esta en: $CarpetaSalida" "OK"
    exit 0
} else {
    Write-Log "Proceso terminado con avisos. Revisa la carpeta: $CarpetaSalida" "WARN"
    exit 0
}
