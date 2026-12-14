"""Escena de Blender de la arena isométrica (1344x756, proyección 2:1).

Se ejecuta con:
    blender --background --python tools/arena/render_arena.py

Construye la arena completa (suelo de losas, muro perimetral bajo y cuatro
columnas de piedra), guarda tools/arena/arena.blend y deja dos renders en
build/ para que key.py los procese:

    fondo_bruto.png     suelo + muro perimetral, sin columnas
    columna_bruto.png   una columna aislada sobre fondo transparente
"""
import math
import os
import random
import sys

import bpy

AQUI = os.path.dirname(os.path.abspath(__file__))
if AQUI not in sys.path:
    sys.path.insert(0, AQUI)
import layout as L  # noqa: E402

BUILD = os.path.join(AQUI, 'build')


def srgb(r, g, b):
    def c(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (c(r), c(g), c(b), 1.0)


def crear_material(nombre, color, rugosidad=0.86, ruido=0.0):
    mat = bpy.data.materials.new(nombre)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = color
    bsdf.inputs['Roughness'].default_value = rugosidad
    if 'Specular IOR Level' in bsdf.inputs:
        bsdf.inputs['Specular IOR Level'].default_value = 0.18
    if ruido > 0.0:
        tex = nt.nodes.new('ShaderNodeTexNoise')
        tex.inputs['Scale'].default_value = 26.0
        tex.inputs['Detail'].default_value = 3.0
        tex.inputs['Roughness'].default_value = 0.55
        bump = nt.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = ruido
        bump.inputs['Distance'].default_value = 0.035
        nt.links.new(tex.outputs['Fac'], bump.inputs['Height'])
        nt.links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])
    return mat


MAT_SUELO = []
MAT_JUNTA = None
MAT_MURO = None
MAT_MURO_OSCURO = None
MAT_PIEDRA = None
MAT_PIEDRA_CLARA = None
MAT_PIEDRA_OSCURA = None


def crear_materiales():
    global MAT_SUELO, MAT_JUNTA, MAT_MURO, MAT_MURO_OSCURO
    global MAT_PIEDRA, MAT_PIEDRA_CLARA, MAT_PIEDRA_OSCURA
    MAT_SUELO = [
        crear_material('suelo_%d' % i, c, 0.88, 0.22)
        for i, c in enumerate([
            srgb(72, 76, 82), srgb(82, 84, 88), srgb(64, 68, 76),
            srgb(78, 79, 80), srgb(69, 74, 74), srgb(86, 85, 82),
            srgb(60, 64, 72),
        ])
    ]
    MAT_JUNTA = crear_material('junta', srgb(17, 20, 26), 0.95)
    MAT_MURO = crear_material('muro', srgb(88, 92, 100), 0.88, 0.25)
    MAT_MURO_OSCURO = crear_material('muro_oscuro', srgb(57, 62, 72), 0.90, 0.2)
    MAT_PIEDRA = crear_material('piedra', srgb(112, 114, 118), 0.85, 0.28)
    MAT_PIEDRA_CLARA = crear_material('piedra_clara', srgb(134, 135, 136), 0.82, 0.25)
    MAT_PIEDRA_OSCURA = crear_material('piedra_oscura', srgb(79, 83, 92), 0.88, 0.25)


