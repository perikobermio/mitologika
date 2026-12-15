"""Layout compartido de la arena isométrica (2:1).

Las constantes viven aquí para que build.py (colisiones y JSON), render_arena.py
(escena de Blender) y los tests hablen de la misma geometría. El mundo de juego
es 2D en píxeles de pantalla; la proyección isométrica es la clásica 2:1:
un cuadrado de suelo de 9 unidades ocupa un rombo de 1200x600 px centrado en
la pantalla, con un muro perimetral de 0,3 unidades de grosor alrededor.
"""
import math

W, H = 1344, 756
CENTRO = (W / 2.0, H / 2.0)

# Lado del cuadrado de suelo transitable en unidades de Blender.
FLOOR_HALF = 4.5
FLOOR_SIDE = FLOOR_HALF * 2.0
# Muro perimetral: cara interior en ±4.5, cara exterior en ±4.8.
MURO_GROSOR_MUNDO = 0.3
MURO_EXTERNO = FLOOR_HALF + MURO_GROSOR_MUNDO
# Altura del muro bajo perimetral (unidades de Blender).
MURO_ALTO = 0.24

# Cámara ortográfica de Blender: el suelo interior proyecta 1200 px de ancho.
ORTHO_SCALE = FLOOR_SIDE * math.sqrt(2.0) * W / 1200.0
PX_POR_UNIDAD = W / ORTHO_SCALE

# Rombo interior (cara interior del muro) en píxeles de pantalla.
DIAMANTE = {
    'izquierda': (CENTRO[0] - 600.0, CENTRO[1]),
    'arriba': (CENTRO[0], CENTRO[1] - 300.0),
    'derecha': (CENTRO[0] + 600.0, CENTRO[1]),
    'abajo': (CENTRO[0], CENTRO[1] + 300.0),
}

# Cuatro columnas en cuadrícula 2x2 alrededor del pasillo central. Sus centros
# son el centro de la huella de colisión y el ancla del sprite en el mundo 2D.
COL_W, COL_H = 64, 32
COLUMNAS = [
    (472.0, 245.0),
    (872.0, 245.0),
    (472.0, 511.0),
    (872.0, 511.0),
]

ARTZAI = (192.0, 378.0)
WARROK = (1152.0, 378.0)


def pixel_a_mundo(px, py, z=0.0):
    """Convierte un píxel de pantalla (origen arriba-izquierda) al punto de
    Blender (x, y, z) que cae en él con la cámara isométrica 2:1."""
    dx = px - CENTRO[0]
    dy = py - CENTRO[1]
    # right = (1,1,0)/sqrt2 ; up = (-1,1,0)*0.353553 + z*0.866025
    a = dx / (math.sqrt(0.5) * PX_POR_UNIDAD)      # = x + y
    b = (dy + z * 0.8660254037844386 * PX_POR_UNIDAD) / (0.35355339059327373 * PX_POR_UNIDAD)
    # b = x - y
    x = (a + b) / 2.0
    y = (a - b) / 2.0
    return (x, y, z)


def mundo_a_pixel(x, y, z=0.0):
    """Inversa de pixel_a_mundo (útil para depuración)."""
    dx = (x + y) * math.sqrt(0.5) * PX_POR_UNIDAD
    dy = (-(-0.35355339059327373 * x + 0.35355339059327373 * y + 0.8660254037844386 * z)
          * PX_POR_UNIDAD)
    return (CENTRO[0] + dx, CENTRO[1] + dy)


def geometria_muros():
    """Cuatro rectángulos de colisión girados, pegados a la cara interior del
    rombo. Devuelven el centro de cada shape y su rotación en radianes."""
    lados = [
        (DIAMANTE['izquierda'], DIAMANTE['arriba']),
        (DIAMANTE['arriba'], DIAMANTE['derecha']),
        (DIAMANTE['derecha'], DIAMANTE['abajo']),
        (DIAMANTE['abajo'], DIAMANTE['izquierda']),
    ]
    grosor = 24.0
    paredes = []
    for (x0, y0), (x1, y1) in lados:
        dx, dy = x1 - x0, y1 - y0
        largo = math.hypot(dx, dy)
        rot = math.atan2(dy, dx)
        mx, my = (x0 + x1) / 2.0, (y0 + y1) / 2.0
        # Normal interior (hacia el centro) y desplazamiento hacia fuera.
        nx, ny = CENTRO[0] - mx, CENTRO[1] - my
        nlen = math.hypot(nx, ny)
        nx /= nlen
        ny /= nlen
        cx = mx - nx * grosor / 2.0
        cy = my - ny * grosor / 2.0
        paredes.append({
            'x': cx, 'y': cy,
            'largo': largo, 'grosor': grosor,
            'rot': rot,
        })
    return paredes
