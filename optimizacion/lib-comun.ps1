# ============================================================
# lib-comun.ps1 - Funciones compartidas
# Proyecto: Optimizacion HP EliteBook 845 G7 (Ryzen 7 PRO 4750U)
# Se carga con:  . "$PSScriptRoot\lib-comun.ps1"
# ============================================================

$ErrorActionPreference = 'Stop'

$script:Base            = 'C:\Me\Optimizacion'
$script:LogPath         = Join-Path $script:Base 'log.txt'
$script:BackupDir       = Join-Path $script:Base 'backup'
$script:BaselineDir     = Join-Path $script:BackupDir 'baseline'
$script:EstadoFile      = Join-Path $script:Base 'estado.json'
$script:BaselineRegFile = Join-Path $script:BaselineDir 'registro.json'
$script:BaselineSvcFile = Join-Path $script:BaselineDir 'servicios.json'
$script:BaselineReg     = $null

function Write-Log {
    param([string]$Componente, [string]$Mensaje)
    $linea = "[{0}] [{1}] {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Componente, $Mensaje
    try { Add-Content -Path $script:LogPath -Value $linea -Encoding UTF8 } catch { }
    Write-Host $linea
}

function Assert-Admin {
    param([string]$Componente = 'general')
    $identidad = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identidad)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Log $Componente 'ERROR: este script requiere ejecutarse como Administrador.'
        throw 'Se requieren privilegios de Administrador.'
    }
}

# ---------- JSON <-> Hashtable (compatible con PowerShell 5.1) ----------

function ConvertTo-Hashtable {
    param($Objeto)
    if ($null -eq $Objeto) { return $null }
    if ($Objeto -is [System.Management.Automation.PSCustomObject]) {
        $h = @{}
        foreach ($prop in $Objeto.PSObject.Properties) {
            $h[$prop.Name] = ConvertTo-Hashtable $prop.Value
        }
        return $h
    }
    if (($Objeto -is [System.Collections.IEnumerable]) -and ($Objeto -isnot [string])) {
        $lista = New-Object System.Collections.ArrayList
        foreach ($item in $Objeto) { [void]$lista.Add((ConvertTo-Hashtable $item)) }
        return ,$lista.ToArray()
    }
    return $Objeto
}

function Read-JsonFile {
    param([string]$Ruta)
    if (-not (Test-Path -Path $Ruta)) { return $null }
    $txt = Get-Content -Path $Ruta -Raw -Encoding UTF8
    if ([string]::IsNullOrWhiteSpace($txt)) { return $null }
    $obj = $txt | ConvertFrom-Json
    return ConvertTo-Hashtable $obj
}

