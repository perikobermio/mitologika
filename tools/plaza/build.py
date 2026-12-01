"""Paso 2 (plaza): genera los recursos de la plaza de Goiko a partir de las capas.

Salida: assets/scenes/plaza/ (fondo y un PNG por objeto) y build/scene.json
con tiras, colisiones, farolas y puntos de entrada para gen_tscn.py.

Capas (1344x756, mismo encuadre), en capas/:
  goiko_plaza.jpeg  ilustración completa: es la base del fondo
  floor.jpeg        suelo; el azul oscuro liso es "fuera del mapa"
  wall.jpeg         fachadas + bordillos (fondo blanco)
  top.jpeg          tejados + quiosco (fondo blanco)
  items.jpeg        farolas, barriles, cajas, carros, banco...
  interactive.jpeg  puertas y objetos con los que se podrá interactuar

Los edificios se hornean en el fondo y bloquean toda su silueta: no hay calle
visible por detrás de ellos, así que nunca tapan al abade. El quiosco y los
objetos sueltos van con Y-sort en tiras verticales y colisión en su base.
"""
import json, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(AQUI, '..', '..'))
SRC = os.path.join(AQUI, 'capas')
SCR = os.path.join(AQUI, 'build')
OUT = os.path.join(PROJ, 'assets', 'scenes', 'plaza')
os.makedirs(OUT, exist_ok=True)
W, H = 1344, 756
STRIP = 6


def rgb(n):
    return np.array(Image.open(os.path.join(SRC, n + '.jpeg')).convert('RGB'))


def rgba(n):
    return np.array(Image.open(os.path.join(SCR, n + '.png')))


goiko = rgb('goiko_plaza')
floor = rgb('floor')
wall, top, top_fino, inter, objs = (rgba(n) for n in ('wall', 'top', 'top_fino', 'interactive', 'objs'))
yy, xx = np.mgrid[0:H, 0:W]

# ---------------------------------------------------------------- vacío, quiosco y edificios
vacio = (np.abs(floor.astype(int) - [31, 36, 40]) < 14).all(axis=2)
vacio = nd.binary_opening(vacio, iterations=2)

top_a = top[..., 3] > 60
lab, n = nd.label(nd.binary_dilation(top_a, iterations=2))
kiosco = (lab == lab[470, 675]) & top_a
tejados = top_a & ~kiosco
kiosco = nd.binary_dilation(kiosco, iterations=4) & (top_fino[..., 3] > 0)

wall_a = wall[..., 3] > 60
cuerpo = nd.binary_opening(wall_a, iterations=5)          # fuera bordillos (líneas finas)
cuerpo = nd.binary_dilation(cuerpo, iterations=6) & wall_a
edif = nd.binary_fill_holes(nd.binary_closing(cuerpo | tejados, iterations=2))
# restos sueltos pequeños (trozos de bordillo pegados)
lab, n = nd.label(edif)
tam = nd.sum(edif, lab, range(n + 1))
edif = tam[lab] > 1500

# ---------------------------------------------------------------- objetos
obj_a = objs[..., 3] > 0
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
inter_a = inter[..., 3] > 0
for g in np.unique(grupo):
    if g == 0:
        continue
    m = grupo == g
    if m.sum() < 40:
        continue
    ys_, xs_ = np.nonzero(m)
    w_, h_ = xs_.max() - xs_.min() + 1, ys_.max() - ys_.min() + 1
    # puertas: grandes, del interactive y pegadas a una fachada -> se hornean
    if (m & edif).sum() > 0.6 * m.sum() and (m & inter_a).sum() > 0.6 * m.sum() and m.sum() > 1000:
        objetos.append(dict(mask=m, tipo='puerta'))
        continue
    tipo = 'farola' if (w_ <= 14 and h_ >= 55) else 'carro' if (w_ > 55 and h_ > 40) else 'bulto'
    objetos.append(dict(mask=m, tipo=tipo))
objetos.sort(key=lambda o: (o['tipo'], np.nonzero(o['mask'])[0].max()))
cuenta = {}
NOMBRE = {'farola': 'Farola', 'carro': 'Carro', 'bulto': 'Bulto', 'puerta': 'Puerta'}
for o in objetos:
    t = o['tipo']
    cuenta[t] = cuenta.get(t, 0) + 1
    o['nombre'] = '%s%d' % (NOMBRE[t], cuenta[t])
objetos.append(dict(nombre='Quiosco', mask=kiosco, tipo='quiosco'))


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


