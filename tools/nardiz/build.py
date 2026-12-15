"""Paso 2 (Nardiz): genera los recursos de la calle de Nardiz a partir de las capas.

Salida: assets/scenes/nardiz/ (fondo y un PNG por objeto) y build/scene.json
con tiras, colisiones, farolas y puntos de entrada para gen_tscn.py.

Capas (1344x756, mismo encuadre), en capas/:
  nardiz.jpeg       ilustración completa: es la base del fondo
  floor.jpeg        losa de suelo sobre negro; el negro es "fuera del mapa"
  wall.jpeg         fachadas (fondo blanco)
  top.jpeg          tejados (fondo blanco)
  items.jpeg        farolas, barriles, cajas, carretilla...
  interactive.jpeg  puertas, escaparates, letreros y objetos interactivos

Como en la plaza, la calle y sus aceras siguen por detrás de las casas: sólo
bloquean los solares (SOLARES: las zonas enlosadas cercadas por bordillos bajos
en floor.jpeg) y la base de los objetos. Las casas son sprites con Y-sort por
manzanas y se difuminan cuando el artzai pasa por detrás. La losa es un
diorama: su canto (la cara lateral de tierra) tampoco se pisa. La calle sale
por arriba (noroeste) hacia la plaza.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(AQUI, '..', '..'))
SRC = os.path.join(AQUI, 'capas')
SCR = os.path.join(AQUI, 'build')
OUT = os.path.join(PROJ, 'assets', 'scenes', 'nardiz')
os.makedirs(OUT, exist_ok=True)
W, H = 1344, 756
STRIP = 6


def rgb(n):
    return np.array(Image.open(os.path.join(SRC, n + '.jpeg')).convert('RGB'))


def rgba(n):
    return np.array(Image.open(os.path.join(SCR, n + '.png')))


goiko = rgb('nardiz')
floor = rgb('floor')
wall, top, inter, items = (rgba(n) for n in ('wall', 'top', 'interactive', 'items'))
yy, xx = np.mgrid[0:H, 0:W]

# ---------------------------------------------------------------- vacío y edificios
# vacío: el negro conectado con el borde de la imagen
negro = floor.astype(int).max(axis=2) < 40
lab, n = nd.label(negro)
borde = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
vacio = nd.binary_dilation(np.isin(lab, list(borde)), iterations=2)
# canto de la losa: la cara de tierra mide ~CANTO px en vertical bajo el borde
CANTO = 30
losa = ~vacio
encima = np.zeros_like(losa)
encima[:-CANTO] = losa[CANTO:]
vacio |= ~encima

# solares: lo cercado por los bordillos bajos del suelo (polígonos a mano sobre floor.jpeg)
SOLARES = [
    [(230, 412), (360, 343), (440, 381), (304, 449)],                         # trasera izquierda
    [(370, 483), (455, 450), (500, 430), (548, 456), (582, 492), (616, 552),
     (565, 582)],                                                             # casa baja
    [(552, 247), (1112, 543), (1018, 592), (950, 570), (930, 545), (888, 530),
     (855, 510), (825, 495), (785, 470), (740, 430), (720, 410), (680, 375),
     (648, 332), (600, 302), (545, 282)],                                     # fila derecha
]
im_ = Image.new('L', (W, H), 0)
for p_ in SOLARES:
    ImageDraw.Draw(im_).polygon(p_, fill=1)
solar = np.array(im_, bool) & ~vacio
bloque = vacio | solar          # lo que no es calle: fuera de la losa o solar

tejados = top[..., 3] > 60
wall_a = wall[..., 3] > 60
cuerpo = nd.binary_opening(wall_a, iterations=5)          # fuera salientes finos
cuerpo = nd.binary_dilation(cuerpo, iterations=6) & wall_a
edif = nd.binary_fill_holes(nd.binary_closing(cuerpo | tejados, iterations=2))
lab, n = nd.label(edif)
tam = nd.sum(edif, lab, range(n + 1))
edif = tam[lab] > 1500

# ---------------------------------------------------------------- objetos
# Los sueltos salen de items. Lo de interactive que no está en items (puertas,
# escaparates, letreros, toldo) va pegado a las fachadas y ya está en el fondo.
obj_a = items[..., 3] > 0
lab, n = nd.label(obj_a, structure=np.ones((3, 3)))
# motas sueltas: al objeto más cercano (hasta 6 px)
tam = nd.sum(obj_a, lab, range(n + 1))
grande = (lab > 0) & (tam[lab] >= 60)
dist, (iy, ix) = nd.distance_transform_edt(~grande, return_indices=True)
suelta = (lab > 0) & ~grande & (dist <= 6)
lab[suelta] = lab[iy[suelta], ix[suelta]]
cajas = nd.find_objects(lab)
# farolas partidas (cabeza y poste): unir piezas estrechas alineadas en vertical
padre = list(range(n + 1))


def raiz(i):
    while padre[i] != i:
        i = padre[i]
    return i


for i in range(1, n + 1):
    for j in range(i + 1, n + 1):
        a, b = cajas[i - 1], cajas[j - 1]
        if a is None or b is None:
            continue
        wa_, wb_ = a[1].stop - a[1].start, b[1].stop - b[1].start
        if max(wa_, wb_) > 30:
            continue
        solape = min(a[1].stop, b[1].stop) - max(a[1].start, b[1].start)
        hueco = max(a[0].start, b[0].start) - min(a[0].stop, b[0].stop)
        if solape >= 0.5 * min(wa_, wb_) and hueco < 30:
            padre[raiz(j)] = raiz(i)
grupo = np.array([raiz(i) for i in range(n + 1)])[lab] * obj_a

R_, G_, B_ = [goiko[..., k].astype(int) for k in range(3)]
llama = (R_ > 180) & (G_ > 140) & (R_ - B_ > 60)   # cristal encendido de las farolas
objetos = []   # dict(nombre, mask, tipo)
for g in np.unique(grupo):
    if g == 0:
        continue
    m = grupo == g
    if m.sum() < 40:
        continue
    # no dibujado en la ilustración (los tapados por una casa sí se quedan:
    # se ven al difuminarla)
    ys_, xs_ = np.nonzero(m)
    tapado = edif[ys_.max() + 2:ys_.max() + 12, xs_.min():xs_.max() + 1].mean() > 0.5   # casa delante
    dif = np.abs(goiko[m].astype(int) - items[m][:, :3].astype(int)).mean()
    if dif > 45 and not tapado:
        continue
    ys_, xs_ = np.nonzero(m)
    w_, h_ = xs_.max() - xs_.min() + 1, ys_.max() - ys_.min() + 1
    tipo = 'farola' if (w_ <= 18 and h_ >= 55) else 'carro' if (w_ > 55 and h_ > 40) else 'bulto'
    objetos.append(dict(mask=m, tipo=tipo))
objetos.sort(key=lambda o: (o['tipo'], np.nonzero(o['mask'])[0].max()))
cuenta = {}
NOMBRE = {'farola': 'Farola', 'carro': 'Carro', 'bulto': 'Bulto'}
for o in objetos:
    t = o['tipo']
    cuenta[t] = cuenta.get(t, 0) + 1
    o['nombre'] = '%s%d' % (NOMBRE[t], cuenta[t])


def rombo(m):
    """Huella isométrica (L, F, R, B) a partir del contorno inferior del dibujo."""
    ys_, xs_ = np.nonzero(m)
    low = {}
    for x, y in zip(xs_, ys_):
        if y > low.get(x, -1):
            low[x] = y
    X = np.array(sorted(low))
    Y = np.array([low[x] for x in X])
    yf = Y.max()
    xf = X[Y >= yf - 1].mean()
    ok = Y >= yf - 0.5 * np.abs(X - xf) - 3
    xl, xr = X[ok].min(), X[ok].max()
    F = (xf, yf)
    L = (xl, yf - 0.5 * (xf - xl))
    R = (xr, yf - 0.5 * (xr - xf))
    B = (L[0] + R[0] - F[0], L[1] + R[1] - F[1])
    return [L, F, R, B]


def poligono(pts):
    im = Image.new('L', (W, H), 0)
    ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=1)
    return np.array(im, bool)


huellas = np.zeros((H, W), bool)
for o in objetos:
    pts = rombo(o['mask'])
    fp = poligono(pts)
    if fp.sum() < 30:  # postes y objetos finos: rombo mínimo en el pie
        x, y = rombo(o['mask'])[1]
        fp = poligono([(x - 6, y - 3), (x, y - 6), (x + 6, y - 3), (x, y)])
    o['huella'] = fp
    huellas |= fp

# ---------------------------------------------------------------- suelo transitable
# Faldón: el dibujo de algunas casas (la catedral) sobresale de su solar. El
# suelo oculto entre la base visible de la casa y su solar, si está cerca, es
# parte del edificio; si el solar queda lejos, sólo se bloquea un zócalo junto
# a la base para no atravesar la fachada. Lo de más allá es calle por detrás.
FALDON_MAX, FALDON_MIN = 70, 16
cerrado = nd.binary_closing(edif, structure=np.ones((5, 1)))
faldon = np.zeros((H, W), bool)
for x in range(W):
    col = cerrado[:, x]
    y = H - 1
    while y >= 0:
        if not col[y]:
            y -= 1
            continue
        e = y
        while y >= 0 and col[y]:
            y -= 1
        s0 = y + 1
        if e >= H - 3:          # cortada por el borde: no hay base a la vista
            continue
        yy_ = e
        while yy_ >= max(s0, e - FALDON_MAX) and not bloque[yy_, x]:
            yy_ -= 1
        if yy_ >= max(s0, e - FALDON_MAX):   # su solar está cerca: lo de en medio es casa
            faldon[yy_:e + 1, x] = True
        else:                                # dibujo encima de la calle: sólo el zócalo
            faldon[max(s0, e - FALDON_MIN):e + 1, x] = True
faldon = nd.binary_opening(faldon, iterations=1)
# cierre: tapa muescas del contorno de los solares donde se engancharía el artzai
walk = nd.binary_closing(~bloque & ~faldon, iterations=12, border_value=1) & ~huellas
walk &= (xx > 6) & (xx < W - 6) & (yy > 6) & (yy < H - 10)   # sin salir de cámara
lab, n = nd.label(walk)
tam = nd.sum(walk, lab, range(n + 1))
walk = lab == int(np.argmax(tam[1:]) + 1)
walk = nd.binary_opening(walk, iterations=2)
Image.fromarray((walk * 255).astype(np.uint8)).save(SCR + '/walk.png')
# Mapa de distancia al borde bloqueado para `CapaNavegacion` (fase IA 8.2).
# Cada píxel vale la distancia en px (0..63; 63 = holgura amplia) y el juego
# lo usa como umbral para el radio real del cuerpo del enemigo.
_nav = np.clip(nd.distance_transform_cdt(walk, metric='chessboard'), 0, 63)
Image.fromarray(_nav.astype(np.uint8)).save(OUT + '/navegacion.png')

near_walk = nd.binary_dilation(walk, iterations=10)
blocked = near_walk & ~walk
rects = []
CW = 4
for x0 in range(0, W, CW):
    col = blocked[:, x0:x0 + CW].any(axis=1)
    y = 0
    while y < H:
        if col[y]:
            s = y
            while y < H and col[y]:
                y += 1
            rects.append((x0, s, CW, y - s))
        else:
            y += 1
rects.sort(key=lambda r: (r[1], r[3], r[0]))
merged = []
for r_ in rects:
    if merged and merged[-1][1] == r_[1] and merged[-1][3] == r_[3] and merged[-1][0] + merged[-1][2] == r_[0]:
        m_ = merged[-1]
        merged[-1] = (m_[0], m_[1], m_[2] + r_[2], m_[3])
    else:
        merged.append(r_)
rects = merged

# ---------------------------------------------------------------- fondo
# Fuera de las casas, la ilustración completa; bajo los objetos con Y-sort, el
# suelo por capas para que no queden dobles. Bajo las casas, el suelo: es lo que
# se ve cuando se difuminan.
capas = Image.fromarray(floor).convert('RGBA')
capas.alpha_composite(Image.fromarray(wall))
capas.alpha_composite(Image.fromarray(top))
fijo = inter.copy()                       # puertas y escaparates, sin los objetos sueltos
fijo[nd.binary_dilation(items[..., 3] > 0, iterations=3), 3] = 0
capas.alpha_composite(Image.fromarray(fijo))
capas = np.array(capas.convert('RGB'))
tapa = np.zeros((H, W), bool)
for o in objetos:
    tapa |= o['mask']
tapa = nd.binary_dilation(tapa, iterations=4)
fondo = goiko.copy()
fondo[tapa] = capas[tapa]
# bajo las casas, el suelo; lo que no es losa (vacío) se rellena de enlosado
# para que la ventana del artzai no descubra una mancha negra
sys.path.insert(0, os.path.dirname(AQUI))
from rellena import rellena
suelo = rellena(floor[..., :3], vacio & edif, (495, 500), (80, 80))
fondo[edif] = suelo[edif]
Image.fromarray(fondo).save(OUT + '/fondo.png')

# ---------------------------------------------------------------- casas por manzanas
# Imagen de las casas: la ilustración, pero sin los objetos que tienen delante
# (esos van en su propio sprite).
casas = goiko.copy()
casas[tapa] = capas[tapa]
# tramos verticales de cada columna de STRIP px; cada uno a la manzana del solar
# que tiene justo encima de su base
# una manzana por solar, y otra para lo que hay detrás de la losa (casas del fondo)
solares = np.zeros((H, W), np.int32)
for k_, p_ in enumerate(SOLARES, 1):
    im_ = Image.new('L', (W, H), 0)
    ImageDraw.Draw(im_).polygon(p_, fill=1)
    solares[np.array(im_, bool)] = k_
cima = np.argmax(~vacio, axis=0)            # primera fila de losa en cada columna
detras = (yy < cima[None, :]) & (~vacio).any(axis=0)[None, :]
solares[detras & (solares == 0)] = len(SOLARES) + 1
_, (iy_s, ix_s) = nd.distance_transform_edt(solares == 0, return_indices=True)
cols_b = nd.binary_closing(edif, structure=np.ones((5, 1)))   # cose cortes de 1-2 px
tramos = {}   # solar -> [(x, y0, y1)]
for x in range(0, W, STRIP):
    col = cols_b[:, x:x + STRIP].any(axis=1)
    y = 0
    while y < H:
        if not col[y]:
            y += 1
            continue
        s0 = y
        while y < H and col[y]:
            y += 1
        if y - s0 < 3:
            continue
        xc = min(x + STRIP // 2, W - 1)
        yb = max(y - 4, s0)
        sol = solares[iy_s[yb, xc], ix_s[yb, xc]]
        tramos.setdefault(int(sol), []).append((x, s0, y))
manzanas = []
for k, sol in enumerate(sorted(tramos, key=lambda s_: min(t[1] for t in tramos[s_])), 1):
    ts = tramos[sol]
    x0 = min(t[0] for t in ts)
    x1 = min(W, max(t[0] for t in ts) + STRIP)
    y0 = min(t[1] for t in ts)
    y1 = max(t[2] for t in ts)
    img = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
    for x, a_, b_ in ts:
        xe = min(x + STRIP, W)
        m = edif[a_:b_, x:xe]
        img[a_ - y0:b_ - y0, x - x0:xe - x0][m] = np.dstack([casas[a_:b_, x:xe], np.full(m.shape, 255, np.uint8)])[m]
    nombre = 'Manzana%d' % k
    fn = 'casas_%d.png' % k
    Image.fromarray(img).save(OUT + '/' + fn)
    # (x relativo, y relativo, alto, base)
    strips = [(int(x - x0), int(a_ - y0), int(b_ - a_), int(b_)) for x, a_, b_ in ts]
    manzanas.append((nombre, fn, int(x0), int(y0), int(x1 - x0), int(y1 - y0), strips))

# ---------------------------------------------------------------- sprites en tiras
sprites = []
for o in objetos:
    m = o['mask']
    src = items
    ys_, xs_ = np.nonzero(m)
    x0, y0, x1, y1 = xs_.min(), ys_.min(), xs_.max() + 1, ys_.max() + 1
    img = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
    sub = m[y0:y1, x0:x1]
    img[sub] = src[y0:y1, x0:x1][sub]
    if o['tipo'] in ('carro', 'bulto'):
        c_ = img[..., :3].astype(int)
        sombra = (c_.min(axis=2) > 150) & (c_.max(axis=2) - c_.min(axis=2) < 22)
        img[sombra, 3] = 0
    fn = 'obj_%s.png' % o['nombre'].lower()
    Image.fromarray(img).save(OUT + '/' + fn)
    # base de cada columna: el borde inferior de la huella
    fp = o['huella']
    fx = np.nonzero(fp.any(axis=0))[0]
    fbase = {x: np.nonzero(fp[:, x])[0].max() for x in fx}
    strips = []
    for cx in range(0, x1 - x0, STRIP):
        if not sub[:, cx:cx + STRIP].any():
            continue
        bb = max(fbase[min(max(x, fx[0]), fx[-1])] for x in range(x0 + cx, min(x1, x0 + cx + STRIP)))
        strips.append((int(cx), 0, int(y1 - y0), int(bb)))
    sprites.append((o['nombre'], fn, int(x0), int(y0), int(x1 - x0), int(y1 - y0), strips))

# ---------------------------------------------------------------- farolas: luz en el cristal
luces = []
for o in objetos:
    if o['tipo'] != 'farola':
        continue
    zona = nd.binary_dilation(o['mask'], iterations=3) & llama
    if zona.sum() == 0:   # farola apagada
        continue
    cy, cx = nd.center_of_mass(zona)
    luces.append((o['nombre'], float(cx), float(cy)))

# ---------------------------------------------------------------- salida a la plaza
# La calle muere arriba, en el canto trasero de la losa entre SAL_X0 y SAL_X1:
# la zona de salida es la franja transitable pegada a ese canto.
SAL_X0, SAL_X1 = 460, 570
orilla = walk & nd.binary_dilation(vacio, iterations=10) & (xx >= SAL_X0) & (xx <= SAL_X1) & (yy < 330)
borde = []
for x in range(SAL_X0, SAL_X1 + 1, 4):
    col = np.nonzero(walk[:, x])[0]
    col = col[col >= 268]          # sin motas sueltas pegadas al canto
    if len(col):
        borde.append((x, int(col.min())))
zona_salida = [(x, y - 14) for x, y in borde] + [(x, y + 10) for x, y in borde[::-1]]
# llegada: unos pasos calle abajo (hacia el sureste) desde el centro de la salida
mx, my = borde[len(borde) // 2]
llegada = (mx + 24, my + 40)
while not walk[llegada[1], llegada[0]]:
    llegada = (llegada[0] + 1, llegada[1] + 2)

json.dump({
    'sprites': sprites, 'rects': rects, 'luces': luces,
    'salida': zona_salida, 'llegada': llegada, 'manzanas': manzanas,
}, open(SCR + '/scene.json', 'w'), default=lambda o: o.item())

# ---------------------------------------------------------------- imagen de control
dbg = Image.fromarray(fondo).convert('RGBA')
ov = np.zeros((H, W, 4), np.uint8)
ov[edif] = [0, 255, 0, 50]
ov[solar] = [0, 255, 255, 50]
ov[faldon] = [255, 120, 0, 120]
ov[huellas] = [255, 0, 0, 160]
ov[blocked] = [0, 0, 255, 110]
dbg.alpha_composite(Image.fromarray(ov))
d = ImageDraw.Draw(dbg)
for o in objetos:
    ys_, xs_ = np.nonzero(o['mask'])
    d.text((xs_.min(), ys_.min() - 10), o['nombre'], fill=(255, 255, 0))
d.polygon(zona_salida, outline=(255, 0, 255))
d.ellipse([llegada[0] - 3, llegada[1] - 3, llegada[0] + 3, llegada[1] + 3], fill=(255, 0, 255))
for _, x, y in luces:
    d.ellipse([x - 4, y - 4, x + 4, y + 4], outline=(255, 255, 0))
dbg.save(SCR + '/debug.png')
print(len(sprites), 'sprites', sum(len(s[6]) for s in sprites), 'tiras', len(rects), 'rects',
      len(luces), 'farolas', 'llegada', llegada)
