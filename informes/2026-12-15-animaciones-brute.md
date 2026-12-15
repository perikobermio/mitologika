# Set completo de animaciones de Brute

Fecha: 2026-12-15
Ámbito: héroe Artzai (`assets/characters/brute/generar_brute.py`,
`assets/characters/brute/brute.glb`,
`assets/characters/brute/source/brute.blend`, `definiciones/artzai.tres`,
`scenes/artzai.tscn`, `tests/movimiento/animaciones_brute.gd`,
`hoja_ruta.md`).

## Resumen

Se hornean en `brute.glb` los **26 FBX de `assets/moves/Brute/` que aún no
estaban incluidos** y **5 FBX Mixamo compatibles de `assets/source/`**, y se
registran todas las claves lógicas en `definiciones/artzai.tres` y
`scenes/artzai.tscn`. El GLB pasa de **43 a 74 clips**. No se cambia ningún
ataque, combo, estado, balance ni comportamiento de gameplay: los clips nuevos
quedan disponibles para `AnimationTree`/`ControladorAnimacion` por su clave
lógica.

## Tamaños

| Archivo | Antes | Después |
|---|---:|---:|
| `assets/characters/brute/brute.glb` | 30.264.984 B (~28,9 MiB) | 40.348.164 B (~38,5 MiB) |
| `assets/characters/brute/source/brute.blend` | 34.878.626 B (~33,3 MiB) | 50.265.037 B (~47,9 MiB) |

Generado con:

```text
blender --background assets/characters/pastor_animado/source/pastor_animado.blend \
  --python assets/characters/brute/generar_brute.py
```

## Clips nuevos (31)

De `assets/moves/Brute/` (26):

- `standing_disarm_over_shoulder` ← `Standing Disarm Over Shoulder.fbx`
- `standing_disarm_underarm` ← `Standing Disarm Underarm.fbx`
- `standing_idle_looking_ver_1` ← `Standing Idle Looking Ver. 1.fbx`
- `standing_idle_looking_ver_2` ← `Standing Idle Looking Ver. 2.fbx`
- `standing_jump` ← `Standing Jump.fbx`
- `standing_melee_attack_360_high` ← `Standing Melee Attack 360 High.fbx`
- `standing_melee_attack_360_low` ← `Standing Melee Attack 360 Low.fbx`
- `standing_melee_attack_horizontal` ← `Standing Melee Attack Horizontal.fbx`
- `standing_melee_attack_kick_ver_2` ← `Standing Melee Attack Kick Ver. 2.fbx`
- `standing_melee_combo_attack_ver_1` ← `Standing Melee Combo Attack Ver. 1.fbx`
- `standing_melee_combo_attack_ver_1_1` ← `Standing Melee Combo Attack Ver. 1(1).fbx`
- `standing_melee_combo_attack_ver_2` ← `Standing Melee Combo Attack Ver. 2.fbx`
- `standing_taunt_chest_thump` ← `Standing Taunt Chest Thump.fbx`
- `standing_turn_left_90` ← `Standing Turn Left 90.fbx`
- `standing_turn_right_90` ← `Standing Turn Right 90.fbx`
- `standing_walk_left` ← `Standing Walk Left.fbx`
- `standing_walk_right` ← `Standing Walk Right.fbx`
- `unarmed_equip_over_shoulder` ← `Unarmed Equip Over Shoulder.fbx`
- `unarmed_equip_underarm` ← `Unarmed Equip Underarm.fbx`
- `unarmed_idle_looking_ver_1` ← `Unarmed Idle Looking Ver. 1.fbx`
- `unarmed_idle_looking_ver_2` ← `Unarmed Idle Looking Ver. 2.fbx`
- `unarmed_jump` ← `Unarmed Jump.fbx`
- `unarmed_jump_running` ← `Unarmed Jump Running.fbx`
- `unarmed_turn_left_90` ← `Unarmed Turn Left 90.fbx`
- `unarmed_turn_right_90` ← `Unarmed Turn Right 90.fbx`
- `unarmed_walk_back` ← `Unarmed Walk Back.fbx`

De `assets/source/` (5, Mixamo compatible con el rig `mixamorig:*`):

- `closing` ← `Closing.fbx` (67 huesos)
- `dodging` ← `Dodging.fbx` (65 huesos)
- `hit_to_body` ← `Hit To Body.fbx` (65 huesos)
- `injured_stumble_idle` ← `Injured Stumble Idle.fbx` (65 huesos)
- `standing_2h_magic_attack_01` ← `Standing 2H Magic Attack 01.fbx` (67 huesos)

