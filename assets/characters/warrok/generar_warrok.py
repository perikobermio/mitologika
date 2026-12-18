# Construye el GLB de Warrok (ogro cornudo de Mixamo) con sus animaciones de
# zombi. Uso, desde la raíz del proyecto:
#   blender --background --python assets/characters/warrok/generar_warrok.py
#
# El modelo y los clips viven en assets/moves/Warrok/ (carpeta local en
# .gitignore). El FBX del modelo y cada FBX de animación comparten el mismo
# esqueleto Mixamo de 81 huesos, así que el horneado copia pose de hueso a
# hueso sin retargeting: solo se queda el cuerpo de Warrok y se descartan las
# mallas y texturas duplicadas de cada clip.
#
# Salidas versionadas:
#   assets/characters/warrok/warrok.glb
#   assets/characters/warrok/source/warrok.blend  (fuente para regenerar)
#
# Clips y recortes: los ataques se recortan para quitar el reposo largo de
# Mixamo. `impactos_golpe` de scenes/warrok.tscn se calcula como
# (frame_contacto - src_ini) / (src_fin - src_ini), con el contacto medido en
# el rig (máxima extensión hacia delante del puño/pie, ver hoja_ruta.md).

import bpy
import math
import os
from mathutils import Matrix, Quaternion, Vector

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
MOVES = os.path.join(RAIZ, "assets", "moves", "Warrok")
MODELO = os.path.join(MOVES, "Warrok W Kurniawan.fbx")
SALIDA_BLEND = os.path.join(RAIZ, "assets", "characters", "warrok", "source", "warrok.blend")
SALIDA_GLB = os.path.join(RAIZ, "assets", "characters", "warrok", "warrok.glb")

FPS = 30
os.makedirs(os.path.dirname(SALIDA_BLEND), exist_ok=True)

# ------------------------------------------------------------------ modelo ----
# Arrancar de una escena vacía: el archivo de inicio de Blender trae una Cube,
# una cámara y una luz que no deben acabar en el GLB.
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=MODELO)
warrok = next(o for o in bpy.data.objects if o.type == "ARMATURE")
print("Warrok:", warrok.name, "huesos", len(warrok.data.bones))
# Objetos del cuerpo que hay que conservar (armadura + malla Warrok) frente a
# las copias que trae cada FBX de animación y que se descartan.
objetos_modelo = set(bpy.data.objects)
if warrok.animation_data:
    warrok.animation_data.action = None
    for t in list(warrok.animation_data.nla_tracks):
        warrok.animation_data.nla_tracks.remove(t)
for a in list(bpy.data.actions):
    if a.name.startswith("Armature|mixamo"):
        bpy.data.actions.remove(a)

scene = bpy.context.scene
scene.render.fps = FPS
scene.frame_start = 0
scene.frame_end = 1

warrok_names = {b.name for b in warrok.data.bones}

# --------------------------------------------------------------- utilidades ----
def reset_pose():
    for pb in warrok.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = Matrix()


def nueva_accion(nombre: str = "") -> bpy.types.Action:
    reset_pose()
    act = bpy.data.actions.new(nombre)
    warrok.animation_data_create()
    warrok.animation_data.action = act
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


