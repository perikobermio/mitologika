# Genera de nuevo la accion "attack" del pastor_animado.
# Bastonazo amplio: el baston se dibuja atras y barre en horizontal de atras
# hacia delante, con el cuerpo girando y una estela ancha.
#
# El modelo no tiene armature: es una jerarquia de empties/mallas. La accion
# anima rotaciones locales de chest, brazos, etc. La direccion del baston se
# calcula en una segunda pasada a partir de la posicion real de la empunadura,
# para que el baston apunte siempre hacia fuera y no atraviese el cuerpo.

import bpy
import math
from mathutils import Vector, Quaternion, Euler

F_END = 30
A = bpy.data.actions["attack"]
STRIP = A.layers[0].strips[0]
SLOTS = {s.identifier: s for s in A.slots}
WORLD_REST = Quaternion((1.0, 0.0, 0.0), math.radians(-90.0))

# ---------------------------------------------------------------- curvas ----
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


def deg(points, u):
    return math.radians(catmull(points, u))


# Cuerpo: giro sobre el eje vertical (Y local), inclinacion (X) y balanceo (Z).
CHEST_YAW = [
    (0.00, 0.0), (0.10, 0.0), (0.32, 55.0), (0.42, 45.0),
    (0.54, -15.0), (0.62, -80.0), (0.70, -100.0), (0.80, -85.0),
    (0.90, -30.0), (1.0, 0.0),
]
CHEST_PITCH = [
    (0.00, 0.0), (0.10, 0.0), (0.32, -12.0), (0.42, -8.0),
    (0.54, 8.0), (0.62, 18.0), (0.70, 22.0), (0.80, 18.0),
    (0.90, 5.0), (1.0, 0.0),
]
CHEST_ROLL = [
    (0.00, 0.0), (0.10, 0.0), (0.32, -14.0), (0.42, -8.0),
    (0.54, 8.0), (0.62, 16.0), (0.70, 20.0), (0.80, 12.0),
    (0.90, 3.0), (1.0, 0.0),
]

# Brazo derecho: se calcula por IK de un hueso para que la empunadura quede
# siempre fuera del cuerpo. Estas curvas son solo para la pose de contrapeso.
ARM_OUT = [
    (0.00, 0.0), (0.08, 0.0), (0.24, 1.0), (0.80, 1.0),
    (0.93, 0.0), (1.0, 0.0),
]
ARM_ELEV = [
    (0.00, 0.0), (0.10, 0.0), (0.32, 22.0), (0.42, 16.0),
    (0.54, 6.0), (0.62, -4.0), (0.70, -12.0), (0.80, -6.0),
    (0.90, 0.0), (1.0, 0.0),
]

# Brazo derecho: valores artisticos de referencia (no se usan ahora).
ARM_R_LIFT = [
    (0.00, 0.0), (0.10, 0.0), (0.32, 72.0), (0.42, 70.0),
    (0.54, 60.0), (0.62, 48.0), (0.70, 42.0), (0.80, 34.0),
    (0.90, 12.0), (1.0, 0.0),
]
ARM_R_SWING = [
    (0.00, 0.0), (0.10, 0.0), (0.32, 18.0), (0.42, 10.0),
    (0.54, -10.0), (0.62, -20.0), (0.70, -22.0), (0.80, -16.0),
    (0.90, -6.0), (1.0, 0.0),
]
ELBOW_R_Z = [
    (0.00, 0.0), (0.10, 0.0), (0.32, 18.0), (0.42, 14.0),
    (0.54, 8.0), (0.62, 4.0), (0.80, 0.0), (1.0, 0.0),
]
ELBOW_R_X = [
    (0.00, 0.0), (0.10, 0.0), (0.32, -12.0), (0.42, -8.0),
    (0.54, 4.0), (0.62, 8.0), (0.80, 4.0), (1.0, 0.0),
]

# Brazo izquierdo, contrapeso.
ARM_L_LIFT = [
    (0.00, 0.0), (0.10, 0.0), (0.32, -24.0), (0.42, -32.0),
    (0.54, -42.0), (0.62, -48.0), (0.70, -46.0), (0.80, -34.0),
    (0.90, -12.0), (1.0, 0.0),
]
ARM_L_SWING = [
    (0.00, 0.0), (0.10, 0.0), (0.32, -8.0), (0.42, 0.0),
    (0.54, 16.0), (0.62, 28.0), (0.70, 32.0), (0.80, 22.0),
    (0.90, 8.0), (1.0, 0.0),
]
ELBOW_L_Z = [
    (0.00, 0.0), (0.10, 0.0), (0.32, -16.0), (0.42, -14.0),
    (0.54, -10.0), (0.62, -6.0), (0.80, 0.0), (1.0, 0.0),
]

