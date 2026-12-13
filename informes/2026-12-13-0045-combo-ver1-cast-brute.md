# Tercer golpe corto del combo (`attack3_simple`)

Fecha: 2026-12-13
Ámbito: héroe Abade (`assets/characters/brute/generar_brute.py`,
`definiciones/abade.tres`, `definiciones/sparring.tres`,
`scenes/abade.tscn`, `scripts/definiciones/definicion_combo.gd`,
`scripts/definiciones/definicion_personaje.gd`,
`scripts/componentes/controlador_combate.gd`,
`scripts/efectos/estela_viento.gd` y tests).

## Combo

El combo anterior se mantiene:

- `attack`/`attack2`: `Standing Melee Combo Attack Ver. 3`, frames 3–40 y
  40–83, daños 18/22, stamina 10/12.
- Tercero mantenido: `Standing Melee Run Jump Attack`, frames 22–110,
  daño 30 × 1,2 = 36 + onda 20, stamina 25. Solo arranca con el tercer click
  mantenido ≥0,35 s.
- Tercero corto: **`attack3_simple`** desde `Standing Melee Attack Downward.fbx`,
  con `quitar_raiz_xz=True`. Sustituye al intento anterior, descartado.

## Tabla del tercer simple

| Golpe | Daño efectivo | Stamina | Anticipación | Activo | Recuperación | Onda |
|---|---:|---:|---:|---:|---:|---|
| `attack3_simple` | 26 | 12 | 0,30 | 0,12 | 0,30 | — |

- No hereda la escala 1,2 del remate: `ControladorCombate` usa
  `multiplicador_forzado = 1.0` al arrancar `ataque_corto`.
- No lanza onda.
- Si no hay tercer click, el combo termina en dos golpes.

## Implementación

- `DefinicionCombo.ataque_corto` (DefinicionAtaque) y `es_ataque_corto(def)`.
- `DefinicionPersonaje.todos_los_ataques()` incluye `ataque_corto` para que
  `ControladorAnimacion` registre velocidad y rango de estela.
- `ControladorCombate.empezar_ataque_def(def, indice)` arranca una definición
  concreta con el índice lógico 3. `terminar_golpe()` lo usa cuando
  `ataque_actual == 2` y `!personaje._permite_tercer_golpe()`.
- `attack3_simple` se mapea en `abade.tres` y `sparring.tres`.

## Estela

- Clip Downward: 1–69 (2,27 s a 30 fps). La punta real del hacha (vértice más
  alejado de `mixamorig:RightHand` sobre el rig de Brute) mide la bajada
  principal en los frames ~25–29, con el pico en ~27 (~42 m/s). El backswing
  (subida a la cabeza, frames 12–17) queda fuera.
- Tramo elegido: `fases_golpe = [0.34, 0.43]`, impacto `0.39`,
  `estela_inicio = 0.34`, `estela_fin = 0.43`.
- `EstelaViento.ARCOS["attack3_simple"] = [-10, 180]` (arco vertical de
  respaldo, de arriba abajo). La trayectoria real se usa cuando el esqueleto
  está disponible.
- `tests/estelas_brute.gd` comprueba que la cinta se ve en el golpe y no en el
  backswing ni en el reposo.

## GLB

Re-horneado con:

```text
blender --background assets/characters/pastor_animado/source/pastor_animado.blend \
  --python assets/characters/brute/generar_brute.py
```

Acciones: `attack` 38 frames, `attack2` 44, `attack3` 89,
`attack3_simple` 73 (Downward), `cast` 61 (pastor) y `cast_walk` 33
(pastor), entre las demás. Se borró el temporal `brute.blend1`.

## Tests

Pasaron:

- `tests/tercer_golpe.gd`: 3 taps → 3 golpes simples (66 daño, 34 stamina, sin
  onda); tercero mantenido → `attack3` + onda; soltar antes de 0,35 s →
  `attack3_simple`; sin tercer click → 2 golpes.
- `tests/combo.gd`, `tests/combos.gd`, `tests/estelas_brute.gd`,
  `tests/sparring_movset.gd`.
- `tests/ataques_fijos.gd`, `tests/stamina.gd`, `tests/buffer.gd`,
  `tests/fase3_ataque.gd`, `tests/onda_combo.gd`, `tests/sparring_onda.gd`,
  `tests/verifica_ataque.gd`, `tests/sparring_golpe.gd`, `tests/rayo_carga.gd`.
- `godot --headless --path . --quit` carga sin errores.

`tests/parry_ventana_enemigo.gd` no forma parte de este ajuste y en el árbol
actual falla por los cambios concurrentes de parry (`parryable`/`ventana_parry`
y su test), no por el tercer golpe corto ni por el cast.

No se ha hecho commit: los cambios quedan en el árbol de trabajo para revisión.
