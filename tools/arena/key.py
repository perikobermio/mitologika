"""Paso 1 (arena): lanza Blender y prepara las piezas en build/.

La arena es un escenario isométrico 2:1 modelado y renderizado en Blender
(tools/arena/render_arena.py -> arena.blend + dos PNG de 1344x756):

  fondo_bruto.png    suelo de losas y muro perimetral (sin columnas)
  columna_bruto.png  una columna aislada sobre alfa

Este paso recorta la columna, le añade una sombra suave de apoyo, escribe
build/fondo.png, build/columna.png y build/columna_meta.json (tamaño y ancla
del sprite en píxeles) para que build.py y gen_tscn.py los consuman.

Requiere Pillow y Blender en el PATH (o la variable de entorno BLENDER).
"""
import json
import os
import shutil
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFilter

AQUI = os.path.dirname(os.path.abspath(__file__))
if AQUI not in sys.path:
    sys.path.insert(0, AQUI)
import layout as L  # noqa: E402

BUILD = os.path.join(AQUI, 'build')
RENDER = os.path.join(AQUI, 'render_arena.py')


def buscar_blender():
    for candidato in (os.environ.get('BLENDER'), shutil.which('blender'),
                      shutil.which('blender.exe')):
        if candidato and os.path.exists(candidato):
            return candidato
    for base in (r'C:\Program Files\Blender Foundation',
                 '/Applications/Blender.app/Contents/MacOS/Blender',
                 '/usr/bin/blender'):
        if os.path.isfile(base):
            return base
        if os.path.isdir(base):
            for raiz, _dirs, archivos in os.walk(base):
                for nombre in archivos:
                    if nombre.lower() in ('blender.exe', 'blender'):
                        return os.path.join(raiz, nombre)
    raise SystemExit('arena: no se encuentra Blender; añádelo al PATH o define BLENDER')


def renderizar_blender():
    blender = buscar_blender()
    print('arena: renderizando en Blender (%s)' % blender)
    proc = subprocess.run(
        [blender, '--background', '--python', RENDER],
        cwd=os.path.dirname(AQUI),
        capture_output=True, text=True, encoding='utf-8', errors='replace')
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        raise SystemExit('arena: Blender falló con código %d' % proc.returncode)
    for nombre in ('fondo_bruto.png', 'columna_bruto.png'):
        if not os.path.exists(os.path.join(BUILD, nombre)):
            sys.stderr.write(proc.stdout[-2000:])
            raise SystemExit('arena: Blender no generó %s' % nombre)
    # Blender deja un .blend1 al sobrescribir el .blend; no lo guardamos.
    respaldo = os.path.join(AQUI, 'arena.blend1')
    if os.path.exists(respaldo):
        os.remove(respaldo)


def preparar_fondo():
    origen = Image.open(os.path.join(BUILD, 'fondo_bruto.png')).convert('RGB')
    if origen.size != (L.W, L.H):
        origen = origen.resize((L.W, L.H), Image.LANCZOS)
    origen.save(os.path.join(BUILD, 'fondo.png'))


def preparar_columna():
    columna = Image.open(os.path.join(BUILD, 'columna_bruto.png')).convert('RGBA')
    if columna.size != (L.W, L.H):
        columna = columna.resize((L.W, L.H), Image.LANCZOS)

    # Sombra de apoyo suave bajo el plinto; el ancla es el centro de la huella
    # en el suelo (donde proyecta el origen del mundo Blender).
    ax, ay = L.CENTRO
    sombra = Image.new('RGBA', columna.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(sombra)
    d.ellipse([ax - 40, ay - 20, ax + 40, ay + 20], fill=(4, 6, 10, 165))
    sombra = sombra.filter(ImageFilter.GaussianBlur(4.0))
    columna = Image.alpha_composite(sombra, columna)

    alfa = columna.getchannel('A')
    caja = alfa.point(lambda v: 255 if v > 2 else 0).getbbox()
    if caja is None:
        raise SystemExit('arena: el render de la columna está vacío')
    pad = 4
    x0 = max(0, caja[0] - pad)
    y0 = max(0, caja[1] - pad)
    x1 = min(columna.width, caja[2] + pad)
    y1 = min(columna.height, caja[3] + pad)
    recorte = columna.crop((x0, y0, x1, y1))
    recorte.save(os.path.join(BUILD, 'columna.png'))
    meta = {
        'tamano': [recorte.width, recorte.height],
        'ancla': [ax - x0, ay - y0],
    }
    with open(os.path.join(BUILD, 'columna_meta.json'), 'w', encoding='utf-8') as f:
        json.dump(meta, f, indent=2)


def main():
    os.makedirs(BUILD, exist_ok=True)
    renderizar_blender()
    preparar_fondo()
    preparar_columna()
    print('arena: fondo y columna de Blender listos en', BUILD)


if __name__ == '__main__':
    main()
