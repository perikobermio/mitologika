#!/bin/sh
# Regenera la arena isométrica:
#   key.py (renderiza arena.blend en Blender y prepara build/) -> build.py
#   (assets/scenes/arena + scene.json + debug.png) -> gen_tscn.py
#   (scenes/arena.tscn)
# Requiere python3 con pillow y Blender en el PATH (o variable BLENDER).
set -e
cd "$(dirname "$0")"
python3 key.py
python3 build.py
python3 gen_tscn.py
