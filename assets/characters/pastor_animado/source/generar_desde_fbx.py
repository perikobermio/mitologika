# Retarget de una animación Mixamo (FBX) al rig de vacíos del pastor.
#
# Uso (desde la raíz del proyecto):
#   blender --background assets/characters/pastor_animado/source/pastor_animado.blend \
#     --python assets/characters/pastor_animado/source/generar_desde_fbx.py -- \
#     "assets/source/Unarmed Idle.fbx" idle \
#     "assets/characters/pastor_animado/pastor_animado.glb"
#
# Argumentos:
#   1. FBX de Mixamo.
#   2. Nombre de la acción nueva en el .blend (idle, attack_fbx...).
#   3. GLB de salida (se exportan todas las acciones del .blend).
#   4. Opcional: "staff" para que el bastón siga a la mano Mixamo.
#   5. Opcional: escala de la traslación de cadera (por defecto 0.92).
#
# - Mantiene el fps del .blend (24) y remuestrea desde el fps del FBX.
# - Crea la acción copiando "attack" para conservar los slots de cada objeto,
#   le reescribe las curvas y la enlaza en pistas NLA mudas (como las demás);
#   así el exportador de glTF la encuentra.
# - No guarda el .blend: úsalo sobre una copia o guarda a mano si quieres
#   conservar la acción en el archivo fuente.

import bpy
import sys
import math

args = sys.argv[sys.argv.index("--") + 1:]
if len(args) < 3:
    raise SystemExit("faltan argumentos: FBX, nombre de acción y GLB de salida")

FBX = args[0]
NOMBRE = args[1]
SALIDA = args[2]
USAR_MANO = len(args) > 3 and args[3] == "staff"
ESCALA_TRASLACION = float(args[4]) if len(args) > 4 else 0.92

FPS_DESTINO = bpy.context.scene.render.fps
print("fps destino:", FPS_DESTINO)

# Objeto del pastor -> hueso Mixamo. El orden importa: padres antes que hijos.
MAPEO = [
    ("hips", "mixamorig:Hips"),
    ("chest", "mixamorig:Spine2"),
    ("head", "mixamorig:Head"),
    ("armL", "mixamorig:LeftArm"),
    ("elbowL", "mixamorig:LeftForeArm"),
    ("armR", "mixamorig:RightArm"),
    ("elbowR", "mixamorig:RightForeArm"),
    ("legL", "mixamorig:LeftUpLeg"),
    ("kneeL", "mixamorig:LeftLeg"),
    ("legR", "mixamorig:RightUpLeg"),
    ("kneeR", "mixamorig:RightLeg"),
]
if USAR_MANO:
    MAPEO.append(("staff", "mixamorig:RightHand"))

ANIMADOS = ["hips", "chest", "head", "armL", "elbowL", "armR", "elbowR",
            "staff", "legL", "kneeL", "legR", "kneeR"]

# --- estado de reposo del pastor -------------------------------------------
for nombre in ANIMADOS:
    o = bpy.data.objects[nombre]
    if o.animation_data:
        o.animation_data.action = None
bpy.context.scene.frame_set(0)
bpy.context.view_layer.update()

rest_q = {}
rest_world_q = {}
rest_loc = {}
for nombre in ANIMADOS + ["root"]:
    o = bpy.data.objects[nombre]
    rest_world_q[nombre] = o.matrix_world.to_quaternion().copy()
    if nombre in ANIMADOS:
        rest_loc[nombre] = o.location.copy()
        rest_q[nombre] = o.rotation_quaternion.copy()

# ---------------------------------------------------------------- importar --
antes = set(o.name for o in bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=FBX)
nuevos = [o for o in bpy.data.objects if o.name not in antes]
arm = next(o for o in nuevos if o.type == "ARMATURE")
act = arm.animation_data.action
arm.animation_data.action = act
try:
    arm.animation_data.action_slot = act.slots[0]
except Exception as e:
    print("slot:", e)

src_ini = int(round(act.frame_range[0]))
src_fin = int(round(act.frame_range[1]))
fps_src = bpy.context.scene.render.fps

# El importador cambia el fps de la escena: lo devolvemos al del juego.
bpy.context.scene.render.fps = FPS_DESTINO

duracion = (src_fin - src_ini) / float(fps_src)
n_frames = int(round(duracion * FPS_DESTINO))
print("fuente:", src_ini, "-", src_fin, "a", fps_src, "fps =", round(duracion, 3), "s")
print("destino:", n_frames + 1, "frames a", FPS_DESTINO, "fps")

# ------------------------------------------------------------- muestreo ----
def q_mundo(hueso):
    pb = arm.pose.bones[hueso]
    return (arm.matrix_world @ pb.matrix).to_quaternion()

def p_mundo(hueso):
    pb = arm.pose.bones[hueso]
    return (arm.matrix_world @ pb.matrix).translation.copy()

def ir_a_frame(i):
    t = src_ini + i * (fps_src / float(FPS_DESTINO))
    base = int(math.floor(t))
    bpy.context.scene.frame_set(base, subframe=t - base)
    bpy.context.view_layer.update()

