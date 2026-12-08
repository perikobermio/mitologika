#!/bin/sh
# Regenera la plaza de Goiko desde las capas de capas/:
#   capas/*.jpeg -> assets/scenes/plaza/*.png + scenes/plaza.tscn
# Requiere python3 con numpy, pillow y scipy.
set -e
cd "$(dirname "$0")"
python3 key.py
python3 build.py
python3 gen_tscn.py
