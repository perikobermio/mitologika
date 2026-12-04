# Genera de nuevo la accion "cast_magic" del pastor_animado: una invocacion
# a dos manos, inspirada en el gesto grabado con FreeMoCap (brazos adelante,
# cuerpo inclinado y pequena preparacion). Sustituye el move de invocacion.
#
# Se ejecuta en Blender sobre pastor_animado.blend. El modelo no tiene armature:
# la accion anima rotaciones locales de chest, brazos y codos.

import bpy
import math
from mathutils import Vector, Quaternion

FPS = 24
F_END = 48          # 2.0 s: subida + recuperacion
A = bpy.data.actions["cast_magic"]
STRIP = A.layers[0].strips[0]
SLOTS = {s.identifier: s for s in A.slots}
WORLD_REST = Quaternion((1.0, 0.0, 0.0), math.radians(-90.0))

REST_ARM = Vector((0.0, 0.0, -1.0))
REST_FORE = Vector((0.0, 0.0, -1.0))
REST_CHEST = Vector((0.0, 0.0, 1.0))

# Gesto final: brazos adelante, manos a la altura del pecho y cuerpo inclinado.
PEAK_ARM_R = Vector((-0.10, -0.99, -0.10)).normalized()
PEAK_ARM_L = Vector((0.10, -0.99, -0.10)).normalized()
PEAK_FORE_R = Vector((-0.03, -0.998, -0.05)).normalized()
PEAK_FORE_L = Vector((0.03, -0.998, -0.05)).normalized()
PEAK_CHEST = Vector((0.0, -0.18, 0.984)).normalized()

# 0 = reposo, 1 = brazos adelante. Pico hacia 0.9 s; recuperacion lenta.
P_CURVE = [
    (0.00, 0.0), (0.12, 0.05), (0.55, 0.85), (0.88, 1.0),
    (1.00, 1.0), (1.30, 0.90), (1.70, 0.30), (2.00, 0.0),
]


def catmull(points, u):
    pts = sorted(points, key=lambda p: p[0])
    if u <= pts[0][0]:
        return pts[0][1]
    if u >= pts[-1][0]:
        return pts[-1][1]
    i = 0
    while i < len(pts) - 2 and u > pts[i + 1][0]:
        i += 1
    u1, v1 = pts[i]
    u2, v2 = pts[i + 1]
    u0, v0 = pts[i - 1] if i > 0 else pts[i]
    u3, v3 = pts[i + 2] if i + 2 < len(pts) else pts[i + 1]
    h = u2 - u1
    if h <= 0.0:
        return v2
    m1 = (v2 - v0) / (u2 - u0) * h if u2 > u0 else (v2 - v1)
    m2 = (v3 - v1) / (u3 - u1) * h if u3 > u1 else (v3 - v2)
    t = (u - u1) / h
    t2, t3 = t * t, t * t * t
    return (
        (2 * t3 - 3 * t2 + 1) * v1
        + (t3 - 2 * t2 + t) * m1
        + (-2 * t3 + 3 * t2) * v2
        + (t3 - t2) * m2
    )


def curve_dir(a, b, p):
    return a.lerp(b, max(0.0, min(1.0, p))).normalized()


def aim(axis, parent_world, target_world):
    local = parent_world.inverted() @ target_world
    return axis.rotation_difference(local)


def channelbag(name):
    slot = SLOTS.get("OB" + name)
    if slot is None:
        return None
    cb = STRIP.channelbag(slot)
    if cb is None:
        try:
            cb = STRIP.channelbag(slot, ensure=True)
        except TypeError:
            cb = STRIP.channelbag(slot)
    return cb


def clear_bag(cb):
    for fc in list(cb.fcurves):
        cb.fcurves.remove(fc)


def write_curve(cb, path, index, samples, name):
    try:
        fc = cb.fcurves.new(path, index=index, group_name=name)
    except TypeError:
        fc = cb.fcurves.new(path, index=index)
    fc.keyframe_points.add(len(samples))
    for kp, (frame, value) in zip(fc.keyframe_points, samples):
        kp.co = (float(frame), float(value))
        kp.interpolation = "LINEAR"
    fc.update()


def generate():
    names = ["chest", "armL", "armR", "elbowL", "elbowR",
             "hips", "legL", "kneeL", "legR", "kneeR"]
    bags = {}
    for n in names:
        cb = channelbag(n)
        if cb is not None:
            clear_bag(cb)
            bags[n] = cb

    data = {n: [] for n in bags}
    prev = {}

    for f in range(F_END + 1):
        u = f / FPS
        p = max(0.0, min(1.0, catmull(P_CURVE, u)))
        d_chest = curve_dir(REST_CHEST, PEAK_CHEST, p)
        d_armR = curve_dir(REST_ARM, PEAK_ARM_R, p)
        d_armL = curve_dir(REST_ARM, PEAK_ARM_L, p)
        d_foreR = curve_dir(REST_FORE, PEAK_FORE_R, p)
        d_foreL = curve_dir(REST_FORE, PEAK_FORE_L, p)

        # Hips quietas: el torso y los brazos hacen la invocacion.
        q_hips = Quaternion()
        q_chest = aim(Vector((0.0, -1.0, 0.0)), WORLD_REST @ q_hips, d_chest)
        q_chest_world = WORLD_REST @ q_hips @ q_chest
        q_armR = aim(Vector((0.0, 1.0, 0.0)), q_chest_world, d_armR)
        q_armL = aim(Vector((0.0, 1.0, 0.0)), q_chest_world, d_armL)
        q_armR_world = q_chest_world @ q_armR
        q_armL_world = q_chest_world @ q_armL
        q_elbowR = aim(Vector((0.0, 1.0, 0.0)), q_armR_world, d_foreR)
        q_elbowL = aim(Vector((0.0, 1.0, 0.0)), q_armL_world, d_foreL)

        rots = {
            "chest": q_chest, "armR": q_armR, "armL": q_armL,
            "elbowR": q_elbowR, "elbowL": q_elbowL,
            "hips": q_hips,
            "legL": Quaternion(), "kneeL": Quaternion(),
            "legR": Quaternion(), "kneeR": Quaternion(),
        }
        for n in bags:
            q = rots[n]
            if n in prev and prev[n].dot(q) < 0.0:
                q = -q
            prev[n] = q.copy()
            data[n].append((f, q))

    for n, cb in bags.items():
        qs = data[n]
        for i in range(4):
            write_curve(cb, "rotation_quaternion", i,
                        [(fr, q[i]) for fr, q in qs], n)

    A.use_frame_range = True
    A.frame_start = 0.0
    A.frame_end = float(F_END)
    bpy.context.scene.frame_start = 0
    bpy.context.scene.frame_end = F_END
    # Actualiza las pistas NLA de "cast_magic" para que la duracion sea la nueva.
    for o in bpy.data.objects:
        ad = o.animation_data
        if not ad:
            continue
        for tr in ad.nla_tracks:
            if tr.name == "cast_magic":
                for st in tr.strips:
                    st.action_frame_start = 0.0
                    st.action_frame_end = float(F_END)
                    st.frame_end = float(F_END)
    bpy.context.scene.frame_set(0)
    print("INVOCACION generada: %d frames (%.1f s)" % (F_END, F_END / FPS))


generate()
bpy.ops.wm.save_as_mainfile(filepath="/home/erik/Proyectos/mitologika/assets/characters/pastor_animado/source/pastor_animado.blend")
