# ============================================================
# aplicar-red.ps1 - Red: Wi-Fi/Ethernet, energia de NIC, TCP y DoH
# NO cambia direcciones IP ni servidores DNS (Ethernet estatica, Wi-Fi DHCP).
# Los cambios de propiedades del adaptador se aplican sin reiniciar el
# adaptador (-NoRestart); algunos requieren reinicio del equipo.
# ============================================================

. "$PSScriptRoot\lib-comun.ps1"

$comp = 'red'
Assert-Admin $comp
Write-Log $comp 'Inicio aplicar-red.ps1'

$script:RedFile = Join-Path $script:BaselineDir 'red.json'
$script:Red = Read-JsonFile $script:RedFile
if ($null -eq $script:Red) { $script:Red = @{} }
if (-not $script:Red.ContainsKey('Adaptadores')) { $script:Red['Adaptadores'] = @{} }
if (-not $script:Red.ContainsKey('PowerMgmt'))   { $script:Red['PowerMgmt'] = @{} }
if (-not $script:Red.ContainsKey('PnPClaves'))   { $script:Red['PnPClaves'] = @{} }
if (-not $script:Red.ContainsKey('DohAgregados')) { $script:Red['DohAgregados'] = @() }
if (-not $script:Red.ContainsKey('Tcp')) { $script:Red['Tcp'] = @{} }

function Save-Red {
    Write-JsonFile $script:RedFile $script:Red
}

function Get-PropValor {
    param([string]$Adaptador, [string]$Keyword)
    $p = Get-NetAdapterAdvancedProperty -Name $Adaptador -RegistryKeyword $Keyword -ErrorAction SilentlyContinue
    if (-not $p) { return $null }
    return [string](@($p.RegistryValue) | Select-Object -First 1)
}

function Set-PropAdaptador {
    param([string]$Adaptador, [string]$Keyword, [string]$Valor)
    $actual = Get-NetAdapterAdvancedProperty -Name $Adaptador -RegistryKeyword $Keyword -ErrorAction SilentlyContinue
    if (-not $actual) {
        Write-Log $comp "AVISO: $Adaptador no tiene la propiedad '$Keyword'; se omite."
        return
    }
    $vAct = Get-PropValor -Adaptador $Adaptador -Keyword $Keyword
    if (-not $script:Red['Adaptadores'].ContainsKey($Adaptador)) { $script:Red['Adaptadores'][$Adaptador] = @{} }
    if (-not $script:Red['Adaptadores'][$Adaptador].ContainsKey($Keyword)) {
        $script:Red['Adaptadores'][$Adaptador][$Keyword] = $vAct
        Save-Red
    }
    if ($vAct -eq $Valor) {
        Write-Log $comp "$Adaptador\$Keyword ya vale $Valor"
        return
    }
    try {
        Set-NetAdapterAdvancedProperty -Name $Adaptador -RegistryKeyword $Keyword -RegistryValue $Valor -NoRestart -ErrorAction Stop | Out-Null
        $nuevo = Get-PropValor -Adaptador $Adaptador -Keyword $Keyword
        Write-Log $comp "$Adaptador\$Keyword : $vAct -> $nuevo (aplicar tras reiniciar)"
    } catch {
        Write-Log $comp "AVISO: no se pudo cambiar $Adaptador\$Keyword a $Valor : $($_.Exception.Message)"
    }
}

