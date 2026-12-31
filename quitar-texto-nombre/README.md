# quitar-texto-nombre

Script de PowerShell para eliminar una cadena de texto del nombre de los archivos de un directorio.

Por defecto elimina `[Audio Latino]`, pero acepta cualquier texto literal mediante el parámetro `-Texto`. Los caracteres especiales de expresiones regulares se escapan automáticamente, por lo que corchetes, paréntesis y símbolos similares se tratan como texto literal.

## Archivo

- `quitar_texto_nombre.ps1`

## Uso

```powershell
# Elimina "[Audio Latino]" en el directorio actual
.\quitar_texto_nombre.ps1

# Elimina otro texto
.\quitar_texto_nombre.ps1 -Texto "[Audio Castellano]"

# Indica un directorio específico
.\quitar_texto_nombre.ps1 -Directorio "C:\Series\Temporada 1" -Texto "1080p"

# Busca en subcarpetas y simula sin renombrar
.\quitar_texto_nombre.ps1 -Recurse -WhatIf

# Muestra la ayuda integrada
.\quitar_texto_nombre.ps1 -Help
```

## Parámetros

- `-Directorio`: directorio donde buscar. Por defecto, el directorio actual.
- `-Texto`: texto a eliminar del nombre. Por defecto, `[Audio Latino]`.
- `-Recurse`: incluye subcarpetas.
- `-WhatIf`: muestra qué se renombraría sin aplicar cambios.
- `-Help`: muestra la ayuda integrada.

## Comportamiento

- Usa rutas literales (`-LiteralPath`) para soportar nombres con caracteres especiales.
- Limpia espacios dobles y espacios al inicio/fin que queden tras eliminar el texto.
- Si el nuevo nombre ya existe, omite ese archivo y lo reporta como error.
- No renombra si el texto no produce cambios en el nombre.
