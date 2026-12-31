# Scripts Útiles

Colección de scripts de uso personal para Windows 11. Cada utilidad está separada en su propia carpeta y documentada con su propio `README.md`.

## Contenido del repositorio

| Carpeta | Script(s) principal(es) | Qué hace |
|---|---|---|
| [`descargar-musica/`](descargar-musica/) | `descargar-musica.ps1` | Descarga audio desde YouTube para una lista fija definida dentro del script, con deduplicación por ID y por nombre. |
| [`quitar-texto-nombre/`](quitar-texto-nombre/) | `quitar_texto_nombre.ps1` | Renombra archivos eliminando una cadena de texto literal del nombre (por defecto `[Audio Latino]`). |
| [`optimizacion/`](optimizacion/) | `aplicar-todo.ps1`, `verificar.ps1`, `revertir.ps1` | Conjunto de scripts para aplicar, verificar y revertir ajustes de energía, sistema, juegos, red y seguridad en un HP EliteBook 845 G7 (Windows 11) (Aplicable de igual manera a otras PCs, pero fue creado especificamente para este modelo). |

## Requisitos generales

- Sistema operativo: Windows 11 (los scripts fueron escritos y probados para ese entorno).
- Shell: PowerShell 5.1 (incluido en Windows). Algunos scripts también pueden ejecutarse en PowerShell más reciente, pero el objetivo del repositorio es PowerShell 5.1.
- Permisos: varios scripts requieren ejecución como Administrador (se indica en cada carpeta).
- Política de ejecución: si PowerShell bloquea la ejecución, usar `-ExecutionPolicy Bypass` solo para la invocación puntual, como se muestra en los ejemplos.

## Cómo usar este repositorio

1. Abra PowerShell.
2. Entre a la carpeta del script que necesita.
3. Lea el `README.md` de esa carpeta antes de ejecutar nada.
4. Revise rutas, listas y valores internos: algunos scripts contienen configuración fija pensada para mi equipo.
5. Ejecute primero una simulación o verificación cuando el script lo permita.

## Convenciones del repositorio

- Cada carpeta agrupa una utilidad independiente.
- Los artefactos de ejecución local (logs, estado, descargas, respaldos) no se versionan como parte de la utilidad salvo que tengan valor de documentación.
- `descargar-musica/` incluye su `AGENTS.md` dentro de la carpeta porque contiene instrucciones específicas de ese proyecto.

## Advertencia

Estos scripts modifican archivos, configuración del sistema o descargan contenido según el caso. Revise el código y ejecute bajo su propia responsabilidad, especialmente los scripts de `optimizacion/` (cambian registro, servicios, energía, red y configuración de Defender).