def hornear_mixamo(ruta, nombre, src_ini=None, src_fin=None,
                   target_frames=None, quitar_raiz_xz=False, reversa=False):
    """Copia una animación Mixamo al esqueleto de Warrok.

    Los dos FBX comparten el rig de 81 huesos de Mixamo, así que no hay
    retargeting de proporciones: se copia rotación, posición y escala de cada
    hueso por nombre. `quitar_raiz_xz` anula el avance horizontal de la cadera
    (el desplazamiento lo pone el controlador 2D); la altura se conserva.
    `reversa` recorre el mismo ciclo de fin a inicio para locomoción hacia atrás.
    """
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
    comunes = [b.name for b in arm.data.bones if b.name in warrok_names]

    act = nueva_accion(nombre)
    paso = (fin - ini) / float(n_out) if n_out > 0 else 0.0
    for i in range(n_out + 1):
        f = fin - i * paso if reversa else ini + i * paso
        base = int(math.floor(f))
        scene.frame_set(base, subframe=f - base)
        bpy.context.view_layer.update()
        for n in comunes:
            sp = arm.pose.bones[n]
            dp = warrok.pose.bones[n]
            dp.rotation_mode = "QUATERNION"
            dp.rotation_quaternion = sp.rotation_quaternion.copy()
            dp.location = sp.location.copy()
            dp.scale = sp.scale.copy()
            if quitar_raiz_xz and n == "mixamorig:Hips":
                dp.location.x = 0.0
                dp.location.z = 0.0
        for pb in warrok.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=i)
            pb.keyframe_insert("location", frame=i)
            pb.keyframe_insert("scale", frame=i)
    cerrar_accion(act, n_out)
    print("  mixamo", os.path.basename(ruta), "->", nombre, n_out + 1, "frames")

    eliminar_objetos(nuevos)
    if act_src.name in bpy.data.actions:
        bpy.data.actions.remove(act_src)
    return act


