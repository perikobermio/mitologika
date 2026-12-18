"""Amplía el valle P1 hacia el este desde Blender MCP.

Ejecutar en el Blender vivo que tiene abierto valle_p1.blend:
    exec(compile(open("tools/valle_p1/ampliar_bosque_este.py").read(),
                 "ampliar_bosque_este.py", "exec"))

La ampliación añade terreno continuo, caminos, bosque y proxies COL_*.
Conserva las mallas existentes; solo abre una puerta en el muro oriental de
COL_Limites para conectar el nuevo camino con Camino_06.
"""

import json
import math
import os
import random

import bpy
from mathutils import Vector


assert bpy.data.filepath.endswith("assets/scenes/valle_p1/valle_p1.blend"), (
    "Abre assets/scenes/valle_p1/valle_p1.blend antes de ejecutar."
)

ROOT_DIR = os.path.dirname(bpy.data.filepath)
GLB_PATH = os.path.join(ROOT_DIR, "valle_p1.glb")
MAT_PROXY = bpy.data.materials["Proxy colisión invisible"]
MAT_DIRT = bpy.data.materials["Camino de tierra apisonada"]
MAT_BARK = bpy.data.materials["Tronco"]
MAT_ROCK = bpy.data.materials["Roca gris musgo"]
MAT_GROUND = bpy.data.materials.get("Prado bosque")
if MAT_GROUND is None:
    MAT_GROUND = bpy.data.materials.new("Prado bosque")
