# quitar-texto-nombre

Script de PowerShell para eliminar una cadena de texto del nombre de los archivos de un directorio. Está pensado para limpiezas rápidas de nombres (por ejemplo, quitar etiquetas como `[Audio Latino]`, `1080p`, `[WEB-DL]`, etc.).

## Archivo

- `quitar_texto_nombre.ps1`

## Requisitos

- Windows con PowerShell 5.1 o superior.
- Permisos de lectura/escritura sobre el directorio y los archivos a renombrar.

## Sintaxis

```powershell
.\quitar_texto_nombre.ps1 [[-Directorio] <string>] [[-Texto] <string>] [-Recurse] [-WhatIf] [-Help]
```

## Parámetros

| Parámetro | Tipo | Valor por defecto | Descripción |
|---|---|---|---|
| `-Directorio` | `string` | Directorio actual (`Get-Location`) | Carpeta donde se buscan los archivos. |
| `-Texto` | `string` | `[Audio Latino]` | Texto literal a eliminar del nombre del archivo. No puede estar vacío ni contener solo espacios. |
| `-Recurse` | `switch` | No | Incluye subcarpetas en la búsqueda. |
| `-WhatIf` | `switch` | No | Simula la operación y muestra qué se renombraría, sin cambiar archivos. |
| `-Help` | `switch` | No | Muestra la ayuda integrada y termina. |

También se puede usar la ayuda nativa de PowerShell:

```powershell
Get-Help .\quitar_texto_nombre.ps1 -Full
```

## Ejemplos

```powershell
# 1) Caso por defecto: elimina "[Audio Latino]" en la carpeta actual
.\quitar_texto_nombre.ps1

# 2) Elimina otro texto literal
.\quitar_texto_nombre.ps1 -Texto "[Audio Castellano]"

# 3) Trabaja sobre otra carpeta
.\quitar_texto_nombre.ps1 -Directorio "C:\Series\Temporada 1" -Texto "1080p"

# 4) Incluye subcarpetas y simula primero
.\quitar_texto_nombre.ps1 -Recurse -WhatIf

# 5) Combinación completa
.\quitar_texto_nombre.ps1 -Directorio "D:\Peliculas" -Texto "[WEBDL]" -Recurse -WhatIf
```

## Cómo funciona

1. Valida que `-Texto` no esté vacío.
2. Valida que `-Directorio` exista, sea accesible y sea una carpeta.
3. Escapa el texto con `[regex]::Escape()` para tratarlo como literal (los corchetes, paréntesis, puntos, etc. no se interpretan como regex).
4. Busca archivos (recursivo o no, según `-Recurse`) cuyo nombre contenga el texto.
5. Para cada coincidencia:
   - elimina el texto;
   - colapsa espacios dobles;
   - recorta espacios al inicio y al final;
   - omite el archivo si el nombre no cambia;
   - omite y reporta error si ya existe un archivo con el nombre destino;
   - renombra con `Rename-Item -LiteralPath`.
6. Muestra un resumen con cantidad de renombrados y errores.

## Comportamiento ante errores

- Si el directorio no existe o no hay permisos, muestra el error y termina con código de salida `1`.
- Si no hay coincidencias, informa y termina con código `0`.
- Si un archivo destino ya existe, no lo sobrescribe: lo marca como error y continúa con los demás.
- Si falla un renombrado puntual, lo reporta y continúa.

## Recomendación de uso seguro

Ejecute primero con `-WhatIf` para confirmar el resultado, especialmente cuando use `-Recurse`:

```powershell
.\quitar_texto_nombre.ps1 -Directorio "D:\Videos" -Texto "[Audio Latino]" -Recurse -WhatIf
```
