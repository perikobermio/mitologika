# Construye el GLB del héroe Brute con las animaciones Mixamo y del pastor.
# Uso (desde la raíz del proyecto):
#   blender --background assets/characters/pastor_animado/source/pastor_animado.blend \
#     --python assets/characters/brute/generar_brute.py
#
# El .blend de entrada aporta las acciones del pastor (cast_magic, walk_cast,
# die). Brute y las animaciones Mixamo se importan desde assets/source/.
# Se guarda assets/characters/brute/source/brute.blend y se exporta
# assets/characters/brute/brute.glb.

import bpy
import math
from mathutils import Quaternion, Vector, Matrix

ASSETS = "assets/source"
OUT_BLEND = "assets/characters/brute/source/brute.blend"
OUT_GLB = "assets/characters/brute/brute.glb"

FPS = 30

# ------------------------------------------------------------------ Brute ----
bpy.ops.import_scene.fbx(filepath=ASSETS + "/Brute.fbx")
brute = next(o for o in bpy.data.objects if o.type == "ARMATURE")
print("Brute:", brute.name, "huesos", len(brute.data.bones))
if brute.animation_data:
    brute.animation_data.action = None
    for t in list(brute.animation_data.nla_tracks):
        brute.animation_data.nla_tracks.remove(t)
for a in list(bpy.data.actions):
    if a.name.startswith("Armature|mixamo"):
        bpy.data.actions.remove(a)

scene = bpy.context.scene
scene.render.fps = FPS
scene.frame_start = 0
scene.frame_end = 1

# Las acciones del pastor se renombran para no chocar con las de Brute.
for a in list(bpy.data.actions):
    if not a.name.startswith("pastor_") and not a.name.startswith("Armature|"):
        a.name = "pastor_" + a.name
for o in bpy.data.objects:
    if o.animation_data:
        for t in o.animation_data.nla_tracks:
            t.mute = True
        o.animation_data.action = None

# Huesos comunes (sin Weapon, ojos, pelo... que Brute añade).
brute_names = {b.name for b in brute.data.bones}

# --------------------------------------------------------------- utilidades ----
def reset_pose():
    for pb in brute.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = Matrix()

def nueva_accion(nombre: str = "") -> bpy.types.Action:
    reset_pose()
    act = bpy.data.actions.new(nombre)
    brute.animation_data_create()
    brute.animation_data.action = act
    return act

def lineal(act):
    for layer in act.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for fc in bag.fcurves:
                    for kp in fc.keyframe_points:
                        kp.interpolation = "LINEAR"

def cerrar_accion(act, n_frames: int):
    act.use_frame_range = True
    act.frame_start = 0
    act.frame_end = float(n_frames)
    lineal(act)

def eliminar_objetos(objs):
    for o in list(objs):
        if o and o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)

def importar_fbx(ruta):
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=ruta)
    nuevos = [o for o in bpy.data.objects if o not in antes]
    arm = next(o for o in nuevos if o.type == "ARMATURE")
    return arm, nuevos

# -------------------------------------------------------- Mixamo -> Brute ----
def hornear_mixamo(ruta, nombre, src_ini=None, src_fin=None,
                   target_frames=None, quitar_raiz_xz=False):
    arm, nuevos = importar_fbx(ruta)
    act_src = arm.animation_data.action
    arm.animation_data.action = act_src
    try:
        arm.animation_data.action_slot = act_src.slots[0]
    except Exception:
        pass
    ini = int(round(src_ini if src_ini is not None else act_src.frame_range[0]))
    fin = int(round(src_fin if src_fin is not None else act_src.frame_range[1]))
    n_out = target_frames if target_frames is not None else (fin - ini)
    comunes = [b.name for b in arm.data.bones if b.name in brute_names]

    act = nueva_accion(nombre)
    paso = (fin - ini) / float(n_out) if n_out > 0 else 0.0
    for i in range(n_out + 1):
        f = ini + i * paso
        base = int(math.floor(f))
        scene.frame_set(base, subframe=f - base)
        bpy.context.view_layer.update()
        for n in comunes:
            sp = arm.pose.bones[n]
            dp = brute.pose.bones[n]
            dp.rotation_mode = "QUATERNION"
            dp.rotation_quaternion = sp.rotation_quaternion.copy()
            dp.location = sp.location.copy()
            dp.scale = sp.scale.copy()
            if quitar_raiz_xz and n == "mixamorig:Hips":
                dp.location.x = 0.0
                dp.location.z = 0.0
        for pb in brute.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=i)
            pb.keyframe_insert("location", frame=i)
            pb.keyframe_insert("scale", frame=i)
    cerrar_accion(act, n_out)
    print("  mixamo", ruta.split("/")[-1], "->", nombre, n_out + 1, "frames")

    eliminar_objetos(nuevos)
    if act_src.name in bpy.data.actions:
        bpy.data.actions.remove(act_src)
    return act

