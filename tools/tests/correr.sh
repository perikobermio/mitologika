#!/bin/bash
# Batería de tests de Godot sin ventana visible.
#
# Uso:
#   tools/tests/correr.sh                 # todos los tests
#   tools/tests/correr.sh ia combate      # solo esas carpetas de tests/
#   tools/tests/correr.sh tests/ia/ia_poise.gd   # tests sueltos
#
# - Headless salvo los tests que hacen capturas (frame_post_draw), que abren
#   una ventana fuera de la pantalla.
# - Falla rápido: si aparece un SCRIPT ERROR o Parse Error, el test se corta
#   en el acto y cuenta como fallo (no espera al límite de tiempo).
# - Límite por test: LIMITE segundos (25 por defecto). PARALELO (1 por
#   defecto) tests a la vez; los que dependen de tiempo real van mejor en serie.
# - Deja un .log por test en SALIDA (por defecto /tmp/mitologika-tests) y
#   termina con código distinto de 0 si algo falla.
cd "$(dirname "$0")/../.."
SALIDA=${SALIDA:-/tmp/mitologika-tests}
LIMITE=${LIMITE:-25}
PARALELO=${PARALELO:-1}
rm -rf "$SALIDA"; mkdir -p "$SALIDA"

lista=()
if [ $# -eq 0 ]; then
  mapfile -t lista < <(find tests -name '*.gd' -not -path 'tests/apoyo/*' | sort)
else
  for a in "$@"; do
    if [ -f "$a" ]; then lista+=("$a")
    elif [ -d "tests/$a" ]; then mapfile -t -O "${#lista[@]}" lista < <(find "tests/$a" -name '*.gd' | sort)
    else echo "no existe: $a"; exit 2; fi
  done
fi

uno() {
  local t=$1 n log modo pid i
  n=$(echo "${t#tests/}" | sed 's#/#__#g; s#\.gd$##')
  log="$SALIDA/$n.log"
  if grep -q frame_post_draw "$t"; then modo="--position 20000,20000"; else modo="--headless"; fi
  godot $modo --path . -s "$t" > "$log" 2>&1 &
  pid=$!
  for ((i = 0; i < LIMITE * 10; i++)); do
    if ! kill -0 $pid 2>/dev/null; then wait $pid; echo "resultado=$?" >> "$log"; return; fi
    if grep -q "SCRIPT ERROR\|Parse Error" "$log"; then
      sleep 0.3; kill $pid 2>/dev/null; wait $pid 2>/dev/null
      echo "resultado=error" >> "$log"; return
    fi
    sleep 0.1
  done
  kill $pid 2>/dev/null; wait $pid 2>/dev/null
  echo "resultado=limite" >> "$log"
}
export -f uno; export SALIDA LIMITE

printf '%s\n' "${lista[@]}" | xargs -P "$PARALELO" -I{} bash -c 'uno {}'

fallos=0
for log in "$SALIDA"/*.log; do
  r=$(tail -1 "$log")
  if [ "$r" != "resultado=0" ]; then
    fallos=$((fallos + 1))
    echo "FALLA $(basename "$log" .log) ($r)"
    grep -m3 "FALLO\|SCRIPT ERROR\|Parse Error" "$log" | sed 's/^/    /'
  fi
done
echo "${#lista[@]} tests, $fallos con fallos. Logs en $SALIDA"
[ $fallos -eq 0 ]
