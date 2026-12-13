# Construye el GLB de Arissa (personaje Mixamo) a partir del FBX fuente.
# Uso, desde la raíz del proyecto:
#   blender --background --python assets/characters/arissa/generar_arissa.py
#
# El FBX solo trae el modelo en pose de bind (una acción de 1-2 frames), así que
# aquí no se hornea ninguna animación: se limpia esa acción, se deja el
# esqueleto en reposo y se exporta la malla con sus texturas incrustadas.
# Las animaciones y la ficha de personaje se prepararán cuando se vaya a usar.
#
# Salidas versionadas:
#   assets/characters/arissa/arissa.glb
#   assets/characters/arissa/source/arissa.blend  (fuente para regenerar)

import bpy
import os
from mathutils import Matrix

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
MODELO = os.path.join(RAIZ, "assets", "source", "Arissa.fbx")
SALIDA_BLEND = os.path.join(RAIZ, "assets", "characters", "arissa",
                            "source", "arissa.blend")
SALIDA_GLB = os.path.join(RAIZ, "assets", "characters", "arissa", "arissa.glb")

os.makedirs(os.path.dirname(SALIDA_BLEND), exist_ok=True)

# ------------------------------------------------------------------ modelo ----
# Escena vacía: el archivo de inicio de Blender trae Cube, cámara y luz que no
# deben acabar en el GLB.
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=MODELO)

armadura = next(o for o in bpy.data.objects if o.type == "ARMATURE")
print("Arissa:", armadura.name, "huesos", len(armadura.data.bones))
print("mallas:", sorted(o.name for o in bpy.data.objects if o.type == "MESH"))

# El FBX trae una acción de bind de un par de frames. No es una animación de
# juego: se elimina para que el GLB salga limpio y sin AnimationPlayer.
if armadura.animation_data:
    armadura.animation_data.action = None
    for pista in list(armadura.animation_data.nla_tracks):
        armadura.animation_data.nla_tracks.remove(pista)
for accion in list(bpy.data.actions):
    bpy.data.actions.remove(accion)

# Reposo limpio en el primer frame.
for hueso in armadura.pose.bones:
    hueso.rotation_mode = "QUATERNION"
    hueso.matrix_basis = Matrix()

escena = bpy.context.scene
escena.render.fps = 30
escena.frame_start = 0
escena.frame_end = 0
escena.frame_set(0)
bpy.context.view_layer.update()

# ---------------------------------------------------------------- limpieza ----
bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True,
                       do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=SALIDA_BLEND)
bpy.ops.export_scene.gltf(
    filepath=SALIDA_GLB,
    export_format="GLB",
    export_animations=False,
    export_yup=True,
    export_skins=True,
    export_materials="EXPORT",
)
print("exportado", SALIDA_GLB)
print("objetos:", sorted(o.name for o in bpy.data.objects))
