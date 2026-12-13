# Universal Animation Library 1 — Standard

- Autor: **Quaternius**.
- Licencia: **CC0 1.0** (ver `UAL1_License.txt`).
- Fuente: <https://opengameart.org/content/universal-animation-library>
  (zip `universal_animation_librarystandard.zip`, SHA-256
  `18ff1a7215f4852b320203e8aaf02a1578b5c8eef9027fbaedfcedc7b85a3ac2`).
- Archivo añadido: `UAL1_Standard.glb`, extraído de
  `Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb`.
- Rig humanoide compatible con Godot/Unreal/Unity, pensado para retargeting.

## Animaciones (46)

Locomoción incluida en la versión **Standard gratuita**:

- `Walk`, `Walk_Formal`, `Jog_Fwd`, `Sprint`
- `Crouch_Fwd`, `Crouch_Idle`
- `Jump`, `Jump_Start`, `Jump_Land`, `Roll`, `Push`, `Swim_Fwd`, `Swim_Idle`

Acciones: `Idle`, ídles y baile, `Punch_*`, `Sword_Attack`, `Sword_Idle`,
`Spell_Simple_*`, `Pistol_*`, `Sitting_*`, `Interact`, `PickUp_Table`,
`Hit_*`, `Death01`, etc.

**No incluye** `walk_left/right/back`, `run_left/right/back` ni `strafe`.
La locomoción en 8 direcciones (jog/sprint/strafe/back) está en la versión
**Pro/Source** de pago. Para un set direccional completo ya presente en el
proyecto, usar `assets/characters/brute/brute.glb`.

## Mapeo para la IA

`definiciones/ual1.tres` usa este GLB como cuerpo y declara la ficha de IA
`definiciones/ia/ual1.tres`. El mapeo lógico → clip es:

| Lógico | Clip UAL1 |
|---|---|
| `idle` | `Idle` |
| `walk` | `Walk` |
| `run` / `run_fijado` | `Jog_Fwd` |
| `crouch_idle` | `Crouch_Idle` |
| `crouch_walk` | `Crouch_Fwd` |
| `attack` / `attack3` / `attack3_simple` | `Sword_Attack` |
| `attack2` | `Punch_Cross` |
| `block` | `Sword_Idle` |
| `block_react` / `hurt` | `Hit_Chest` |
| `cast` | `Spell_Simple_Shoot` |
| `cast_walk` | `Walk` |
| `roll` | `Roll` |
| `item` | `Interact` |
| `die` / `die_back` / `die_forward` | `Death01` |

`walk_back`, `walk_left`, `walk_right`, `run_back`, `run_left` y `run_right`
quedan sin mapear: UAL1 Standard no trae esos clips. La IA no los inventa;
`animacion.puede(clip)` devuelve `false` y cae a walk/idle.

Para probarlo en una escena, arrastra `scenes/enemigo_ual1.tscn` (o instancia
un `Enemigo` y asígnale `definicion = res://definiciones/ual1.tres`). El test
`tests/ual1_ia.gd` comprueba el mapeo y que el cerebro mueve al enemigo con
`walk`/`run`.