def octogono(m):
    """Base octogonal del quiosco (planta circular vista en 2:1)."""
    ys_, xs_ = np.nonzero(m)
    cx = (xs_.min() + xs_.max()) / 2
    rx = (xs_.max() - xs_.min()) / 2 - 4
    yf = ys_.max() - 4
    cy = yf - rx * 0.5
    ang = np.radians(np.arange(8) * 45 + 22.5)
    return [(cx + rx * np.cos(a) / np.cos(np.radians(22.5)), cy + 0.5 * rx * np.sin(a) / np.cos(np.radians(22.5)))
            for a in ang]


def poligono(pts):
    im = Image.new('L', (W, H), 0)
    ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=1)
    return np.array(im, bool)


huellas = np.zeros((H, W), bool)
for o in objetos:
    if o['tipo'] == 'puerta':
        continue
    pts = octogono(o['mask']) if o['tipo'] == 'quiosco' else rombo(o['mask'])
    fp = poligono(pts)
    if fp.sum() < 30:  # postes y objetos finos: rombo mínimo en el pie
        x, y = rombo(o['mask'])[1]
        fp = poligono([(x - 6, y - 3), (x, y - 6), (x + 6, y - 3), (x, y)])
    o['huella'] = fp
    huellas |= fp

# ---------------------------------------------------------------- suelo transitable
walk = ~vacio & ~nd.binary_dilation(edif, iterations=2) & ~huellas
walk &= (xx > 6) & (xx < W - 6) & (yy > 6) & (yy < H - 10)   # sin salir de cámara
lab, n = nd.label(walk)
tam = nd.sum(walk, lab, range(n + 1))
walk = lab == int(np.argmax(tam[1:]) + 1)
walk = nd.binary_opening(walk, iterations=2)
Image.fromarray((walk * 255).astype(np.uint8)).save(SCR + '/walk.png')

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
# La ilustración completa, salvo bajo los objetos con Y-sort: ahí va el suelo
# por capas (suelo + fachadas + tejados) para que no queden dobles.
capas = Image.fromarray(floor).convert('RGBA')
capas.alpha_composite(Image.fromarray(wall))
t2 = top.copy()
t2[kiosco] = 0
capas.alpha_composite(Image.fromarray(t2))
capas = np.array(capas.convert('RGB'))
tapa = np.zeros((H, W), bool)
for o in objetos:
    if o['tipo'] != 'puerta':
        tapa |= o['mask']
tapa = nd.binary_dilation(tapa, iterations=4)
fondo = goiko.copy()
fondo[tapa] = capas[tapa]
Image.fromarray(fondo).save(OUT + '/fondo.png')

# ---------------------------------------------------------------- sprites en tiras
sprites = []
for o in objetos:
    if o['tipo'] == 'puerta':
        continue
    m = o['mask']
    src = top_fino if o['tipo'] == 'quiosco' else objs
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
        strips.append((int(cx), int(bb)))
    sprites.append((o['nombre'], fn, int(x0), int(y0), int(x1 - x0), int(y1 - y0), strips))

# ---------------------------------------------------------------- farolas: luz en el cristal
luces = []
for o in objetos:
    if o['tipo'] != 'farola':
        continue
    zona = nd.binary_dilation(o['mask'], iterations=3) & llama
    if zona.sum() == 0:   # farola apagada (las que hay tras el quiosco)
        continue
    cy, cx = nd.center_of_mass(zona)
    luces.append((o['nombre'], float(cx), float(cy)))

# ---------------------------------------------------------------- puerta de la iglesia
# El portal grande de la catedral; la zona de salida es la franja de suelo a sus pies.
puertas = [o for o in objetos if o['tipo'] == 'puerta']
portal = max(puertas, key=lambda o: o['mask'].sum())
ys_, xs_ = np.nonzero(portal['mask'])
px0, px1 = int(xs_.min()) + 12, int(xs_.max()) - 12
borde = []
for x in range(px0, px1 + 1, 4):
    col = np.nonzero(walk[:, x])[0]
    borde.append((x, int(col.min()) if len(col) else int(ys_.max())))
zona_salida = [(x, y - 8) for x, y in borde] + [(x, y + 10) for x, y in borde[::-1]]
mx = (px0 + px1) // 2
col = np.nonzero(walk[:, mx])[0]
llegada = (mx, int(col.min()) + 28)

json.dump({
    'sprites': sprites, 'rects': rects, 'luces': luces,
    'salida': zona_salida, 'llegada': llegada,
}, open(SCR + '/scene.json', 'w'), default=lambda o: o.item())

# ---------------------------------------------------------------- imagen de control
dbg = Image.fromarray(fondo).convert('RGBA')
ov = np.zeros((H, W, 4), np.uint8)
ov[edif] = [0, 255, 0, 50]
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