ir_a_frame(0)
ref_q = {hueso: q_mundo(hueso) for _, hueso in MAPEO}
ref_p = p_mundo("mixamorig:Hips")

padres = {
    "hips": "root", "chest": "hips", "head": "chest",
    "armL": "chest", "elbowL": "armL", "armR": "chest", "elbowR": "armR",
    "staff": "elbowR", "legL": "hips", "kneeL": "legL",
    "legR": "hips", "kneeR": "legR",
}
orden = []
pendientes = list(ANIMADOS)
while pendientes:
    for n in list(pendientes):
        if padres[n] not in ANIMADOS or padres[n] in orden:
            orden.append(n)
            pendientes.remove(n)
            break
    else:
        raise RuntimeError("ciclo en la jerarquía")

mapeo_hueso = dict(MAPEO)
muestras_q = {n: [] for n in ANIMADOS}
muestras_loc = {"hips": []}
prev_q = {}
for i in range(n_frames + 1):
    ir_a_frame(i)
    mundo = {"root": rest_world_q["root"]}
    for nombre in orden:
        parent = padres[nombre]
        if nombre in mapeo_hueso:
            hueso = mapeo_hueso[nombre]
            qs = q_mundo(hueso)
            q = qs @ ref_q[hueso].inverted() @ rest_world_q[nombre]
        else:
            q = mundo[parent] @ rest_q[nombre]
        mundo[nombre] = q
        qlocal = mundo[parent].inverted() @ q
        if nombre in prev_q and prev_q[nombre].dot(qlocal) < 0.0:
            qlocal = -qlocal
        prev_q[nombre] = qlocal.copy()
        muestras_q[nombre].append(qlocal)

    # Traslación de la cadera: diferencia de posición de la cadera Mixamo.
    d = (p_mundo("mixamorig:Hips") - ref_p) * ESCALA_TRASLACION
    qroot = rest_world_q["root"]
    muestras_loc["hips"].append(rest_loc["hips"] + (qroot.inverted() @ d))

# --------------------------------------------------------------- acción ----
if NOMBRE in bpy.data.actions:
    bpy.data.actions.remove(bpy.data.actions[NOMBRE])
A = bpy.data.actions["attack"].copy()
A.name = NOMBRE
A.use_frame_range = True
A.frame_start = 0.0
A.frame_end = float(n_frames)

strip = A.layers[0].strips[0]
slots = {s.identifier: s for s in A.slots}

def bag(nombre):
    slot = slots.get("OB" + nombre)
    if slot is None:
        slot = A.slots.new(id_type="OBJECT", name=nombre)
        slots["OB" + nombre] = slot
    b = strip.channelbag(slot)
    if b is None:
        b = strip.channelbag(slot, ensure=True)
    return b

def limpiar(b):
    for fc in list(b.fcurves):
        b.fcurves.remove(fc)

def curva(b, path, index, valores, grupo):
    try:
        fc = b.fcurves.new(path, index=index, group_name=grupo)
    except TypeError:
        fc = b.fcurves.new(path, index=index)
    fc.keyframe_points.add(len(valores))
    for f, v in enumerate(valores):
        kp = fc.keyframe_points[f]
        kp.co = (float(f), float(v))
        kp.interpolation = "LINEAR"
    fc.update()

for nombre in ANIMADOS:
    b = bag(nombre)
    limpiar(b)
    for i in range(4):
        curva(b, "rotation_quaternion", i,
              [q[i] for q in muestras_q[nombre]], nombre)
    if nombre == "hips":
        for i in range(3):
            curva(b, "location", i,
                  [loc[i] for loc in muestras_loc["hips"]], nombre)

# El exportador agrupa las acciones a partir de las pistas NLA de cada objeto.
for nombre in ANIMADOS:
    o = bpy.data.objects[nombre]
    ad = o.animation_data_create()
    for track in list(ad.nla_tracks):
        if track.name == NOMBRE:
            ad.nla_tracks.remove(track)
    slot = next(s for s in A.slots if s.identifier == "OB" + nombre)
    track = ad.nla_tracks.new()
    track.name = NOMBRE
    track.mute = True
    estrip = track.strips.new(NOMBRE, int(A.frame_start), A)
    estrip.action_slot = slot

# ---------------------------------------------- quitar el FBX y exportar ----
for o in nuevos:
    bpy.data.objects.remove(o, do_unlink=True)
if act.name in bpy.data.actions:
    bpy.data.actions.remove(act)

bpy.context.scene.frame_set(0)
bpy.context.view_layer.update()

bpy.ops.export_scene.gltf(
    filepath=SALIDA,
    export_format="GLB",
    export_animations=True,
    export_animation_mode="ACTIONS",
    export_nla_strips=False,
    export_optimize_animation_size=False,
    export_anim_single_armature=False,
    export_yup=True,
)
print("exportado:", SALIDA)
print("acciones:", sorted(a.name for a in bpy.data.actions))