# ------------------------------------------------------- Pastor -> Brute ----
PUPPET_MAP = {
    "hips": "mixamorig:Hips",
    "chest": "mixamorig:Spine2",
    "head": "mixamorig:Head",
    "armL": "mixamorig:LeftArm",
    "elbowL": "mixamorig:LeftForeArm",
    "armR": "mixamorig:RightArm",
    "elbowR": "mixamorig:RightForeArm",
    "legL": "mixamorig:LeftUpLeg",
    "kneeL": "mixamorig:LeftLeg",
    "legR": "mixamorig:RightUpLeg",
    "kneeR": "mixamorig:RightLeg",
}
PUPPET_OBJS = list(PUPPET_MAP.keys())

def rest_local_q(bone):
    if bone.parent:
        m = bone.parent.matrix_local.inverted() @ bone.matrix_local
    else:
        m = bone.matrix_local
    return m.to_quaternion()

def capture_brute_ref():
    reset_pose()
    brute.animation_data.action = bpy.data.actions["idle"]
    scene.frame_set(0)
    bpy.context.view_layer.update()
    q = {}
    qlocal = {}
    for pb in brute.pose.bones:
        q[pb.name] = (brute.matrix_world @ pb.matrix).to_quaternion().copy()
        qlocal[pb.name] = pb.rotation_quaternion.copy()
    loc = brute.pose.bones["mixamorig:Hips"].location.copy()
    return q, qlocal, loc

def asignar_accion_puppet(o, act):
    ad = o.animation_data_create()
    ad.action = act
    for slot in act.slots:
        if slot.identifier == "OB" + o.name:
            ad.action_slot = slot
            return
    ad.action = None

