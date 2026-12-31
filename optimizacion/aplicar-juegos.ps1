# ============================================================
# aplicar-juegos.ps1 - Ajustes de juegos para Windows 11
# Modo de juego, HAGS, GameDVR/captura en segundo plano y ReLive.
# HAGS requiere reiniciar para surtir efecto.
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"

$comp = 'juegos'
Assert-Admin $comp
Write-Log $comp 'Inicio aplicar-juegos.ps1'

# ------------------------------------------------------------
# 1) Modo de juego de Windows: activado
# ------------------------------------------------------------
Set-RegValor -Clave 'HKCU:\Software\Microsoft\GameBar' -Nombre 'AllowAutoGameMode' -Valor 1 -Tipo DWord -Componente $comp
Set-RegValor -Clave 'HKCU:\Software\Microsoft\GameBar' -Nombre 'AutoGameModeEnabled' -Valor 1 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 2) Programacion de GPU acelerada por hardware (HAGS): activada
#    HwSchMode = 2. Requiere reinicio.
# ------------------------------------------------------------
Set-RegValor -Clave 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Nombre 'HwSchMode' -Valor 2 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 3) GameDVR / captura en segundo plano: desactivada
#    (menos overhead en la iGPU Vega 7)
# ------------------------------------------------------------
Set-RegValor -Clave 'HKCU:\System\GameConfigStore' -Nombre 'GameDVR_Enabled' -Valor 0 -Tipo DWord -Componente $comp
$gdvr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
Set-RegValor -Clave $gdvr -Nombre 'AppCaptureEnabled' -Valor 0 -Tipo DWord -Componente $comp
Set-RegValor -Clave $gdvr -Nombre 'HistoricalCaptureEnabled' -Valor 0 -Tipo DWord -Componente $comp
Set-RegValor -Clave 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Nombre 'AllowGameDVR' -Valor 0 -Tipo DWord -Componente $comp

# ------------------------------------------------------------
# 4) AMD ReLive (captura de Radeon Software): desactivado
# ------------------------------------------------------------
Set-RegValor -Clave 'HKCU:\Software\AMD\DVR' -Nombre 'DvrEnabled' -Valor 0 -Tipo DWord -Componente $comp

Write-Log $comp 'Fin aplicar-juegos.ps1 (HAGS requiere reinicio)'
