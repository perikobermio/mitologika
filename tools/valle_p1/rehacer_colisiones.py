"""Regenera las colisiones de rocas y muretes del valle P1 en Blender.

Uso:
    blender -b assets/scenes/valle_p1/valle_p1.blend \
        --python tools/valle_p1/rehacer_colisiones.py

Reconstruye `COL_Rocas` con el casco convexo de cada malla de la colección
`Rocas` (rocas y afloramientos), crea/actualiza `COL_Muretes_Patio` con el
casco convexo de cada `Murete_*` de `Baserris` y copia la superficie visible
de los tableros de los puentes en `COL_Puente_Principal_Deck` y
`COL_Puente_Secundario_Deck` (estaban 0,22 m por debajo y los pies se hundían
en la madera). Después guarda el `.blend` y exporta `valle_p1.glb` con las
mismas opciones del export original (extras y colecciones como nodos,
cámaras y luces fuera).
"""

import os

import bmesh
import bpy
from mathutils import Matrix

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BLEND = os.path.join(RAIZ, "assets", "scenes", "valle_p1", "valle_p1.blend")
GLB = os.path.join(RAIZ, "assets", "scenes", "valle_p1", "valle_p1.glb")
MATERIAL = "Proxy colisión invisible"


def _tris_casco(obj):
    """Devuelve triángulos (Vector, Vector, Vector) del casco convexo en mundo."""
    mw = obj.matrix_world
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        v.co = mw @ v.co
    res = bmesh.ops.convex_hull(bm, input=list(bm.verts), use_existing_faces=False)
    caras = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace)]
    tris = []
    for cara in caras:
        vs = [v.co.copy() for v in cara.verts]
        for i in range(1, len(vs) - 1):
            tris.append((vs[0], vs[i], vs[i + 1]))
    bm.free()
    return tris


def _mallas_de(coleccion, prefijo):
    return sorted(
        (
            o
            for o in bpy.data.collections[coleccion].objects
            if o.type == "MESH" and o.name.startswith(prefijo)
        ),
        key=lambda o: o.name,
    )


def _rehacer_malla(objeto, fuentes):
    """Sustituye la geometría de la malla proxy por los cascos de las fuentes."""
    tris = []
    for fuente in fuentes:
        tris.extend(_tris_casco(fuente))
    verts = []
    caras = []
    for tri in tris:
        base = len(verts)
        verts.extend(tri)
        caras.append((base, base + 1, base + 2))
    inversa = objeto.matrix_world.inverted()
    verts_locales = [inversa @ v for v in verts]

    malla = objeto.data
    malla.clear_geometry()
    malla.from_pydata(verts_locales, [], caras)
    malla.update()
    material = bpy.data.materials.get(MATERIAL)
    if material is not None and material.name not in [m.name for m in malla.materials if m]:
        malla.materials.clear()
        malla.materials.append(material)
    return len(tris), len(fuentes)


def _copiar_superficie(objeto, fuente):
    """Copia en el proxy la geometría visible de la fuente (misma topología)."""
    mw = fuente.matrix_world
    inversa = objeto.matrix_world.inverted()
    verts = [inversa @ (mw @ v.co) for v in fuente.data.vertices]
    caras = [tuple(p.vertices) for p in fuente.data.polygons]
    malla = objeto.data
    malla.clear_geometry()
    malla.from_pydata(verts, [], caras)
    malla.update()
    material = bpy.data.materials.get(MATERIAL)
    if material is not None and material.name not in [m.name for m in malla.materials if m]:
        malla.materials.clear()
        malla.materials.append(material)
    return len(verts), len(caras)


def _asegurar_proxy(nombre):
    existente = bpy.data.objects.get(nombre)
    if existente is not None:
        return existente
    malla = bpy.data.meshes.new(nombre + "_Mesh")
    objeto = bpy.data.objects.new(nombre, malla)
    bpy.data.collections["Colisiones"].objects.link(objeto)
    raiz = bpy.data.objects["ROOT_Colisiones"]
    objeto.parent = raiz
    objeto.matrix_world = Matrix.Identity(4)
    objeto["godot_collision_proxy"] = True
    objeto["collision_shape_hint"] = "StaticBody3D / trimesh"
    material = bpy.data.materials.get(MATERIAL)
    if material is not None:
        malla.materials.append(material)
    return objeto


def main():
    rocas = _mallas_de("Rocas", "")
    rocas = [o for o in rocas if not o.name.startswith("COL_")]
    muretes = _mallas_de("Baserris", "Murete_")

    proxy_rocas = _asegurar_proxy("COL_Rocas")
    tris_rocas, n_rocas = _rehacer_malla(proxy_rocas, rocas)
    print("COL_Rocas: %d fuentes, %d triángulos" % (n_rocas, tris_rocas))

    proxy_muretes = _asegurar_proxy("COL_Muretes_Patio")
    tris_muretes, n_muretes = _rehacer_malla(proxy_muretes, muretes)
    print("COL_Muretes_Patio: %d fuentes, %d triángulos" % (n_muretes, tris_muretes))

    for nombre_proxy, nombre_tablero in [
        ("COL_Puente_Principal_Deck", "Puente_Principal_Tablero"),
        ("COL_Puente_Secundario_Deck", "Puente_Secundario_Tablero"),
    ]:
        proxy = _asegurar_proxy(nombre_proxy)
        n_verts, n_caras = _copiar_superficie(proxy, bpy.data.objects[nombre_tablero])
        print("%s: copia de %s (%d vértices, %d caras)" % (
            nombre_proxy, nombre_tablero, n_verts, n_caras))

    bpy.ops.wm.save_mainfile(filepath=BLEND)
    bpy.ops.export_scene.gltf(
        filepath=GLB,
        export_format="GLB",
        export_extras=True,
        export_hierarchy_full_collections=True,
    )
    print("Guardado %s y exportado %s" % (BLEND, GLB))


if __name__ == "__main__":
    main()
