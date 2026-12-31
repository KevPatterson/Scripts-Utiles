# ============================================================
# verificar.ps1 - Verificacion de solo lectura (requiere Administrador)
# Comprueba el estado real del sistema frente a lo planificado y guarda
# el resultado en docs\verificacion-<fecha>.txt
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"
. "$PSScriptRoot\datos-energia.ps1"

$comp = 'verificar'
Assert-Admin $comp

$salida = New-Object System.Collections.ArrayList
$script:ok = 0
$script:fallos = 0
$script:avisos = 0

function Out-Linea {
    param([string]$Texto = '')
    Write-Host $Texto
    [void]$salida.Add($Texto)
}
function Check {
    param([string]$Descripcion, [bool]$Condicion, [string]$Detalle = '')
    if ($Condicion) { $script:ok++; $marca = 'OK  ' }
    else { $script:fallos++; $marca = 'FALLO' }
    Out-Linea ("[{0}] {1} {2}" -f $marca, $Descripcion, $Detalle)
}
function Info {
    param([string]$Texto)
    $script:avisos++
    Out-Linea ("[INFO ] " + $Texto)
}

Out-Linea ("VERIFICACION - " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Out-Linea ("Equipo: " + $env:COMPUTERNAME + " / Usuario: " + $env:USERNAME)
Out-Linea ''

# ================= 1) ENERGIA =================
Out-Linea '===== 1) PLAN DE ENERGIA ====='
$estado = Get-Estado
$scheme = if ($estado.ContainsKey('SchemeGuid')) { [string]$estado['SchemeGuid'] } else { '' }
$activoTxt = (& powercfg.exe /getactivescheme 2>&1) -join ' '
$mAct = [regex]::Match($activoTxt, '[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}')
$activo = if ($mAct.Success) { $mAct.Value } else { '' }
Out-Linea ("Plan personalizado (estado.json): " + $scheme)
Out-Linea ("Plan activo: " + $activo + "  |  " + $activoTxt.Trim())
Check 'Plan personalizado activo' ($scheme -ne '' -and $activo -eq $scheme) ''
Out-Linea ''
Out-Linea ('{0,-58} {1,-10} {2,-10} {3,-6} {4}' -f 'Ajuste', 'AC real', 'DC real', 'Attr', 'Resultado')
$raizAjustes = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings'
foreach ($a in $AjustesEnergia) {
    $q = (& powercfg.exe /q $scheme $a.S $a.G 2>&1) -join "`n"
    $mAc = [regex]::Match($q, 'alterna actual:\s*(0x[0-9A-Fa-f]+)')
    $mDc = [regex]::Match($q, 'continua actual:\s*(0x[0-9A-Fa-f]+)')
    $vAc = if ($mAc.Success) { [Convert]::ToInt64($mAc.Groups[1].Value, 16) } else { -999 }
    $vDc = if ($mDc.Success) { [Convert]::ToInt64($mDc.Groups[1].Value, 16) } else { -999 }
    $clave = Join-Path $raizAjustes "$($a.S)\$($a.G)"
    $attr = $null
    if (Test-Path -Path $clave) { $attr = (Get-ItemProperty -Path $clave -Name Attributes -ErrorAction SilentlyContinue).Attributes }
    $bien = (($vAc -eq [int64]$a.AC) -and ($vDc -eq [int64]$a.DC) -and ($attr -eq 2))
    if ($bien) { $script:ok++ } else { $script:fallos++ }
    $res = if ($bien) { 'OK' } else { 'FALLO' }
    $nombreCorto = $a.N
    if ($nombreCorto.Length -gt 56) { $nombreCorto = $nombreCorto.Substring(0, 56) }
    Out-Linea ('{0,-58} {1,-10} {2,-10} {3,-6} {4}' -f $nombreCorto, $vAc, $vDc, $attr, $res)
}
Out-Linea ''

# ================= 2) REGISTRO =================
Out-Linea '===== 2) REGISTRO (GENERAL / JUEGOS / SEGURIDAD) ====='
$valoresEsperados = @(
    @{ C='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N='AllowTelemetry'; V=0 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; N='VisualFXSetting'; V=2 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; N='EnableTransparency'; V=0 },
    @{ C='HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; N='AllowNewsAndInterests'; V=0 },
    @{ C='HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem'; N='LongPathsEnabled'; V=1 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'; N='AllowDevelopmentWithoutDevLicense'; V=1 },
    @{ C='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; N='HiberbootEnabled'; V=0 },
    @{ C='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; N='DisablePagingExecutive'; V=1 },
    @{ C='HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'; N='Win32PrioritySeparation'; V=38 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; N='NetworkThrottlingIndex'; V=-1 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; N='SystemResponsiveness'; V=10 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; N='GPU Priority'; V=8 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; N='Priority'; V=6 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; N='Scheduling Category'; V='High' },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'; N='SFIO Priority'; V='High' },
    @{ C='HKCU:\Software\Microsoft\GameBar'; N='AllowAutoGameMode'; V=1 },
    @{ C='HKCU:\Software\Microsoft\GameBar'; N='AutoGameModeEnabled'; V=1 },
    @{ C='HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; N='HwSchMode'; V=2 },
    @{ C='HKCU:\System\GameConfigStore'; N='GameDVR_Enabled'; V=0 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; N='AppCaptureEnabled'; V=0 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; N='HistoricalCaptureEnabled'; V=0 },
    @{ C='HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; N='AllowGameDVR'; V=0 },
    @{ C='HKCU:\Software\AMD\DVR'; N='DvrEnabled'; V=0 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\AppHost'; N='EnableWebContentEvaluation'; V=1 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer'; N='SmartScreenEnabled'; V='Warn' },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; N='NoDriveTypeAutoRun'; V=255 },
    @{ C='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'; N='NoAutorun'; V=1 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; N='NoDriveTypeAutoRun'; V=255 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'; N='NoAutorun'; V=1 },
    @{ C='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers'; N='DisableAutoplay'; V=1 },
    @{ C='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; N='EnableMulticast'; V=0 },
    @{ C='HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging'; N='EnableScriptBlockLogging'; V=1 },
    @{ C='HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging'; N='EnableModuleLogging'; V=1 },
    @{ C='HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames'; N='*'; V='*' },
    @{ C='HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'; N='EnableAutoDoh'; V=2 }
)
foreach ($v in $valoresEsperados) {
    $real = $null
    try { $real = (Get-ItemProperty -Path $v.C -Name $v.N -ErrorAction Stop).($v.N) } catch { }
    $coincide = ("$real" -eq "$($v.V)")
    # Un REG_DWORD -1 (0xFFFFFFFF) se puede leer como entero sin signo 4294967295
    if (($v.V -eq -1) -and (("$real" -eq '4294967295') -or ("$real" -eq '0xffffffff'))) { $coincide = $true }
    Check ("{0}\{1} = {2}" -f $v.C.Replace('HKEY_LOCAL_MACHINE', 'HKLM').Replace('HKEY_CURRENT_USER', 'HKCU'), $v.N, $v.V) $coincide ("(real: $real)")
}
Out-Linea ''

# ================= 3) SERVICIOS E INICIO =================
Out-Linea '===== 3) SERVICIOS E INICIO ====='
foreach ($s in 'DiagTrack', 'HP Comm Recover', 'HPAudioAnalytics', 'LanWlanWwanSwitchingServiceUWP') {
    $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$s'" -ErrorAction SilentlyContinue
    if ($svc) { Check "Servicio '$s' en Manual" ($svc.StartMode -eq 'Manual') "(StartMode=$($svc.StartMode), State=$($svc.State))" }
    else { Info "Servicio '$s' no existe" }
}
$runProps = @()
if (Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run') { $runProps = @((Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').Property | Where-Object { $_ -notlike 'PS*' }) }
Check 'Inicio HKCU: Proton VPN eliminado' (($runProps -notcontains 'Proton VPN')) "(Run actual: $($runProps -join ', '))"
Check 'Inicio HKCU: MicrosoftEdgeAutoLaunch eliminado' (-not (@($runProps | Where-Object { $_ -like 'MicrosoftEdgeAutoLaunch_*' }).Count -gt 0)) ''
Check 'Inicio HKCU: OneDrive conservado' ($runProps -contains 'OneDrive') ''
Out-Linea ''

# ================= 4) DEFENDER =================
Out-Linea '===== 4) DEFENDER Y SEGURIDAD ====='
try {
    $mp = Get-MpPreference -ErrorAction Stop
    Check 'Defender Proteccion de red en bloqueo' ([int]$mp.EnableNetworkProtection -eq 1) "(real: $($mp.EnableNetworkProtection))"
    Check 'Defender PUA en bloqueo' ([int]$mp.PUAProtection -eq 1) "(real: $($mp.PUAProtection))"
    Check 'Defender analisis de USB habilitado' (-not [bool]$mp.DisableRemovableDriveScanning) "(Deshabilitado=$($mp.DisableRemovableDriveScanning))"
    Check 'Defender analisis de correo habilitado' (-not [bool]$mp.DisableEmailScanning) "(Deshabilitado=$($mp.DisableEmailScanning))"
    $ids = @($mp.AttackSurfaceReductionRules_Ids | Where-Object { $_ })
    $acts = @($mp.AttackSurfaceReductionRules_Actions)
    $enBloqueo = @($acts | Where-Object { [int]$_ -eq 1 }).Count
    Check 'Reglas ASR activas (11) y en bloqueo' (($ids.Count -eq 11) -and ($enBloqueo -eq 11)) "(reglas=$($ids.Count), en bloqueo=$enBloqueo, acciones=$($acts -join ','))"
    $cs = Get-MpComputerStatus
    Info ("Defender: Antivirus=$($cs.AntivirusEnabled) TiempoReal=$($cs.RealTimeProtectionEnabled) Tamper=$($cs.IsTamperProtected) Nube=$($cs.MAPSReporting) Firma=$($cs.AntivirusSignatureVersion)")
} catch { Check 'Consultar Defender' $false $_.Exception.Message }
try {
    $sc = Get-SmbClientConfiguration
    $ss = Get-SmbServerConfiguration
    Check 'SMB cliente: firma requerida' ([bool]$sc.RequireSecuritySignature) ''
    Check 'SMB cliente: acceso invitado inseguro desactivado' (-not [bool]$sc.EnableInsecureGuestLogons) ''
    Check 'SMB servidor: firma requerida y activada' ([bool]$ss.RequireSecuritySignature -and [bool]$ss.EnableSecuritySignature) ''
} catch { Check 'Consultar SMB' $false $_.Exception.Message }
foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer') {
    $a1 = (Get-ItemProperty -Path $k -Name NoDriveTypeAutoRun -ErrorAction SilentlyContinue).NoDriveTypeAutoRun
    $a2 = (Get-ItemProperty -Path $k -Name NoAutorun -ErrorAction SilentlyContinue).NoAutorun
    Check "AutoRun bloqueado en $k" (($a1 -eq 255) -and ($a2 -eq 1)) "(NoDriveTypeAutoRun=$a1, NoAutorun=$a2)"
}
Out-Linea ''

# ================= 5) RED =================
Out-Linea '===== 5) RED ====='
function Get-PropValorV {
    param([string]$Adaptador, [string]$Keyword)
    $p = Get-NetAdapterAdvancedProperty -Name $Adaptador -RegistryKeyword $Keyword -ErrorAction SilentlyContinue
    if (-not $p) { return $null }
    return [string](@($p.RegistryValue) | Select-Object -First 1)
}
$w = Get-NetAdapter -Name 'Wi-Fi' -ErrorAction SilentlyContinue
if ($w) {
    Check 'Wi-Fi RegROAMSensitiveLevel = 80' ((Get-PropValorV 'Wi-Fi' 'RegROAMSensitiveLevel') -eq '80') "(real: $(Get-PropValorV 'Wi-Fi' 'RegROAMSensitiveLevel'))"
    Check 'Wi-Fi *WakeOnMagicPacket = 0' ((Get-PropValorV 'Wi-Fi' '*WakeOnMagicPacket') -eq '0') "(real: $(Get-PropValorV 'Wi-Fi' '*WakeOnMagicPacket'))"
    Check 'Wi-Fi *WakeOnPattern = 0' ((Get-PropValorV 'Wi-Fi' '*WakeOnPattern') -eq '0') "(real: $(Get-PropValorV 'Wi-Fi' '*WakeOnPattern'))"
    Check 'Wi-Fi WakeOnDisconnect = 0' ((Get-PropValorV 'Wi-Fi' 'WakeOnDisconnect') -eq '0') "(real: $(Get-PropValorV 'Wi-Fi' 'WakeOnDisconnect'))"
    Info ("Wi-Fi conservados: PreferBand=$(Get-PropValorV 'Wi-Fi' 'PreferBand') TxPwrLevel=$(Get-PropValorV 'Wi-Fi' 'TxPwrLevel') HTMode=$(Get-PropValorV 'Wi-Fi' 'HTMode') WirelessMode=$(Get-PropValorV 'Wi-Fi' 'WirelessMode')")
}
$e = Get-NetAdapter -Name 'Ethernet' -ErrorAction SilentlyContinue
if ($e) {
    Check 'Ethernet *WakeOnMagicPacket = 0' ((Get-PropValorV 'Ethernet' '*WakeOnMagicPacket') -eq '0') "(real: $(Get-PropValorV 'Ethernet' '*WakeOnMagicPacket'))"
    Check 'Ethernet *WakeOnPattern = 0' ((Get-PropValorV 'Ethernet' '*WakeOnPattern') -eq '0') "(real: $(Get-PropValorV 'Ethernet' '*WakeOnPattern'))"
    Check 'Ethernet WakeOnLinkChange = 0' ((Get-PropValorV 'Ethernet' 'WakeOnLinkChange') -eq '0') "(real: $(Get-PropValorV 'Ethernet' 'WakeOnLinkChange'))"
}
foreach ($nombreAd in 'Wi-Fi', 'Ethernet') {
    if (-not (Get-NetAdapter -Name $nombreAd -ErrorAction SilentlyContinue)) { continue }
    $claveClase = Get-ClaseAdaptadorClave -NombreAdaptador $nombreAd
    $pnp = $null
    if ($claveClase) { $pnp = (Get-ItemProperty -Path $claveClase -Name PnPCapabilities -ErrorAction SilentlyContinue).PnPCapabilities }
    Check "$nombreAd : 'Permitir que el equipo apague este dispositivo' desactivado (PnPCapabilities=24)" ($pnp -eq 24) "(clave: $claveClase; real: $pnp)"
    $pmi = $null
    try { $pmi = Get-NetAdapterPowerManagement -Name $nombreAd -ErrorAction Stop } catch { }
    if ($pmi) { Info "$nombreAd : AllowComputerToTurnOffDevice via cmdlet = $($pmi.AllowComputerToTurnOffDevice) (puede tardar en reflejarse hasta reiniciar el adaptador)" }
}
$armados = @((& powercfg.exe /devicequery wake_armed 2>&1) | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -and ($_ -notmatch '^(NINGUNO|NONE|Ninguno)$') })
Check 'Reactivacion por red desarmada (wake_armed sin NIC)' (@($armados | Where-Object { $_ -match 'Realtek|Wi-Fi|Ethernet' }).Count -eq 0) "(wake_armed: $($armados -join '; '))"
$ipE = Get-NetIPAddress -InterfaceAlias 'Ethernet' -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254*' }
$dnsE = (Get-DnsClientServerAddress -InterfaceAlias 'Ethernet' -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses
Check 'Ethernet conserva IP 192.168.45.123 y DNS 192.168.33.13' (($ipE.IPAddress -contains '192.168.45.123') -and ($dnsE -contains '192.168.33.13')) "(IP: $($ipE.IPAddress -join ',') / DNS: $($dnsE -join ','))"
$tcpH = (& netsh.exe int tcp show heuristics 2>&1) -join "`n"
$tcpG = (& netsh.exe int tcp show global 2>&1) -join "`n"
Check 'TCP heuristics deshabilitadas' (-not ($tcpH -match 'Heur[^\r\n]*:\s*enabled')) ''
Check 'TCP RSS habilitado' (-not ($tcpG -match 'escalado de lado de recepci[^\r\n]*:\s*disabled')) ''
Check 'TCP autotuning normal' ($tcpG -match 'ajuste autom[^\r\n]*:\s*normal') ''
$doh1 = (& netsh.exe dns show encryption 'server=1.1.1.1' 2>&1) -join "`n"
$doh9 = (& netsh.exe dns show encryption 'server=9.9.9.9' 2>&1) -join "`n"
Check 'DoH plantilla 1.1.1.1 presente' ($doh1 -match 'cloudflare-dns\.com') ''
Check 'DoH plantilla 9.9.9.9 presente' ($doh9 -match 'dns\.quad9\.net') ''
Out-Linea ''

# ================= 6) POSTURA / PENDIENTES =================
Out-Linea '===== 6) POSTURA DE SEGURIDAD Y NOTAS ====='
try { $sb = Confirm-SecureBootUEFI; Info "Secure Boot UEFI: $sb" } catch { Info "Secure Boot UEFI: no disponible ($($_.Exception.Message))" }
try {
    $bl = Get-BitLockerVolume -MountPoint 'C:' -ErrorAction Stop
    Info "BitLocker C: ProtectionStatus=$($bl.ProtectionStatus) EncryptionPercentage=$($bl.EncryptionPercentage)"
} catch { Info "BitLocker C: no se pudo consultar ($($_.Exception.Message))" }
try {
    $dg = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard -ErrorAction Stop
    Info "VBS/HVCI: VirtualizationBasedSecurityStatus=$($dg.VirtualizationBasedSecurityStatus) SecurityServicesRunning=$((@($dg.SecurityServicesRunning)) -join ',')"
} catch { Info "VBS: no se pudo consultar" }
try { $tpm = Get-Tpm; Info "TPM: Present=$($tpm.TpmPresent) Ready=$($tpm.TpmReady)" } catch { Info 'TPM: no se pudo consultar' }
$pend = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
Info "Reinicio pendiente (Windows Update): $pend ; HAGS y propiedades NIC requieren reiniciar si aun no se ha hecho."
$boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
Info "Ultimo arranque: $boot"

Out-Linea ''
Out-Linea ("RESULTADO: OK=$($script:ok)  FALLOS=$($script:fallos)  INFO=$($script:avisos)")

$docDir = Join-Path $script:Base 'docs'
if (-not (Test-Path $docDir)) { New-Item -ItemType Directory -Path $docDir -Force | Out-Null }
$outFile = Join-Path $docDir ("verificacion-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".txt")
Set-Content -Path $outFile -Value $salida -Encoding UTF8
Write-Log $comp "Verificacion guardada en $outFile (OK=$($script:ok) FALLOS=$($script:fallos))"