def nuevo_objeto(nombre, malla):
    obj = bpy.data.objects.new(nombre, malla)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def crear_caja(nombre, sx, sy, sz, loc, mat, bisel=0.0, rot_z=0.0):
    hx, hy, hz = sx / 2.0, sy / 2.0, sz / 2.0
    verts = [
        (-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz),
        (-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz),
    ]
    faces = [
        (0, 3, 2, 1), (4, 5, 6, 7),
        (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
    ]
    malla = bpy.data.meshes.new(nombre + '_malla')
    malla.from_pydata(verts, [], faces)
    malla.materials.append(mat)
    malla.update()
    obj = nuevo_objeto(nombre, malla)
    obj.location = loc
    obj.rotation_euler = (0.0, 0.0, rot_z)
    if bisel > 0.0:
        mod = obj.modifiers.new('Bisel', 'BEVEL')
        mod.width = bisel
        mod.segments = 2
        mod.limit_method = 'ANGLE'
    return obj


def crear_cono(nombre, r1, r2, alto, loc, mat, lados=24):
    verts = []
    for z, r in ((-alto / 2.0, r1), (alto / 2.0, r2)):
        for i in range(lados):
            a = 2.0 * math.pi * i / lados
            verts.append((r * math.cos(a), r * math.sin(a), z))
    faces = []
    for i in range(lados):
        j = (i + 1) % lados
        faces.append((i, j, lados + j, lados + i))
    faces.append(tuple(range(lados - 1, -1, -1)))
    faces.append(tuple(range(lados, lados * 2)))
    malla = bpy.data.meshes.new(nombre + '_malla')
    malla.from_pydata(verts, [], faces)
    malla.materials.append(mat)
    malla.update()
    obj = nuevo_objeto(nombre, malla)
    obj.location = loc
    return obj


def crear_suelo():
    """Losas de 0,375 unidades (24x24) en una sola malla con variación de tono."""
    rng = random.Random(20261214)
    n = 24
    paso = L.FLOOR_SIDE / n
    gap = 0.022
    z0, z1 = -0.10, 0.0
    semilla = paso / 2.0 - gap / 2.0
    verts, faces, indices = [], [], []
    for ix in range(n):
        for iy in range(n):
            cx = -L.FLOOR_HALF + paso / 2.0 + ix * paso
            cy = -L.FLOOR_HALF + paso / 2.0 + iy * paso
            x0, x1 = cx - semilla, cx + semilla
            y0, y1 = cy - semilla, cy + semilla
            # Leve desnivel por losa para que la luz marque las juntas.
            zt = z1 + rng.uniform(-0.006, 0.006)
            base = len(verts)
            verts += [
                (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                (x0, y0, zt), (x1, y0, zt), (x1, y1, zt), (x0, y1, zt),
            ]
            faces += [
                (base + 0, base + 3, base + 2, base + 1),
                (base + 4, base + 5, base + 6, base + 7),
                (base + 0, base + 1, base + 5, base + 4),
                (base + 1, base + 2, base + 6, base + 5),
                (base + 2, base + 3, base + 7, base + 6),
                (base + 3, base + 0, base + 4, base + 7),
            ]
            idx = rng.randrange(len(MAT_SUELO))
            indices += [idx] * 6
    malla = bpy.data.meshes.new('suelo_malla')
    malla.from_pydata(verts, [], faces)
    for m in MAT_SUELO:
        malla.materials.append(m)
    malla.update()
    for poli, idx in zip(malla.polygons, indices):
        poli.material_index = idx
    obj = nuevo_objeto('Suelo', malla)
    return obj


def crear_estructura():
    objs = []
    # Losa base bajo las juntas.
    objs.append(crear_caja('Losa', 9.0, 9.0, 0.5, (0, 0, -0.27), MAT_JUNTA))
    # Muro perimetral bajo, entre ±4.5 y ±4.8.
    c = L.FLOOR_HALF + L.MURO_GROSOR_MUNDO / 2.0
    largo = L.MURO_EXTERNO * 2.0
    alto = L.MURO_ALTO + 0.30
    zc = L.MURO_ALTO - alto / 2.0
    for nombre, sx, sy, x, y in [
        ('MuroN', largo, L.MURO_GROSOR_MUNDO, 0.0, c),
        ('MuroS', largo, L.MURO_GROSOR_MUNDO, 0.0, -c),
        ('MuroE', L.MURO_GROSOR_MUNDO, largo, c, 0.0),
        ('MuroO', L.MURO_GROSOR_MUNDO, largo, -c, 0.0),
    ]:
        objs.append(crear_caja(nombre, sx, sy, alto, (x, y, zc), MAT_MURO, 0.025))
    # Remate ligeramente más claro sobre el muro.
    zt = L.MURO_ALTO + 0.015
    for nombre, sx, sy, x, y in [
        ('RemateN', largo + 0.08, L.MURO_GROSOR_MUNDO + 0.08, 0.0, c),
        ('RemateS', largo + 0.08, L.MURO_GROSOR_MUNDO + 0.08, 0.0, -c),
        ('RemateE', L.MURO_GROSOR_MUNDO + 0.08, largo + 0.08, c, 0.0),
        ('RemateO', L.MURO_GROSOR_MUNDO + 0.08, largo + 0.08, -c, 0.0),
    ]:
        objs.append(crear_caja(nombre, sx, sy, 0.06, (x, y, zt), MAT_MURO_OSCURO, 0.02))
    # Postes en las cuatro esquinas exteriores.
    p = L.MURO_EXTERNO - 0.14
    for i, (x, y) in enumerate([(-p, -p), (p, -p), (p, p), (-p, p)]):
        objs.append(crear_caja('Poste%d' % (i + 1), 0.40, 0.40, 0.64,
                               (x, y, 0.02), MAT_PIEDRA_OSCURA, 0.035))
        objs.append(crear_caja('PosteTapa%d' % (i + 1), 0.46, 0.46, 0.09,
                               (x, y, 0.37), MAT_PIEDRA, 0.025))
    return objs


def crear_columna(prefijo, x, y):
    """Columna clásica mínima: plinto, toro, fuste, collarino, equino y ábaco.
    El centro de la huella (x, y, z=0) coincide con el origen de la base."""
    objs = []
    objs.append(crear_caja(prefijo + '_Plinto', 0.48, 0.48, 0.14,
                           (x, y, 0.07), MAT_PIEDRA_OSCURA, 0.018))
    objs.append(crear_cono(prefijo + '_Toro', 0.225, 0.225, 0.07,
                           (x, y, 0.175), MAT_PIEDRA, 20))
    objs.append(crear_cono(prefijo + '_Fuste', 0.16, 0.135, 1.0,
                           (x, y, 0.71), MAT_PIEDRA, 24))
    objs.append(crear_cono(prefijo + '_Collarino', 0.17, 0.17, 0.055,
                           (x, y, 1.2375), MAT_PIEDRA_CLARA, 20))
    objs.append(crear_cono(prefijo + '_Equino', 0.215, 0.215, 0.075,
                           (x, y, 1.3025), MAT_PIEDRA, 20))
    objs.append(crear_caja(prefijo + '_Abaco', 0.46, 0.46, 0.14,
                           (x, y, 1.41), MAT_PIEDRA_CLARA, 0.022))
    return objs


def configurar_escena():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    escena = bpy.context.scene
    escena.render.engine = 'BLENDER_EEVEE'
    escena.render.resolution_x = L.W
    escena.render.resolution_y = L.H
    escena.render.resolution_percentage = 100
    escena.render.image_settings.file_format = 'PNG'
    escena.render.image_settings.color_depth = '8'
    escena.render.film_transparent = False
    escena.view_settings.view_transform = 'Standard'
    escena.view_settings.look = 'None'
    escena.view_settings.exposure = 0.0
    escena.view_settings.gamma = 1.0
    escena.eevee.taa_render_samples = 32
    escena.eevee.use_shadows = True

    mundo = bpy.data.worlds.new('Noche')
    mundo.use_nodes = True
    bg = mundo.node_tree.nodes.get('Background')
    bg.inputs['Color'].default_value = srgb(10, 13, 19)
    bg.inputs['Strength'].default_value = 1.0
    escena.world = mundo

    cam_data = bpy.data.cameras.new('Camara')
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = L.ORTHO_SCALE
    cam = bpy.data.objects.new('Camara', cam_data)
    escena.collection.objects.link(cam)
    # Yaw 45°, elevación 30° -> proyección 2:1 con las columnas verticales.
    cam.rotation_euler = (math.radians(60.0), 0.0, math.radians(45.0))
    cam.location = (0.6123724357 * 30.0, -0.6123724357 * 30.0, 0.5 * 30.0)
    escena.camera = cam
    return escena


def mirar(obj, objetivo):
    from mathutils import Vector
    direccion = Vector(objetivo) - obj.location
    obj.rotation_euler = direccion.to_track_quat('-Z', 'Y').to_euler()


def crear_luces(escena):
    sol = bpy.data.lights.new('Sol', 'SUN')
    sol.energy = 3.1
    sol.color = (1.0, 0.93, 0.82)
    sol.angle = math.radians(7.0)
    o_sol = bpy.data.objects.new('Sol', sol)
    escena.collection.objects.link(o_sol)
    o_sol.location = (5.0, -7.0, 11.0)
    mirar(o_sol, (0.0, 0.0, 0.0))

    relleno = bpy.data.lights.new('Relleno', 'AREA')
    relleno.energy = 420.0
    relleno.color = (0.70, 0.80, 1.0)
    relleno.size = 7.0
    o_relleno = bpy.data.objects.new('Relleno', relleno)
    escena.collection.objects.link(o_relleno)
    o_relleno.location = (-6.5, -3.5, 6.0)
    mirar(o_relleno, (0.0, 0.0, 0.0))

    lateral = bpy.data.lights.new('Lateral', 'AREA')
    lateral.energy = 180.0
    lateral.color = (0.85, 0.9, 1.0)
    lateral.size = 5.0
    o_lateral = bpy.data.objects.new('Lateral', lateral)
    escena.collection.objects.link(o_lateral)
    o_lateral.location = (0.0, 6.0, 5.0)
    mirar(o_lateral, (0.0, 0.0, 0.0))


def main():
    os.makedirs(BUILD, exist_ok=True)
    escena = configurar_escena()
    crear_materiales()
    crear_luces(escena)

    crear_suelo()
    estructura = crear_estructura()
    columnas = []
    for i, (px, py) in enumerate(L.COLUMNAS):
        x, y, _ = L.pixel_a_mundo(px, py)
        columnas += crear_columna('Columna%d' % (i + 1), x, y)

    # El .blend guarda la arena completa, con sus cuatro columnas.
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(AQUI, 'arena.blend'))

    # 1) Fondo: suelo y muro, sin columnas (van como sprites con Y-sort).
    for obj in columnas:
        obj.hide_render = True
    escena.render.film_transparent = False
    escena.render.image_settings.color_mode = 'RGB'
    escena.render.filepath = os.path.join(BUILD, 'fondo_bruto.png')
    bpy.ops.render.render(write_still=True)

    # 2) Sprite de una columna, sobre fondo transparente y con la misma cámara.
    for obj in estructura:
        obj.hide_render = True
    for obj in bpy.data.objects:
        if obj.name == 'Suelo':
            obj.hide_render = True
    sprite = crear_columna('SpriteColumna', 0.0, 0.0)
    for obj in sprite:
        obj.hide_render = False
    escena.render.film_transparent = True
    escena.render.image_settings.color_mode = 'RGBA'
    escena.render.filepath = os.path.join(BUILD, 'columna_bruto.png')
    bpy.ops.render.render(write_still=True)
    print('arena: renders de Blender en', BUILD)


if __name__ == '__main__':
    main()
