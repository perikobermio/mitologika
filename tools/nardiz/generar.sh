#!/bin/sh
# Regenera la calle de Nardiz desde las capas de capas/:
#   capas/*.jpeg -> assets/scenes/nardiz/*.png + scenes/nardiz.tscn
# Requiere python3 con numpy, pillow y scipy.
set -e
cd "$(dirname "$0")"
python3 key.py
python3 build.py
python3 gen_tscn.py
