# Auditoría — árbol de trabajo y últimas líneas en curso

- Fecha: 2026-12-13 16:30
- Commit auditado: `33182c9` (`ondo`) + árbol de trabajo. El árbol cambió durante la auditoría: al empezar había 3 archivos modificados; a las 15:52 apareció trabajo concurrente de IA 8.2 (navegación/táctica), a las 15:55 `tests/ia_navegacion.gd` y a las 16:26 los nuevos agentes `efectos`/`optimizacion` y más cambios en `hoja_ruta.md`, `roadmap_ia_enemiga.md`, `warrok.tscn`, `definiciones/` y `scripts/ia/`. Al cierre hay 21+ archivos modificados. Los hallazgos reflejan el snapshot de 16:10–16:30; hay que revalidarlos con el árbol quieto.
- Alcance: ataque cargado / tercer golpe, paneles (`scripts/paneles/`, `estado.gd`), idle ambiental, bloqueo direccional, parry por ataque (`parryable`/`ventana_parry`), aviso de parry y cambio de objetivo con el stick derecho. Se revisan también los commits recientes (`d4150a0`, `41c0c4a`, `98e4358`, `08fbce6`) y el estado final del árbol.

> Nota de estado: `hoja_ruta.md` se está actualizando en paralelo. A las 16:30 la fila de Target Lock (fase 7) ya figura como implementada (`7.1-7.6 | ? fijado, cambio, stick derecho y cámara`) y la línea 990 habla de «visible o alertado». El hallazgo 2 se mantiene para el snapshot, pero puede quedar resuelto por esa edición; conviene revalidarlo. El hallazgo 1 (encadenado secuencial) seguía vigente a las 16:30.

## Resumen

Las líneas auditadas están implementadas y los tests propios pasan cuando se ejecutan aislados: `fijado_stick`, `bloqueo_direccional*`, `parry`, `parry_bloqueo`, `parry_ventana_enemigo`, `tercer_golpe`, `stamina`, `stamina_defensa`, `paneles_pausa`, `reacciones` (idle ambiental) y `warrok`. El proyecto cargó con `godot --headless --path . --quit` (exit 0) a las 15:36 y 16:26; al cierre el shim `godot` devolvía `-1` sin arrancar por los procesos concurrentes, así que la carga final no es verificable. No hay `.uid` huérfanos ni referencias `res://` rotas.

Hay dos defectos que no son de documentación: `ataques_fijos` falla de forma intermitente (el reloj del cuerpo no se reinicia al repetir la misma animación de ataque) y `_crear_estocada()` ensucia el arranque de Warrok con 7 avisos de pistas no resueltas. Además, la sesión de IA 8.2 que trabaja en paralelo dejó el árbol inestable: a las 16:10 `maquina_estados` y `movimiento_ataque` fallaron con componentes `Nil`; `maquina_estados` ya vuelve a pasar, pero `movimiento_ataque` no se pudo confirmar. No es atribuible a los commits auditados, pero hay que repetir la suite cuando el árbol esté quieto.

Lo que no está al día es la documentación: `hoja_ruta.md` sigue describiendo el encadenado secuencial de duración fija (el tercer golpe ya entra al cerrar la ventana activa del segundo) y el stick derecho como un flick con más de un enemigo visible (ahora vale con el fijado fuera de pantalla y repite mientras se mantiene). También queda un `RIESGO` real en `_crear_estocada()`: añade una animación con rutas del pastor a cualquier modelo sin `estocada`, y Warrok genera 7 avisos de pistas no resueltas en cada arranque.

El árbol se movió mientras se ejecutaba la suite (sesión de IA 8.2 en paralelo): entre las 15:52 y las 15:53 el proyecto llegó a fallar la carga por errores de parseo transitorios y varios tests se quedaron sin salida o agotaron el tiempo por procesos Godot huérfanos del propio arnés de la suite. Esos resultados no se atribuyen a los commits auditados; se repitieron los tests afectados y se indica cuáles quedan sin verificar de forma estable.

