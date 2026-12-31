# ============================================================
# aplicar-general.ps1 - Optimizacion general del sistema
# Servicios, arranque, telemetria, efectos visuales, sistema de archivos,
# respuesta multimedia y planificador.
# NO desactiva Defender, firewall, VBS/HVCI ni virtualizacion.
# Todo cambio queda respaldado en backup\baseline\ para revertir.ps1.
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"

$comp = 'general'
Assert-Admin $comp
Write-Log $comp 'Inicio aplicar-general.ps1'

# ------------------------------------------------------------
# 1) Servicios de fondo -> Manual (arranque bajo demanda)
#    DiagTrack (telemetria), HP Comm Recover, HPAudioAnalytics y
#    LanWlanWwanSwitchingServiceUWP (HP Connection Optimizer).
# ------------------------------------------------------------
$serviciosManual = @(
    'DiagTrack',
    'HP Comm Recover',
    'HPAudioAnalytics',
    'LanWlanWwanSwitchingServiceUWP'
)
foreach ($s in $serviciosManual) {
    try { Set-ServicioManual -Nombre $s -Componente $comp }
    catch { Write-Log $comp "AVISO: no se pudo ajustar el servicio '$s': $($_.Exception.Message)" }
}

# ------------------------------------------------------------
# 2) Programas de inicio (HKCU Run)
#    Proton VPN y Microsoft Edge AutoLaunch. OneDrive NO se toca.
#    Los programas siguen instalados y se abren manualmente.
# ------------------------------------------------------------
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runProps = @()
if (Test-Path -Path $runKey) {
    $itemRun = Get-Item -Path $runKey
    $runProps = @($itemRun.Property | Where-Object { $_ -notlike 'PS*' })
}
foreach ($n in $runProps) {
    if (($n -eq 'Proton VPN') -or ($n -like 'MicrosoftEdgeAutoLaunch_*')) {
        Remove-RegValor -Clave $runKey -Nombre $n -Componente $comp
    }
}

# ------------------------------------------------------------
# 3) Telemetria: AllowTelemetry = 0 (solo diagnostico basico requerido)
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Nombre 'AllowTelemetry' -Valor 0 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 4) Efectos visuales: mejor rendimiento y sin transparencias
# ------------------------------------------------------------
Set-RegValor -Clave 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Nombre 'VisualFXSetting' -Valor 2 -Tipo DWord -Componente $comp
Set-RegValor -Clave 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Nombre 'EnableTransparency' -Valor 0 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 5) Widgets / Noticias e intereses: desactivados por directiva
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' -Nombre 'AllowNewsAndInterests' -Valor 0 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 6) Rutas largas (>260 caracteres) para programacion
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Nombre 'LongPathsEnabled' -Valor 1 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 7) Modo desarrollador (sin requerir cuenta Microsoft)
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -Nombre 'AllowDevelopmentWithoutDevLicense' -Valor 1 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 8) Inicio rapido (Fast Startup) desactivado; hibernacion intacta
#    Evita estado hibrido entre apagados (util para drivers/seguridad).
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Nombre 'HiberbootEnabled' -Valor 0 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 9) Kernel: DisablePagingExecutive = 1 (kernel en RAM, no paginado)
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -Nombre 'DisablePagingExecutive' -Valor 1 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 10) Planificador: Win32PrioritySeparation = 38 (0x26)
#     Quantum corto y variable con refuerzo 3:1 para la ventana activa.
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -Nombre 'Win32PrioritySeparation' -Valor 38 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 11) Perfil multimedia: sin limitacion de red y respuesta para juegos
# ------------------------------------------------------------
$mm = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
Set-RegValor -Clave $mm -Nombre 'NetworkThrottlingIndex' -Valor -1 -Tipo DWord -Componente $comp
Set-RegValor -Clave $mm -Nombre 'SystemResponsiveness' -Valor 10 -Tipo DWord -Componente $comp
$mmGames = "$mm\Tasks\Games"
Set-RegValor -Clave $mmGames -Nombre 'GPU Priority' -Valor 8 -Tipo DWord -Componente $comp
Set-RegValor -Clave $mmGames -Nombre 'Priority' -Valor 6 -Tipo DWord -Componente $comp
Set-RegValor -Clave $mmGames -Nombre 'Scheduling Category' -Valor 'High' -Tipo String -Componente $comp
Set-RegValor -Clave $mmGames -Nombre 'SFIO Priority' -Valor 'High' -Tipo String -Componente $comp

Write-Log $comp 'Fin aplicar-general.ps1'