def hornear_puppet(accion, nombre, aplanar_pies=True):
    act_src = bpy.data.actions[accion]
    # Poner la acción en cada objeto del pastor (los que tengan slot).
    # El root también: la acción die solo anima ese objeto y la cadera hereda.
    for n in PUPPET_OBJS + ["root"]:
        asignar_accion_puppet(bpy.data.objects[n], act_src)
    ini, fin = act_src.frame_range
    ini = int(round(ini)); fin = int(round(fin))
    duracion = (fin - ini) / 24.0
    n_out = int(round(duracion * FPS))

    # Referencia de reposo del pastor (sin acciones).
    for n in PUPPET_OBJS + ["root"]:
        o = bpy.data.objects[n]
        if o.animation_data:
            o.animation_data.action = None
    scene.frame_set(0)
    bpy.context.view_layer.update()
    p_rest = {n: bpy.data.objects[n].matrix_world.to_quaternion().copy() for n in PUPPET_OBJS}

    # Volver a poner la acción.
    for n in PUPPET_OBJS + ["root"]:
        asignar_accion_puppet(bpy.data.objects[n], act_src)

    # Referencia del Brute: la pose del idle en su primer frame.
    t_ref, t_local, t_hips_loc = capture_brute_ref()
    q_arm = brute.matrix_world.to_quaternion()
    rest_loc = {b.name: rest_local_q(b) for b in brute.data.bones}

    act = nueva_accion(nombre)
    paso = (fin - ini) / float(n_out) if n_out > 0 else 0.0
    for i in range(n_out + 1):
        f = ini + i * paso
        base = int(math.floor(f))
        scene.frame_set(base, subframe=f - base)
        bpy.context.view_layer.update()
        p_q = {n: bpy.data.objects[n].matrix_world.to_quaternion().copy() for n in PUPPET_OBJS}

        des = {}
        for pb in brute.pose.bones:
            parent = pb.parent
            qpadre = q_arm if parent is None else des[parent.name]
            if pb.name in PUPPET_MAP.values():
                obj = next(k for k, v in PUPPET_MAP.items() if v == pb.name)
                qdes = p_q[obj] @ p_rest[obj].inverted() @ t_ref[pb.name]
            elif aplanar_pies and pb.name in (
                    "mixamorig:LeftFoot", "mixamorig:RightFoot",
                    "mixamorig:LeftToeBase", "mixamorig:RightToeBase"):
                qdes = t_ref[pb.name].copy()
            else:
                qdes = qpadre @ rest_loc[pb.name] @ t_local[pb.name]
            des[pb.name] = qdes
            qpose = (qpadre @ rest_loc[pb.name]).inverted() @ qdes
            if i > 0:
                prev = pb.rotation_quaternion.copy()
                if prev.dot(qpose) < 0.0:
                    qpose = -qpose
            pb.rotation_quaternion = qpose
            pb.location = t_hips_loc.copy() if pb.name == "mixamorig:Hips" else Vector((0, 0, 0))
        for pb in brute.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=i)
            pb.keyframe_insert("location", frame=i)
            pb.keyframe_insert("scale", frame=i)
    cerrar_accion(act, n_out)
    print("  pastor", accion, "->", nombre, n_out + 1, "frames")
    return act

