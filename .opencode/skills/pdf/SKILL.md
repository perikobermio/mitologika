---
name: Leer PDF
description: Extrae e interpreta el contenido de archivos PDF (texto, páginas, tablas y escaneos) usando Poppler en local cuando la herramienta read no puede leer PDF
---

# Leer PDF

Este proyecto tiene Poppler instalado en el `PATH`. La herramienta `read`
directa sobre un `.pdf` puede fallar si el modelo activo no acepta PDF como
entrada; usa siempre esta vía de extracción en su lugar.

## 1. Inspeccionar el documento

```powershell
pdfinfo documento.pdf
```

Comprueba páginas, tamaño, cifrado y si tiene capa de texto.

## 2. Extraer texto a un fichero temporal

Escribe siempre la salida en un fichero temporal (no en el repo) y después
léelo con la herramienta `read` o busca en él con `grep`/`Select-String`:

```powershell
$out = "C:\Users\Erik\AppData\Local\Temp\opencode\documento.txt"
pdftotext -layout -enc UTF-8 documento.pdf $out
```

- Conserva el diseño con `-layout` (útil para tablas y columnas).
- Para un rango de páginas: `pdftotext -layout -enc UTF-8 -f 3 -l 8 documento.pdf $out`.
- Omite `-layout` si solo importa el texto corrido o si `-layout` desordena columnas.
- Si el PDF es largo, extrae por rangos de páginas o vuelca todo y filtra con
  `Select-String -Pattern "..." -Context 2,2 $out`.

## 3. PDF escaneado o sin texto

Si `pdftotext` devuelve un fichero vacío o casi vacío (y `pdfimages -list`
muestra imágenes por página), es un escaneo. Convierte las páginas a PNG y
léelas como imagen con la herramienta `read`:

```powershell
$dir = "C:\Users\Erik\AppData\Local\Temp\opencode\documento_paginas"
New-Item -ItemType Directory -Force $dir | Out-Null
pdftoppm -png -r 150 -f 1 -l 5 documento.pdf "$dir\pag"
```

No hace falta OCR si el modelo puede leer la imagen; sube la resolución
(`-r 200` o `-r 300`) si el texto es pequeño.

## 4. Respaldos si falta Poppler

- Windows: `winget install oschwartz10612.Poppler` (u otra build de Poppler
  for Windows) y reabre la terminal para que aparezca en el `PATH`.
- Python: `python -m pip install pypdf` y extrae con `pypdf.PdfReader` /
  `page.extract_text()`. Para escaneos con OCR: `pytesseract` + Tesseract.

## Reglas

- No dejes los `.txt`/`.png` extraídos en el repositorio; usa el directorio
  temporal indicado (`C:\Users\Erik\AppData\Local\Temp\opencode`).
- Cita páginas o apartados concretos cuando resumas el contenido.
- Si el PDF está cifrado o no se puede extraer, dilo en vez de inventar.
