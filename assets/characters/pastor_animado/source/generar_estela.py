# Genera la estela del ataque a partir de la trayectoria real del extremo del
# baston. Se ejecuta en Blender sobre pastor_animado.blend, despues de
# generar_ataque.py. Sustituye la malla de Estela por una cinta ancha.

import bpy
import math
from mathutils import Vector

F_START = 13.0
F_END = 22.0
STEPS = 36          # muestras a lo largo de la trayectoria
ANCHO_MAX = 1.90    # metros (la anchura del personaje es ~0.65)
MARGEN = 0.10       # recorte en los extremos (0..0.5)
COLOR = (0.82, 0.12, 1.0)


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def sample_path():
    sc = bpy.context.scene
    staff = bpy.data.objects["staff"]
    pts = []
    for i in range(STEPS + 1):
        f = F_START + (F_END - F_START) * i / STEPS
        base = int(math.floor(f))
        sc.frame_set(base, subframe=f - base)
        bpy.context.view_layer.update()
        # extremo largo del baston: +Y local
        pts.append(staff.matrix_world @ Vector((0.0, 0.7, 0.0)))
    return pts


def suavizar(pts, pases=2):
    for _ in range(pases):
        out = [pts[0].copy()]
        for i in range(1, len(pts) - 1):
            out.append((pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) / 4.0)
        out.append(pts[-1].copy())
        pts = out
    return pts


def build():
    pts = suavizar(sample_path())
    n = len(pts)
    verts = []
    loops_col = []

    # Anchura radial: una cinta plana y ancha alrededor del cuerpo. Al no
    # girar con la tangente no se retuerce ni forma dientes en el barrido.
    wdirs = []
    for p in pts:
        radial = Vector((p.x, p.y, 0.0))
        if radial.length < 1e-4:
            radial = Vector((0.0, 1.0, 0.0))
        radial.normalize()
        wdirs.append(radial)

    rows = [
        (-1.0, 0.45), (-0.72, 0.75), (-0.38, 0.95),
        (0.0, 1.0),
        (0.38, 0.95), (0.72, 0.75), (1.0, 0.45),
    ]
    for i, p in enumerate(pts):
        wdir = wdirs[i]
        t = i / float(n - 1)
        u = max(0.0, min(1.0, (t - MARGEN) / (1.0 - 2.0 * MARGEN)))
        # cinta ancha casi uniforme, con los extremos afilados
        ends = smooth(min(1.0, t / 0.14)) * smooth(min(1.0, (1.0 - t) / 0.14))
        bump = 0.72 + 0.28 * math.sin(math.pi * u)
        ancho = ANCHO_MAX * ends * bump
        for k, (off, alfa) in enumerate(rows):
            verts.append(p + wdir * (ancho * 0.5 * off))
            loops_col.append((t, alfa))

    faces = []
    row_count = len(rows)
    for i in range(n - 1):
        for k in range(row_count - 1):
            a = i * row_count + k
            b = a + 1
            c = a + row_count
            d = c + 1
            faces.append((a, c, d))
            faces.append((a, d, b))

    me = bpy.data.meshes.new("EstelaAtaque")
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()

    # UV.x = avance a lo largo del golpe; el shader lo usa para revelar la
    # estela detras de la punta del baston.
    uv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            i = vi // row_count
            k = vi % row_count
            uv.data[li].uv = (i / float(n - 1), k / float(row_count - 1))

    estela = bpy.data.objects["Estela"]
    mat = bpy.data.materials.get("EstelaEspada")
    if mat:
        me.materials.append(mat)
        # La emision blanca del material original lavaba el color violeta.
        for nodo in mat.node_tree.nodes:
            if nodo.type == "BSDF_PRINCIPLED":
                nodo.inputs["Emission Strength"].default_value = 0.0

    ca = me.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    # color por esquina: alfa por posicion y por fila
    vidx = {i: [] for i in range(len(verts))}
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            vidx[vi].append(li)
    for vi, lis in vidx.items():
        t, alfa_fila = loops_col[vi]
        u = max(0.0, min(1.0, (t - MARGEN) / (1.0 - 2.0 * MARGEN)))
        alfa = (math.sin(math.pi * u) ** 0.35) * alfa_fila
        col = (COLOR[0], COLOR[1], COLOR[2], alfa)
        for li in lis:
            ca.data[li].color = col

    for poly in me.polygons:
        poly.use_smooth = True

    estela.data = me
    estela.hide_render = False
    estela.hide_set(False)
    print("ESTELA generada: %d puntos, %d vertices, %d caras" % (n, len(verts), len(faces)))


build()
for _obj in bpy.data.objects:
    _obj.hide_set(False)
    _obj.hide_render = False
bpy.ops.wm.save_as_mainfile(filepath="/home/erik/Proyectos/mitologika/assets/characters/pastor_animado/source/pastor_animado.blend")