def hornear_strafe_zombi(ruta_lateral, nombre, target_frames):
    """Mezcla las piernas del strafe Mixamo con el torso de Zombie Running.

    Las piernas se retargetean en espacio de mundo: los dos rigs Mixamo tienen
    proporciones y orientaciones de reposo distintas, así que copiar el
    cuaternión local tal cual convertía el paso lateral en un paso hacia
    delante. Se conserva el delta de rotación global de la pierna de origen y
    se aplica sobre la pose de reposo de Warrok; el torso y los brazos siguen
    saliendo de Zombie Running. Después se ajusta la altura de la cadera para
    que el pie de apoyo no se hunda. La traslación horizontal de la cadera se
    anula porque el movimiento lo aplica Godot.
    """
    arm_lateral, objetos_laterales = importar_fbx(ruta_lateral)
    arm_zombi, objetos_zombi = importar_fbx(
        os.path.join(MOVES, "Zombie Running.fbx"))

    def activar_accion(arm):
        act_src = arm.animation_data.action
        arm.animation_data.action = act_src
        try:
            arm.animation_data.action_slot = act_src.slots[0]
        except Exception:
            pass
        return act_src

    act_lateral = activar_accion(arm_lateral)
    act_zombi = activar_accion(arm_zombi)
    lateral_ini, lateral_fin = act_lateral.frame_range
    zombi_ini, zombi_fin = act_zombi.frame_range
    n_out = int(target_frames)
    comunes_lateral = {b.name for b in arm_lateral.data.bones} & warrok_names
    comunes_zombi = {b.name for b in arm_zombi.data.bones} & warrok_names
    piernas = [
        "mixamorig:LeftUpLeg", "mixamorig:LeftLeg",
        "mixamorig:LeftFoot", "mixamorig:LeftToeBase",
        "mixamorig:RightUpLeg", "mixamorig:RightLeg",
        "mixamorig:RightFoot", "mixamorig:RightToeBase",
    ]
    piernas = [n for n in piernas if n in warrok_names]
    rest_lateral = {n: arm_lateral.data.bones[n].matrix_local.to_quaternion()
                    for n in piernas if n in arm_lateral.data.bones}
    rest_warrok = {b.name: b.matrix_local.to_quaternion() for b in warrok.data.bones}

    def muestrear(arm, huesos, frame):
        base = int(math.floor(frame))
        scene.frame_set(base, subframe=frame - base)
        bpy.context.view_layer.update()
        return {
            n: (
                arm.pose.bones[n].rotation_quaternion.copy(),
                arm.pose.bones[n].location.copy(),
                arm.pose.bones[n].scale.copy(),
            )
            for n in huesos
        }

    def muestrear_mundo(arm, huesos, frame):
        base = int(math.floor(frame))
        scene.frame_set(base, subframe=frame - base)
        bpy.context.view_layer.update()
        return {n: arm.pose.bones[n].matrix.to_quaternion().normalized()
                for n in huesos}

    act = nueva_accion(nombre)
    for i in range(n_out + 1):
        fase = i / float(n_out) if n_out > 0 else 0.0
        frame_lateral = lateral_ini + fase * (lateral_fin - lateral_ini)
        frame_zombi = zombi_ini + fase * (zombi_fin - zombi_ini)
        pose_zombi = muestrear(arm_zombi, comunes_zombi, frame_zombi)
        mundo_lateral = muestrear_mundo(arm_lateral, rest_lateral.keys(), frame_lateral)
        # Torso, brazos, cabeza y cadera desde Zombie Running.
        for n in warrok_names:
            if n in piernas:
                continue
            pose = pose_zombi.get(n)
            if pose is None:
                continue
            dp = warrok.pose.bones[n]
            dp.rotation_mode = "QUATERNION"
            dp.rotation_quaternion, dp.location, dp.scale = pose
            if n == "mixamorig:Hips":
                dp.location.x = 0.0
                dp.location.z = 0.0
        bpy.context.view_layer.update()
        hips_pb = warrok.pose.bones["mixamorig:Hips"]
        hips_pose = hips_pb.matrix.to_quaternion().normalized()
        parent_pose = {"mixamorig:Hips": hips_pose}
        # Piernas retargeteadas en espacio de mundo, de proximal a distal.
        for n in piernas:
            if n not in mundo_lateral:
                continue
            pb = warrok.pose.bones[n]
            parent_name = pb.parent.name if pb.parent else "mixamorig:Hips"
            p_pose = parent_pose[parent_name]
            p_rest = rest_warrok[parent_name]
            r_rest = rest_warrok[n]
            delta = (mundo_lateral[n] @ rest_lateral[n].inverted()).normalized()
            g_tgt = (delta @ r_rest).normalized()
            rest_rel = (p_rest.inverted() @ r_rest).normalized()
            basis = (rest_rel.inverted() @ p_pose.inverted() @ g_tgt).normalized()
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = basis
            pb.location = (0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)
            parent_pose[n] = g_tgt
        # Ajustar la cadera para que el pie de apoyo no se hunda en el suelo.
        bpy.context.view_layer.update()
        zs = [(warrok.matrix_world @ warrok.pose.bones[n].head).z
              for n in ("mixamorig:LeftToe_End", "mixamorig:RightToe_End",
                        "mixamorig:LeftFoot", "mixamorig:RightFoot")
              if n in warrok.pose.bones]
        if zs:
            dz_world = -0.02 - min(zs)
            if abs(dz_world) > 1e-5:
                arm_delta = warrok.matrix_world.to_3x3().inverted() @ Vector((0.0, 0.0, dz_world))
                hips_rest = warrok.data.bones["mixamorig:Hips"]
                hips_pb.location = hips_pb.location + (
                    hips_rest.matrix_local.to_3x3().inverted() @ arm_delta)
        # Claves de todos los huesos de Warrok.
        for n in warrok_names:
            dp = warrok.pose.bones[n]
            dp.keyframe_insert("rotation_quaternion", frame=i)
            dp.keyframe_insert("location", frame=i)
            dp.keyframe_insert("scale", frame=i)
    cerrar_accion(act, n_out)
    print("  strafe zombi retarget", os.path.basename(ruta_lateral), "->",
          nombre, n_out + 1, "frames")

    eliminar_objetos(objetos_laterales + objetos_zombi)
    for act_src in (act_lateral, act_zombi):
        if act_src.name in bpy.data.actions:
            bpy.data.actions.remove(act_src)
    return act