## Hallazgos

| # | Severidad | Archivo:línea | Hallazgo | Evidencia |
|---|---|---|---|---|
| 1 | REGRESIÓN (documentación) | `hoja_ruta.md:757-765` | La hoja dice que «el siguiente golpe no empieza hasta que el actual termina del todo» y que la fase 4.3 se cerró sin cancelación. El código arranca el tercer golpe (mantenido o corto) en cuanto termina la ventana activa del segundo, durante su recuperación. El cambio es deliberado (commits `41c0c4a` y `d4150a0`) y el test `ataques_fijos` ya lo documenta; lo que hay que corregir es la hoja de ruta, no el código. | `scripts/componentes/controlador_combate.gd:255-273`; `tests/ataques_fijos.gd:48-49`; `git show 41c0c4a` / `d4150a0` |
| 2 | REGRESIÓN (documentación) | `hoja_ruta.md:990` (snapshot: 949) | El texto vigente dice que el stick derecho solo cambia con «más de un enemigo» y que «con un solo enemigo el stick no cambia nada». El código usa `objetivo.hay_otro()`: también cambia si el fijado se ha salido de pantalla y queda otro visible, y repite el cambio cada `espera_stick_objetivo` mientras el stick siga desviado. | `scripts/jugador.gd:213-245`; `scripts/componentes/controlador_objetivo.gd:56-66`; `tests/fijado_stick.gd:70-94` |
| 3 | RIESGO | `scripts/cuerpo_3d.gd:758-768` | `_crear_estocada()` añade a cualquier modelo que no traiga `estocada` una animación con pistas del esqueleto del pastor (`world/root/hips/...`, `staff`). En Warrok no existen esos nodos: el `AnimationTree` emite 7 avisos `AnimationMixer: 'estocada', couldn't resolve track` en cada carga y deja una entrada muerta. En el Brute no ocurre (trae su propia `estocada`); en el pastor genérico es correcta. | Salida de `godot --headless --path . --quit` y `.err.log` de todos los tests; `scripts/cuerpo_3d.gd:308,758-803`; `assets/characters/warrok/warrok.glb` no tiene nodo `staff` |
| 4 | REGRESIÓN | `scripts/cuerpo_3d.gd:1114-1115` | `poner()` sale antes si se pide la misma animación (`nombre == _anim`), así que no se llama a `_empezar_reloj_ataque()` y el reloj del ataque no se reinicia. Reiniciar el mismo golpe tras `combate.reiniciar()` (sin pasar por idle) hereda el reloj anterior. `tests/ataques_fijos` pasó en la primera pasada con 0,64 s (esperado 0,72) y **falló en la segunda** con 0,60 s y 0,50 s de duración: dos `FALLO`. Es el mismo síntoma (reloj heredado) agravado por la carga concurrente. | `tests/ataques_fijos.log` de la primera pasada («0.64 s, esperado 0.72») y de la segunda («FALLO: … 0.60 s, esperado 0.72»; «FALLO: … 0.60 vs 0.50»); `scripts/cuerpo_3d.gd:615-645,1108-1126` |
| 5 | DEUDA | `hoja_ruta.md:724` | Ventanas de ataque obsoletas: la hoja dice `0.30/0.10/0.20`, `0.28/0.12/0.25`, `0.40/0.12/0.35` y un ataque cargado `0.65/0.15/0.50`. Los datos reales son `0.35/0.10/0.15`, `0.30/0.12/0.30`, `0.45/0.12/0.75` y `attack3_simple 0.30/0.12/0.30`; no hay ataque cargado de 0,65 s. La tabla de 4.1 (`hoja_ruta.md:741-744`) sí está al día. | `definiciones/abade.tres:24-26,43-45,62-65,77-79` |
| 6 | DEUDA | `hoja_ruta.md:996` (snapshot: 955) | Dice `walk_speed = 85` para el héroe; la escena y la propia hoja (línea 604 actual) usan 75. | `scenes/abade.tscn:78`; `hoja_ruta.md:604` |
| 7 | DEUDA | `scripts/componentes/controlador_objetivo.gd:56` | `hay_varios()` quedó sin uso al sustituirlo por `hay_otro()` en el cambio de stick. Se conserva como API pública, pero conviene retirarlo o documentar que es legado. | `grep hay_varios`: solo la definición |
| 8 | DEUDA | `tests/fijado_stick.gd:2-4` | La cabecera sigue describiendo la regla antigua («Con más de un enemigo visible…»), mientras el cuerpo prueba el caso del fijado fuera de pantalla y `hay_otro()`. | `tests/fijado_stick.gd:70-94` |
| 9 | DEUDA | `scenes/plaza.tscn:1` | La plaza se regeneró con el pipeline y perdió `uid` y los `unique_id` de Godot 4.7 (la versión anterior tenía `uid://mfsm01olmvqf`). El próximo guardado desde el editor reescribirá otra vez miles de líneas. No rompe la carga. | `scenes/plaza.tscn:1`; `git show d4150a0^:scenes/plaza.tscn` |
| 10 | DEUDA (higiene) | `assets/characters/warrok/source/warrok.blend1` | Copia de seguridad de Blender de 14,4 MB versionada en `08fbce6`, junto al `.blend` real. Es basura de guardado; no la referencia nada. **No se ha borrado** por prudencia (arte de `assets/` y árbol en movimiento). | `git ls-files`; tamaño 14.382.104 bytes |
| 11 | RIESGO (árbol concurrente) | `scripts/ia/*`, `scripts/enemigo.gd`, `tests/ia_*` | Mientras se auditaba, otra sesión añadió IA 8.2 (navegación/táctica): scripts nuevos sin seguimiento en git (`capa_navegacion`, `navegacion_enemigo`, `movimiento_tactico_ia`, `ajustes_enemigo`, `definicion_combate_ia`, `definicion_movimiento_ia`), `scripts/personaje.gd`/`enemigo.gd` modificados y tests nuevos (`ia_navegacion`, `ia_leash`, `ia_patrulla`, `ia_spacing`). Entre las 15:52 y 15:53 el árbol no cargó (`Could not find type "DefinicionMovimientoIA"`; `Failed to load enemigo.gd`). A las 16:10 `maquina_estados` y `movimiento_ataque` fallaron con componentes `Nil`; a las 16:27 `maquina_estados` vuelve a pasar, pero `movimiento_ataque` se quedó sin arrancar. No es atribuible a los commits auditados, pero el árbol no está quieto. | `git status`; timestamps de `scripts/ia/*`; salida de carga 15:52/15:53; ejecuciones directas a las 16:10 y 16:27 |
| 12 | OK | `project.godot:27-32`, `scripts/capas.gd:13-16` | Capas de física sin cambios y coherentes con los nombres del proyecto. | Carga y `tests/colisiones.gd` |
| 13 | OK | `scripts/estado.gd:248-256`, `scripts/paneles/*` | Paneles montados en `Estado/Paneles` (layer 20), `PROCESS_MODE_ALWAYS`, pausa con dueño único y modal de salida. | `tests/paneles_pausa.gd` (ver Tests) |
| 14 | OK | `scripts/definiciones/definicion_ataque.gd:31-40`, `controlador_defensa.gd:238-255` | Parry por ataque, ventana por golpe y golpe de poder no parryable implementados y usados por la `Hitbox` y la onda. | `tests/parry_ventana_enemigo.gd`, `tests/parry*.gd` |
| 15 | OK | `scripts/componentes/controlador_animacion.gd:92-115`, `jugador.gd:385-412` | Idle ambiental a los 5 s, en bucle, con corte por entrada/acción/daño/objetivo/agachado y respaldo si el modelo no trae `idle_unarmed`. | `tests/reacciones.gd` |