# Baston: se alarga y se desliza por la mano para que el extremo que golpea
# sea el largo. El extremo corto queda pegado al cuerpo sin atravesarlo.
STAFF_SCALE = [
    (0.00, 1.0), (0.10, 1.0), (0.32, 1.03), (0.42, 1.04),
    (0.54, 1.04), (0.62, 1.03), (0.70, 1.02), (0.80, 1.01),
    (0.90, 1.0), (1.0, 1.0),
]
STAFF_OFFSET = [
    (0.00, 0.0), (0.10, 0.0), (0.32, 0.42), (0.42, 0.48),
    (0.54, 0.52), (0.62, 0.51), (0.70, 0.49), (0.80, 0.36),
    (0.90, 0.10), (1.0, 0.0),
]
# Cuanto se separa el baston de la vertical para entrar en el barrido.
SWEEP_BLEND = [
    (0.00, 0.0), (0.08, 0.0), (0.20, 1.0), (0.80, 1.0),
    (0.90, 0.0), (1.0, 0.0),
]
# Inclinacion del baston durante el barrido (grados; + arriba, - abajo).
SWEEP_TILT = [
    (0.00, 8.0), (0.32, 18.0), (0.42, 12.0), (0.54, 2.0),
    (0.62, -8.0), (0.70, -18.0), (0.80, -12.0), (1.0, 0.0),
]
# Mezcla radial/tangencial: 0 = radial puro, 90 = tangencial puro.
SWEEP_LEAD = 28.0

UP = Vector((0.0, 0.0, 1.0))


# ------------------------------------------------------------ utilidades ----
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


def new_curve(cb, path, index, name):
    try:
        return cb.fcurves.new(path, index=index, group_name=name)
    except TypeError:
        return cb.fcurves.new(path, index=index)


def write_curve(cb, path, index, samples, name):
    fc = new_curve(cb, path, index, name)
    fc.keyframe_points.add(len(samples))
    for kp, (frame, value) in zip(fc.keyframe_points, samples):
        kp.co = (float(frame), float(value))
        kp.interpolation = "LINEAR"
    fc.update()


# ------------------------------------------------------------ animacion ----
def write_body():
    animated = ["hips", "chest", "armR", "elbowR", "staff", "armL", "elbowL",
                "legL", "kneeL", "legR", "kneeR"]
    bags = {}
    for name in animated:
        cb = channelbag(name)
        if cb is None:
            continue
        clear_bag(cb)
        bags[name] = cb

    data = {name: [] for name in bags}
    prev_q = {}
    for f in range(F_END + 1):
        u = f / float(F_END)
        q_chest = Euler((deg(CHEST_PITCH, u), deg(CHEST_YAW, u), deg(CHEST_ROLL, u)), "XYZ").to_quaternion()
        q_armR = Quaternion()
        q_elbowR = Quaternion()
        q_armL = Euler((deg(ARM_L_SWING, u), 0.0, deg(ARM_L_LIFT, u)), "XYZ").to_quaternion()
        q_elbowL = Euler((0.0, 0.0, deg(ELBOW_L_Z, u)), "XYZ").to_quaternion()
        rots = {
            "hips": Quaternion(), "chest": q_chest,
            "armR": q_armR, "elbowR": q_elbowR,
            "staff": Quaternion(), "armL": q_armL, "elbowL": q_elbowL,
            "legL": Quaternion(), "kneeL": Quaternion(),
            "legR": Quaternion(), "kneeR": Quaternion(),
        }
        for name in bags:
            q = rots[name]
            if name in prev_q and prev_q[name].dot(q) < 0.0:
                q = -q
            prev_q[name] = q.copy()
            data[name].append((f, q))

    for name, cb in bags.items():
        qs = data[name]
        for i in range(4):
            write_curve(cb, "rotation_quaternion", i, [(fr, q[i]) for fr, q in qs], name)
    staff_cb = bags["staff"]
    write_curve(staff_cb, "location", 1,
                [(f, 0.23 + catmull(STAFF_OFFSET, f / float(F_END))) for f in range(F_END + 1)], "staff")
    for i in range(3):
        write_curve(staff_cb, "scale", i,
                    [(f, catmull(STAFF_SCALE, f / float(F_END)) if i == 1 else 1.0)
                     for f in range(F_END + 1)], "staff")
    return bags


