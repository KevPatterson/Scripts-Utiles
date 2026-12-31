# ============================================================
# aplicar-energia.ps1 - Plan de energia personalizado
# "Elitebook - Maximo rendimiento": AC maximo rendimiento, DC ahorro.
# - Crea el plan (duplicando Ultimate Performance o Equilibrado).
# - Hace visibles TODOS los ajustes usados (Attributes=2).
# - Aplica valores AC y DC.
# - Activa el plan y verifica.
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"
. "$PSScriptRoot\datos-energia.ps1"

$comp = 'energia'
Assert-Admin $comp
Write-Log $comp 'Inicio aplicar-energia.ps1'

$SchemeName = 'Elitebook - Maximo rendimiento'
$SchemeDesc = 'Personalizado: AC maximo rendimiento / DC ahorro de bateria'

# ---------- 1) Crear o reutilizar el plan ----------
$estado = Get-Estado
$listaPlanes = (& powercfg.exe /list 2>&1) -join "`n"
$scheme = $null
if ($estado.ContainsKey('SchemeGuid') -and $estado.SchemeGuid -and ($listaPlanes -match [regex]::Escape([string]$estado.SchemeGuid))) {
    $scheme = ([string]$estado.SchemeGuid).ToLower()
    Write-Log $comp "Plan personalizado existente reutilizado: $scheme"
}

if (-not $scheme) {
    $activo = (& powercfg.exe /getactivescheme 2>&1) -join ' '
    $m = [regex]::Match($activo, '[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}')
    if ($m.Success -and (-not $estado.ContainsKey('PlanActivoOriginal'))) {
        $estado['PlanActivoOriginal'] = $m.Value.ToLower()
    }
    $plantillas = @('e9a42b02-d5df-448d-aa00-03f14749eb61', '381b4222-f694-41f0-9685-ff5bb260df2e')
    foreach ($plantilla in $plantillas) {
        $out = (& powercfg.exe /duplicatescheme $plantilla 2>&1) -join "`n"
        if ($LASTEXITCODE -ne 0) {
            Write-Log $comp "No se pudo duplicar la plantilla $plantilla : $out"
            continue
        }
        $candidatos = [regex]::Matches($out, '[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}') |
            ForEach-Object { $_.Value.ToLower() } |
            Where-Object { $_ -ne $plantilla } |
            Select-Object -Unique
        if (-not $candidatos) {
            Write-Log $comp "La salida de /duplicatescheme $plantilla no contiene un GUID nuevo: $out"
            continue
        }
        $nuevo = [string]($candidatos | Select-Object -First 1)
        $q = (& powercfg.exe /q $nuevo 2>&1) -join "`n"
        $tieneSlider = $q -match 'c763b4ec-0e50-4b6b-9bed-2b92a6ee884e'
        $tienePowerPlay = $q -match 'f693fb01-e858-4f00-b20f-f30e12ac06d6'
        if ($tieneSlider -and $tienePowerPlay) {
            $scheme = $nuevo
            Write-Log $comp "Plan creado duplicando $plantilla : $scheme (incluye subgrupos AMD Power Slider y AMD PowerPlay)"
            break
        } else {
            Write-Log $comp "El plan duplicado de $plantilla no incluye ambos subgrupos AMD; se elimina y se prueba la siguiente plantilla"
            & powercfg.exe /delete $nuevo 2>&1 | Out-Null
        }
    }
    if (-not $scheme) { throw 'No se pudo crear un plan de energia que incluya los subgrupos AMD.' }
    $estado['SchemeGuid'] = $scheme
    $estado['SchemeName'] = $SchemeName
    $estado['FechaCreacion'] = (Get-Date).ToString('s')
    Save-Estado $estado
}

# Nombre y descripcion visibles en el Panel de control
& powercfg.exe /changename $scheme $SchemeName $SchemeDesc | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Log $comp "AVISO: no se pudo renombrar el plan (codigo $LASTEXITCODE)" }