## Tests

Suite completa con el comando del proyecto, con tres matices:

1. Los tests de captura (`combate`, `captura_ataque`, `invocacion`, `rayo_dano`, `rayo_iman`) se colgaron en headless por `frame_post_draw`, como ya estaba documentado; no se cuentan como regresión.
2. La primera pasada se contaminó: el arnés (`Start-Process` + `$p.Kill()`) mataba solo el wrapper de consola y dejaba vivos los procesos Godot hijos; a partir de `estelas_brute`/`distancias_perspectiva` varios tests agotaron los 45 s por competencia de CPU y no por su lógica. Se limpiaron los procesos huérfanos del arnés y se repitió la suite con `taskkill /T` y 120 s por test.
3. La segunda y la tercera pasada no pudieron completarse: la sesión concurrente de IA 8.2 estaba ejecutando sus propios Godot (`ia_navegacion`, `ia_leash`, `_tmp_frames`) y algunos tests se quedaron sin salida o el wrapper no arrancó el motor. Los tests del alcance que sí se pudieron ejecutar aislados se marcan como «OK (directo)»; los que no, se dejan como «sin verificar».

| Test | Resultado | Notas |
|---|---|---|
| `aceleracion`, `agacharse`, `arbol_animacion` | OK | Valores esperados en la primera y la segunda pasada. |
| `ataques_fijos` | FALLO intermitente | Primera pasada: OK con 0,64 s (esperado 0,72). Segunda: 2 fallos, 0,60 s y estabilidad 0,60 vs 0,50. Ver hallazgo 4. |
| `ataque_tras_rodar` | OK | `accion=attack`, índice 1, mirada -1,57; sin estela (Brute). |
| `bloqueo`, `bloqueo_direccional`, `bloqueo_direccional_dano` | OK | Bloqueo 96,4 PS, retroceso -21,7 px, `defense_walk`, arco frontal. |
| `buffer`, `combo`, `combos`, `dano_combo`, `fase3_ataque` | OK | Primera pasada, antes del trabajo concurrente. |
| `carrera_dos_sets`, `colisiones`, `fijado`, `giro_carrera`, `guarda_movimiento` | OK | Pilas, pies 18/36 px, muro, visión. |
| `fijado_stick` | OK | Flick izquierda/derecha, con fijado fuera de pantalla y con un solo visible. |
| `hud_atajos`, `hud_barras`, `hud_enemigo`, `hud_estado` | OK | Sin cambios de HUD en el alcance. |
| `ia_compatibilidad`, `ia_alerta_aliados`, `ia_combate_reloj`, `ia_memoria`, `ia_oido`, `ia_percepcion` | OK | Pasaron antes de que la sesión concurrente reescribiera `cerebro_ia.gd`. |
| `ia_vision_cono` | Sin verificar | `Enemigo._ready:82`: `CerebroIA.new()` no resolvía porque `definicion_personaje.gd` no compilaba durante la escritura concurrente (`DefinicionMovimientoIA` no encontrada). No se repitió aislado cuando el árbol se estabilizó. |
| `interrumpir_ataque`, `interrupciones`, `locomocion` | OK con ruido | Imprimieron los valores esperados, pero sus `.err.log` recogieron los errores de parseo transitorios de las 15:52. |
| `locomocion_direccional`, `muerte_direccional`, `oclusion`, `orientacion` | OK | Pasaron tras el arreglo transitorio del árbol. |
| `maquina_estados` | OK tras estabilizarse | A las 16:10 falló con componentes `Nil` durante la edición concurrente; a las 16:27 pasa aislado con todas las transiciones esperadas. |
| `movimiento_ataque` | Sin verificar | La primera pasada lo dio OK; a las 16:10 falló con `Nil` y a las 16:27 se quedó sin arrancar (sin salida) por la sesión concurrente. No se puede confirmar el estado final. |
| `onda_combo`, `estelas_brute`, `distancias_perspectiva` | TIMEOUT del arnés | `onda_combo` y `estelas_brute` imprimieron `OK` y no terminaron en 45 s por los procesos huérfanos del arnés. `distancias_perspectiva` no llegó a escribir. No se consideran fallos del sistema auditado. |
| `paneles_pausa` | OK (directo) | Ejecutado aislado: pausa, foco, modal, logo, regresión de X/Espacio, sin nodos colgados; `paneles_pausa: OK`. |
| `parry`, `parry_bloqueo`, `parry_ventana_enemigo` | OK (directo) | Parry anula y aturde, retorno a `block`/`levantarse`, ventana por ataque, golpe de poder no parryable, aviso que se enciende y se retira. |
| `tercer_golpe` | OK (directo) | Tres taps → `attack3_simple`, mantenido → `attack3` + onda, soltar antes de 0,35 s → simple, sin tercer click → dos golpes; cast del pastor y poses. |
| `stamina`, `stamina_defensa` | OK (directo) | Coste por golpe, encadenado sin stamina, bloqueo/parry/voltereta con y sin stamina. |
| `reacciones` | OK (directo) | Idle ambiental: 5 s, `idle_unarmed` en bucle, cortes por entrada/daño/objetivo/agachado y respaldo sin clip. |
| `warrok` | OK (directo) | Ficha, clips, ventanas, IA, escala 3×, pies 66, hurtbox 42, Y-sort y convivencia con el sparring. |
| `pocima`, `rayo_carga`, `ritmo_vertical`, `rodar_direccion`, `sparring*`, `transiciones_animacion`, `verifica_ataque`, `interrupciones`, `locomocion` | Sin verificar de forma estable | La sesión concurrente y los procesos huérfanos impidieron completarlas; no se inventan resultados. |
| `ia_navegacion`, `ia_leash`, `ia_patrulla`, `ia_spacing` | No ejecutados por esta auditoría | Tests nuevos de la sesión concurrente; se excluyen para no interferir. |
| `godot --headless --path . --quit` | OK a las 16:26 / no verificable al cierre | A las 15:36, 15:53 y 16:26: exit 0, solo los avisos de `estocada` del hallazgo 3. Al cierre (16:30) el shim devolvía -1 sin arrancar por los procesos concurrentes. |

