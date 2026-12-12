# Héroe: crouch, defensa compuesta, dos sets de carrera y stamina defensiva

Fecha: 2026-12-12
Ámbito: Abade (`scenes/abade.tscn`, `scripts/jugador.gd`, `scripts/personaje.gd`,
`scripts/componentes/*`, `definiciones/abade.tres`, `definiciones/sparring.tres`,
`assets/characters/brute/generar_brute.py`, `hoja_ruta.md`, `tests/`).

## Resumen

Se separó la defensa (L1) del crouch (toggle cuadrado/Ctrl), se compuso la
locomoción de guardia a partir de torso y piernas de clips distintos, se
dividió la carrera en dos sets (Unarmed sin foco / Standing con foco), se
movió el rayo a L2 y la poción a la cruceta, y se añadió el coste de stamina de
bloqueo, parry y voltereta. La defensa pasa a ser persistente: mientras L1 siga
pulsado, desde la guardia arrancan ataque, voltereta, poción, magia y parry, y
al terminar se vuelve a `block` si L1 sigue pulsado.

No se ha hecho commit.

## Controles finales (mando / teclado)

| Acción | Mando | Teclado |
|---|---|---|
| Atacar | X (cruz) | Espacio |
| Agacharse (toggle) | Cuadrado | Ctrl |
| Rodar | Círculo | X |
| Poción | Cruceta arriba | E |
| Rayo | L2 | C |
| Bloquear (mantener) | L1 | Z |
| Parry | R1 | V |
| Correr | R2 | Mayús |
| Fijar objetivo | L3 | Tab |
| Siguiente objetivo | R3 | R |

La cruceta ya no mueve: el movimiento es el stick izquierdo o WASD/flechas.
El triángulo queda libre. No hay una lista de botones en el HUD actual (los
atajos del HUD son ranuras de arma/magia/poción), así que no se reescribió el
trabajo externo del HUD.

## Animaciones / además del GLB

Regenerado `assets/characters/brute/brute.glb` y
`assets/characters/brute/source/brute.blend` con
`blender --background assets/characters/pastor_animado/source/pastor_animado.blend
--python assets/characters/brute/generar_brute.py`.

Acciones nuevas en el GLB:

- Carrera: `run` (`Unarmed Run Forward`), `run_back` (`Unarmed Run Back`),
  `run_fijado` (`Standing Run Forward`) y `run_back_fijado`
  (`Standing Run Back`). Los antiguos `run`/`run_back` de Standing pasan a los
  clips `*_fijado`.
- Crouch: `crouch_idle` (`Crouch Idle`), `crouch_walk`
  (`Crouched Walking`), `crouch_walk_back` (`Crouched Walking` invertido) y
  `crouch_walk_left/right` (`Crouched Sneaking Left/Right`; el derecho con
  giro de 180°).
- Defensa compuesta: `defense_walk`, `defense_walk_back`,
  `defense_walk_left`, `defense_walk_right`, horneadas con
  `hornear_compuesto`: torso/brazos/hacha de `Standing Block Idle` (frame 0) y
  cadera/piernas de `Standing Walk Forward/Back` o
  `Great Sword Strafe Left/Right`.
- Se retiraron del GLB los nombres antiguos `block_walk*`.
- **Muerte:** `die` ← `Two Handed Sword Death.fbx` (`assets/moves/Brute`,
  2,4 s), en lugar del `die` retargeteado del pastor. `Flying Back Death` y
  `Standing React Death Forward` quedan en `assets/moves/Brute/` como variantes
  opcionales para muertes direccionales.

## Lógica implementada

- **Dos sets de carrera.** `ControladorAnimacion._variante_locomocion()` y
  `_variante_lado()` eligen Unarmed/Strafe sin objetivo y Standing + strafes
  frontales con objetivo. Factores de ciclo por zancada (velocidad de juego
  ≈ 5,59 m/s con `walk_speed` 75 y `multiplicador_correr` 1,9; la base de
  velocidades ya aplica `walk_speed / 110`): `run` ×1,068, `run_back` ×1,381,
  `run_fijado` ×1,142, `run_back_fijado` ×1,494. Los laterales sin foco
  conservan el ×0,62 de la base de carrera.