MAT_GROUND.diffuse_color = (0.28, 0.34, 0.23, 1.0)
MAT_GROUND.use_nodes = True
_ground_bsdf = next(n for n in MAT_GROUND.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
_ground_bsdf.inputs["Base Color"].default_value = (0.28, 0.34, 0.23, 1.0)
_ground_bsdf.inputs["Roughness"].default_value = 0.96
_ground_emission = _ground_bsdf.inputs.get("Emission Color")
if _ground_emission is not None:
    _ground_emission.default_value = (0.12, 0.17, 0.10, 1.0)
_ground_emission_strength = _ground_bsdf.inputs.get("Emission Strength")
if _ground_emission_strength is not None:
    _ground_emission_strength.default_value = 1.0

COL_TERRAIN = bpy.data.collections["Terreno"]
COL_PATHS = bpy.data.collections["Caminos"]
COL_TREES = bpy.data.collections["Arboles"]
COL_ROUTES = bpy.data.collections["Rutas"]
COLLISIONS = bpy.data.collections["Colisiones"]
ROOT_TERRAIN = bpy.data.objects["ROOT_Terreno"]
ROOT_PATHS = bpy.data.objects["ROOT_Caminos"]
ROOT_TREES = bpy.data.objects["ROOT_Arboles"]
ROOT_ROUTES = bpy.data.objects["ROOT_Rutas"]
ROOT_COLLISIONS = bpy.data.objects["ROOT_Colisiones"]

EAST_START = 40.0
EAST_END = 120.0
HALF_WIDTH = 25.0
RNG = random.Random(190627)

OWNED_PREFIXES = (
    "Terreno_Bosque_Este",
    "Camino_Bosque_Este_",
    "Arbol_Bosque_Este_",
    "Matorral_Bosque_Este",
    "Piedra_Bosque_Este",
    "COL_Bosque_",
    "COL_Limites_Bosque",
    "RUTA_Bosque_",
    "RUTA_Sendero_",
    "RUTA_Claro_Bosque",
)
assert not any(o.name.startswith(OWNED_PREFIXES) for o in bpy.data.objects), (
    "Ya existe una ampliación del Bosque Este; se cancela para no duplicarla."
)


def _material_bosque():
    mat = bpy.data.materials.get("Follaje bosque")
    if mat is None:
        mat = bpy.data.materials.new("Follaje bosque")
    mat.diffuse_color = (0.105, 0.16, 0.12, 1.0)
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (0.105, 0.16, 0.12, 1.0)
    shader.inputs["Roughness"].default_value = 0.94
    return mat


MAT_FOLIAGE = _material_bosque()


def _new_mesh_object(name, verts, faces, collection, parent, materials, indices=None):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    for mat in materials:
        mesh.materials.append(mat)
    if indices is not None:
        for poly, index in zip(mesh.polygons, indices):
            poly.material_index = index
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.parent = parent
    obj.matrix_parent_inverse = parent.matrix_world.inverted()
    return obj


def _world_mesh_verts(obj):
    return [obj.matrix_world @ v.co for v in obj.data.vertices]


# Sample the existing 1 m terrain grid. The new east edge starts at the exact
# source heights, so there is no seam or step at x=40.
old_ground = bpy.data.objects["Terreno_80x50"]
ground_grid = {}
for vertex in old_ground.data.vertices:
    p = old_ground.matrix_world @ vertex.co
    ground_grid[(round(p.x), round(p.y))] = p.z


def _bilinear_old(x, y):
    x0 = max(-40, min(39, math.floor(x)))
    y0 = max(-25, min(24, math.floor(y)))
    tx = max(0.0, min(1.0, x - x0))
    ty = max(0.0, min(1.0, y - y0))
    a = ground_grid[(x0, y0)]
    b = ground_grid[(x0 + 1, y0)]
    c = ground_grid[(x0, y0 + 1)]
    d = ground_grid[(x0 + 1, y0 + 1)]
    return (a * (1 - tx) * (1 - ty) + b * tx * (1 - ty)
            + c * (1 - tx) * ty + d * tx * ty)


def _smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def _ground(x, y):
    y = max(-HALF_WIDTH, min(HALF_WIDTH, y))
    if x <= EAST_START:
        return _bilinear_old(x, y)
    edge = _bilinear_old(EAST_START, y)
    t = x - EAST_START
    fade = _smoothstep(0.0, 8.0, t)
    undulation = (
        0.24 * math.sin(x * 0.105 + y * 0.071)
        + 0.12 * math.sin(x * 0.226 - y * 0.164)
        + 0.10 * math.cos(y * 0.29 + x * 0.063)
    )
    return edge - 0.006 * t + fade * undulation


# Continuous terrain extension: shares the exact old edge and carries the
# subdued moss material through the transition into the dark woodland.
terrain_verts = []
terrain_faces = []
nx = int((EAST_END - EAST_START) / 2.0)
for ix in range(nx + 1):
    x = EAST_START + ix * 2.0
    for iy in range(51):
        y = -HALF_WIDTH + iy
        terrain_verts.append((x, y, _ground(x, y)))
for ix in range(nx):
    for iy in range(50):
        a = ix * 51 + iy
        b = a + 51
        terrain_faces.append((a, b, b + 1, a + 1))
terrain = _new_mesh_object(
    "Terreno_Bosque_Este", terrain_verts, terrain_faces,
    COL_TERRAIN, ROOT_TERRAIN, [MAT_GROUND],
)


# Six winding tracks create a connected maze of forks and loops. Distances are
# measured along their Catmull-Rom paths when placing tree trunks.
paths = [
    {
        "width": 3.25,
        "points": [
            (37.4, -2.7), (40.0, -2.2), (43.0, -1.0), (46.0, -1.5),
            (49.0, -4.5), (52.0, -6.0), (55.0, -4.0), (58.0, -1.0),
            (62.0, 0.0), (66.0, 1.0), (70.0, -1.0), (73.0, -4.0),
            (77.0, -3.0), (80.0, 1.0), (83.0, 3.0), (87.0, 1.0),
            (90.0, -3.0), (94.0, -4.0), (98.0, -1.0), (102.0, 2.0),
            (106.0, 5.0), (111.0, 6.0), (116.0, 3.0), (120.0, 1.0),
        ],
    },
    {
        "width": 2.35,
        "points": [
            (50.0, -1.0), (52.0, 4.0), (56.0, 7.0), (61.0, 9.0),
            (66.0, 8.0), (70.0, 11.0), (74.0, 15.0), (80.0, 16.0),
            (84.0, 13.0), (89.0, 11.0), (94.0, 12.0), (98.0, 16.0),
            (105.0, 18.0), (112.0, 16.0), (118.0, 19.0),
        ],
    },
    {
        "width": 2.15,
        "points": [
            (55.0, -3.0), (58.0, -7.0), (63.0, -10.0), (68.0, -9.0),
            (72.0, -13.0), (78.0, -15.0), (83.0, -12.0), (88.0, -13.0),
            (92.0, -18.0), (98.0, -20.0), (103.0, -18.0),
            (108.0, -21.0), (115.0, -19.0),
        ],
    },
    {
        "width": 1.95,
        "points": [
            (61.0, 8.5), (60.0, 4.0), (63.0, 2.0), (66.0, 1.0),
            (70.0, 3.0), (74.0, 6.0), (78.0, 5.0), (82.0, 3.0),
        ],
    },
    {
        "width": 1.85,
        "points": [
            (84.0, 12.5), (86.0, 7.0), (91.0, 9.0), (95.0, 5.0),
            (94.0, -1.0), (90.0, -3.0), (86.0, -7.0), (82.0, -9.0),
        ],
    },
    {
        "width": 1.8,
        "points": [
            (77.0, -3.0), (80.0, -7.0), (84.0, -10.0), (89.0, -10.0),
            (93.0, -7.0), (98.0, -6.0), (102.0, -9.0), (106.0, -12.0),
        ],
    },
]


def _catmull(a, b, c, d, t):
    t2, t3 = t * t, t * t * t
    return 0.5 * (
        2 * b + (-a + c) * t
        + (2 * a - 5 * b + 4 * c - d) * t2
        + (-a + 3 * b - 3 * c + d) * t3
    )


def _sample_path(points, per_segment=9):
    samples = []
    coords = [Vector((p[0], p[1])) for p in points]
    for i in range(len(coords) - 1):
        p0 = coords[max(0, i - 1)]
        p1 = coords[i]
        p2 = coords[i + 1]
        p3 = coords[min(len(coords) - 1, i + 2)]
        for step in range(per_segment):
            t = step / float(per_segment)
            q = Vector((_catmull(p0.x, p1.x, p2.x, p3.x, t),
                        _catmull(p0.y, p1.y, p2.y, p3.y, t)))
            samples.append(q)
    samples.append(coords[-1])
    return samples


def _ribbon(samples, width):
    verts, faces = [], []
    half = width * 0.5
    for i, p in enumerate(samples):
        before = samples[max(0, i - 1)]
        after = samples[min(len(samples) - 1, i + 1)]
        tangent = after - before
        if tangent.length < 1e-5:
            tangent = Vector((1.0, 0.0))
        tangent.normalize()
        side = Vector((-tangent.y, tangent.x))
        left, right = p + side * half, p - side * half
        verts.extend([
            (left.x, left.y, _ground(left.x, left.y) + 0.10),
            (right.x, right.y, _ground(right.x, right.y) + 0.10),
        ])
    for i in range(len(samples) - 1):
        a = i * 2
        faces.append((a, a + 1, a + 3, a + 2))
    return verts, faces


sampled_paths = []
for index, path in enumerate(paths):
    samples = _sample_path(path["points"])
    sampled_paths.append((samples, path["width"]))
    verts, faces = _ribbon(samples, path["width"])
    _new_mesh_object(
        "Camino_Bosque_Este_%02d" % index, verts, faces,
        COL_PATHS, ROOT_PATHS, [MAT_DIRT],
    )


def _distance_to_path(point, samples):
    best = 1e9
    for a, b in zip(samples, samples[1:]):
        v = b - a
        denom = max(v.length_squared, 1e-8)
        t = max(0.0, min(1.0, (point - a).dot(v) / denom))
        best = min(best, (point - (a + t * v)).length)
    return best


def _road_clearance(x, y):
    p = Vector((x, y))
    minimum = 1e9
    for samples, width in sampled_paths:
        minimum = min(minimum, _distance_to_path(p, samples) - width * 0.5)
    return minimum


def _add_tube(verts, faces, indices, points, radii, material_index, sides=7):
    centers = [Vector(p) for p in points]
    rings = []
    for i, center in enumerate(centers):
        tangent = centers[min(i + 1, len(centers) - 1)] - centers[max(0, i - 1)]
        if tangent.length < 1e-6:
            tangent = Vector((0, 0, 1))
        tangent.normalize()
        side = tangent.cross(Vector((0, 0, 1)))
        if side.length < 1e-5:
            side = Vector((1, 0, 0))
        side.normalize()
        up = tangent.cross(side).normalized()
        ring = []
        for j in range(sides):
            angle = 2.0 * math.pi * j / sides
            v = center + radii[i] * (math.cos(angle) * side + math.sin(angle) * up)
            ring.append(len(verts))
            verts.append(tuple(v))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for j in range(sides):
            faces.append((
                rings[i][j], rings[i][(j + 1) % sides],
                rings[i + 1][(j + 1) % sides], rings[i + 1][j],
            ))
            indices.append(material_index)


def _add_ellipsoid(verts, faces, indices, center, radii, material_index, segments=7):
    cx, cy, cz = center
    rx, ry, rz = radii
    rings = []
    for lat in (-math.pi / 3.0, 0.0, math.pi / 3.0):
        ring = []
        for j in range(segments):
            lon = 2.0 * math.pi * j / segments
            ring.append(len(verts))
            verts.append((
                cx + rx * math.cos(lat) * math.cos(lon),
                cy + ry * math.cos(lat) * math.sin(lon),
                cz + rz * math.sin(lat),
            ))
        rings.append(ring)
    bottom = len(verts)
    verts.append((cx, cy, cz - rz))
    top = len(verts)
    verts.append((cx, cy, cz + rz))
    for j in range(segments):
        faces.append((bottom, rings[0][(j + 1) % segments], rings[0][j]))
        indices.append(material_index)
        for r in range(2):
            faces.append((
                rings[r][j], rings[r][(j + 1) % segments],
                rings[r + 1][(j + 1) % segments], rings[r + 1][j],
            ))
            indices.append(material_index)
        faces.append((rings[2][j], rings[2][(j + 1) % segments], top))
        indices.append(material_index)


def _make_tree_mesh(seed, height):
    rng = random.Random(seed)
    verts, faces, indices = [], [], []
    drift_x = rng.uniform(-0.9, 0.9)
    drift_y = rng.uniform(-0.9, 0.9)
    trunk_points = [
        (0.0, 0.0, 0.0),
        (drift_x * 0.18, drift_y * 0.18, height * 0.28),
        (drift_x * 0.45, drift_y * 0.36, height * 0.57),
        (drift_x * 0.76, drift_y * 0.68, height * 0.82),
        (drift_x, drift_y, height),
    ]
    _add_tube(
        verts, faces, indices, trunk_points,
        [0.48, 0.38, 0.28, 0.17, 0.07], 0, sides=8,
    )

    crown_points = []
    branch_count = rng.randint(5, 7)
    for branch in range(branch_count):
        angle = rng.uniform(0.0, math.tau)
        level = rng.uniform(0.34, 0.70)
        start = Vector((drift_x * level * 0.6, drift_y * level * 0.6, height * level))
        length = rng.uniform(1.6, 3.0)
        end = Vector((
            start.x + math.cos(angle) * length,
            start.y + math.sin(angle) * length,
            start.z + rng.uniform(0.7, 2.0),
        ))
        middle = start.lerp(end, 0.55) + Vector((0, 0, rng.uniform(-0.1, 0.45)))
        _add_tube(
            verts, faces, indices,
            [start, middle, end], [0.20, 0.115, 0.035], 0, sides=6,
        )
        crown_points.append((end.x, end.y, end.z))
        if rng.random() > 0.12:
            _add_ellipsoid(
                verts, faces, indices, end,
                (rng.uniform(1.0, 1.65), rng.uniform(0.9, 1.5), rng.uniform(0.85, 1.35)),
                1,
            )

    # Irregular, overlapping crown clusters keep the canopy dense and gnarled.
    for _ in range(rng.randint(4, 6)):
        angle = rng.uniform(0.0, math.tau)
        radius = rng.uniform(0.25, 1.55)
        center = (
            drift_x + math.cos(angle) * radius,
            drift_y + math.sin(angle) * radius,
            height * rng.uniform(0.72, 0.98),
        )
        _add_ellipsoid(
            verts, faces, indices, center,
            (rng.uniform(1.0, 1.75), rng.uniform(0.9, 1.6), rng.uniform(1.0, 1.55)),
            1,
        )
    return verts, faces, indices


# Staggered random woodland placement. Trunks stay outside walking corridors;
# the broad crowns overlap overhead and cast shadows across those trails.
tree_positions = []
attempts = 0
while len(tree_positions) < 72 and attempts < 12000:
    attempts += 1
    x = RNG.uniform(44.0, 117.0)
    y = RNG.uniform(-22.0, 22.0)
    clearance = _road_clearance(x, y)
    if clearance < 1.10:
        continue
    if any((x - px) ** 2 + (y - py) ** 2 < 3.7 ** 2 for px, py, _ in tree_positions):
        continue
    height = RNG.uniform(8.0, 11.5)
    tree_positions.append((x, y, height))

tree_proxy_verts, tree_proxy_faces = [], []
for index, (x, y, height) in enumerate(tree_positions):
    z = _ground(x, y)
    verts, faces, indices = _make_tree_mesh(2800 + index, height)
    obj = _new_mesh_object(
        "Arbol_Bosque_Este_%03d" % index, verts, faces,
        COL_TREES, ROOT_TREES, [MAT_BARK, MAT_FOLIAGE], indices,
    )
    obj.location = (x, y, z)
    # A gentle variation in scale and lean makes the canopy less repetitive.
    scale = RNG.uniform(0.92, 1.12)
    obj.scale = (scale, scale, scale)
    obj.rotation_euler.z = RNG.uniform(-math.pi, math.pi)
    sides = 8
    low = len(tree_proxy_verts)
    for ring_z, radius in ((z, 0.36), (z + 3.5, 0.27)):
        for side in range(sides):
            angle = math.tau * side / sides
            tree_proxy_verts.append((
                x + math.cos(angle) * radius,
                y + math.sin(angle) * radius,
                ring_z,
            ))
    for side in range(sides):
        tree_proxy_faces.append((
            low + side, low + (side + 1) % sides,
            low + sides + (side + 1) % sides, low + sides + side,
        ))


# Low ferns and shadowed shrubs as a single mesh: inexpensive, visual-only
# understory that fills gaps without adding dozens of draw calls.
under_verts, under_faces, under_indices = [], [], []
shrub_count = 0
for _ in range(450):
    if shrub_count >= 64:
        break
    x = RNG.uniform(42.0, 118.0)
    y = RNG.uniform(-23.0, 23.0)
    if _road_clearance(x, y) < 0.65:
        continue
    z = _ground(x, y) + 0.08
    clumps = RNG.randint(3, 5)
    for _clump in range(clumps):
        offset_x, offset_y = RNG.uniform(-0.65, 0.65), RNG.uniform(-0.65, 0.65)
        _add_ellipsoid(
            under_verts, under_faces, under_indices,
            (x + offset_x, y + offset_y, z + RNG.uniform(0.1, 0.45)),
            (RNG.uniform(0.35, 0.75), RNG.uniform(0.35, 0.7), RNG.uniform(0.25, 0.6)),
            0, segments=6,
        )
    shrub_count += 1
_new_mesh_object(
    "Matorral_Bosque_Este", under_verts, under_faces,
    COL_TREES, ROOT_TREES, [MAT_FOLIAGE], under_indices,
)


# Scattered small mossy stones sit at the edge of clearings, away from paths.
rock_verts, rock_faces = [], []
rock_count = 0
for _ in range(500):
    if rock_count >= 24:
        break
    x = RNG.uniform(43.0, 117.0)
    y = RNG.uniform(-23.0, 23.0)
    if _road_clearance(x, y) < 1.6:
        continue
    radius = RNG.uniform(0.28, 0.72)
    height = RNG.uniform(0.18, 0.55)
    center_z = _ground(x, y) + height * 0.42
    _add_ellipsoid(
        rock_verts, rock_faces, [], (x, y, center_z),
        (radius, radius * RNG.uniform(0.7, 1.2), height), 0, segments=6,
    )
    rock_count += 1
_new_mesh_object(
    "Piedra_Bosque_Este", rock_verts, rock_faces,
    bpy.data.collections["Rocas"], bpy.data.objects["ROOT_Rocas"], [MAT_ROCK],
)


def _new_proxy(name, verts, faces):
    obj = _new_mesh_object(
        name, verts, faces, COLLISIONS, ROOT_COLLISIONS, [MAT_PROXY],
    )
    obj.display_type = "WIRE"
    obj.hide_render = True
    obj["godot_collision_proxy"] = True
    obj["collision_shape_hint"] = "StaticBody3D / trimesh"
    return obj


# Ground collision mirrors the new walkable top surface.
_new_proxy("COL_Bosque_Terreno", terrain_verts, terrain_faces)
_new_proxy("COL_Bosque_Arboles", tree_proxy_verts, tree_proxy_faces)


# Extend the outer collision fence around the forest without a wall at x=40.
boundary_verts, boundary_faces = [], []


def _wall_quad(a, b, c, d):
    i = len(boundary_verts)
    boundary_verts.extend([a, b, c, d])
    boundary_faces.append((i, i + 1, i + 2, i + 3))


_wall_quad((40, -25, 0), (120, -25, 0), (120, -25, 18), (40, -25, 18))
_wall_quad((120, 25, 0), (40, 25, 0), (40, 25, 18), (120, 25, 18))
_wall_quad((120, -25, 0), (120, 25, 0), (120, 25, 18), (120, -25, 18))
_new_proxy("COL_Limites_Bosque", boundary_verts, boundary_faces)


# Open only the existing eastern wall where the old path meets the extension;
# its north/south walls, corners and every other COL_* mesh remain untouched.
limit_obj = bpy.data.objects["COL_Limites"]
old_verts = [tuple(v.co) for v in limit_obj.data.vertices]
old_faces = [tuple(poly.vertices) for poly in limit_obj.data.polygons]
kept_faces = []
east_wall_removed = False
for face in old_faces:
    points = [Vector(old_verts[i]) for i in face]
    on_east_wall = all(abs(p.x - 40.0) < 0.01 for p in points)
    spans_full_wall = (
        on_east_wall
        and min(p.y for p in points) <= -24.9
        and max(p.y for p in points) >= 24.9
        and min(p.z for p in points) <= 0.01
        and max(p.z for p in points) >= 9.9
    )
    if spans_full_wall:
        east_wall_removed = True
    else:
        kept_faces.append(face)
assert east_wall_removed, "No se encontró la cara del límite oriental esperado."
for y0, y1 in ((-25.0, -5.0), (0.0, 25.0)):
    i = len(old_verts)
    old_verts.extend([
        (40.0, y0, 0.0), (40.0, y1, 0.0),
        (40.0, y1, 10.0), (40.0, y0, 10.0),
    ])
    kept_faces.append((i, i + 1, i + 2, i + 3))
limit_obj.data.clear_geometry()
limit_obj.data.from_pydata(old_verts, [], kept_faces)
limit_obj.data.update()


route_points = {
    "RUTA_Bosque_Entrada": (44.0, -1.5),
    "RUTA_Bosque_Bifurcacion": (70.0, -1.0),
    "RUTA_Sendero_Norte": (89.0, 11.0),
    "RUTA_Claro_Bosque": (111.0, 6.0),
}
for name, (x, y) in route_points.items():
    marker = bpy.data.objects.new(name, None)
    marker.empty_display_type = "SPHERE"
    marker.empty_display_size = 0.55
    COL_ROUTES.objects.link(marker)
    marker.parent = ROOT_ROUTES
    marker.matrix_parent_inverse = ROOT_ROUTES.matrix_world.inverted()
    marker.location = (x, y, _ground(x, y) + 0.12)


# Persist the Blender source and export with the existing Y-up, full-collection,
# extras-preserving GLB conventions. Cameras and lights stay out of Godot.
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
bpy.ops.export_scene.gltf(
    filepath=GLB_PATH,
    export_format="GLB",
    export_yup=True,
    export_cameras=False,
    export_lights=False,
    export_extras=True,
    export_hierarchy_full_collections=True,
)
print(json.dumps({
    "saved_blend": bpy.data.filepath,
    "exported_glb": GLB_PATH,
    "extension_x": [EAST_START, EAST_END],
    "new_trees": len(tree_positions),
    "new_shrubs": shrub_count,
    "new_stones": rock_count,
    "new_paths": len(paths),
    "new_routes": list(route_points),
    "new_collisions": ["COL_Bosque_Terreno", "COL_Bosque_Arboles", "COL_Limites_Bosque"],
    "east_gate_opened": east_wall_removed,
}))