> Nota: la segunda y la tercera pasada no llegaron a completarse por la sesión concurrente (tests propios de IA 8.2 ejecutándose y el motor a veces sin arrancar). Los tests del alcance se ejecutaron aislados cuando fue posible; lo que falta se deja explícitamente como «sin verificar». No se inventan resultados.

## Limpieza de huérfanos

No se ha borrado ningún archivo. El punto de partida se comprobó con `godot --headless --path . --quit`: pasó al empezar (exit 0), falló de forma transitoria a las 15:52 por la escritura concurrente y volvió a pasar a las 15:53. Según la regla de no borrar mientras el árbol está en movimiento y no hay un estado base estable, se conserva todo y se reporta.

| Archivo | Motivo | Acción |
|---|---|---|
| `tests/_tmp_nav_api.gd`, `_tmp_nav_api2.gd`, `_tmp_nav_api3.gd`, `_tmp_nav_bake.gd`, `_tmp_nav_bake2.gd`, `_tmp_nav_plaza.gd`, `_tmp_nav_plaza2.gd`, `_tmp_nav_plaza3.gd` (+ sus `.uid`) | Existían al empezar (15:33–15:43) y eran temporales de la sesión de IA 8.2. Esta auditoría no los borró; la propia sesión los retiró al terminar (a las 16:30 ya no están). | No borrados por esta auditoría |
| `assets/characters/warrok/source/warrok.blend1` | Copia `.blend1` de Blender, 14,4 MB, versionada en `08fbce6`; no la referencia nada. Candidata clara, pero es arte de `assets/` y el árbol estaba cambiando. | Conservado (DEUDA) |
| `<archivo>.uid` sin dueño | Ninguno: todos los `.uid` del repo tienen su `.gd`/`.gdshader`/`.glb.import` dueño. | Nada que borrar |
| `tests/_tmp_*` (otros), `*.log`, `*.bak`, `*.orig`, `*.tmp` | No existen fuera de los `_tmp_nav_*` de la sesión en curso. | Nada que borrar |
| `scenes/personaje.tscn` | No lo referencia ninguna escena, script ni test, pero `hoja_ruta.md:942` lo documenta como plantilla para personajes nuevos. | Conservado (plantilla documentada) |

