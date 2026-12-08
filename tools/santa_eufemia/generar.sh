#!/bin/sh
# Regenera la escena Santa Eufemia desde las capas de capas/:
#   capas/*.jpeg -> assets/scenes/santa_eufemia/*.png + scenes/santa_eufemia.tscn
# Requiere python3 con numpy, pillow y scipy.
set -e
cd "$(dirname "$0")"
python3 key.py
python3 build.py
python3 gen_tscn.py
