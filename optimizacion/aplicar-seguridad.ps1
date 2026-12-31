# ============================================================
# aplicar-seguridad.ps1 - Endurecimiento defensivo (ciber seguridad)
# - Defender: proteccion de red, PUA en bloqueo, analisis de USB/correo
# - Reglas ASR conservadoras en bloqueo
# - SmartScreen, AutoRun/AutoPlay, LLMNR, firma SMB, registro PowerShell
# NO desactiva Defender, firewall, VBS/HVCI, TPM ni virtualizacion.
# Todo cambio de Defender se respalda en backup\baseline\defender.json.
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"

$comp = 'seguridad'
Assert-Admin $comp
Write-Log $comp 'Inicio aplicar-seguridad.ps1'

$defFile = Join-Path $script:BaselineDir 'defender.json'
$smbFile = Join-Path $script:BaselineDir 'smb.json'

# ---------- 1) Linea base de Defender ----------
try {
    $mp = Get-MpPreference -ErrorAction Stop
} catch {
    throw "No se pudo consultar Get-MpPreference: $($_.Exception.Message)"
}
if (-not (Test-Path -Path $defFile)) {
    $defBase = @{
        EnableNetworkProtection      = [int]$mp.EnableNetworkProtection
        PUAProtection                = [int]$mp.PUAProtection
        DisableRemovableDriveScanning = [bool]$mp.DisableRemovableDriveScanning
        DisableEmailScanning         = [bool]$mp.DisableEmailScanning
        AsrIds                       = @($mp.AttackSurfaceReductionRules_Ids)
        AsrActions                   = @($mp.AttackSurfaceReductionRules_Actions)
    }
    Write-JsonFile $defFile $defBase
    Write-Log $comp "Linea base Defender guardada (NP=$($defBase.EnableNetworkProtection), PUA=$($defBase.PUAProtection), USBscanDeshab=$($defBase.DisableRemovableDriveScanning), EmailScanDeshab=$($defBase.DisableEmailScanning), ASR=$($defBase.AsrIds.Count))"
}

# ---------- 2) Preferencias de Defender ----------
function Invoke-MpAjuste {
    param([string]$Descripcion, [scriptblock]$Accion)
    try {
        & $Accion
        Write-Log $comp "Defender OK: $Descripcion"
    } catch {
        Write-Log $comp "AVISO Defender: no se pudo aplicar '$Descripcion': $($_.Exception.Message)"
    }
}

Invoke-MpAjuste 'Proteccion de red en bloqueo (EnableNetworkProtection)' { Set-MpPreference -EnableNetworkProtection Enabled -ErrorAction Stop }
Invoke-MpAjuste 'PUA en bloqueo (PUAProtection)' { Set-MpPreference -PUAProtection Enabled -ErrorAction Stop }
Invoke-MpAjuste 'Analisis de unidades extraibles habilitado (DisableRemovableDriveScanning=$false)' { Set-MpPreference -DisableRemovableDriveScanning $false -ErrorAction Stop }
Invoke-MpAjuste 'Analisis de correo habilitado (DisableEmailScanning=$false)' { Set-MpPreference -DisableEmailScanning $false -ErrorAction Stop }

# ---------- 3) Reglas ASR (solo bloqueo, conjunto conservador) ----------
$reglasAsr = @(
    @{ Id='BE9BA2D9-53EA-4CDC-84E5-9B1EEEE46550'; N='Contenido ejecutable de correo' },
    @{ Id='D4F940AB-401B-4EFC-AADC-AD5F3C50688A'; N='Procesos secundarios creados por Office' },
    @{ Id='3B576869-A4EC-4529-8536-B80A7769E899'; N='Contenido ejecutable de Office' },
    @{ Id='75668C1F-73B5-4CF0-BB93-3ECF5CB7CC84'; N='Inyeccion de codigo en Office' },
    @{ Id='92E97FA1-2EDF-4476-BDD6-9DD0B4DDDC7B'; N='Llamadas Win32 desde macros de Office' },
    @{ Id='7674BA52-37EB-4A4F-A9A1-F0F9A1619A2C'; N='Procesos secundarios creados por Adobe Reader' },
    @{ Id='D3E037E1-3EB8-44C8-A917-57927947596D'; N='JS/VBS descargados que lanzan ejecutables' },
    @{ Id='9E6C4E1F-7D60-472F-BA1A-A39EF669E4B2'; N='Robo de credenciales de LSASS' },
    @{ Id='B2B3F03D-6A65-4F7B-A9C7-1C7EF74A9BA4'; N='Procesos no confiables desde USB' },
    @{ Id='C1DB55AB-C21A-4637-BB3F-A12568109D35'; N='Proteccion avanzada contra ransomware' },
    @{ Id='56A863A9-875E-4185-98A7-B882C64B5CE5'; N='Controladores firmados vulnerables' }
)
$asrOk = 0
foreach ($r in $reglasAsr) {
    try {
        Add-MpPreference -AttackSurfaceReductionRules_Ids $r.Id -AttackSurfaceReductionRules_Actions Enabled -ErrorAction Stop
        $asrOk++
        Write-Log $comp "ASR bloqueo: $($r.N) [$($r.Id)]"
    } catch {
        Write-Log $comp "AVISO ASR: no se pudo activar '$($r.N)' [$($r.Id)]: $($_.Exception.Message)"
    }
}
Write-Log $comp "Reglas ASR en bloqueo activadas: $asrOk de $($reglasAsr.Count)"