## Estado del roadmap

- **Combate (fases 1–6):** vigente. El combo `doble_tajo_y_salto` con tercer golpe corto (`attack3_simple`) y mantenido (`attack3` + onda) funciona; el aviso de parry y la ventana por ataque están integrados. La sección «Duración fija» (4.1) y la tabla de la fase 3 (línea 724) están desactualizadas; el resto de la 4.1, 4.4, 4.5 y 5/6 coincide con el código.
- **Target Lock (fase 7):** la hoja actualizada ya la marca implementada (`7.1-7.6 | ? fijado, cambio, stick derecho y cámara`); el código (fijado, stick e indicador) está probado por `tests/fijado.gd` y `tests/fijado_stick.gd`. La fila que la marcaba pendiente era del snapshot anterior.
- **IA (fase 8):** 8.0 y 8.1 cerradas; 8.2 (navegación, spacing, patrulla, leash) está en curso en el árbol de trabajo, sin commit y con tests temporales. No se audita como cerrada.
- **HUD:** fases 1–2 cerradas y 3–5 parciales; sin cambios en esta auditoría.
- **Paneles:** fases 1–3 cerradas (pausa, confirmación, logo). El código de `scripts/paneles/` y `Estado` está coherente con la hoja; `tests/paneles_pausa.gd` pasa aislado.
- **Idle ambiental, bloqueo direccional y parry por ataque:** documentados en la hoja y respaldados por tests.