function Set-EnergiaAdaptador {
    param([string]$Nombre)
    $claveClase = Get-ClaseAdaptadorClave -NombreAdaptador $Nombre
    if (-not $claveClase) {
        Write-Log $comp "AVISO: no se encontro la clave de clase de $Nombre; no se aplica PnPCapabilities."
        return
    }
    if (-not $script:Red['PnPClaves'].ContainsKey($Nombre)) {
        $pnp = $null
        try {
            $itemClase = Get-Item -Path $claveClase
            if ($itemClase.Property -contains 'PnPCapabilities') { $pnp = $itemClase.GetValue('PnPCapabilities') }
        } catch { }
        $script:Red['PnPClaves'][$Nombre] = @{ Clave = $claveClase; Existia = ($null -ne $pnp); Valor = $pnp }
        Save-Red
    }
    # PnPCapabilities = 24 (0x18): desmarca "Permitir que el equipo apague este dispositivo
    # para ahorrar energia" y deshabilita el wake por el adaptador (valor documentado por Microsoft).
    # El cmdlet Disable-NetAdapterPowerManagement no cambia esta casilla; solo las cargas
    # de NDIS (ARP/NS offload), por eso se usa el valor de registro.
    Set-RegValor -Clave $claveClase -Nombre 'PnPCapabilities' -Valor 24 -Tipo DWord -Componente $comp
    Write-Log $comp "${Nombre}: 'Permitir que el equipo apague este dispositivo' DESACTIVADO (PnPCapabilities=24; aplicar tras reiniciar)"
}

# ---------- 1) Wi-Fi Realtek RTL8822CE ----------
if (Get-NetAdapter -Name 'Wi-Fi' -ErrorAction SilentlyContinue) {
    # Roaming mas conservador (3. Medium-Low = 80) para no saltar de AP con mala senal
    Set-PropAdaptador -Adaptador 'Wi-Fi' -Keyword 'RegROAMSensitiveLevel' -Valor '80'
    # Sin reactivacion por WoWLAN desde la red (menos consumo y superficie de ataque)
    Set-PropAdaptador -Adaptador 'Wi-Fi' -Keyword '*WakeOnMagicPacket' -Valor '0'
    Set-PropAdaptador -Adaptador 'Wi-Fi' -Keyword '*WakeOnPattern' -Valor '0'
    if (Get-NetAdapterAdvancedProperty -Name 'Wi-Fi' -RegistryKeyword 'WakeOnDisconnect' -ErrorAction SilentlyContinue) {
        Set-PropAdaptador -Adaptador 'Wi-Fi' -Keyword 'WakeOnDisconnect' -Valor '0'
    }
    Set-EnergiaAdaptador -Nombre 'Wi-Fi'
    # Se conservan PreferBand=2 (5G primero), TxPwrLevel=0 (maxima), HTMode=4 (VHT) y WirelessMode=7
    Write-Log $comp "Wi-Fi propiedades conservadas: PreferBand=$(Get-PropValor 'Wi-Fi' 'PreferBand') TxPwrLevel=$(Get-PropValor 'Wi-Fi' 'TxPwrLevel') HTMode=$(Get-PropValor 'Wi-Fi' 'HTMode') WirelessMode=$(Get-PropValor 'Wi-Fi' 'WirelessMode')"
} else {
    Write-Log $comp 'AVISO: adaptador Wi-Fi no encontrado.'
}

# ---------- 2) Ethernet Realtek USB FE ----------
if (Get-NetAdapter -Name 'Ethernet' -ErrorAction SilentlyContinue) {
    Set-PropAdaptador -Adaptador 'Ethernet' -Keyword '*WakeOnMagicPacket' -Valor '0'
    Set-PropAdaptador -Adaptador 'Ethernet' -Keyword '*WakeOnPattern' -Valor '0'
    Set-PropAdaptador -Adaptador 'Ethernet' -Keyword 'WakeOnLinkChange' -Valor '0'
    Set-EnergiaAdaptador -Nombre 'Ethernet'
    Write-Log $comp 'Ethernet: IP/DNS estaticos NO modificados.'
} else {
    Write-Log $comp 'AVISO: adaptador Ethernet no encontrado.'
}