def write_arm_out(bags):
    """Apunta el brazo derecho hacia fuera del cuerpo en cada frame."""
    arm = bpy.data.objects["armR"]
    chest = bpy.data.objects["chest"]
    sc = bpy.context.scene
    samples = []
    last_radial = Vector((0.0, -1.0, 0.0))
    prev_q = None
    for f in range(F_END + 1):
        u = f / float(F_END)
        sc.frame_set(f)
        bpy.context.view_layer.update()
        cq = chest.matrix_world.to_quaternion()
        sh = arm.matrix_world.translation
        radial = Vector((sh.x, sh.y, 0.0))
        if radial.length < 0.05:
            radial = last_radial.copy()
        else:
            radial.normalize()
        last_radial = radial.copy()
        elev = math.radians(catmull(ARM_ELEV, u))
        udir = (radial * math.cos(elev) + UP * math.sin(elev)).normalized()
        local_dir = cq.inverted() @ udir
        q_aim = Vector((0.0, 1.0, 0.0)).rotation_difference(local_dir)
        w = max(0.0, min(1.0, catmull(ARM_OUT, u)))
        q = Quaternion().slerp(q_aim, w)
        if prev_q is not None and prev_q.dot(q) < 0.0:
            q = -q
        prev_q = q.copy()
        samples.append((f, q))

    cb = bags["armR"]
    for i in range(4):
        for fc in list(cb.fcurves):
            if fc.data_path == "rotation_quaternion" and fc.array_index == i:
                cb.fcurves.remove(fc)
        write_curve(cb, "rotation_quaternion", i, [(fr, q[i]) for fr, q in samples], "armR")


def write_staff_sweep(bags):
    staff = bpy.data.objects["staff"]
    elbow = bpy.data.objects["elbowR"]
    hand_rest = Vector((0.0, 0.23, -0.045))
    down = Vector((0.0, 0.0, -1.0))
    sc = bpy.context.scene
    samples = []
    last_radial = Vector((0.0, -1.0, 0.0))
    prev_q = None
    for f in range(F_END + 1):
        u = f / float(F_END)
        sc.frame_set(f)
        bpy.context.view_layer.update()
        hand = elbow.matrix_world @ hand_rest
        radial = Vector((hand.x, hand.y, 0.0))
        if radial.length < 0.05:
            radial = last_radial.copy()
        else:
            radial.normalize()
        last_radial = radial.copy()
        tangent = Vector((-radial.y, radial.x, 0.0))
        lead = math.radians(SWEEP_LEAD)
        dh = (radial * math.cos(lead) + tangent * math.sin(lead)).normalized()
        eps = math.radians(catmull(SWEEP_TILT, u))
        d = (dh * math.cos(eps) + UP * math.sin(eps)).normalized()
        w = max(0.0, min(1.0, catmull(SWEEP_BLEND, u)))
        d = (down * (1.0 - w) + d * w).normalized()
        q_parent = staff.parent.matrix_world.to_quaternion()
        local_d = q_parent.inverted() @ d
        q = Vector((0.0, 1.0, 0.0)).rotation_difference(local_d)
        if prev_q is not None and prev_q.dot(q) < 0.0:
            q = -q
        prev_q = q.copy()
        samples.append((f, q))

    cb = bags["staff"]
    for i in range(4):
        # Borra las curvas de rotacion de la primera pasada y escribe las nuevas.
        for fc in list(cb.fcurves):
            if fc.data_path == "rotation_quaternion" and fc.array_index == i:
                cb.fcurves.remove(fc)
        write_curve(cb, "rotation_quaternion", i, [(fr, q[i]) for fr, q in samples], "staff")


def generate():
    bags = write_body()
    write_arm_out(bags)
    write_staff_sweep(bags)
    A.use_frame_range = True
    A.frame_start = 0.0
    A.frame_end = float(F_END)
    bpy.context.scene.frame_start = 0
    bpy.context.scene.frame_end = F_END
    bpy.context.scene.frame_set(0)
    print("ATAQUE generado: %d frames, %d objetos" % (F_END, len(bags)))


generate()