# ---------- 2) Hacer visibles TODOS los ajustes usados (Attributes=2) ----------
$raizAjustes = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings'
$visibles = 0
$sinClave = 0
foreach ($a in $AjustesEnergia) {
    $clave = Join-Path $raizAjustes "$($a.S)\$($a.G)"
    if (Test-Path -Path $clave) {
        Set-RegValor -Clave $clave -Nombre 'Attributes' -Valor 2 -Tipo DWord -Componente $comp
        $visibles++
    } else {
        $sinClave++
        Write-Log $comp "AVISO: no existe la clave de ajuste $($a.G) ($($a.N))"
    }
}
Write-Log $comp "Ajustes marcados como visibles (Attributes=2): $visibles ; sin clave: $sinClave"

# ---------- 3) Aplicar valores AC y DC ----------
$fallos = 0
foreach ($a in $AjustesEnergia) {
    $outAc = (& powercfg.exe /setacvalueindex $scheme $a.S $a.G $a.AC 2>&1) -join ' '
    if ($LASTEXITCODE -ne 0) { $fallos++; Write-Log $comp "FALLO AC [$($a.N)] ($($a.G)): $outAc" }
    $outDc = (& powercfg.exe /setdcvalueindex $scheme $a.S $a.G $a.DC 2>&1) -join ' '
    if ($LASTEXITCODE -ne 0) { $fallos++; Write-Log $comp "FALLO DC [$($a.N)] ($($a.G)): $outDc" }
}
Write-Log $comp "Valores AC/DC enviados: $($AjustesEnergia.Count) ajustes; fallos de powercfg: $fallos"

# ---------- 4) Activar el plan ----------
$outAct = (& powercfg.exe /setactive $scheme 2>&1) -join ' '
if ($LASTEXITCODE -ne 0) { Write-Log $comp "FALLO al activar el plan: $outAct" } else { Write-Log $comp "Plan activado: $scheme ($SchemeName)" }
$estado = Get-Estado
$estado['SchemeGuid'] = $scheme
$estado['SchemeName'] = $SchemeName
Save-Estado $estado

# ---------- 5) Verificacion (powercfg /q y Attributes) ----------
$errVerif = 0
foreach ($a in $AjustesEnergia) {
    $q = (& powercfg.exe /q $scheme $a.S $a.G 2>&1) -join "`n"
    $mAc = [regex]::Match($q, 'alterna actual:\s*(0x[0-9A-Fa-f]+)')
    $mDc = [regex]::Match($q, 'continua actual:\s*(0x[0-9A-Fa-f]+)')
    if (-not $mAc.Success -or -not $mDc.Success) {
        $errVerif++
        Write-Log $comp "VERIFICACION: sin valor efectivo para [$($a.N)] ($($a.G))"
        continue
    }
    $vAc = [Convert]::ToInt64($mAc.Groups[1].Value, 16)
    $vDc = [Convert]::ToInt64($mDc.Groups[1].Value, 16)
    if (($vAc -ne [int64]$a.AC) -or ($vDc -ne [int64]$a.DC)) {
        $errVerif++
        Write-Log $comp "VERIFICACION: [$($a.N)] esperado AC=$($a.AC)/DC=$($a.DC), obtenido AC=$vAc/DC=$vDc"
    }
    $clave = Join-Path $raizAjustes "$($a.S)\$($a.G)"
    if (Test-Path -Path $clave) {
        $attr = (Get-ItemProperty -Path $clave -Name Attributes -ErrorAction SilentlyContinue).Attributes
        if ($attr -ne 2) {
            $errVerif++
            Write-Log $comp "VERIFICACION: [$($a.N)] Attributes=$attr (se esperaba 2)"
        }
    }
}
Write-Log $comp "Verificacion energia: $($AjustesEnergia.Count) ajustes, $errVerif discrepancias"
Write-Log $comp 'Fin aplicar-energia.ps1'
if ($errVerif -gt 0) { throw "Verificacion de energia con $errVerif discrepancias." }