function Write-JsonFile {
    param([string]$Ruta, $Datos)
    $dir = Split-Path -Path $Ruta -Parent
    if (-not (Test-Path -Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $json = $Datos | ConvertTo-Json -Depth 12
    Set-Content -Path $Ruta -Value $json -Encoding UTF8
}

function Get-Estado {
    $e = Read-JsonFile $script:EstadoFile
    if ($null -eq $e) { $e = @{} }
    return $e
}

function Save-Estado {
    param($Estado)
    Write-JsonFile $script:EstadoFile $Estado
}

# ---------- Linea base del registro (solo valores concretos) ----------

function Get-BaselineReg {
    if ($null -eq $script:BaselineReg) {
        $d = Read-JsonFile $script:BaselineRegFile
        if ($null -eq $d) { $script:BaselineReg = @{} } else { $script:BaselineReg = $d }
    }
    return $script:BaselineReg
}

function Save-BaselineReg {
    Write-JsonFile $script:BaselineRegFile (Get-BaselineReg)
}

function Convertir-RutaRegistro {
    param([string]$Clave)
    $r = $Clave
    if ($r -like 'HKLM:\*') { return ('HKLM\' + $r.Substring(6)) }
    if ($r -like 'HKCU:\*') { return ('HKCU\' + $r.Substring(6)) }
    if ($r -like 'HKCR:\*') { return ('HKCR\' + $r.Substring(6)) }
    if ($r -like 'HKU:\*')  { return ('HKU\'  + $r.Substring(5)) }
    return $r
}

function Register-RegBaseline {
    param([string]$Clave, [string]$Nombre)
    $b = Get-BaselineReg
    $id = "$Clave|$Nombre"
    if ($b.ContainsKey($id)) { return }
    $entrada = @{ Clave = $Clave; Nombre = $Nombre; Existia = $false; Tipo = $null; Valor = $null }
    if (Test-Path -Path $Clave) {
        $item = Get-Item -Path $Clave -ErrorAction SilentlyContinue
        if ($item -and ($item.Property -contains $Nombre)) {
            $entrada.Existia = $true
            $entrada.Tipo = [string]$item.GetValueKind($Nombre)
            $entrada.Valor = $item.GetValue($Nombre, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        }
    }
    $b[$id] = $entrada
    Save-BaselineReg
    # Respaldo de emergencia: exportar la clave completa una sola vez
    try {
        $regDir = Join-Path $script:BaselineDir 'registro-claves'
        if (-not (Test-Path -Path $regDir)) { New-Item -ItemType Directory -Path $regDir -Force | Out-Null }
        $seguro = ($Clave -replace '[:\\]', '_')
        $seguro = ($seguro -replace '[^A-Za-z0-9_\-]', '_')
        $rutaReg = Join-Path $regDir ($seguro + '.reg')
        if (-not (Test-Path -Path $rutaReg)) {
            $claveReg = Convertir-RutaRegistro $Clave
            $salida = & reg.exe export $claveReg $rutaReg /y 2>&1
            if ($LASTEXITCODE -ne 0) { Remove-Item -Path $rutaReg -ErrorAction SilentlyContinue }
        }
    } catch { }
}

function Set-RegValor {
    param(
        [string]$Clave,
        [string]$Nombre,
        $Valor,
        [ValidateSet('DWord','QWord','String','ExpandString','MultiString','Binary')]
        [string]$Tipo = 'DWord',
        [string]$Componente = 'registro'
    )
    Register-RegBaseline -Clave $Clave -Nombre $Nombre
    if (-not (Test-Path -Path $Clave)) { New-Item -Path $Clave -Force | Out-Null }
    if ($Tipo -eq 'DWord') { $Valor = [int]$Valor }
    if ($Tipo -eq 'QWord') { $Valor = [long]$Valor }
    $actual = $null
    try { $actual = (Get-Item -Path $Clave).GetValue($Nombre, $null, 'DoNotExpandEnvironmentNames') } catch { }
    $igual = $false
    if (($null -ne $actual) -and ($null -ne $Valor)) {
        if ($Valor -is [array]) { $igual = (($actual -join "`n") -eq ($Valor -join "`n")) }
        else { $igual = ("$actual" -eq "$Valor") }
    } elseif (($null -eq $actual) -and ($null -eq $Valor)) { $igual = $true }
    $itemActual = Get-Item -Path $Clave
    if ($igual -and ($itemActual.Property -contains $Nombre) -and ([string]$itemActual.GetValueKind($Nombre) -eq $Tipo)) {
        Write-Log $Componente "Registro sin cambios: $Clave\$Nombre = $Valor"
        return
    }
    New-ItemProperty -Path $Clave -Name $Nombre -Value $Valor -PropertyType $Tipo -Force | Out-Null
    Write-Log $Componente "Registro: $Clave\$Nombre = $Valor ($Tipo)"
}

function Remove-RegValor {
    param([string]$Clave, [string]$Nombre, [string]$Componente = 'registro')
    if (Test-Path -Path $Clave) {
        $item = Get-Item -Path $Clave
        if ($item.Property -contains $Nombre) {
            Register-RegBaseline -Clave $Clave -Nombre $Nombre
            Remove-ItemProperty -Path $Clave -Name $Nombre -Force
            Write-Log $Componente "Registro eliminado: $Clave\$Nombre"
        }
    }
}

function Restaurar-RegBaseline {
    param([string]$Componente = 'revertir')
    $b = Read-JsonFile $script:BaselineRegFile
    if ($null -eq $b) { Write-Log $Componente 'No hay linea base de registro; nada que restaurar.'; return }
    $total = 0
    foreach ($id in $b.Keys) {
        $e = $b[$id]
        $clave = $e.Clave
        $nombre = $e.Nombre
        $total++
        try {
            if ($e.Existia) {
                if (-not (Test-Path -Path $clave)) { New-Item -Path $clave -Force | Out-Null }
                $tipo = [string]$e.Tipo
                $valor = $e.Valor
                if ($tipo -eq 'DWord') { $valor = [int]$valor; $pt = 'DWord' }
                elseif ($tipo -eq 'QWord') { $valor = [long]$valor; $pt = 'QWord' }
                elseif ($tipo -eq 'Binary') {
                    [byte[]]$bytes = @(); foreach ($x in @($valor)) { $bytes += [byte]$x }
                    $valor = $bytes; $pt = 'Binary'
                }
                elseif ($tipo -eq 'MultiString') { $valor = [string[]]@($valor); $pt = 'MultiString' }
                elseif ($tipo -eq 'ExpandString') { $valor = [string]$valor; $pt = 'ExpandString' }
                else { $valor = [string]$valor; $pt = 'String' }
                New-ItemProperty -Path $clave -Name $nombre -Value $valor -PropertyType $pt -Force | Out-Null
            } else {
                if (Test-Path -Path $clave) {
                    $item = Get-Item -Path $clave
                    if ($item.Property -contains $nombre) { Remove-ItemProperty -Path $clave -Name $nombre -Force }
                }
            }
        } catch {
            Write-Log $Componente "AVISO: no se pudo restaurar $clave\$nombre : $($_.Exception.Message)"
        }
    }
    Write-Log $Componente "Valores de registro restaurados desde linea base: $total"
}

# ---------- Servicios (linea base de modo de inicio y estado) ----------

function Set-ServicioManual {
    param([string]$Nombre, [string]$Componente = 'servicios')
    $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$Nombre'" -ErrorAction SilentlyContinue
    if (-not $svc) { Write-Log $Componente "Servicio '$Nombre' no existe en este equipo; se omite."; return }
    $b = Read-JsonFile $script:BaselineSvcFile
    if ($null -eq $b) { $b = @{} }
    if (-not $b.ContainsKey($Nombre)) {
        $b[$Nombre] = @{ Modo = [string]$svc.StartMode; Estado = [string]$svc.State }
        Write-JsonFile $script:BaselineSvcFile $b
    }
    if ($svc.StartMode -ne 'Manual') {
        Set-Service -Name $Nombre -StartupType Manual -ErrorAction Stop
        Write-Log $Componente "Servicio '$Nombre': $($svc.StartMode) -> Manual"
    } else {
        Write-Log $Componente "Servicio '$Nombre' ya estaba en Manual"
    }
    if ($svc.State -eq 'Running') {
        try {
            Stop-Service -Name $Nombre -Force -ErrorAction Stop
            Write-Log $Componente "Servicio '$Nombre' detenido"
        } catch {
            Write-Log $Componente "AVISO: no se pudo detener '$Nombre': $($_.Exception.Message)"
        }
    }
}

# ---------- Utilidades de red ----------

function Get-ClaseAdaptadorClave {
    param([string]$NombreAdaptador)
    $ad = Get-NetAdapter -Name $NombreAdaptador -ErrorAction SilentlyContinue
    if (-not $ad) { return $null }
    $clase = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
    foreach ($sub in (Get-ChildItem -Path $clase -ErrorAction SilentlyContinue)) {
        $props = Get-ItemProperty -Path $sub.PSPath -ErrorAction SilentlyContinue
        if ($props -and ($props.NetCfgInstanceId -eq $ad.InterfaceGuid)) {
            # Devolver ruta con unidad de PowerShell (HKLM:\...) para Test-Path/Get-Item/Set-RegValor
            return ($sub.PSPath -replace '^Microsoft\.PowerShell\.Core\\Registry::HKEY_LOCAL_MACHINE', 'HKLM:')
        }
    }
    return $null
}
