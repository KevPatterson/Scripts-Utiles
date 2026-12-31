# ============================================================
# verificar-hotkeys.ps1 - Diagnostico POST-REINICIO
# Comprueba si el dispositivo ELAN2513 (hotkeys) se recupero
# tras el apagado completo, y el estado de HP Hotkey Support
# y HP Support Assistant.
# Solo lectura: no modifica nada.
# ============================================================

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Este script requiere ejecutarse como Administrador."
    exit 1
}

$Log = 'C:\Optimizacion\log.txt'
function Log($msg) { Add-Content $Log "[$(Get-Date -Format 'yyyy-MM-dd HH:mm')] [verificar-hotkeys] $msg" }
Log "Inicio de verificar-hotkeys.ps1"

Write-Output "============================================================"
Write-Output " VERIFICACION POST-REINICIO - HP EliteBook 845 G7"
Write-Output "============================================================"
Write-Output ""

# ------------------------------------------------------------
# 1) Dispositivo ELAN2513 (controlador de hotkeys)
# ------------------------------------------------------------
Write-Output "--- Dispositivo ACPI\ELAN2513 (hotkeys) ---"
$elan = Get-PnpDevice -InstanceId 'ACPI\ELAN2513\2' -ErrorAction SilentlyContinue
if ($elan) {
    Write-Output ("Estado: {0} | Problema: {1} ({2})" -f $elan.Status, $elan.Problem, $elan.ProblemDescription)
    if ($elan.Status -eq 'OK') {
        Write-Output ">> OK: el controlador de hotkeys esta operativo."
    } else {
        Write-Output ">> SIGUE EN ERROR: probable problema de firmware/driver."
        Write-Output "   Siguiente paso: reinstalar HP Hotkey Support (sp168736.exe)"
        Write-Output "   y revisar BIOS (F10) que los dispositivos I2C/HID esten habilitados."
    }
} else {
    Write-Output ">> No encontrado (puede haber cambiado de instancia). Buscando..."
    Get-PnpDevice | Where-Object { $_.InstanceId -match 'ELAN' } | Select-Object Status, FriendlyName, InstanceId | Format-Table -AutoSize
}
Write-Output ""

# ------------------------------------------------------------
# 2) Dispositivos hijo HID del ELAN (columnas funcionales)
# ------------------------------------------------------------
Write-Output "--- Dispositivos HID ELAN2513 (hijos) ---"
$hijos = Get-PnpDevice | Where-Object { $_.InstanceId -match 'ELAN2513&COL' }
if ($hijos) {
    $hijos | Select-Object Status, FriendlyName | Format-Table -AutoSize
    $malos = $hijos | Where-Object { $_.Status -ne 'OK' -and $_.Status -ne 'Unknown' }
    if (-not $malos) { Write-Output ">> Hijos sin errores graves." }
} else {
    Write-Output ">> No se encontraron dispositivos hijo (el padre sigue sin enumerar)."
}
Write-Output ""

# ------------------------------------------------------------
# 3) HP Hotkey Support UWP (servicio y software component)
# ------------------------------------------------------------
Write-Output "--- HP Hotkey Support UWP ---"
$svc = Get-Service 'HotKeyServiceUWP' -ErrorAction SilentlyContinue
if ($svc) {
    Write-Output ("Servicio HotKeyServiceUWP: {0} | Inicio: {1}" -f $svc.Status, $svc.StartType)
}
$sw = Get-PnpDevice | Where-Object { $_.InstanceId -match 'HPHOTKEYSUPPORTUWP' } -ErrorAction SilentlyContinue
if ($sw) {
    Write-Output ("Componente SWD: {0} | {1}" -f $sw.Status, $sw.FriendlyName)
}
$proc = Get-Process 'HotKeyServiceUWP' -ErrorAction SilentlyContinue
if ($proc) { Write-Output (">> Proceso activo (PID {0})" -f $proc.Id) } else { Write-Output ">> Proceso NO activo" }
Write-Output ""

# ------------------------------------------------------------
# 4) HP Support Assistant (AppX)
# ------------------------------------------------------------
Write-Output "--- HP Support Assistant ---"
$hsa = Get-AppxPackage -Name 'AD2F1837.HPSupportAssistant' -ErrorAction SilentlyContinue
if ($hsa) {
    Write-Output ("Paquete: {0} | Estado: {1}" -f $hsa.PackageFullName, $hsa.Status)
    $procHsa = Get-Process | Where-Object { $_.Name -match 'HPSA|SupportAssistant' }
    if ($procHsa) { Write-Output ">> Proceso activo" } else { Write-Output ">> Sin proceso activo (normal si esta cerrado)" }
} else {
    Write-Output ">> Paquete no encontrado"
}
Write-Output ""

# ------------------------------------------------------------
# 5) Servicios de activacion UWP (referencia)
# ------------------------------------------------------------
Write-Output "--- Servicios AppX/UWP ---"
Get-Service AppXSvc,ClipSVC,InstallService,StateRepository -ErrorAction SilentlyContinue |
    Select-Object Name, Status, StartType | Format-Table -AutoSize

# ------------------------------------------------------------
# 6) Resumen final
# ------------------------------------------------------------
Write-Output "============================================================"
if ($elan -and $elan.Status -eq 'OK') {
    Write-Output " RESULTADO: ELAN2513 OK - los hotkeys deberian funcionar."
    Write-Output " Prueba las teclas Fn+F1..F12 (brillo, volumen)."
} else {
    Write-Output " RESULTADO: ELAN2513 sigue en error."
    Write-Output " Acciones: 1) Apagado completo real (shutdown /s /f /t 0)"
    Write-Output "           2) Reinstalar sp168736.exe (HP Hotkey Support)"
    Write-Output "           3) Revisar BIOS F10 > dispositivos I2C/HID"
}
Write-Output "============================================================"

Log "Fin de verificar-hotkeys.ps1 (ELAN2513: $(if($elan){$elan.Status}else{'no encontrado'}))"
