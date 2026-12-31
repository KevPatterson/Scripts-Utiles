# ============================================================
# revertir.ps1 - Revierte TODOS los cambios de la optimizacion
# Restaura: plan de energia original, servicios, Defender, SMB, NIC,
# registro (linea base) y plantillas DoH agregadas.
# Los respaldos viven en C:\Me\Optimizacion\backup\ (baseline + snapshots).
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"

$comp = 'revertir'
Assert-Admin $comp
Write-Log $comp '========== INICIO revertir.ps1 =========='

# ---------- 1) Energia: volver al plan original y eliminar el duplicado ----------
$estado = Get-Estado
$schemeNuevo = if ($estado.ContainsKey('SchemeGuid')) { [string]$estado['SchemeGuid'] } else { '' }
$schemeViejo = if ($estado.ContainsKey('PlanActivoOriginal') -and $estado['PlanActivoOriginal']) { [string]$estado['PlanActivoOriginal'] } else { '381b4222-f694-41f0-9685-ff5bb260df2e' }
try {
    & powercfg.exe /setactive $schemeViejo 2>&1 | Out-Null
    Write-Log $comp "Plan original reactivado: $schemeViejo"
    if ($schemeNuevo -and ($schemeNuevo -ne $schemeViejo)) {
        & powercfg.exe /delete $schemeNuevo 2>&1 | Out-Null
        Write-Log $comp "Plan personalizado eliminado: $schemeNuevo"
    }
} catch {
    Write-Log $comp "AVISO al restaurar el plan de energia: $($_.Exception.Message)"
}

# ---------- 2) Servicios: restaurar modo de inicio y estado ----------
$svcBase = Read-JsonFile $script:BaselineSvcFile
if ($svcBase) {
    foreach ($nombre in $svcBase.Keys) {
        $e = $svcBase[$nombre]
        $modo = [string]$e.Modo
        $tipo = switch ($modo) { 'Auto' { 'Automatic' } 'Manual' { 'Manual' } 'Disabled' { 'Disabled' } default { $modo } }
        try {
            Set-Service -Name $nombre -StartupType $tipo -ErrorAction Stop
            Write-Log $comp "Servicio '$nombre' -> $tipo (estado original: $($e.Estado))"
            if ([string]$e.Estado -eq 'Running') { Start-Service -Name $nombre -ErrorAction SilentlyContinue }
        } catch {
            Write-Log $comp "AVISO: no se pudo restaurar el servicio '$nombre': $($_.Exception.Message)"
        }
    }
} else {
    Write-Log $comp 'Sin linea base de servicios; nada que restaurar.'
}

# ---------- 3) Defender: restaurar preferencias y reglas ASR ----------
$defFile = Join-Path $script:BaselineDir 'defender.json'
$def = Read-JsonFile $defFile
if ($def) {
    $mapaNp = @{ 0 = 'Disabled'; 1 = 'Enabled'; 2 = 'AuditMode' }
    $mapaPua = @{ 0 = 'Disabled'; 1 = 'Enabled'; 2 = 'AuditMode' }
    try {
        $np = [int]$def.EnableNetworkProtection
        Set-MpPreference -EnableNetworkProtection $mapaNp[$np] -ErrorAction Stop
        Write-Log $comp "Defender EnableNetworkProtection -> $($mapaNp[$np])"
    } catch { Write-Log $comp "AVISO Defender NP: $($_.Exception.Message)" }
    try {
        $pua = [int]$def.PUAProtection
        Set-MpPreference -PUAProtection $mapaPua[$pua] -ErrorAction Stop
        Write-Log $comp "Defender PUAProtection -> $($mapaPua[$pua])"
    } catch { Write-Log $comp "AVISO Defender PUA: $($_.Exception.Message)" }
    try {
        Set-MpPreference -DisableRemovableDriveScanning ([bool]$def.DisableRemovableDriveScanning) -DisableEmailScanning ([bool]$def.DisableEmailScanning) -ErrorAction Stop
        Write-Log $comp "Defender analisis USB/correo -> valores originales (USB deshab=$($def.DisableRemovableDriveScanning), correo deshab=$($def.DisableEmailScanning))"
    } catch { Write-Log $comp "AVISO Defender analisis: $($_.Exception.Message)" }
    # Reglas ASR: quitar las agregadas y restaurar las que existieran
    try {
        $mp = Get-MpPreference
        $actuales = @($mp.AttackSurfaceReductionRules_Ids | Where-Object { $_ })
        $baseIds = @($def.AsrIds | Where-Object { $_ })
        $baseActs = @($def.AsrActions)
        foreach ($id in $actuales) {
            if ($baseIds -notcontains $id) {
                Remove-MpPreference -AttackSurfaceReductionRules_Ids $id -ErrorAction SilentlyContinue
                Write-Log $comp "ASR eliminada: $id"
            }
        }
        for ($i = 0; $i -lt $baseIds.Count; $i++) {
            $act = if ($i -lt $baseActs.Count) { $baseActs[$i] } else { 1 }
            Add-MpPreference -AttackSurfaceReductionRules_Ids $baseIds[$i] -AttackSurfaceReductionRules_Actions $act -ErrorAction SilentlyContinue
            Write-Log $comp "ASR restaurada: $($baseIds[$i]) -> accion $act"
        }
        if ($baseIds.Count -eq 0) { Write-Log $comp 'ASR: no habia reglas originalmente; quedan sin reglas.' }
    } catch { Write-Log $comp "AVISO ASR: $($_.Exception.Message)" }
} else {
    Write-Log $comp 'Sin linea base de Defender; nada que restaurar.'
}