# -------------------------------------------------------------- animaciones ----
# Locomoción: no hay clip de andar en el set; `walk` es el ciclo de carrera
# remuestreado a 40 frames (1,33 s) para que el zombi se arrastre, y `run` usa
# el ciclo corto original (25 frames, 0,8 s). La raíz XZ se anula en ambos.
hornear_mixamo(os.path.join(MOVES, "Zombie Idle.fbx"), "idle")
hornear_mixamo(os.path.join(MOVES, "Zombie Running.fbx"), "walk",
               target_frames=40, quitar_raiz_xz=True)
hornear_mixamo(os.path.join(MOVES, "Zombie Running.fbx"), "run",
               quitar_raiz_xz=True)
hornear_mixamo(os.path.join(MOVES, "Zombie Running.fbx"), "walk_back",
               target_frames=40, quitar_raiz_xz=True, reversa=True)
hornear_mixamo(os.path.join(MOVES, "Zombie Running.fbx"), "run_back",
               quitar_raiz_xz=True, reversa=True)

# Strafes para mantener la mirada mientras orbita. Las piernas vienen de los
# ciclos laterales del set Brute, y se les conserva torso/brazos zombi mediante
# la mezcla anterior; todos comparten el rig Mixamo. El final duplica el inicio
# para cerrar cada bucle y la cadera no traslada al personaje.
for archivo, nombre, frames in [
    ("Standing Walk Left.fbx", "walk_left", 40),
    ("Standing Walk Right.fbx", "walk_right", 40),
    ("Left Strafe.fbx", "run_left", 20),
    ("Right Strafe.fbx", "run_right", 20),
]:
    hornear_strafe_zombi(
        os.path.join(RAIZ, "assets", "moves", "Brute", archivo),
        nombre, frames)

# Ataques normales (sin onda ni carga). Recortes y contacto medidos en el rig:
#   attack  = Zombie Attack(1), fotogramas 15..55; contacto 33 -> 0,450
#   attack2 = Zombie Punching, fotogramas 20..55; contacto 39 -> 0,543
#   attack3 = Zombie Kicking,  fotogramas  8..50; contacto 27 -> 0,452
hornear_mixamo(os.path.join(MOVES, "Zombie Attack(1).fbx"), "attack",
               src_ini=15, src_fin=55, quitar_raiz_xz=True)
hornear_mixamo(os.path.join(MOVES, "Zombie Punching.fbx"), "attack2",
               src_ini=20, src_fin=55, quitar_raiz_xz=True)
hornear_mixamo(os.path.join(MOVES, "Zombie Kicking.fbx"), "attack3",
               src_ini=8, src_fin=50, quitar_raiz_xz=True)

# Guardia (IA enemiga): el set de Warrok no trae clips de bloqueo, así que se
# hornean los del set Brute, que comparte el rig Mixamo de 81 huesos. `block`
# es el bucle de guardia y `block_react` la reacción al golpe bloqueado. La
# raíz horizontal se anula para que cubrirse no desplace al enemigo; el
# movimiento táctico 2D sigue siendo el único que traslada el cuerpo.
hornear_mixamo(os.path.join(RAIZ, "assets", "moves", "Brute",
                            "Standing Block Idle.fbx"), "block",
               quitar_raiz_xz=True)
hornear_mixamo(os.path.join(RAIZ, "assets", "moves", "Brute",
                            "Standing Block React Large.fbx"), "block_react",
               quitar_raiz_xz=True)

# Esquivas direccionales (IA enemiga). Se hornean cuatro clips del set Brute
# (mismo rig Mixamo) para que la IA pueda escapar del ataque del héroe con una
# voltereta corta. La raíz horizontal se anula: el desplazamiento lo ejecuta el
# controlador 2D (`ControladorDefensa.empezar_esquiva`) con i-frames.
for archivo, nombre in [
    ("Standing Dodge Backward.fbx", "dodge_back"),
    ("Standing Dodge Forward.fbx", "dodge_forward"),
    ("Standing Dodge Left.fbx", "dodge_left"),
    ("Standing Dodge Right.fbx", "dodge_right"),
]:
    hornear_mixamo(os.path.join(MOVES, archivo), nombre, quitar_raiz_xz=True)