Los 5 FBX de `assets/source/` comparten el esqueleto Mixamo de Brute, pero
tienen 65–67 huesos (faltan `Hair1..4`, `LeftEye`/`RightEye` y/o `Weapon`).
Se hornearon copiando los huesos comunes; los que faltan quedan en su pose de
reposo, igual que en el resto de FBX Mixamo. `Arissa.fbx` es otro personaje y
no se toca.

Además se añadieron al mapping `estocada` y `walk_unarmed`, que ya estaban en
el GLB pero no tenían clave lógica en `animaciones_3d` (sin cambiar sus clips).

## Decisiones

- Todos los clips nuevos se hornean con `quitar_raiz_xz=True`: el avance
  horizontal lo pone el controlador. En los saltos se conserva la altura Y de
  la cadera y en los giros de 90° se conserva el yaw; solo se quita el
  desplazamiento XZ. Es el mismo criterio que el resto de locomoción, giros,
  roll y reacciones del GLB.
- Nombres en `snake_case` derivados del FBX, con `_1` para el clip de
  `Ver. 1(1)` (`standing_melee_combo_attack_ver_1_1`). No se renombra ni
  duplica ningún clip/clave existente.
- `scenes/artzai.tscn` tenía un mapping antiguo/incompleto con alias de otro
  modelo (`cast_magic`, `dodge`, `block_walk*`). Se iguala al de
  `definiciones/artzai.tres` (74 claves, todas al clip homónimo); el modelo y
  mapping efectivos del héroe siguen viniendo de la definición, así que no
  cambia el runtime. Las mezclas existentes se conservan y el resto de clips
  usa la mezcla por defecto (`* = 0,08 s`); no se inventan transiciones de
  ataque/estado.
- No se añaden ataques, combos ni estados nuevos.

## Tests

Nuevo `tests/movimiento/animaciones_brute.gd`:

- `glb: clips=74 esperados=74`
- Las 74 claves están en `artzai.tres` y `artzai.tscn`, coinciden entre sí y
  apuntan a clips existentes.
- `tracks faltantes: 0` (todas las pistas resuelven a nodos del modelo).
- `nuevas reproducidas: 31/31` por su clave lógica en el árbol.
- Resultado: `animaciones_brute: OK` (exit 0).

Pasaron también:

- `tests/movimiento/transiciones_animacion.gd` (exit 0, todos los valores
  esperados).
- `tests/movimiento/ritmo_vertical.gd`, `tests/movimiento/aceleracion.gd`,
  `tests/movimiento/orientacion.gd`.
- `tests/combate/ataque_pesado.gd`, `tests/combate/ataque_cargado.gd`,
  `tests/combate/muerte_direccional.gd`.
- `tests/escenas/movimiento_camara.gd`.
- `tests/personajes/sparring.gd`, `tests/personajes/warrok.gd`,
  `tests/personajes/definicion_capas.gd`.
- `godot --headless --path . --quit` (exit 0, sin errores).

Fallos/limitaciones ajenos a este cambio (ya presentes en el árbol de trabajo
de la rama `new_combat` antes de tocar código):

- `tests/movimiento/arbol_animacion.gd`: ya fallaba en la línea base antes de
  este trabajo. `InputMap` no tiene la acción `rodar` en esta rama y por eso
  `terminadas=[]` (esperado `roll`); el resto de comprobaciones pasa.
- `tests/movimiento/locomocion.gd` y `tests/movimiento/maquina_estados.gd`:
  errores de acciones `correr`, `parry` y `bloquear` no registradas en la
  rama `new_combat`; no tienen relación con las animaciones.
- `tests/combate/ataque_ligero.gd` (3 fallos: estela, daño durante
  preparación, duración con velocidad 2) y `tests/combate/fase3_ataque.gd`
  (3 fallos de suma de fases/ventana): hay cambios concurrentes ya presentes
  en el árbol de trabajo en `definiciones/ataques/artzai/ataque_ligero.tres`
  y `scripts/componentes/controlador_combate.gd`; ajenos a este trabajo.
- `tests/combate/combate.gd` se probó pero espera
  `RenderingServer.frame_post_draw` y se queda colgado en headless; se
  interrumpió. No es una prueba válida en headless.

No se ha hecho commit ni stage. Se borró el temporal
`assets/characters/brute/source/brute.blend1` y los logs temporales.