# ---------- 4) SmartScreen ----------
Set-RegValor -Clave 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AppHost' -Nombre 'EnableWebContentEvaluation' -Valor 1 -Tipo DWord -Componente $comp
Set-RegValor -Clave 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' -Nombre 'SmartScreenEnabled' -Valor 'Warn' -Tipo String -Componente $comp

# ---------- 5) AutoRun / AutoPlay desactivados ----------
foreach ($base in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer') {
    Set-RegValor -Clave $base -Nombre 'NoDriveTypeAutoRun' -Valor 255 -Tipo DWord -Componente $comp
    Set-RegValor -Clave $base -Nombre 'NoAutorun' -Valor 1 -Tipo DWord -Componente $comp
}
Set-RegValor -Clave 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers' -Nombre 'DisableAutoplay' -Valor 1 -Tipo DWord -Componente $comp

# ---------- 6) LLMNR desactivado (evita resolucion de nombres por multicast) ----------
Set-RegValor -Clave 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' -Nombre 'EnableMulticast' -Valor 0 -Tipo DWord -Componente $comp

# ---------- 7) SMB: firma obligatoria y sin invitados inseguros ----------
try {
    $sc = Get-SmbClientConfiguration
    $ss = Get-SmbServerConfiguration
    if (-not (Test-Path -Path $smbFile)) {
        $smbBase = @{
            ClienteRequireSecuritySignature = [bool]$sc.RequireSecuritySignature
            ClienteEnableSecuritySignature  = [bool]$sc.EnableSecuritySignature
            ClienteInsecureGuestLogons      = [bool]$sc.EnableInsecureGuestLogons
            ServidorRequireSecuritySignature = [bool]$ss.RequireSecuritySignature
            ServidorEnableSecuritySignature  = [bool]$ss.EnableSecuritySignature
        }
        Write-JsonFile $smbFile $smbBase
    }
    Set-SmbClientConfiguration -RequireSecuritySignature $true -EnableSecuritySignature $true -EnableInsecureGuestLogons $false -Force -ErrorAction Stop | Out-Null
    Write-Log $comp 'SMB cliente: firma requerida y activada; acceso invitado inseguro desactivado'
    Set-SmbServerConfiguration -RequireSecuritySignature $true -EnableSecuritySignature $true -Force -ErrorAction Stop | Out-Null
    Write-Log $comp 'SMB servidor: firma requerida y activada'
} catch {
    Write-Log $comp "AVISO SMB: $($_.Exception.Message)"
}

# ---------- 8) Registro de PowerShell (ScriptBlock + Module) ----------
Set-RegValor -Clave 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging' -Nombre 'EnableScriptBlockLogging' -Valor 1 -Tipo DWord -Componente $comp
Set-RegValor -Clave 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging' -Nombre 'EnableModuleLogging' -Valor 1 -Tipo DWord -Componente $comp
Set-RegValor -Clave 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames' -Nombre '*' -Valor '*' -Tipo String -Componente $comp

# ---------- 9) Verificacion de preferencias aplicadas ----------
try {
    $mp2 = Get-MpPreference
    $asrIds2 = @($mp2.AttackSurfaceReductionRules_Ids)
    $asrAct2 = @($mp2.AttackSurfaceReductionRules_Actions)
    Write-Log $comp "Estado Defender tras aplicar: NP=$($mp2.EnableNetworkProtection) PUA=$($mp2.PUAProtection) USBscanDeshab=$($mp2.DisableRemovableDriveScanning) EmailScanDeshab=$($mp2.DisableEmailScanning) ASR=$($asrIds2.Count)"
    for ($i = 0; $i -lt $asrIds2.Count; $i++) {
        $act = if ($i -lt $asrAct2.Count) { $asrAct2[$i] } else { '?' }
        Write-Log $comp "  ASR activo: $($asrIds2[$i]) -> accion $act"
    }
} catch {
    Write-Log $comp "AVISO: no se pudo releer Get-MpPreference: $($_.Exception.Message)"
}

# ---------- 10) Postura de seguridad (solo informe) ----------
try { $sb = Confirm-SecureBootUEFI; Write-Log $comp "Secure Boot UEFI: $sb" } catch { Write-Log $comp "Secure Boot UEFI: no se pudo consultar ($($_.Exception.Message))" }
try {
    $bl = Get-BitLockerVolume -MountPoint 'C:' -ErrorAction Stop
    Write-Log $comp "BitLocker C: ProtectionStatus=$($bl.ProtectionStatus) EncryptionPercentage=$($bl.EncryptionPercentage) KeyProtector=$((@($bl.KeyProtector | ForEach-Object { $_.KeyProtectorType })) -join ',')"
} catch { Write-Log $comp "BitLocker C: no se pudo consultar ($($_.Exception.Message))" }
try { $tpm = Get-Tpm; Write-Log $comp "TPM: Present=$($tpm.TpmPresent) Ready=$($tpm.TpmReady) Enabled=$($tpm.TpmEnabled)" } catch { Write-Log $comp "TPM: no se pudo consultar ($($_.Exception.Message))" }
try {
    $dg = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard -ErrorAction Stop
    Write-Log $comp "VBS: SecurityServicesRunning=$((@($dg.SecurityServicesRunning)) -join ',') VirtualizationBasedSecurityStatus=$($dg.VirtualizationBasedSecurityStatus)"
} catch { Write-Log $comp "VBS: no se pudo consultar ($($_.Exception.Message))" }

Write-Log $comp 'Fin aplicar-seguridad.ps1'