- **Crouch.** `Personaje.agachado` (persistente) y
  `multiplicador_agachado = 0,45`. `Jugador._alternar_agachado()` lo cambia con
  `agacharse`. `ControladorAnimacion.poner()` remapea `idle → crouch_idle` y
  `walk/run → crouch_walk`; `_variante_lado()` elige
  `crouch_walk_back/left/right`. Agachado no corre y no reduce daño.
- **Defensa compuesta.** `ControladorDefensa.clip_bloqueo()` devuelve `block`
  sin entrada y `defense_walk*` según la dirección. La velocidad de guardia es
  el 45 % y el ritmo se ajusta con las mismas piernas que `walk*`.
- **Salida de guardia.** De pie y parado se usa `levantarse`; andando se sale
  sin esperar; si `agachado` sigue activo se vuelve a `crouch_idle`/
  `crouch_walk`, nunca a `levantarse`.
- **Defensa persistente.** `MaquinaEstados.TRANSICIONES["block"]` incluye
  `attack`, `roll`, `pocima` y `magia` además de `parry`/`levantarse`.
  `Jugador._leer_acciones_en_guardia()` consume el buffer antes del frame común
  y `_actualizar_control()` usa `is_action_pressed("bloquear")` para volver a
  `block` al quedar libre. Correr sigue cancelando la defensa y no se reentra
  en `block` mientras se corre con dirección, aunque L1 siga pulsado.
- **Stamina defensiva (fases 5 y 6).** `coste_bloqueo = 10`,
  `coste_parry = 8`, `coste_voltereta = 25`, en `Personaje` y
  `DefinicionMovimiento`. Bloquear un impacto paga stamina; sin ella la guardia
  se rompe (daño entero + reacción `hurt`). Parry y voltereta no arrancan sin
  stamina y pagan al arrancar. La fuente de verdad del héroe es el `Estado`
  global (`tiene_stamina()`/`pagar_stamina()`).

## Tests

Todos los tests de lógica pasan en headless. Los tests que capturan imagen
(`combate.gd`, `captura_ataque.gd`, `invocacion.gd`, `rayo_dano.gd`,
`rayo_iman.gd`) **se quedan esperando `RenderingServer.frame_post_draw` en
headless**, así que se ejecutaron con ventana. Todos salen con código 0; los
cinco siguen intentando escribir en `/tmp/opencode/...` y en Windows el
`save_png` falla con `Can't save PNG at path`, que es un defecto preexistente
de esos scripts de captura y no afecta a las comprobaciones de lógica.

| Grupo | Resultado |
|---|---|
| Crouch, entradas y guardia (`agacharse`, `guarda_movimiento`, `bloqueo_direccional`) | OK |
| Carrera (`carrera_dos_sets`, `locomocion_direccional`, `giro_carrera`, `ritmo_vertical`, `locomocion`) | OK |
| Defensa persistente y parry (`defensa_persistente`, `parry`, `parry_bloqueo`, `reacciones`, `buffer`) | OK |
| Stamina (`stamina`, `stamina_defensa`) | OK |
| Combate, combos y animación (`combate` con ventana, `combo`, `combos`, `dano_combo`, `captura_ataque` con ventana, `fase3_ataque`, `ataques_fijos`, `arbol_animacion`, `transiciones_animacion`, `estelas_brute`) | OK |
| Movimiento/cámara/colisiones (`aceleracion`, `colisiones`, `distancias_perspectiva`, `movimiento_ataque`, `movimiento_camara`, `orientacion`, `oclusion`, `camara`) | OK |
| Magia y consumibles (`rayo_carga`, `rayo_dano` con ventana, `rayo_iman` con ventana, `invocacion` con ventana, `pocima`, `fijado`) | OK |
| Sparring y enemigo (`sparring*`, `interrupciones`, `interrumpir_ataque`, `onda_combo`) | OK |
| HUD (`hud_atajos`, `hud_barras`, `hud_enemigo`, `hud_estado`) | OK |
| IA (`ia_*`) | OK |

`godot --headless --path . --quit` termina con código 0 y sin errores de
parseo/carga.

