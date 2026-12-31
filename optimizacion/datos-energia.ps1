# ============================================================
# datos-energia.ps1 - Tabla unica de ajustes de energia
# La usan aplicar-energia.ps1 y verificar.ps1.
# Campos: S=subgrupo, Sub=nombre, G=ajuste, N=descripcion, AC=valor enchufado, DC=valor bateria
# Todos los ajustes de esta tabla se hacen visibles en el Panel de control
# (Attributes=2 en HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings).
# ============================================================

$AjustesEnergia = @(
    # --- Procesador ---
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='893dee8e-2bef-41e0-89c6-b55d0929964c'; N='Estado minimo del procesador (%)'; AC=5; DC=5 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='bc5038f7-23e0-4960-96da-33abaf5935ec'; N='Estado maximo del procesador (%)'; AC=100; DC=100 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='be337238-0d82-4146-a960-4f3749d470c7'; N='Modo de mejora del rendimiento del procesador'; AC=2; DC=4 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; N='Directiva de preferencia de rendimiento de energia (EPP)'; AC=0; DC=100 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='36687f9e-e3a5-4dbf-b1dc-15eb381c6864'; N='EPP clase 1'; AC=0; DC=100 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='36687f9e-e3a5-4dbf-b1dc-15eb381c6865'; N='EPP clase 2'; AC=0; DC=100 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='94d3a615-a899-4ac5-ae2b-e4d8f634367f'; N='Directiva de refrigeracion del sistema (1=Activa, 0=Pasiva)'; AC=1; DC=0 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='0cc5b647-c1df-4637-891a-dec35c318583'; N='Minima detencion de nucleos de rendimiento (core parking min %)'; AC=100; DC=10 },
    @{ S='54533251-82be-4824-96c1-47b60b740d00'; Sub='Procesador'; G='ea062031-0e34-4ff1-9b6d-eb1059334028'; N='Maxima detencion de nucleos de rendimiento (core parking max %)'; AC=100; DC=100 },

    # --- Pantalla ---
    @{ S='7516b95f-f776-4464-8c53-06167f40cc99'; Sub='Pantalla'; G='3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'; N='Apagar la pantalla tras (segundos)'; AC=600; DC=240 },

    # --- Disco duro ---
    @{ S='0012ee47-9041-4b5d-9b77-535fba8b1442'; Sub='Disco duro'; G='6738e2c4-e8a5-4a42-b16a-e040e769756e'; N='Apagar disco duro tras (segundos)'; AC=0; DC=180 },

    # --- Suspender ---
    @{ S='238c9fa8-0aad-41ed-83f4-97be242c8f20'; Sub='Suspender'; G='29f6c1db-86da-48c5-9fdb-f2b67b1f44da'; N='Suspender tras (segundos)'; AC=0; DC=900 },
    @{ S='238c9fa8-0aad-41ed-83f4-97be242c8f20'; Sub='Suspender'; G='9d7815a6-7ee4-497e-8888-515a05f02364'; N='Hibernar tras (segundos)'; AC=0; DC=0 },
    @{ S='238c9fa8-0aad-41ed-83f4-97be242c8f20'; Sub='Suspender'; G='bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d'; N='Permitir temporizadores de reactivacion (0=Deshabilitar)'; AC=0; DC=0 },

    # --- USB ---
    @{ S='2a737441-1930-4402-8d77-b2bebba308a3'; Sub='USB'; G='48e6b7a6-50f5-4782-a5d4-53bb8f07e226'; N='Suspension selectiva de USB (0=Deshabilitada, 1=Habilitada)'; AC=0; DC=1 },

    # --- Adaptador inalambrico ---
    @{ S='19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'; Sub='Wi-Fi'; G='12bbebe6-58d6-4636-95bb-3217ef867c1a'; N='Modo de ahorro de energia inalambrica (0=Max rendimiento, 3=Max ahorro)'; AC=0; DC=3 },

    # --- PCI Express ---
    @{ S='501a4d13-42af-4429-9fd1-a8218c268e20'; Sub='PCI Express'; G='ee12f906-d277-404b-b6da-e5fa1a576df5'; N='Administracion de energia del estado de vinculos (ASPM)'; AC=0; DC=2 },

    # --- Botones de inicio/apagado y tapa ---
    @{ S='4f971e89-eebd-4455-a8de-9e59040e7347'; Sub='Botones y tapa'; G='5ca83367-6e45-459f-a27b-476b1d01c936'; N='Accion al cerrar la tapa (1=Suspender)'; AC=1; DC=1 },
    @{ S='4f971e89-eebd-4455-a8de-9e59040e7347'; Sub='Botones y tapa'; G='7648efa3-dd9c-4e3e-b566-50f929386280'; N='Accion del boton de encendido (1=Suspender)'; AC=1; DC=1 },

    # --- Multimedia ---
    @{ S='9596fb26-9850-41fd-ac3e-f7c3c00afd4b'; Sub='Multimedia'; G='03680956-93bc-4294-bba6-4e0f09bb717f'; N='Al compartir multimedia (1=Prevenir suspension, 0=Permitir)'; AC=1; DC=0 },
    @{ S='9596fb26-9850-41fd-ac3e-f7c3c00afd4b'; Sub='Multimedia'; G='34c7b99f-9a6d-4b3c-8dc7-b6693b78cef4'; N='Al reproducir video (0=Calidad, 2=Ahorro)'; AC=0; DC=2 },
    @{ S='9596fb26-9850-41fd-ac3e-f7c3c00afd4b'; Sub='Multimedia'; G='10778347-1370-4ee0-8bbd-33bdacaade49'; N='Compensacion de calidad de reproduccion de video (1=Rendimiento, 0=Ahorro)'; AC=1; DC=0 },

    # --- Bateria ---
    @{ S='e73a048d-bf27-4f12-9731-8b2076e8891f'; Sub='Bateria'; G='8183ba9a-e910-48da-8769-14ae6dc1170a'; N='Nivel de bateria baja (%)'; AC=10; DC=10 },
    @{ S='e73a048d-bf27-4f12-9731-8b2076e8891f'; Sub='Bateria'; G='9a66d8d7-4ff7-4ef9-b5a2-5a326ca2a469'; N='Nivel critico de bateria (%)'; AC=5; DC=5 },
    @{ S='e73a048d-bf27-4f12-9731-8b2076e8891f'; Sub='Bateria'; G='f3c5027d-cd16-4930-aa6b-90db844a8f00'; N='Nivel de bateria de reserva (%)'; AC=3; DC=3 },
    @{ S='e73a048d-bf27-4f12-9731-8b2076e8891f'; Sub='Bateria'; G='637ea02f-bbcb-4015-8e2c-a1c7b9c0b546'; N='Accion de nivel critico de bateria (2=Hibernar)'; AC=2; DC=2 },

    # --- AMD Power Slider ---
    @{ S='c763b4ec-0e50-4b6b-9bed-2b92a6ee884e'; Sub='AMD Power Slider'; G='7ec1751b-60ed-4588-afb5-9819d3d77d90'; N='Overlay (0=Ahorro bateria, 3=El mejor desempeno)'; AC=3; DC=0 },

    # --- AMD PowerPlay ---
    @{ S='f693fb01-e858-4f00-b20f-f30e12ac06d6'; Sub='AMD PowerPlay'; G='191f65b5-d45c-4a4f-8aae-1ab8bfd980e6'; N='Configuracion de AMD Powerplay (1=Max rendimiento, 0=Ahorro)'; AC=1; DC=0 }
)
