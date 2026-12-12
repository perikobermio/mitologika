# Auditoría — commit `dena ondo` (crouch, defensa, carrera, stamina, HUD)

- Fecha: 2026-12-12 21:39
- Commit auditado: `c3e6efc` — «dena ondo»
- Alcance: árbol de trabajo y último commit. El encargo avisaba de cambios sin
  commitear en `scripts/`, `definiciones/`, `assets/` y `tests/`, pero
  `git status --short` salió **limpio**: todo el trabajo está dentro de
  `c3e6efc` (42 archivos, +2020/−343). Se audita ese commit y se hace barrido
  global de huérfanos.

## Resumen

El proyecto carga sin errores y la suite lógica pasa entera: 58 de 63 tests
headless salen con código 0 y los 5 tests de captura que necesitan renderizador
también salen 0 al ejecutarlos con ventana. No se ha encontrado ninguna
regresión funcional en los contratos nuevos (crouch, defensa compuesta, dos sets
de carrera, stamina defensiva, reacciones laterales e idle ambiental). La
limpieza ha retirado cuatro scripts temporales `tests/_tmp_*` con sus `.uid` y
un backup `*.blend1`; todo lo demás se conserva. Los hallazgos restantes son
deuda de documentación, de los scripts de captura y de configuración muerta en
`scenes/abade.tscn`.

## Hallazgos

| # | Severidad | Archivo:línea | Hallazgo | Evidencia |
|---|---|---|---|---|
| 1 | OK | — | El proyecto carga sin errores de parseo antes y después de la limpieza. | `godot --headless --path . --quit` → `EXIT=0` en ambos momentos. |
| 2 | OK | `tests/` | Suite lógica completa en verde. | 58 tests `EXITCODE=0`; los 5 de captura se ejecutaron con ventana y también dieron 0 (ver tabla). |
| 3 | OK | `definiciones/abade.tres`, `definiciones/sparring.tres` | Los clips nuevos (`crouch_*`, `defense_walk*`, `run_fijado`, `run_back_fijado`, `hurt_left/right`, `idle_look_*`, `block_react`) están mapeados en ambas fichas y existen en `brute.glb`. | `tests/agacharse.gd`, `carrera_dos_sets.gd`, `reacciones.gd`, `guarda_movimiento.gd` verifican mapa + clip y pasan. |
| 4 | OK | `scripts/componentes/maquina_estados.gd:41-55` | La tabla `TRANSICIONES` admite `block → attack/roll/pocima/magia` y la defensa persistente, coherente con `hoja_ruta.md`. | `tests/maquina_estados.gd`, `defensa_persistente.gd`, `parry_bloqueo.gd`, `buffer.gd` en verde. |
| 5 | OK | `project.godot:12-15`, `scripts/capas.gd` | Nombres de capas de física 2D coherentes (Mundo/Heroe/Enemigos/Zonas). | Comparación directa `layer_names` vs constantes `Capas`. |
| 6 | OK | `scripts/personaje.gd:745-751`, `controlador_defensa.gd` | La reacción lateral (`hurt_left`/`hurt_right`) usa la dirección del atacante y comparte estado `hurt`; la guardia rota deja al héroe expuesto. | `tests/reacciones.gd` y `tests/stamina_defensa.gd` (`la reacción de daño deja al héroe expuesto`) en verde. |
| 7 | DEUDA | `tests/_tmp_medir_estela.gd`, `tests/_tmp_medir_estela.gd.uid`, `tests/_tmp_visual.gd`, `tests/_tmp_visual.gd.uid` | Scripts de depuración temporales versionados en git; auditorías anteriores los conservaron. Sin referencias en código, escenas, recursos ni tests. | `git grep` solo los encuentra en `informes/`; borrados en esta auditoría. |
| 8 | DEUDA | `assets/characters/pastor_animado/source/pastor_animado.blend1` | Backup automático de Blender versionado (`*.blend1` está en la lista de basura temporal). No lo referencia nada. | `git grep "pastor_animado.blend1"` sin resultados; borrado. El `.blend` fuente se conserva. |
| 9 | DEUDA | `tests/combate.gd:30,37,45,51`, `tests/captura_ataque.gd:34`, `tests/invocacion.gd:29`, `tests/rayo_dano.gd:41`, `tests/rayo_iman.gd:36` | Los 5 tests de captura esperan `RenderingServer.frame_post_draw` y se cuelgan en headless; además escriben en `/tmp/opencode/...`, que en Windows no existe (`Can't save PNG at path`). Es preexistente, no de este commit. | Ejecución headless colgada (procesos terminados por timeout); con ventana salen 0 y muestran el error de `save_png`. |
| 10 | DEUDA | `hoja_ruta.md:1119-1122` | La hoja de ruta solo documenta `tests/combate.gd` como test que necesita renderizador; hay otros cuatro (`captura_ataque`, `invocacion`, `rayo_dano`, `rayo_iman`) que también se cuelgan en headless. | Salida de la suite: los 5 quedan esperando `frame_post_draw`. |
| 11 | DEUDA | `scenes/abade.tscn:45-69` | La escena conserva el `modelo_3d` del pastor y un `animaciones_3d` viejo con `block_walk*` (clips retirados del GLB) y `cast_magic`/`dodge`. Es inerte porque `personaje.gd:434-439` sobrescribe modelo y animaciones con `abade.tres`, pero confunde y puede morder si se cambia la ficha. | `git grep block_walk` → `scenes/abade.tscn:51-53`; `personaje.gd:437-439` asigna `modelo_3d` y `animaciones_3d` desde la definición. |
| 12 | DEUDA | `scripts/hud/atajos.gd:36` | `color_oro` queda exportado pero sin uso tras retirar el selector de ranura activa. | `git grep color_oro\b` solo lo encuentra en la declaración dentro de `atajos.gd`. |
| 13 | DEUDA | `hoja_ruta.md:164-179` | El checklist de desarrollo sigue con los 16 puntos sin marcar pese a que movimiento, animaciones, colisiones, Y-sort, cámara, máquina de estados y NPC están implementados. | Checklist literal en la hoja de ruta frente a las secciones «implementada» del mismo documento. |
| 14 | DEUDA | `hoja_ruta.md:341-342` | La tabla del roadmap de combate marca «7. Target Lock 7.1–7.6 pendiente» y «8. en curso (8.1)», pero el fijado está operativo (`tests/fijado.gd`) y la fase 8.1 se documenta como ✅. Desfase de documentación, no de código. | `hoja_ruta.md:881-898` (IA 8.1 ✅) y `tests/fijado.gd` en verde. |
| 15 | DEUDA | `hoja_ruta.md:560` | Sigue pendiente afinar a ojo las zancadas de `run*` y `defense_walk*` en `plaza`; los factores se calcularon con la zancada declarada, no medida en movimiento. | Lo reconoce la propia hoja de ruta y el informe previo `2026-12-12-1430`. |
| 16 | DEUDA | `tests/captura_ataque.gd:34` | La captura imprime `estela false` en todas las posiciones porque consulta `_estela` (malla antigua del pastor), mientras Brute usa `_estela_vert`. El diagnóstico de estela ya no mide el efecto real. | Salida: `captura pos 0.55..1.05 estela false`; `hoja_ruta.md:558` describe `_estela_verts`/`_estela_vert` para Brute. |