# --------------------------------------------------------------- animaciones ----
# Mixamo: idle, combo de tres golpes, bloqueo, daño, roll, poción, estocada.
#
# El primer y el segundo golpe salen del MISMO ataque doble (Combo Ver. 3):
#   - attack  = frames 3..40 (primer golpe + llegada al segundo)
#   - attack2 = frames 40..83 (segundo golpe + vuelta a idle)
# El frame 40 se comparte en los dos clips, así que la pose de salida de
# `attack` y la de entrada de `attack2` son idénticas y el encadenado no salta.
# `attack3` es el remate nuevo (Run Jump Attack): salto y golpe descendente.
hornear_mixamo(ASSETS + "/Unarmed Idle.fbx", "idle")
hornear_mixamo(ASSETS + "/Standing Melee Combo Attack Ver. 3.fbx", "attack",
               src_ini=3, src_fin=40, quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Standing Melee Combo Attack Ver. 3.fbx", "attack2",
               src_ini=40, src_fin=83, quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Standing Melee Run Jump Attack.fbx", "attack3",
               src_ini=22, src_fin=110, quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Standing Melee Attack Kick Ver. 1.fbx", "estocada",
               quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Standing Block Idle.fbx", "block")
hornear_mixamo(ASSETS + "/Crouched Walking.fbx", "block_walk", quitar_raiz_xz=True)
# Pasos laterales agachados para la guardia con objetivo fijado. El
# desplazamiento lateral lo pone el controlador (raíz XZ a cero).
hornear_mixamo(ASSETS + "/Crouched Sneaking Left.fbx", "block_walk_left", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Crouched Sneaking Right.fbx", "block_walk_right", quitar_raiz_xz=True)
# Salida de la guardia: de cuclillas a de pie (~0,63 s a 30 fps). Se reproduce
# al soltar el bloqueo y enlaza con idle; no es un paso, así que no lleva
# desplazamiento de raíz.
hornear_mixamo(ASSETS + "/Crouch To Standing Idle.fbx", "levantarse", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Hit To Body.fbx", "hurt", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Sprinting Forward Roll.fbx", "roll", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Drinking.fbx", "item", target_frames=60, quitar_raiz_xz=True)

# Locomoción Mixamo: adelante, atrás y laterales.
hornear_mixamo(ASSETS + "/Standing Walk Forward.fbx", "walk", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Standing Walk Back.fbx", "walk_back", quitar_raiz_xz=True)
# Strafes reales (Great Sword Strafe): el personaje mira al frente y se
# desplaza de lado, sin girar el cuerpo. La raíz lateral se quita porque el
# desplazamiento lo pone el controlador.
hornear_mixamo(ASSETS + "/Great Sword Strafe Left.fbx", "walk_left", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Great Sword Strafe Right.fbx", "walk_right", quitar_raiz_xz=True)
# Strafes de carrera (Mixamo Left/Right Strafe): el movimiento lateral lo pone
# el controlador; el clip solo mueve las piernas.
hornear_mixamo(ASSETS + "/Left Strafe.fbx", "run_left", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Right Strafe.fbx", "run_right", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Unarmed Run Forward.fbx", "run", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Unarmed Run Back.fbx", "run_back", quitar_raiz_xz=True)
# Cambios de dirección mientras se corre. Se usan como transiciones de una vez;
# el giro lógico lo sigue llevando Movimiento.
hornear_mixamo(ASSETS + "/Change Direction.fbx", "change_direction", quitar_raiz_xz=True)
hornear_mixamo(ASSETS + "/Running Turn 180.fbx", "run_turn_180", quitar_raiz_xz=True)
# Variante sin armas, por si se prefiere para andar; no se mapea de momento.
hornear_mixamo(ASSETS + "/Unarmed Walk Forward.fbx", "walk_unarmed", quitar_raiz_xz=True)

# Pastor: castear, castear andando y morir.
hornear_puppet("pastor_cast_magic", "cast", aplanar_pies=True)
hornear_puppet("pastor_walk_cast", "cast_walk", aplanar_pies=True)
hornear_puppet("pastor_die", "die", aplanar_pies=False)

# ------------------------------------------------------------- limpieza ----
# Quitar los objetos del pastor; sus acciones ya están horneadas en Brute.
for o in list(bpy.data.objects):
    if o != brute and o.type in {"MESH", "EMPTY"} and (
            o.name in PUPPET_MAP or o.name in {"root", "world", "staff", "pelvis", "torso",
            "vest", "belt", "head", "face", "hair", "nose", "beret", "satchel"} or
            o.name.startswith("strap") or o.name.startswith("sleeve") or
            o.name.startswith("forearm") or o.name.startswith("hand") or
            o.name.startswith("thigh") or o.name.startswith("calf") or
            o.name.startswith("boot") or o.name.startswith("wrap") or
            o.name == "Estela"):
        bpy.data.objects.remove(o, do_unlink=True)

# Quitar acciones del pastor (ya horneadas en Brute).
for a in list(bpy.data.actions):
    if a.name.startswith("pastor_"):
        bpy.data.actions.remove(a)

# NLA muda por acción para que el exportador las encuentre.
brute.animation_data_create()
for t in list(brute.animation_data.nla_tracks):
    brute.animation_data.nla_tracks.remove(t)
for a in bpy.data.actions:
    if not a.name.startswith("Armature|"):
        track = brute.animation_data.nla_tracks.new()
        track.name = a.name
        track.mute = True
        st = track.strips.new(a.name, 0, a)
        if a.slots:
            st.action_slot = a.slots[0]

reset_pose()
brute.animation_data.action = bpy.data.actions["idle"]
scene.frame_set(0)
scene.frame_end = int(bpy.data.actions["idle"].frame_end)
bpy.context.view_layer.update()

# Guardar y exportar. Purgar texturas/mallas de los FBX de origen que ya no
# usa nadie: si no, el .blend se queda con todos los packs y crece a lo tonto.
bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format="GLB",
    export_animations=True,
    export_animation_mode="ACTIONS",
    export_nla_strips=False,
    export_optimize_animation_size=False,
    export_yup=True,
    export_skins=True,
)
print("exportado", OUT_GLB)
print("acciones:", sorted(a.name for a in bpy.data.actions))
