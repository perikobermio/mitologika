"""Paso 1 (plaza): quita el fondo blanco de las capas y une los objetos.

Lee capas/{top,wall,items,interactive}.jpeg y deja en build/ las versiones
con transparencia (top.png, wall.png) y la unión de objetos (objs.png).
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

AQUI = os.path.dirname(os.path.abspath(__file__))
CAPAS = os.path.join(AQUI, 'capas')
BUILD = os.path.join(AQUI, 'build')
os.makedirs(BUILD, exist_ok=True)


def recorta(nombre, abrir=True):
    """abrir=False conserva trazos finos (postes de farola, varillas)."""
    a = np.array(Image.open(os.path.join(CAPAS, nombre + '.jpeg')).convert('RGB'))
    mn = a.min(axis=2).astype(int)
    mx = a.max(axis=2).astype(int)
    lum = a.mean(axis=2)
    sat_px = mx - mn

    # fondo: blanco conectado con los bordes de la imagen
    claro = mn > 228
    lab, n = nd.label(claro)
    borde = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    fondo = np.isin(lab, list(borde))
    # huecos cerrados de blanco puro (entre patas de bancos, etc.)
    idx = range(n + 1)
    tam = nd.sum(claro, lab, idx)
    media = nd.mean(mn, lab, idx)
    sat = nd.mean(sat_px, lab, idx)
    if abrir:
        huecos = [i for i in range(1, n + 1)
                  if tam[i] > 1500 or (tam[i] > 5 and media[i] > 238 and sat[i] < 10)]
    else:  # objetos: cualquier hueco blanco cerrado (radios de ruedas...)
        huecos = [i for i in range(1, n + 1) if tam[i] > 1500 or (media[i] > 228 and sat[i] < 14)]
    fondo |= np.isin(lab, huecos)
    # sombras grises pintadas sobre el blanco
    gris = (mn > (192 if abrir else 165)) & (sat_px < 18)
    fondo = nd.binary_propagation(fondo, mask=fondo | gris)

    obj = nd.binary_opening(~fondo, iterations=1) if abrir else ~fondo
    # halo: el dibujo trae una línea clara por fuera del trazo negro.
    # Se pela desde fuera todo píxel claro y poco saturado hasta topar con el trazo.
    # (sólo junto a un trazo oscuro: así no se comen las velas, que no lo tienen)
    for _ in range(5):
        orilla = obj & ~nd.binary_erosion(obj)
        trazo = nd.binary_dilation(obj & (lum < 80), iterations=2)
        obj &= ~(orilla & trazo & (lum > 85) & (sat_px < 45))
    if abrir:
        obj = nd.binary_opening(obj, iterations=1)
    else:  # sólo quita motas sueltas
        lab_, n_ = nd.label(obj)
        tam_ = nd.sum(obj, lab_, range(n_ + 1))
        obj &= tam_[lab_] >= 6

    alfa = np.where(obj, 255, 0).astype(np.uint8)
    orilla = obj & ~nd.binary_erosion(obj)
    alfa[orilla] = 210  # suaviza un poco el canto
    rgba = np.dstack([a, alfa])
    Image.fromarray(rgba).save(os.path.join(BUILD, nombre + '.png'))
    return rgba


if __name__ == '__main__':
    L = {n: recorta(n, n in ('wall', 'top')) for n in ['wall', 'top', 'items', 'interactive']}
    # unión de objetos: items por encima de interactive (muchos salen en las dos)
    u = L['interactive'].copy()
    m = L['items'][..., 3] > 0
    u[m] = L['items'][m]
    Image.fromarray(u).save(os.path.join(BUILD, 'objs.png'))
    # tejados sin abrir: conserva las barandillas finas del quiosco
    os.replace(os.path.join(BUILD, 'top.png'), os.path.join(BUILD, 'top_tmp.png'))
    recorta('top', abrir=False)
    os.replace(os.path.join(BUILD, 'top.png'), os.path.join(BUILD, 'top_fino.png'))
    os.replace(os.path.join(BUILD, 'top_tmp.png'), os.path.join(BUILD, 'top.png'))
    print('capas recortadas en', BUILD)
