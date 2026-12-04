# Crea la animacion de muerte ("die") del pastor_animado: el cuerpo cae hacia
# atras girando sobre los pies. Se ejecuta en Blender sobre pastor_animado.blend.

import bpy
import math
from mathutils import Quaternion

F_END = 30
root = bpy.data.objects["root"]

# Limpia una version anterior para poder repetir el script.
old = bpy.data.actions.get("die")
if old:
    for track in list(root.animation_data.nla_tracks) if root.animation_data else []:
        if track.name == "die":
            root.animation_data.nla_tracks.remove(track)
    bpy.data.actions.remove(old)

action = bpy.data.actions.new("die")
root.animation_data_create()
root.animation_data.action = action
root.rotation_mode = "QUATERNION"

# Caida hacia atras con un pequeno rebote al llegar al suelo.
keys = [
    (0, 0.0), (4, -6.0), (10, -34.0), (16, -77.0),
    (20, -92.0), (24, -86.0), (30, -88.0),
]
for frame, grados in keys:
    root.rotation_quaternion = Quaternion((1.0, 0.0, 0.0), math.radians(grados))
    root.keyframe_insert("rotation_quaternion", frame=frame)

# Suaviza las curvas generadas.
if action.layers:
    for strip in action.layers[0].strips:
        for slot in action.slots:
            cb = strip.channelbag(slot)
            if cb:
                for fc in cb.fcurves:
                    for kp in fc.keyframe_points:
                        kp.interpolation = "BEZIER"
                    fc.update()

action.use_frame_range = True
action.frame_start = 0.0
action.frame_end = float(F_END)

# Exportacion por pistas NLA: una pista "die" con la accion.
track = root.animation_data.nla_tracks.new()
track.name = "die"
strip = track.strips.new("die", 0, action)
strip.action_frame_start = 0.0
strip.action_frame_end = float(F_END)
root.animation_data.action = None
bpy.context.scene.frame_set(0)

bpy.ops.wm.save_as_mainfile(filepath="/home/erik/Proyectos/mitologika/assets/characters/pastor_animado/source/pastor_animado.blend")
print("MUERTE creada: accion die, %d frames" % F_END)