# ---------- 2b) Reactivacion por dispositivo (wake_armed) ----------
# PnPCapabilities=24 no impide por si solo que un adaptador quede "armado" para
# reactivar el equipo; powercfg /devicedisablewake lo saca de wake_armed.
# La linea base (WakeArmed) se guarda solo la primera vez que se toca.
function Get-DispositivosWakeArmed {
    $out = @()
    $txt = (& powercfg.exe /devicequery wake_armed 2>&1) -join "`n"
    foreach ($linea in ($txt -split "`r?`n")) {
        $l = $linea.Trim()
        if ($l -and ($l -notmatch '^(NINGUNO|NONE|Ninguno)$')) { $out += $l }
    }
    return @($out)
}
$armados = @(Get-DispositivosWakeArmed)
if (-not $script:Red.ContainsKey('WakeArmed')) {
    $script:Red['WakeArmed'] = @($armados)
    Save-Red
}
if ($armados.Count -eq 0) {
    Write-Log $comp 'Reactivacion por dispositivo: ningun dispositivo armado (wake_armed vacio)'
} else {
    foreach ($dev in $armados) {
        $res = (& powercfg.exe /devicedisablewake $dev 2>&1) -join ' '
        if ($LASTEXITCODE -eq 0) {
            Write-Log $comp "Reactivacion por dispositivo deshabilitada: $dev"
        } else {
            Write-Log $comp "AVISO: no se pudo deshabilitar reactivacion de $dev : $res"
        }
    }
}

# ---------- 3) TCP (solo verificar y corregir si hiciera falta) ----------
$tcpGlobal = (& netsh.exe int tcp show global 2>&1) -join "`n"
$tcpHeur   = (& netsh.exe int tcp show heuristics 2>&1) -join "`n"
if (-not $script:Red['Tcp'].ContainsKey('Global')) { $script:Red['Tcp']['Global'] = $tcpGlobal; Save-Red }
if (-not $script:Red['Tcp'].ContainsKey('Heuristics')) { $script:Red['Tcp']['Heuristics'] = $tcpHeur; Save-Red }

if ($tcpHeur -match 'Heur[^\r\n]*:\s*enabled') {
    & netsh.exe int tcp set heuristics disabled | Out-Null
    Write-Log $comp 'TCP heuristics: estaban habilitadas -> deshabilitadas'
} else {
    Write-Log $comp 'TCP heuristics: ya estaban deshabilitadas'
}
if ($tcpGlobal -match 'escalado de lado de recepci[^\r\n]*:\s*disabled') {
    & netsh.exe int tcp set global rss=enabled | Out-Null
    Write-Log $comp 'TCP RSS: estaba deshabilitado -> habilitado'
} else {
    Write-Log $comp 'TCP RSS: ya estaba habilitado'
}
$tcpGlobal2 = (& netsh.exe int tcp show global 2>&1) -join "`n"
if ($tcpGlobal2 -match 'ajuste autom[^\r\n]*:\s*normal') { Write-Log $comp 'TCP autotuning: normal' }

# ---------- 4) DNS sobre HTTPS (plantillas) sin cambiar servidores DNS ----------
function Ensure-Doh {
    param([string]$Servidor, [string]$Plantilla, [string]$Marca)
    $out = (& netsh.exe dns show encryption "server=$Servidor" 2>&1) -join "`n"
    if ($out -match [regex]::Escape($Marca)) {
        Write-Log $comp "DoH $Servidor : plantilla ya presente ($Marca)"
        return
    }
    $res = (& netsh.exe dns add encryption "server=$Servidor" "dohtemplate=$Plantilla" 'autoupgrade=yes' 'udpfallback=no' 2>&1) -join ' '
    if ($LASTEXITCODE -eq 0) {
        $lista = @($script:Red['DohAgregados'])
        $lista += $Servidor
        $script:Red['DohAgregados'] = @($lista | Select-Object -Unique)
        Save-Red
        Write-Log $comp "DoH $Servidor : plantilla agregada ($Plantilla)"
    } else {
        Write-Log $comp "AVISO DoH $Servidor : $res"
    }
}
Ensure-Doh -Servidor '1.1.1.1' -Plantilla 'https://cloudflare-dns.com/dns-query' -Marca 'cloudflare-dns.com'
Ensure-Doh -Servidor '9.9.9.9' -Plantilla 'https://dns.quad9.net/dns-query' -Marca 'dns.quad9.net'
Set-RegValor -Clave 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters' -Nombre 'EnableAutoDoh' -Valor 2 -Tipo DWord -Componente $comp

Write-Log $comp 'Servidores DNS e IP NO modificados (Ethernet 192.168.45.123 / DNS 192.168.33.13; Wi-Fi DHCP).'
Write-Log $comp 'Fin aplicar-red.ps1'
