# ============================================================
# aplicar-todo.ps1 - Ejecutor unico (requiere Administrador)
# 1) Crea snapshot previo (powercfg, .reg, punto de restauracion)
# 2) Ejecuta: energia -> general -> juegos -> red -> seguridad
# 3) Registra resultado en log.txt y estado.json
# Uso: Click derecho > Ejecutar como administrador, o:
#   Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','C:\Me\Optimizacion\aplicar-todo.ps1'
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"

$comp = 'todo'
Assert-Admin $comp
Write-Log $comp '========== INICIO aplicar-todo.ps1 =========='

# ---------- 1) Snapshot previo ----------
$sello = Get-Date -Format 'yyyyMMdd-HHmmss'
$snap = Join-Path $script:BackupDir "snapshots\$sello"
New-Item -ItemType Directory -Path $snap -Force | Out-Null
try {
    (& powercfg.exe /list 2>&1) | Out-File -FilePath (Join-Path $snap 'powercfg-list.txt') -Encoding utf8
    (& powercfg.exe /getactivescheme 2>&1) | Out-File -FilePath (Join-Path $snap 'powercfg-activo.txt') -Encoding utf8
    (& powercfg.exe /q 2>&1) | Out-File -FilePath (Join-Path $snap 'powercfg-q.txt') -Encoding utf8
    Write-Log $comp "Snapshot powercfg guardado en $snap"
} catch { Write-Log $comp "AVISO: snapshot powercfg incompleto: $($_.Exception.Message)" }

$clavesExport = @(
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings'; F='PowerSettings.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSchemes'; F='PowerSchemes.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'; F='PowerSchemes-User.reg' },
    @{ K='HKCU\Software\Microsoft\Windows\CurrentVersion\Run'; F='HKCU-Run.reg' },
    @{ K='HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; F='HKCU-VisualEffects.reg' },
    @{ K='HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; F='HKCU-Personalize.reg' },
    @{ K='HKCU\Software\Microsoft\GameBar'; F='HKCU-GameBar.reg' },
    @{ K='HKCU\System\GameConfigStore'; F='HKCU-GameConfigStore.reg' },
    @{ K='HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR'; F='HKCU-GameDVR.reg' },
    @{ K='HKCU\Software\Microsoft\Windows\CurrentVersion\AppHost'; F='HKCU-AppHost.reg' },
    @{ K='HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers'; F='HKCU-AutoplayHandlers.reg' },
    @{ K='HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; F='HKCU-Policies-Explorer.reg' },
    @{ K='HKCU\Software\AMD\DVR'; F='HKCU-AMD-DVR.reg' },
    @{ K='HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; F='HKLM-DataCollection.reg' },
    @{ K='HKLM\SOFTWARE\Policies\Microsoft\Dsh'; F='HKLM-Dsh.reg' },
    @{ K='HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'; F='HKLM-AppModelUnlock.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; F='HKLM-SessionManager-Power.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; F='HKLM-MemoryManagement.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl'; F='HKLM-PriorityControl.reg' },
    @{ K='HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; F='HKLM-Multimedia-SystemProfile.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; F='HKLM-GraphicsDrivers.reg' },
    @{ K='HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; F='HKLM-Policies-GameDVR.reg' },
    @{ K='HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer'; F='HKLM-Explorer.reg' },
    @{ K='HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; F='HKLM-Policies-Explorer.reg' },
    @{ K='HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; F='HKLM-Policies-DNSClient.reg' },
    @{ K='HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell'; F='HKLM-Policies-PowerShell.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; F='HKLM-Dnscache-Parameters.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\FileSystem'; F='HKLM-FileSystem.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\0000'; F='HKLM-Clase-Red-0000.reg' },
    @{ K='HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\0013'; F='HKLM-Clase-Red-0013.reg' }
)
$regOk = 0
foreach ($c in $clavesExport) {
    $destino = Join-Path $snap $c.F
    $okExp = $false
    try {
        $ErrorActionPreference = 'Continue'
        & reg.exe export $c.K $destino /y 2>&1 | Out-Null
        $okExp = ($LASTEXITCODE -eq 0)
    } catch {
        $okExp = $false
    } finally {
        $ErrorActionPreference = 'Stop'
    }
    if ($okExp) { $regOk++ }
}
Write-Log $comp "Exportacion .reg de respaldo: $regOk de $($clavesExport.Count) claves"

# Snapshot NIC (propiedades y administracion de energia)
try {
    $nicSnap = @()
    foreach ($ad in (Get-NetAdapter -ErrorAction SilentlyContinue)) {
        $props = @(Get-NetAdapterAdvancedProperty -Name $ad.Name -ErrorAction SilentlyContinue | ForEach-Object { @{ Keyword = $_.RegistryKeyword; Valor = (@($_.RegistryValue) -join ',') } })
        $pmv = $null
        try { $pmv = [string](Get-NetAdapterPowerManagement -Name $ad.Name -ErrorAction SilentlyContinue).AllowComputerToTurnOffDevice } catch { }
        $nicSnap += @{ Nombre = $ad.Name; InterfaceDescription = $ad.InterfaceDescription; Status = [string]$ad.Status; Props = $props; AllowComputerToTurnOffDevice = $pmv }
    }
    Write-JsonFile (Join-Path $snap 'nic-snapshot.json') $nicSnap
} catch { Write-Log $comp "AVISO: snapshot NIC incompleto: $($_.Exception.Message)" }

# Punto de restauracion del sistema (puede fallar si Proteccion del sistema esta desactivada)
try {
    Checkpoint-Computer -Description 'Antes optimizacion EliteBook 845 G7' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    Write-Log $comp 'Punto de restauracion del sistema creado'
} catch {
    Write-Log $comp "AVISO: no se pudo crear punto de restauracion: $($_.Exception.Message)"
}

# ---------- 2) Componentes ----------
$componentes = @('aplicar-energia.ps1', 'aplicar-general.ps1', 'aplicar-juegos.ps1', 'aplicar-red.ps1', 'aplicar-seguridad.ps1')
$resultados = @()
foreach ($c in $componentes) {
    $ruta = Join-Path $PSScriptRoot $c
    try {
        Write-Log $comp "----- Ejecutando $c -----"
        & $ruta
        $resultados += @{ Script = $c; Ok = $true; Error = '' }
        Write-Log $comp "$c : OK"
    } catch {
        $resultados += @{ Script = $c; Ok = $false; Error = $_.Exception.Message }
        Write-Log $comp "$c : ERROR -> $($_.Exception.Message)"
    }
}

# ---------- 3) Resultado ----------
$estado = Get-Estado
$estado['UltimaEjecucion'] = (Get-Date).ToString('s')
$estado['UltimoSnapshot'] = $snap
$estado['Resultados'] = $resultados
Save-Estado $estado

$fallos = @($resultados | Where-Object { -not $_.Ok })
Write-Log $comp ("RESUMEN: " + (($resultados | ForEach-Object { "$($_.Script)=$(if ($_.Ok) {'OK'} else {'ERROR'})" }) -join '; '))
Write-Log $comp "Plan de energia activo esperado: $($estado['SchemeGuid'])"
Write-Log $comp '========== FIN aplicar-todo.ps1 =========='
if ($fallos.Count -gt 0) {
    Write-Host "ATENCION: $($fallos.Count) componente(s) con errores. Revisa C:\Me\Optimizacion\log.txt" -ForegroundColor Yellow
} else {
    Write-Host 'Optimizacion aplicada. Reinicia el equipo para HAGS, NIC y Fast Startup.' -ForegroundColor Green
}