## Recomendaciones

1. Actualizar `hoja_ruta.md:757-765` y `:990` para que describan el encadenado temprano del tercer golpe y la regla real del stick (`hay_otro`, fijado fuera de pantalla, repetición mientras se mantiene).
2. Corregir `cuerpo_3d._crear_estocada()` para que solo cree la animación con pistas del pastor cuando el modelo tenga esa jerarquía (o gatearla por `_staff`/tipo de cuerpo). Elimina los 7 avisos de `estocada` en Warrok.
3. Revisar `poner()`/`_empezar_reloj_ataque()` para reiniciar el reloj cuando se pide la misma animación de ataque; `tests/ataques_fijos` falla intermitentemente (0,60 s frente a 0,72 s y 0,60 vs 0,50 de estabilidad).
4. Actualizar las ventanas de ataque de `hoja_ruta.md:724` y el `walk_speed` de `:996`; documentar `attack3_simple` (coste 12 y curva 1.0) y `curva_carga = 1.8` de `attack3`.
5. Retirar o marcar como legado `controlador_objetivo.hay_varios()` y corregir la cabecera de `tests/fijado_stick.gd`.
6. Limpiar en un momento sin sesiones activas: `assets/characters/warrok/source/warrok.blend1` y los `tests/_tmp_nav_*` cuando la IA 8.2 cierre. Regenerar `scenes/plaza.tscn` desde el editor una vez para recuperar `uid`/`unique_id` y dejar de arrastrar diffs gigantes.
7. Repetir la suite completa y la carga cuando el árbol esté quieto (la sesión de IA 8.2 y la de agentes/efectos siguen tocando archivos). Usar `taskkill /T` o `--quit-after` para no dejar procesos vivos; los timeouts y el `-1` final son del entorno, no de los sistemas auditados.