## Tests

Ejecutados con `godot --headless --path . --script tests/<archivo>.gd`
(63 archivos, excluyendo `tests/_tmp_*`). Los 5 de captura se repitieron sin
`--headless` (con ventana) por requerir renderizador.

| Test | Resultado | Notas |
|---|---|---|
| `aceleracion`, `agacharse`, `arbol_animacion`, `ataque_tras_rodar`, `ataques_fijos`, `bloqueo`, `bloqueo_direccional`, `buffer`, `camara` | OK | headless, código 0 |
| `carrera_dos_sets`, `colisiones`, `combo`, `combos`, `dano_combo`, `defensa_persistente`, `distancias_perspectiva` | OK | headless, código 0 |
| `estelas_brute`, `fase3_ataque`, `fijado`, `giro_carrera`, `guarda_movimiento`, `hud_atajos`, `hud_barras`, `hud_enemigo`, `hud_estado` | OK | headless, código 0 |
| `ia_alerta_aliados`, `ia_combate_reloj`, `ia_compatibilidad`, `ia_memoria`, `ia_oido`, `ia_percepcion`, `ia_vision_cono` | OK | headless, código 0 |
| `interrumpir_ataque`, `interrupciones`, `locomocion`, `locomocion_direccional`, `maquina_estados`, `movimiento_ataque`, `movimiento_camara` | OK | headless, código 0 |
| `oclusion`, `onda_combo`, `orientacion`, `parry`, `parry_bloqueo`, `pocima`, `rayo_carga` | OK | headless, código 0 |
| `reacciones`, `ritmo_vertical`, `rodar_direccion`, `sparring`, `sparring_estatico`, `sparring_golpe`, `sparring_movset`, `sparring_onda` | OK | headless, código 0 |
| `stamina`, `stamina_defensa`, `transiciones_animacion`, `verifica_ataque` | OK | headless, código 0 |
| `captura_ataque` | OK (ventana) | headless se cuelga; con ventana `EXIT=0`. `save_png` falla por `/tmp/opencode` y el diagnóstico de estela es stale (hallazgo 16). |
| `combate` | OK (ventana) | headless se cuelga; con ventana `EXIT=0`. Daño 100→82→64→46→28 y muerte del héroe correctos. |
| `invocacion` | OK (ventana) | headless se cuelga; con ventana `EXIT=0`. `save_png` falla por `/tmp/opencode`. |
| `rayo_dano` | OK (ventana) | headless se cuelga; con ventana `EXIT=0`; daño/magia coherentes. |
| `rayo_iman` | OK (ventana) | headless se cuelga; con ventana `EXIT=0`; desvío/objetivo coherentes. |