# Reacción al daño, muerte y levantarse. La reacción base no desplaza la raíz;
# la variante (1) sí avanza 0,75 m, así que se descarta para no arrastrar al
# enemigo al recibir un golpe.
hornear_mixamo(os.path.join(MOVES, "Zombie Reaction Hit.fbx"), "hurt",
               src_ini=1, src_fin=45, quitar_raiz_xz=True)
hornear_mixamo(os.path.join(MOVES, "Zombie Death.fbx"), "die",
               src_ini=1, src_fin=80, quitar_raiz_xz=True)
hornear_mixamo(os.path.join(MOVES, "Zombie Stand Up(1).fbx"), "levantarse",
               src_ini=1, src_fin=80, quitar_raiz_xz=True)

# ---------------------------------------------------------------- limpieza ----
# Quitar cualquier objeto que no sea el modelo base (mallas duplicadas de los
# clips). La malla Warrok y su armadura sí se conservan.
for o in list(bpy.data.objects):
    if o not in objetos_modelo:
        bpy.data.objects.remove(o, do_unlink=True)

# NLA muda por acción para que el exportador las encuentre.
warrok.animation_data_create()
for t in list(warrok.animation_data.nla_tracks):
    warrok.animation_data.nla_tracks.remove(t)
for a in bpy.data.actions:
    if not a.name.startswith("Armature|"):
        track = warrok.animation_data.nla_tracks.new()
        track.name = a.name
        track.mute = True
        st = track.strips.new(a.name, 0, a)
        if a.slots:
            st.action_slot = a.slots[0]

reset_pose()
warrok.animation_data.action = bpy.data.actions["idle"]
scene.frame_set(0)
scene.frame_end = int(bpy.data.actions["idle"].frame_end)
bpy.context.view_layer.update()

# FBX independientes para inspección en Blender, siguiendo el patrón de los
# strafes locales. Se exporta el modelo de Warrok con una sola acción activa.
for nombre, archivo in [
    ("walk_back", "Warrok Walk Back.fbx"),
    ("run_back", "Warrok Run Back.fbx"),
]:
    accion = bpy.data.actions[nombre]
    rango_escena = (scene.frame_start, scene.frame_end)
    warrok.animation_data.action = accion
    if accion.slots:
        warrok.animation_data.action_slot = accion.slots[0]
    scene.frame_start = int(accion.frame_start)
    scene.frame_end = int(accion.frame_end)
    scene.frame_set(scene.frame_start)
    bpy.ops.object.select_all(action="DESELECT")
    for objeto in objetos_modelo:
        if objeto.name in bpy.data.objects:
            objeto.select_set(True)
    bpy.context.view_layer.objects.active = warrok
    bpy.ops.export_scene.fbx(
        filepath=os.path.join(MOVES, archivo),
        use_selection=True,
        bake_anim=True,
        bake_anim_use_all_actions=False,
        bake_anim_use_nla_strips=False,
        add_leaf_bones=False,
    )
    scene.frame_start, scene.frame_end = rango_escena
    print("FBX inspección:", archivo)

# Evitar sobrescribir una copia de respaldo .blend1 preexistente.
bpy.context.preferences.filepaths.save_version = 0
bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=SALIDA_BLEND)
bpy.ops.export_scene.gltf(
    filepath=SALIDA_GLB,
    export_format="GLB",
    export_animations=True,
    export_animation_mode="ACTIONS",
    export_nla_strips=False,
    export_optimize_animation_size=False,
    export_yup=True,
    export_skins=True,
)
print("exportado", SALIDA_GLB)
print("acciones:", sorted(a.name for a in bpy.data.actions))
