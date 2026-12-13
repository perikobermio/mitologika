"""Paso 2: genera los recursos de Santa Eufemia a partir de las capas.

Salida: assets/scenes/santa_eufemia/ (fondo, murete delantero y un PNG por
objeto) y build/scene.json con tiras, colisiones y luces para gen_tscn.py.

Capas (1344x756, mismo encuadre):
  floor.jpeg       suelo + murete delantero (opaca)
  top.jpeg         muros del fondo con bóvedas (fondo blanco)
  wall.jpeg        muros + murete delantero (sólo se usa para sacar la máscara del murete)
  items.jpeg       mobiliario (columnas, bancos, tumbas...)
  interactive.jpeg altares, puerta, apliques, cuadros...
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.normpath(os.path.join(AQUI, '..', '..'))
SRC = os.path.join(AQUI, 'capas') + '/'
SCR = os.path.join(AQUI, 'build')          # intermedios y depuración (no se versiona)
OUT = os.path.join(PROJ, 'assets', 'scenes', 'santa_eufemia')
os.makedirs(OUT, exist_ok=True)
W, H = 1344, 756
STRIP = 6

floor = np.array(Image.open(SRC + 'floor.jpeg').convert('RGB'))
top = np.array(Image.open(SCR + '/top.png'))
wall = np.array(Image.open(SCR + '/wall.png'))
objs = np.array(Image.open(SCR + '/objs.png'))

# ---------------------------------------------------------------- objetos
# (nombre, bbox x0,y0,x1,y1, tipo)
#   solido: Y-sort en tiras + huella de colisión
#   muro:   pegado a la pared -> se hornea en el fondo
#   suelo:  plano -> se hornea en el fondo (sin colisión)
#   hoyo:   plano -> se hornea en el fondo y bloquea
#   delante: fuera del suelo, sobre el murete -> capa delantera
OBJ = [
    ('AltarGrande', (82, 372, 180, 540), 'solido'),
    ('Columna1', (176, 314, 218, 488), 'solido'),
    ('Hornacina1', (219, 343, 291, 470), 'solido'),
    ('Pilar1', (275, 354, 345, 554), 'solido'),
    ('Mesa', (351, 317, 432, 407), 'solido'),
    ('Pilar2', (411, 290, 484, 484), 'solido'),
    ('Hornacina2', (494, 216, 566, 340), 'solido'),
    ('Pilar3', (547, 220, 621, 420), 'solido'),
    ('Hornacina3', (634, 181, 693, 326), 'solido'),
    ('Columna2', (684, 170, 730, 342), 'solido'),
    ('Candelabro1', (715, 278, 761, 372), 'solido'),
    ('AltarMayor', (825, 270, 938, 406), 'solido'),
    ('Candelero', (919, 263, 994, 360), 'solido'),
    ('Candelabro2', (970, 396, 1008, 494), 'solido'),
    ('Pilar4', (993, 294, 1062, 502), 'solido'),
    ('Atril', (1097, 334, 1121, 407), 'solido'),
    ('Columna3', (1117, 250, 1160, 420), 'solido'),
    ('PilarRoto1', (854, 440, 930, 567), 'solido'),
    ('PilarRoto2', (714, 456, 788, 622), 'solido'),
    ('PilarRoto3', (578, 530, 657, 692), 'solido'),
    ('Arca', (484, 395, 548, 452), 'solido'),
    ('Banco1', (338, 522, 422, 594), 'solido'),
    ('Banco2', (384, 498, 472, 574), 'solido'),
    ('Banco3', (426, 476, 515, 554), 'solido'),
    ('Banco4', (470, 454, 559, 532), 'solido'),
    ('Banco5', (513, 434, 601, 510), 'solido'),
    ('Banco6', (555, 413, 643, 489), 'solido'),
    ('Banco7', (598, 394, 686, 472), 'solido'),
    ('Banco8', (485, 595, 575, 670), 'solido'),
    ('Banco9', (538, 570, 600, 637), 'solido'),
    ('Banco10', (580, 548, 672, 625), 'solido'),
    ('Banco11', (625, 525, 715, 600), 'solido'),
    ('Banco12', (668, 505, 735, 572), 'solido'),
    ('Banco13', (710, 466, 838, 562), 'solido'),
    ('TumbaAbierta', (984, 512, 1080, 595), 'solido'),
    ('Caja1', (1079, 501, 1130, 552), 'solido'),
    ('Cubo', (953, 567, 994, 614), 'solido'),
    ('TumbaRota', (836, 582, 937, 667), 'solido'),
    ('Silla', (189, 558, 242, 617), 'solido'),
    # pegados al muro
    ('Aplique1', (64, 430, 82, 470), 'muro'),
    ('Aplique2', (150, 388, 169, 431), 'muro'),
    ('Aplique3', (1161, 302, 1180, 348), 'muro'),
    ('Aplique4', (1262, 352, 1281, 395), 'muro'),
    ('Cuadro', (742, 206, 786, 288), 'muro'),
    ('Nicho', (1197, 120, 1251, 216), 'muro'),
    ('Tapiz', (1080, 280, 1121, 338), 'muro'),
    ('Puerta', (1176, 265, 1270, 448), 'muro'),
    # planos
    ('Fosa1', (779, 544, 872, 594), 'hoyo'),
    ('Fosa2', (1111, 438, 1212, 492), 'hoyo'),
    # sobre el murete delantero
    ('CajaS1', (480, 704, 537, 756), 'delante'),
    ('SillaS1', (530, 722, 562, 756), 'delante'),
    ('SillaS2', (650, 708, 694, 756), 'delante'),
    ('CajaS2', (693, 704, 734, 748), 'delante'),
]

alpha = objs[..., 3]
MADERA = ('Banco', 'Mesa', 'Arca', 'Silla', 'Caja', 'Cubo')
opaque = alpha > 40
r, g, b = [objs[..., i].astype(int) for i in range(3)]
wood = opaque & (r - b > 22) & (r > g)
wood = nd.binary_closing(nd.binary_opening(wood, iterations=1), iterations=2) & opaque
stone = nd.binary_erosion(opaque & ~wood, iterations=1)
lw, nw = nd.label(wood)
ls, ns = nd.label(stone)
comp = np.zeros((H, W), int)
comp[lw > 0] = lw[lw > 0]
comp[ls > 0] = ls[ls > 0] + nw
ncomp = nw + ns

boxes = np.zeros((len(OBJ), H, W), bool)
area = []
for i, (_, (x0, y0, x1, y1), _) in enumerate(OBJ):
    boxes[i, y0:y1, x0:x1] = True
    area.append((x1 - x0) * (y1 - y0))
area = np.array(area)
order_small = np.argsort(area)

owner = np.full((H, W), -1, int)
for sl_i, sl in enumerate(nd.find_objects(comp), 1):
    if sl is None:
        continue
    m = comp[sl] == sl_i
    tot = m.sum()
    counts = [(boxes[i][sl] & m).sum() for i in range(len(OBJ))]
    es_madera = sl_i <= nw
    cand = [i for i in range(len(OBJ)) if (OBJ[i][0].startswith(MADERA)) == es_madera and counts[i] > 0]
    if cand:
        counts = [c if i in cand else 0 for i, c in enumerate(counts)]
    best = int(np.argmax(counts))
    if counts[best] == 0:
        continue
    if counts[best] >= 0.9 * tot:
        tie = [i for i in range(len(OBJ)) if counts[i] == counts[best]]
        best = min(tie, key=lambda i: area[i])
        owner[sl][m & boxes[best][sl]] = best
        # lo que sobresale de la caja también es del objeto
        owner[sl][m & ~boxes[best][sl]] = best
    else:
        sub = owner[sl]
        for i in order_small[::-1]:
            pass
        for i in order_small[::-1]:  # grandes primero, pequeños sobrescriben
            sel = m & boxes[i][sl]
            sub[sel] = i
# píxeles sin núcleo (contornos): al más cercano
idx = nd.distance_transform_edt(owner < 0, return_distances=False, return_indices=True)
near = owner[idx[0], idx[1]]
inside_any = boxes.any(axis=0)
fill = (owner < 0) & opaque & inside_any
owner[fill] = near[fill]
owner[~opaque] = -1
# contornos semitransparentes (alpha<=40)
semi = (alpha > 0) & ~opaque
owner[semi & inside_any] = near[semi & inside_any]

# ---------------------------------------------------------------- fondo
fondo = Image.fromarray(floor).convert('RGBA')
fondo.alpha_composite(Image.fromarray(top))
bake = np.zeros_like(objs)
unowned = (alpha > 0) & (owner < 0)
bake[unowned] = objs[unowned]
for i, (_, _, t) in enumerate(OBJ):
    if t in ('muro', 'suelo', 'hoyo'):
        m = owner == i
        bake[m] = objs[m]
fondo.alpha_composite(Image.fromarray(bake))
fondo.convert('RGB').save(OUT + '/fondo.png')

# ---------------------------------------------------------------- murete delantero
top_a = top[..., 3] > 0
wall_a = wall[..., 3] > 60
parapet = wall_a & ~nd.binary_dilation(top_a, iterations=4)
parapet = nd.binary_opening(parapet, iterations=1)
yy, xx = np.mgrid[0:H, 0:W]
# sólo la franja delantera (por debajo de la línea entre las esquinas izq. y der.)
line = 520 + (xx - 40) * (450 - 520) / (1310 - 40)
parapet &= yy > line + 8
lab, n = nd.label(parapet)
sizes = nd.sum(parapet, lab, range(n + 1))
parapet = np.isin(lab, [i for i in range(1, n + 1) if sizes[i] > 400])
parapet = nd.binary_dilation(parapet, iterations=2)
pp = np.zeros((H, W, 4), np.uint8)
pp[..., :3] = floor
pp[..., 3] = np.where(parapet, 255, 0)
solid_px = np.isin(owner, [i for i, o in enumerate(OBJ) if o[2] == 'solido']) & (alpha > 60)
pp[solid_px & ~np.isin(owner, [i for i, o in enumerate(OBJ) if o[2] == 'delante'])] = 0
for i, (_, _, t) in enumerate(OBJ):
    if t == 'delante':
        m = owner == i
        pp[m] = objs[m]
        parapet |= m
ys, xs = np.nonzero(pp[..., 3])
px0, py0, px1, py1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
Image.fromarray(pp[py0:py1, px0:px1]).save(OUT + '/delante.png')

# ---------------------------------------------------------------- suelo transitable
# el vacío negro que rodea la iglesia (conectado con el borde de la imagen);
# así las baldosas en sombra junto a los muros siguen siendo suelo
dark = floor.astype(int).max(axis=2) < 40
lab, n = nd.label(dark)
borde = set(np.unique(np.concatenate([lab[0], lab[:, 0], lab[:, -1]]))) - {0}
vacio = np.isin(lab, list(borde))
floor_m = ~nd.binary_dilation(vacio, iterations=2)
walk = floor_m & ~top_a & ~nd.binary_dilation(parapet & (pp[..., 3] > 0), iterations=1)
# pared del murete: lo que hay por encima del murete hasta su cara superior también es muro
# (wall.jpeg da la silueta completa del murete)
walk &= ~(wall_a & (yy > line + 8))

footprints = {}
hulls = {}


def lower_hull(xs_, ys_):
    """Borde inferior (y máx.) de la envolvente convexa, por columna."""
    pts = {}
    for x, y in zip(xs_, ys_):
        if y > pts.get(x, -1):
            pts[x] = y
    P = sorted(pts.items())
    hull = []
    for p in P:  # cadena con y máxima (abajo en pantalla)
        while len(hull) >= 2:
            (x1, y1), (x2, y2) = hull[-2], hull[-1]
            if (x2 - x1) * (p[1] - y1) - (y2 - y1) * (p[0] - x1) >= 0:
                hull.pop()
            else:
                break
        hull.append(p)
    xs_h = np.array([h[0] for h in hull]); ys_h = np.array([h[1] for h in hull])
    xr = np.arange(xs_h[0], xs_h[-1] + 1)
    return xr, np.interp(xr, xs_h, ys_h)


MANUAL = {  # nombre -> (xl, xf, yf, xr): esquina izq., x e y de la esquina frontal, esquina der.
    'AltarGrande': (85, 115, 535, 176),
    'Pilar1': (280, 311, 550, 342), 'Pilar2': (413, 446, 482, 479),
    'Pilar3': (549, 581, 417, 613), 'Pilar4': (996, 1027, 484, 1058),
    'PilarRoto1': (858, 892, 562, 926), 'PilarRoto2': (720, 751, 618, 783),
    'PilarRoto3': (585, 618, 684, 651),
    'Columna1': (178, 196, 483, 214), 'Columna2': (689, 707, 337, 725),
    'Columna3': (1121, 1138, 415, 1155),
    'Candelabro1': (733, 743, 368, 753), 'Candelabro2': (978, 990, 492, 1002),
    'Atril': (1100, 1110, 403, 1120),
    'Hornacina1': (222, 244, 466, 287), 'Hornacina2': (493, 514, 335, 560),
    'Hornacina3': (638, 672, 310, 689), 'Mesa': (349, 375, 403, 423),
    'AltarMayor': (830, 901, 401, 931), 'Candelero': (921, 976, 355, 990),
    'Arca': (484, 524, 451, 532), 'TumbaAbierta': (984, 1014, 589, 1079),
    'Caja1': (1082, 1097, 547, 1126), 'Silla': (195, 223, 612, 237),
    'Banco1': (338, 402, 595, 419), 'Banco2': (389, 452, 571, 471),
    'Banco3': (431, 496, 550, 514), 'Banco4': (485, 540, 529, 557),
    'Banco5': (513, 580, 509, 599), 'Banco7': (640, 664, 469, 682),
    'Banco8': (489, 554, 669, 572), 'Banco9': (539, 576, 625, 597),
    'Banco11': (659, 695, 599, 713), 'Banco12': (668, 727, 560, 731), 'TumbaRota': (838, 870, 660, 934),
    'Banco10': (584, 655, 622, 670), 'Banco13': (713, 800, 557, 836), 'Banco6': (556, 622, 487, 641), 'Cubo': (958, 972, 612, 987),
}
# objetos macizos: no se puede caminar por detrás de su silueta (altares, muebles bajos...)
MACIZO = {'AltarGrande', 'AltarMayor', 'Hornacina1', 'Hornacina2', 'Hornacina3', 'Mesa',
          'Candelero', 'Arca', 'TumbaAbierta', 'TumbaRota', 'Caja1', 'Cubo'}
FP = {}      # nombre -> (L, F, R, B) esquinas de la huella


def huella(m):
    m2 = nd.binary_opening(m, iterations=2)
    lab_, n_ = nd.label(m2)
    if n_ == 0:
        m2 = m
    else:
        sz = nd.sum(m2, lab_, range(n_ + 1))
        m2 = lab_ == int(np.argmax(sz[1:]) + 1)
    ys_, xs_ = np.nonzero(m2)
    low = {}
    for x, y in zip(xs_, ys_):
        if y > low.get(x, -1):
            low[x] = y
    X = np.array(sorted(low)); Y = np.array([low[x] for x in X])
    yf = Y.max()
    xf = X[Y >= yf - 1].mean()
    v = yf - 0.5 * np.abs(X - xf)
    ok = Y >= v - 3
    xl, xr = X[ok].min(), X[ok].max()
    return xl, xf, yf, xr


for i, (name, _, t) in enumerate(OBJ):
    m = owner == i
    if not m.any():
        print('VACIO', name, file=sys.stderr)
        continue
    if t == 'solido':
        xl, xf, yf, xr = MANUAL.get(name) or huella(m & (alpha > 128))
        F = np.array([xf, yf], float)
        Lc = np.array([xl, yf - 0.5 * (xf - xl)])
        Rc = np.array([xr, yf - 0.5 * (xr - xf)])
        Bc = Lc + Rc - F
        FP[name] = (Lc, F, Rc, Bc)
        c = (Lc + Rc) / 2
        k = 1.0
        poly = [tuple(c + (p - c) * k) for p in (Lc, F, Rc, Bc)]
        im_ = Image.new('L', (W, H), 0)
        ImageDraw.Draw(im_).polygon(poly, fill=1)
        fp = np.array(im_, bool)
        if fp.sum() < 20:  # objetos finos: al menos un rombo pequeño
            im_ = Image.new('L', (W, H), 0)
            ImageDraw.Draw(im_).polygon([(F[0] - 7, F[1] - 4), (F[0], F[1] - 8), (F[0] + 7, F[1] - 4), (F[0], F[1])], fill=1)
            fp = np.array(im_, bool)
        footprints[name] = fp
        walk &= ~fp
        print('%-13s xl=%d xf=%.0f yf=%d xr=%d' % (name, xl, xf, yf, xr))
        if name in MACIZO:
            # todo lo que el dibujo tapa por detrás de la cara frontal también es sólido
            # (no se puede pasar entre el objeto y la pared ni por encima de él)
            sil = nd.binary_fill_holes(m & (alpha > 128))
            Lc_, F_, Rc_ = Lc, F, Rc
            xs_ = np.arange(W)
            base = np.where(xs_ <= F_[0], Lc_[1] + (xs_ - Lc_[0]) * 0.5, F_[1] - (xs_ - F_[0]) * 0.5)
            col = np.zeros((H, W), bool)
            x_in = (xs_ >= Lc_[0]) & (xs_ <= Rc_[0])
            col[:, x_in] = True
            detras = sil & col & (yy <= base[None, :])
            # rellenar cada columna desde la base hasta lo más alto de la silueta
            for x in np.nonzero(detras.any(axis=0))[0]:
                ys_c = np.nonzero(detras[:, x])[0]
                detras[ys_c.min():int(base[x]) + 1, x] = True
            fp |= detras
            footprints[name] = fp
            walk &= ~fp
    elif t == 'hoyo':
        fp = nd.binary_erosion(m, iterations=4)
        footprints[name] = fp
        walk &= ~fp


def base_y(name, x):
    Lc, F, Rc, _ = FP[name]
    x = min(max(x, Lc[0]), Rc[0])
    if x <= F[0]:
        return Lc[1] + (x - Lc[0]) * 0.5
    return F[1] - (x - F[0]) * 0.5

# puerta: umbral transitable
door_poly = [(1192, 412), (1258, 436), (1250, 462), (1184, 438)]
dm = Image.new('L', (W, H), 0)
ImageDraw.Draw(dm).polygon(door_poly, fill=1)
walk |= np.array(dm, bool) & floor_m
# la imagen corta el suelo por abajo: no salir de cámara
walk &= yy < 738
# nos quedamos con la región principal
lab, n = nd.label(walk)
sizes = nd.sum(walk, lab, range(n + 1))
walk = lab == int(np.argmax(sizes[1:]) + 1)
walk = nd.binary_opening(walk, iterations=2)
Image.fromarray((walk * 255).astype(np.uint8)).save(SCR + '/walk.png')
# Mapa de distancia al borde bloqueado para `CapaNavegacion` (fase IA 8.2).
# Cada píxel vale la distancia en px (0..63; 63 = holgura amplia) y el juego
# lo usa como umbral para el radio real del cuerpo del enemigo.
_nav = np.clip(nd.distance_transform_cdt(walk, metric='chessboard'), 0, 63)
Image.fromarray(_nav.astype(np.uint8)).save(OUT + '/navegacion.png')

# colisiones: columnas de 4 px con lo bloqueado cerca de lo transitable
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
# fundir columnas contiguas con el mismo tramo
rects.sort(key=lambda r: (r[1], r[3], r[0]))
merged = []
for r_ in rects:
    if merged and merged[-1][1] == r_[1] and merged[-1][3] == r_[3] and merged[-1][0] + merged[-1][2] == r_[0]:
        m_ = merged[-1]
        merged[-1] = (m_[0], m_[1], m_[2] + r_[2], m_[3])
    else:
        merged.append(r_)
rects = merged

# ---------------------------------------------------------------- sprites de objetos
sprites = []  # (name, png_rel, x0, y0, w, h, strips[(cx, base)])
for i, (name, _, t) in enumerate(OBJ):
    if t != 'solido' or name not in FP:
        continue
    m = owner == i
    ys_, xs_ = np.nonzero(m)
    x0, y0, x1, y1 = xs_.min(), ys_.min(), xs_.max() + 1, ys_.max() + 1
    img = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
    sub = m[y0:y1, x0:x1]
    img[sub] = objs[y0:y1, x0:x1][sub]
    if name.startswith(MADERA):
        # restos del fondo blanco que asoman entre las patas
        c_ = img[..., :3].astype(int)
        claro = (c_.min(axis=2) > 165) & (c_.max(axis=2) - c_.min(axis=2) < 30)
        claro = nd.binary_dilation(claro, iterations=1) & (c_.min(axis=2) > 120) & (c_.max(axis=2) - c_.min(axis=2) < 40)
        img[claro, 3] = 0
    fn = 'obj_%s.png' % name.lower()
    Image.fromarray(img).save(OUT + '/' + fn)
    strips = []
    for cx in range(0, x1 - x0, STRIP):
        if not sub[:, cx:cx + STRIP].any():
            continue
        bb = max(base_y(name, x) for x in range(x0 + cx, min(x1, x0 + cx + STRIP)))
        strips.append((int(cx), int(round(bb))))
    sprites.append((name, fn, int(x0), int(y0), int(x1 - x0), int(y1 - y0), strips))

# ---------------------------------------------------------------- velas
src_l = objs
R, G, B = [src_l[..., k].astype(int) for k in range(3)]
flame = (alpha > 100) & (R > 235) & (G > 190) & (B < 200) & (R - B > 45)
flame = nd.binary_dilation(flame, iterations=2)
lab, n = nd.label(flame)
pts = []
for k, sl in enumerate(nd.find_objects(lab), 1):
    cnt = (lab[sl] == k).sum()
    if cnt < 6:
        continue
    cy, cx = nd.center_of_mass(lab == k)
    pts.append([cx, cy, cnt])
# agrupar llamas cercanas en una sola luz
lights = []
for p in sorted(pts, key=lambda p: -p[2]):
    for l in lights:
        if (l[0] - p[0]) ** 2 + (l[1] - p[1]) ** 2 < 28 ** 2:
            tot = l[2] + p[2]
            l[0] = (l[0] * l[2] + p[0] * p[2]) / tot
            l[1] = (l[1] * l[2] + p[1] * p[2]) / tot
            l[2] = tot
            l[3] += 1
            break
    else:
        lights.append([p[0], p[1], p[2], 1])

json.dump({
    'sprites': sprites, 'rects': rects, 'lights': lights,
    'parapet': [int(px0), int(py0)],
}, open(SCR + '/scene.json', 'w'), default=lambda o: o.item())

# imagen de control
dbg = Image.open(OUT + '/fondo.png').convert('RGBA')
ov = np.zeros((H, W, 4), np.uint8)
rng = np.random.default_rng(3)
for i in range(len(OBJ)):
    c = rng.integers(60, 255, 3)
    ov[owner == i] = [*c, 120]
for fp in footprints.values():
    ov[fp] = [255, 0, 0, 160]
for n_,(Lc,F,Rc,Bc) in FP.items():
    pass
ov[blocked] = [0, 0, 255, 90]
dbg.alpha_composite(Image.fromarray(ov))
d = ImageDraw.Draw(dbg)
for l in lights:
    d.ellipse([l[0] - 4, l[1] - 4, l[0] + 4, l[1] + 4], outline=(255, 255, 0))
for i, (name, (x0, y0, x1, y1), t) in enumerate(OBJ):
    d.text((x0, y0), name, fill=(255, 255, 255))
dbg.save(SCR + '/debug.png')
print(len(sprites), 'sprites', sum(len(s[6]) for s in sprites), 'tiras', len(rects), 'rects', len(lights), 'luces')


if os.environ.get('DBG_WALK'):
    o = np.array(Image.open(OUT + '/fondo.png').convert('RGB'))
    o[vacio] = (o[vacio] * 0.4 + [0, 0, 150]).astype(np.uint8)
    for fp in footprints.values():
        o[fp] = (o[fp] * 0.4 + [150, 0, 0]).astype(np.uint8)
    o[top_a] = (o[top_a] * 0.5 + [0, 100, 0]).astype(np.uint8)
    Image.fromarray(o).save(os.environ['DBG_WALK'])