No se detectaron líneas `FALLO`/`ERROR` de lógica en la salida; los únicos
`ERROR` son los `save_png` de los scripts de captura en Windows.

## Limpieza de huérfanos

Punto de partida verificado con `godot --headless --path . --quit` → `EXIT=0`.
Tras la limpieza se repitió y siguió en 0. Todos los borrados son recuperables
con `git restore` (no se ha tocado el índice).

| Archivo | Motivo | Acción |
|---|---|---|
| `tests/_tmp_medir_estela.gd` | Nombre temporal `_tmp_`; sin referencias fuera de informes | Borrado |
| `tests/_tmp_medir_estela.gd.uid` | `.uid` de un `.gd` temporal borrado | Borrado |
| `tests/_tmp_visual.gd` | Nombre temporal `_tmp_`; sin referencias fuera de informes | Borrado |
| `tests/_tmp_visual.gd.uid` | `.uid` de un `.gd` temporal borrado | Borrado |
| `assets/characters/pastor_animado/source/pastor_animado.blend1` | Backup `*.blend1`; no referenciado | Borrado |

Barrido global: no se encontraron `.uid` sin dueño, ni `.gd`/`.tres`/`.tscn`
sin referencias más allá de los temporales anteriores. `tools/`, `assets/`,
`project.godot`, documentación y `.opencode/` intactos.

## Estado del roadmap

- **Combate 1–6:** siguen vigentes y ampliados: crouch, defensa compuesta,
  dos sets de carrera y coste de stamina de bloqueo/parry/voltereta están
  implementados, documentados y cubiertos por tests.
- **Combate 7 (Target Lock):** el fijado funciona (`TargetController`,
  `tests/fijado.gd`), pero la tabla del roadmap lo deja como «pendiente». Hay
  que decidir si se marca como completado o si faltan subpuntos.
- **Combate 8:** la fase 8.1 (percepción y memoria) está cerrada y probada; la
  8.2 (navegación y spacing) es la siguiente. La tabla de fases está desfasada
  respecto a la sección detallada.
- **HUD:** fases 1 y 2 completas; 3, 4 y 5 parciales tal y como indica la hoja.
  La tira de atajos ya no tiene selector de ranura activa, coherente con el
  texto y con `tests/hud_atajos.gd`.
- **Checklist de desarrollo:** sin marcar y desactualizado (deuda 13).

## Recomendaciones

1. Llevar las capturas a un directorio portable (`user://` o `res://.godot/`)
   y documentar en `hoja_ruta.md` que `captura_ataque`, `invocacion`,
   `rayo_dano` y `rayo_iman` también necesitan ventana; así la suite headless
   no se cuelga.
2. Actualizar `tests/captura_ataque.gd` para diagnosticar `_estela_vert` en
   Brute en lugar de `_estela`, que ya no representa el efecto.
3. Limpiar `scenes/abade.tscn` (modelo pastor y `block_walk*`) o generarlo desde
   `abade.tres` para que no quede configuración muerta que se sobrescribe.
4. Poner al día `hoja_ruta.md`: marcar el checklist, resolver la contradicción
   de la fase 7 y reflejar el estado real de la fase 8.
5. Retirar `color_oro` de `scripts/hud/atajos.gd` si no se va a reutilizar.
6. Añadir `tests/_tmp_*` y `*.blend1` al `.gitignore` para que no vuelvan a
   versionarse temporales.
