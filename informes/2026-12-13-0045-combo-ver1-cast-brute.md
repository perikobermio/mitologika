# Invocación antigua y tercer golpe gateado

Fecha: 2026-12-13 (mañana)
Ámbito: héroe Abade (`assets/characters/brute/generar_brute.py`,
`definiciones/abade.tres`, `definiciones/sparring.tres`,
`scenes/abade.tscn`, `scripts/personaje.gd`, `scripts/jugador.gd`,
`scripts/componentes/controlador_combate.gd` y tests).

## 1. Invocación vuelve al pastor

- `cast` vuelve a `hornear_puppet("pastor_cast_magic", "cast", aplanar_pies=True)`
  en `generar_brute.py`. Se elimina el `hornear_mixamo` de
  `Standing 2H Magic Attack 01`.
- `cast_walk` sigue siendo `pastor_walk_cast`.
- `pose_lanzar` y `retardo_rayo` vuelven a **0,9** en `definiciones/abade.tres`
  y `scenes/abade.tscn`. `sparring.tres` ya tenía 0,9.
- GLB re-horneado: `cast` es el clip del pastor (61 frames, 2,0 s a 30 fps) y
  `cast_walk` sigue con 33 frames.

## 2. Tercer golpe solo con pulsación prolongada

El combo no cambia: `attack`/`attack2` de `Combo Attack Ver. 3` (frames 3–40 y
40–83), `attack3` de `Run Jump Attack` (22–110), daños 18/22/30, stamina
10/12/25, tiempos, `escala_dano [1.0, 1.0, 1.2]` y `onda = true` en el tercero.

Regla nueva:

- El primer y el segundo golpe salen con pulsaciones normales.
- El tercero solo arranca si el tercer click se mantiene **≥0,35 s**.
- Si el tercer click es corto, el combo termina tras el segundo: no hay tercer
  golpe, no se paga su stamina y no se lanza la onda.
- Queda pendiente elegir un ataque simple para el tercer click corto; no se
  implementa todavía.

Implementación:

- `Personaje._permite_tercer_golpe()` devuelve `true` por defecto (IA y
  sparring no cambian).
- `Jugador` lo sobrescribe: exige `Input.is_action_pressed("atacar")` y
  `_t_ataque_pulsado ≥ 0,35`. El temporizador se reinicia en cada
  `Input.is_action_just_pressed("atacar")` y avanza mientras se mantiene.
- `ControladorCombate.terminar_golpe()`, al acabar el segundo golpe con
  `cola_ataque`, consulta el hook. Si es falso, limpia la cola, deja
  `estados.accion = ""` y `ataque_actual = 0`, sin llamar a `empezar_ataque(3)`.

## 3. GLB

Acciones resultantes del re-horneado: `attack` 38 frames, `attack2` 44,
`attack3` 89, `cast` 61 (pastor) y `cast_walk` 33 (pastor), entre las demás.
Se borró el temporal `brute.blend1`.

## 4. Tests

- `tests/combo.gd`: el caso de combo completo pasa a 1→2 con tercer click
  corto; el combo termina en el segundo, sin stamina del tercero.
- `tests/combos.gd`: comprueba que el tercer golpe conserva la onda y la
  escala 1,2, que el héroe no permite el tercero sin pulsación y que la
  IA/sparring lo permite por defecto.
- `tests/tercer_golpe.gd` (nuevo): tres taps → dos golpes; tercer mantenido →
  tres golpes y onda; soltar antes de 0,35 s → dos golpes; el tercero corto no
  cobra stamina ni crea onda. También verifica `cast`/`cast_walk` del pastor y
  `pose_lanzar`/`retardo_rayo` en 0,9.
- Pasaron además `ataques_fijos`, `stamina`, `buffer`, `estelas_brute`,
  `verifica_ataque`, `fase3_ataque`, `onda_combo`, `sparring_movset`,
  `sparring_onda`, `parry_ventana_enemigo`, `sparring_golpe` y `rayo_carga`.
- `godot --headless --path . --quit` carga sin errores.

No se ha hecho commit: los cambios quedan en el árbol de trabajo para revisión.