# ---------- 4) SMB: restaurar configuracion original ----------
$smb = Read-JsonFile (Join-Path $script:BaselineDir 'smb.json')
if ($smb) {
    try {
        Set-SmbClientConfiguration -RequireSecuritySignature ([bool]$smb.ClienteRequireSecuritySignature) -EnableSecuritySignature ([bool]$smb.ClienteEnableSecuritySignature) -EnableInsecureGuestLogons ([bool]$smb.ClienteInsecureGuestLogons) -Force -ErrorAction Stop | Out-Null
        Write-Log $comp 'SMB cliente restaurado'
    } catch { Write-Log $comp "AVISO SMB cliente: $($_.Exception.Message)" }
    try {
        Set-SmbServerConfiguration -RequireSecuritySignature ([bool]$smb.ServidorRequireSecuritySignature) -EnableSecuritySignature ([bool]$smb.ServidorEnableSecuritySignature) -Force -ErrorAction Stop | Out-Null
        Write-Log $comp 'SMB servidor restaurado'
    } catch { Write-Log $comp "AVISO SMB servidor: $($_.Exception.Message)" }
}

# ---------- 5) Red: propiedades de adaptadores, energia y DoH ----------
$red = Read-JsonFile (Join-Path $script:BaselineDir 'red.json')
if ($red) {
    if ($red.ContainsKey('Adaptadores')) {
        foreach ($ad in @($red['Adaptadores'].Keys)) {
            if (-not (Get-NetAdapter -Name $ad -ErrorAction SilentlyContinue)) { continue }
            foreach ($kw in @($red['Adaptadores'][$ad].Keys)) {
                $val = [string]$red['Adaptadores'][$ad][$kw]
                try {
                    Set-NetAdapterAdvancedProperty -Name $ad -RegistryKeyword $kw -RegistryValue $val -NoRestart -ErrorAction Stop | Out-Null
                    Write-Log $comp "NIC $ad\$kw restaurado a $val"
                } catch { Write-Log $comp "AVISO NIC $ad\$kw : $($_.Exception.Message)" }
            }
        }
    }
    if ($red.ContainsKey('PowerMgmt')) {
        foreach ($ad in @($red['PowerMgmt'].Keys)) {
            if (-not (Get-NetAdapter -Name $ad -ErrorAction SilentlyContinue)) { continue }
            $orig = [string]$red['PowerMgmt'][$ad]
            try {
                if ($orig -eq 'Enabled') {
                    Enable-NetAdapterPowerManagement -Name $ad -NoRestart -ErrorAction Stop | Out-Null
                    Write-Log $comp "Administracion de energia NIC $ad -> Habilitada"
                } elseif ($orig -eq 'Disabled') {
                    Disable-NetAdapterPowerManagement -Name $ad -NoRestart -ErrorAction Stop | Out-Null
                    Write-Log $comp "Administracion de energia NIC $ad -> Deshabilitada"
                }
            } catch { Write-Log $comp "AVISO energia NIC $ad : $($_.Exception.Message)" }
        }
    }
    if ($red.ContainsKey('WakeArmed')) {
        foreach ($dev in @($red['WakeArmed'])) {
            if (-not $dev) { continue }
            $res = (& powercfg.exe /deviceenablewake $dev 2>&1) -join ' '
            Write-Log $comp "Reactivacion por dispositivo restaurada: $dev ($res)"
        }
    }
    if ($red.ContainsKey('DohAgregados')) {
        foreach ($srv in @($red['DohAgregados'])) {
            if (-not $srv) { continue }
            & netsh.exe dns delete encryption "server=$srv" 2>&1 | Out-Null
            Write-Log $comp "Plantilla DoH agregada eliminada: $srv"
        }
    }
} else {
    Write-Log $comp 'Sin linea base de red; nada que restaurar.'
}

# ---------- 6) Registro: restaurar TODOS los valores de la linea base ----------
Restaurar-RegBaseline -Componente $comp

Write-Log $comp '========== FIN revertir.ps1 =========='
Write-Host 'Reversion completada. Se recomienda reiniciar el equipo.' -ForegroundColor Green