## Ajustes visuales pendientes

- **Zancadas de `run*`:** los factores se calcularon con la zancada declarada
  (Unarmed 2,507 m/0,80 s; 1,865 m/0,77 s; Standing 2,139 m/0,73 s;
  1,792 m/0,80 s) y la velocidad de juego, pero **no se midió el pie en
  movimiento con captura frame a frame**. Toca afinarlos a ojo en `plaza`,
  sobre todo `run_back` y `run_back_fijado`, que son los más sensibles al
  retroceso.
- **`defense_walk*` compuesto:** el render de revisión muestra la guardia con
  el hacha en alto y las piernas del paso, sin que el arma baje. El torso de
  `Standing Block Idle` (frame 0) y la cadera/piernas del paso vienen de clips
  distintos: puede haber un pequeño balanceo/desfase de cadera respecto a un
  `Block Walk` nativo. Se ve aceptable en las capturas, pero conviene revisarlo
  en movimiento y, si molesta, sustituirlo por clips de guardia reales.
- **Entrada y salida de crouch:** `idle → crouch_idle` y `crouch_idle → idle`
  se resuelven con mezcla; no hay `Standing To Crouch` ni `Crouch Turn`, así
  que el cambio de altura y los giros agachados pueden notarse algo secos.
- **Carrera lateral con foco:** se usan `walk_left/right` acelerados por ritmo.
  Funciona, pero un `Run Strafe` frontal real daría una zancada de carrera más
  convincente. Los `Left Strafe.fbx`/`Right Strafe.fbx` añadidos son la misma
  toma que `run_left/right` (21 frames, misma orientación); no cubren este
  hueco y se movieron a `assets/moves/Brute/` como referencia sin usarse.

## Animaciones de Brute que faltan y serían necesarias

1. **`Block Walk Forward/Back` (o `Great Sword Block Walk`)** y
   **`Block Walk Left/Right` / `Block Strafe`**: locomoción de guardia nativa.
   Evitaría el compuesto torso+piernas y el posible desfase de cadera; es la
   prioridad visual de la defensa.
2. **`Great Sword Run Strafe Left/Right`** (o equivalente autorado mirando al
   frente): carrera lateral real con foco. Hoy se acelera un walk strafe.
3. **`Standing To Crouch`**: entrada suave al crouch. Hoy se cruza de `idle` a
   `crouch_idle` con mezcla.
4. **`Crouch Turn Left/Right 90`** (y `Crouch To Crouch Turn 180`): giros
   agachados con paso, en vez de girar la raíz con el clip de marcha.
5. **`Guard Break` / `Block Stagger`**: reacción específica al quedarse sin
   stamina bloqueando. Hoy se reutiliza `hurt` y el héroe queda expuesto.
6. **`Parry Deflect` / `Parry Success`**: animación dedicada al parry acertado
   (desvío del hacha y contraataque). Hoy se mantiene la pose de `block` con
   destello y aturdimiento del enemigo.
7. **`Crouched Hit React` frontal/izquierda/derecha**: reacción al daño
   agachado; hoy se usa `hurt_left/right/hurt` de pie.
8. **`Run Turn Left/Right 90`**: giros cerrados de carrera. Existen
   `Change Direction` y `Running Turn 180`, pero no un giro de 90 específico
   para retomar la carrera sin patinar.
9. **`Death Crouched` del Brute** (opcional) y variantes direccionales de muerte
   (`Flying Back Death`, `Standing React Death Forward`): la muerte base ya es
   `Two Handed Sword Death`, propia del Brute; las variantes quedaron en
   `assets/moves/Brute/` sin cablear.

## Notas

- No se ha hecho commit.
- Temporales eliminados: `blender_out.log`, `*.blend1` generados por la
  regeneración y scripts `tests/_tmp_*` creados para listar animaciones o
  renderizar. Se conservan los `_tmp_medir_estela.gd`/`_tmp_visual.gd`
  preexistentes.
- El HUD no lista botones; las ranuras de atajos no se reescribieron. Los
  cambios externos de HUD/`AGENTS.md`/`.opencode` no se tocaron.
