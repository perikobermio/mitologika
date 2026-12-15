"""Paso 2 (arena): valida las piezas de build/, publica los PNG en
assets/scenes/arena/ y escribe build/scene.json + build/debug.png.

La geometría del mapa vive en layout.py: rombo isométrico interior de
1200x600 px, muro perimetral bajo y cuatro columnas en cuadrícula 2x2. El
fondo y la columna son renders de Blender preparados por key.py.
"""
import json
import math
import os
import shutil

from PIL import Image, ImageDraw

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(AQUI, '..', '..'))
BUILD = os.path.join(AQUI, 'build')
OUT = os.path.join(PROJ, 'assets', 'scenes', 'arena')

import layout as L  # noqa: E402


def a_poligono(x, y, largo, grosor, rot):
    c, s = math.cos(rot), math.sin(rot)
    esquinas = []
    for lx, ly in ((-largo / 2, -grosor / 2), (largo / 2, -grosor / 2),
                   (largo / 2, grosor / 2), (-largo / 2, grosor / 2)):
        esquinas.append((x + lx * c - ly * s, y + lx * s + ly * c))
    return esquinas


def sobreponer_debug(fondo, paredes, columnas, meta):
    img = fondo.convert('RGBA')
    capa = Image.new('RGBA', (L.W, L.H), (0, 0, 0, 0))
    d = ImageDraw.Draw(capa)
    # Muros perimetrales en azul translúcido.
    for p in paredes:
        d.polygon(a_poligono(p['x'], p['y'], p['largo'], p['grosor'], p['rot']),
                  fill=(50, 105, 225, 95), outline=(25, 55, 150, 255))
    # Huella de colisión de cada columna (rojo) y caja del sprite (verde).
    tw, th = meta['tamano']
    ax, ay = meta['ancla']
    for c in columnas:
        x0, y0 = c['x'] - L.COL_W // 2, c['y'] - L.COL_H // 2
        d.rectangle([x0, y0, x0 + L.COL_W - 1, y0 + L.COL_H - 1],
                    outline=(220, 45, 45, 255), width=2)
        tx0, ty0 = c['x'] - ax, c['y'] - ay
        d.rectangle([tx0, ty0, tx0 + tw - 1, ty0 + th - 1],
                    outline=(35, 160, 80, 255), width=1)
    # Artzai en verde y Warrok en naranja, con su radio de pies aproximado.
    ax0, ay0 = L.ARTZAI
    d.ellipse([ax0 - 8, ay0 - 8, ax0 + 8, ay0 + 8], fill=(30, 170, 70, 220))
    wx0, wy0 = L.WARROK
    d.ellipse([wx0 - 27, wy0 - 27, wx0 + 27, wy0 + 27], fill=(240, 140, 30, 160),
              outline=(180, 90, 10, 255))
    return Image.alpha_composite(img, capa).convert('RGB')


def main():
    os.makedirs(OUT, exist_ok=True)
    for nombre in ('fondo.png', 'columna.png'):
        origen = os.path.join(BUILD, nombre)
        if not os.path.exists(origen):
            raise SystemExit('falta %s: ejecuta primero key.py' % origen)
        shutil.copyfile(origen, os.path.join(OUT, nombre))
    # El borde procedural anterior ya no se usa: el muro va en el render.
    for viejo in ('borde.png', 'borde.png.import'):
        ruta = os.path.join(OUT, viejo)
        if os.path.exists(ruta):
            os.remove(ruta)

    with open(os.path.join(BUILD, 'columna_meta.json'), encoding='utf-8') as f:
        meta = json.load(f)

    paredes = L.geometria_muros()
    columnas = [
        {'name': 'Columna%d' % (i + 1), 'x': cx, 'y': cy}
        for i, (cx, cy) in enumerate(L.COLUMNAS)
    ]
    datos = {
        'escena': 'arena',
        'tamano': [L.W, L.H],
        'fondo': 'res://assets/scenes/arena/fondo.png',
        'columna_textura': 'res://assets/scenes/arena/columna.png',
        'columna_textura_tamano': meta['tamano'],
        'columna_ancla': meta['ancla'],
        'columna_huella': [L.COL_W, L.COL_H],
        'columnas': columnas,
        'paredes': paredes,
        'artzai': list(L.ARTZAI),
        'warrok': list(L.WARROK),
    }
    with open(os.path.join(BUILD, 'scene.json'), 'w', encoding='utf-8') as f:
        json.dump(datos, f, indent=2, ensure_ascii=False)

    fondo = Image.open(os.path.join(BUILD, 'fondo.png'))
    sobreponer_debug(fondo, paredes, columnas, meta).save(os.path.join(BUILD, 'debug.png'))
    print('arena: %d paredes, %d columnas, sprite %dx%d ancla %s'
          % (len(paredes), len(columnas), meta['tamano'][0], meta['tamano'][1],
             meta['ancla']))


if __name__ == '__main__':
    main()
