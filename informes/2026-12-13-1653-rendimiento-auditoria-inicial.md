# Rendimiento — auditoría inicial

- Fecha: 2026-12-13 16:53
- Máquina: Intel Core i7-6700 (3,40 GHz) · NVIDIA GeForce RTX 2060 · 32 GB RAM · Windows 10 Pro 10.0.19045
- Godot: 4.7.2.stable.official.ed1daf0bf
- Escena y recorrido: `scenes/plaza.tscn` (escena principal) y recuentos de `nardiz` / `santa_eufemia`. No se pudo hacer un recorrido jugable (ver «Estado del entorno de medición»).
- Commit: `33182c9` (`ondo`) + árbol de trabajo sucio: 21 archivos modificados y 40+ sin seguimiento. Snapshot, no estado estable.

## Resumen

Se ha hecho una auditoría **sin cambiar nada**: recuento real de nodos y recursos de las tres escenas jugables, auditoría de `assets/` y `.godot/imported`, y revisión de los puntos calientes de código (cuerpos 3D, oclusión, luces, física, transiciones, HUD e IA). Las cifras estructurales confirman el mapa del proyecto y añaden dos correcciones importantes: la oclusión recorre **438 sprites** por frame (no 8), y `assets/moves` deja **1,62 GB de artefactos importados que no referencia ninguna escena, recurso ni script**.

No se pudieron tomar FPS, draw calls, VRAM, RAM ni tiempos de carga: en el snapshot actual el proyecto no llega a completar una carga headless en 30 s y escribe logs de varios GB por los procesos Godot huérfanos de otras sesiones. Por tanto, este informe **no inventa métricas de render ni de tiempo de pared**; deja el arnés y la línea base como primera propuesta.

## Estado del entorno de medición

Esto condiciona todo lo demás y hay que resolverlo antes de la siguiente ficha:

| Comprobación | Resultado (16:44–16:48) |
|---|---|
| `godot --headless --path . --quit` | No completa en 30 s; se mata el proceso. `stdout` vacío; el log de usuario crece varios GB en menos de un minuto (se observaron ficheros de 4–7 GB con timestamps de menos de un minuto). |
| `godot --headless --path . --quit-after 1 --verbose` | Se queda tras `WorkerThreadPool: 8 threads`; no llega a primer frame útil. |
| `godot --headless --path . --script tests/aceleracion.gd` | No completa en 25 s; se mata. |
| Procesos Godot vivos | 20+ procesos, algunos desde las 00:29 con ~16.000 s de CPU. |
| Logs de usuario | 14 ficheros, **48,8 GB** en `%APPDATA%\Godot\app_userdata\Mitologika\logs`; **9,8 GB libres** en C:. |
| Errores en el log | Bucles de `InputMap action "atacar" doesn't exist`, `Jugador._physics_process` con `combate` Nil y `Personaje._process:543` con componente Nil. |

El árbol está siendo editado en paralelo (IA 8.2, agentes `efectos`/`optimizacion`, etc.); el informe `informes/2026-12-13-1630-auditoria-arbol-trabajo.md` ya documenta el mismo problema de procesos huérfanos y de árbol inestable. La carga headless sí pasó a las 16:26 según ese informe, pero **no es verificable en el snapshot de esta auditoría**. No se hizo la pasada de ventana real: habría entrado en el mismo bucle, habría añadido varios GB de log y habría medido un árbol roto compitiendo con 20 procesos; no sería una medición válida. Las pruebas de carga que se intentaron también dejaron logs grandes y se detuvieron en cuanto se detectó el problema.

## Línea base

Método: lectura estática de los `.tscn` y `.tres` (recuento por tipo de nodo y recurso), tamaños de fichero en disco y parseo de los `dest_files` de los `.import`. **No hay columna «Después»**: no se ha aplicado ningún cambio. Para FPS, draw calls, VRAM y RAM el valor es «no medido».

| Métrica | Antes | Después | Δ | Método |
|---|---|---|---|---|
| Nodos totales en `plaza.tscn` | 1713 | — | — | `[node` en el `.tscn` |
| `Sprite2D` en la plaza | 601 | — | — | tipo de nodo |
| `CollisionShape2D` en la plaza | 1043 (bajo 1 `StaticBody2D` «Muros») | — | — | tipo de nodo |
| `CollisionPolygon2D` en la plaza | 2 | — | — | tipo de nodo |
| `PointLight2D` en la plaza | 11 | — | — | tipo de nodo |
| `SubViewport` en la plaza | 3 en runtime (Abade, Enemigo, Warrok) | — | — | `cuerpo_3d.gd:249` por personaje |
| Nodos totales en `nardiz.tscn` | 290 | — | — | `.tscn` |
| `Sprite2D` en nardiz | 257 | — | — | `.tscn` |
| `CollisionShape2D` / `CollisionPolygon2D` en nardiz | 0 / 6 | — | — | `.tscn` |
| `PointLight2D` en nardiz | 3 | — | — | `.tscn` |
| `SubViewport` en nardiz | 1 en runtime (Abade) | — | — | 1 personaje |
| Nodos totales en `santa_eufemia.tscn` | 562 | — | — | `.tscn` |
| `Sprite2D` en santa_eufemia | 472 | — | — | `.tscn` |
| `CollisionShape2D` / `CollisionPolygon2D` en santa_eufemia | 0 / 27 | — | — | `.tscn` |
| `PointLight2D` en santa_eufemia | 16 | — | — | `.tscn` |
| `SubViewport` en santa_eufemia | 1 en runtime (Abade) | — | — | 1 personaje |
| Nodos del grupo `ocluye` en la plaza | 8 | — | — | `groups=["ocluye"]` |
| Sprites dentro de esos 8 nodos | **438** de 601 | — | — | bloques `Sprite2D` hijos |
| Texturas distintas usadas por `Sprite2D` en la plaza | 48 (600 sprites con `region_enabled`) | — | — | `ExtResource` de `texture` |
| Recursos de forma en la plaza | 50 `RectangleShape2D` para 1043 nodos | — | — | `shape = SubResource` |
| Formas más compartidas | `rect_4x11`: 374 nodos; `rect_4x12`: 366 | — | — | `.tscn` |
| Tamaño de `assets/` | 3,92 GB / 2904 ficheros | — | — | `Get-ChildItem` |
| `assets/moves` | 3,44 GB / 2446 ficheros (gitignored) | — | — | `.gitignore:7` |
| `.godot/imported` | 2,62 GB / 3356 ficheros | — | — | `Get-ChildItem` |
| Artefactos importados de `assets/moves` | **1,62 GB / 1223 ficheros** | — | — | `dest_files` de sus `.import` |
| Referencias a `assets/moves` en escenas/recursos/scripts | **0** (por ruta y por UID) | — | — | búsqueda en `.tscn`/`.tres`/`.gd` |
| FPS / frame time | no medido | — | — | bloqueado (ver arriba) |
| Draw calls / primitivas | no medido | — | — | requiere ventana real |
| VRAM | no medido | — | — | requiere ventana real |
| RAM del proceso | no medido | — | — | no hay frame estable |
| Arranque en frío / caliente | no medido | — | — | headless no completa |
| Transición plaza → nardiz → santa_eufemia | no medido | — | — | headless no completa |

## Puntos calientes verificados

1. **Personajes 3D — coste por píxel y por viewport.** `scripts/cuerpo_3d.gd:248-255` crea un `SubViewport` con `lado = ceil(7,0 × 25,5 × 3,0) = 536`, `own_world_3d = true`, `msaa_3d = MSAA_4X` y `render_target_update_mode = UPDATE_ALWAYS`. Cada uno monta un `Environment` con `TONE_MAPPER_FILMIC` (`:262`) y dos `DirectionalLight3D` (`:267-274`). En la plaza hay 3 personajes: 3 × 536² = 861.888 px, el **84,8 %** de los 1.016.064 px de la ventana 1344×756, con 4 muestras MSAA por píxel y sin compartir World3D. En nardiz/santa es 1 personaje (28,3 %). **No medido**: no se puede afirmar el frame time que cuesta, pero es el primer candidato estructural.
2. **Oclusión por frame — 438 comprobaciones, no 8.** `scripts/escena.gd:50` llama a `get_nodes_in_group("ocluye")` cada frame; los 8 nodos agrupan 438 `Sprite2D`. Para cada uno se comprueba Y, transformada e intersección (`:72-77`), y solo los que intersecan la caja del Abade leen hasta 12 píxeles con `get_pixelv` (`:81-87`). Además se escriben 3 parámetros de shader por nodo cada frame (`:65-67`), aunque no cambien. `_imagenes` (`:92-96`) guarda una `Image` completa por textura: 8 texturas pequeñas (la mayor, `casas_6.png`, 564×679), no es un problema de RAM grande, pero sí un hitch en el primer uso.
3. **Luces 2D.** Plaza: 11 `PointLight2D`; santa_eufemia: 16; nardiz: 3. Ninguna declara `shadow_enabled = true` en las escenas: las sombras están apagadas por defecto. `scripts/luz_farola.gd:35-53` y `scripts/vela.gd:31-55` actualizan energía, escala o posición cada frame con ruido y aleatoriedad. El coste real es overdraw y filtrado, **no medido**.
4. **Física estática.** Los 1043 `CollisionShape2D` cuelgan de un único `StaticBody2D` «Muros» y comparten 50 `RectangleShape2D`; no hay 1043 recursos duplicados. El coste potencial es el número de formas en el broadphase, no la memoria de recursos. **No medido**.
5. **Escaneos de grupo y CPU.** `cerebro_ia.gd:320` (alertar aliados), `hitbox.gd:32` (ventana de golpe), `controlador_rayo.gd:222` (imán), `detector_objetivos.gd:21` (fijado) y `onda_expansiva.gd:95,150` (onda) usan `get_nodes_in_group`. La mayoría son eventos o ventanas de ataque, no bucles por frame; `movimiento_tactico_ia.gd:14` ya cachea aliados a 4 Hz. No se propone tocarlos sin perfilado.
6. **Sombras dinámicas y HUD.** `scripts/sombra_dinamica.gd:51-79` corre en cada personaje: en la plaza son 3 sistemas que recorren las 11 luces, construyen diccionarios/arrays y ordenan cada frame. En HUD, `scripts/hud/atenuador.gd:44-54` y `scripts/hud/barra_recurso.gd:151-160` hacen `queue_redraw()` cada frame. Coste pequeño en principio, pero constante.
7. **Transiciones de escena.** `scripts/viaje.gd:12-14` usa `change_scene_to_file.call_deferred` (carga síncrona) y `scripts/salida.gd:19-23` no precarga nada. Instanciar 1713/290/562 nodos y 1043 formas es el coste a medir; no hay cifra.
8. **Autoload `Estado`.** `scripts/estado.gd:103-110` monta el HUD y los paneles en `_ready`; `:239-256` crea el HUD y una `CanvasLayer` con la pausa. Se paga al arrancar aunque el jugador tarde en abrir la pausa; coste no medido.
9. **`_build_frames` (sprites legacy).** `scripts/componentes/controlador_animacion.gd:460-482` no se ejecuta en los personajes actuales: todos usan `modelo_3d` y las definiciones tienen `ruta_sprites = ""`. No es un punto caliente actual.

## Cambios propuestos

Ninguno está aprobado ni aplicado. La ganancia es una **estimación** basada en estructura, no una medición; el estado es «pendiente».

| # | Cambio | Archivos | Ganancia esperada | Coste | Riesgo | Estado |
|---|---|---|---|---|---|---|
| 1 | Arnés de perfilado reproducible y línea base JSON | nuevo `tools/perfil/medir_escena.gd` + `informes/rendimiento/base-<fecha>.json` | Permite medir FPS, frame time, draw calls, VRAM, RAM y carga con el mismo método; sin él no hay ficha verificable | Crear herramienta; ejecución en ventana real | Bajo (no toca juego) | Pendiente de permiso |
| 2 | Excluir `assets/moves` de la importación de Godot y limpiar sus artefactos | `assets/moves/.gdignore` (nuevo) + borrar los `dest_files` de sus 1223 `.import` en `.godot/imported` | −1,62 GB en `.godot`; evitar 1223 importaciones en escaneos/importaciones; **0 ganancia en runtime** | Bajo; conservar los 3,44 GB de fuentes | Las fuentes las usan `generar_brute.py`, `generar_warrok.py` y `generar_desde_fbx.py`; no borrar `assets/moves`. Confirmar que no hay referencias ocultas (0 encontradas) | Pendiente de permiso |
| 3 | Medir y escalar personajes 3D: resolución 3,0 → 2,0, MSAA 4x → 2x y actualización solo cuando haga falta | `scripts/cuerpo_3d.gd:248-274`, `scripts/personaje.gd` (export), `scripts/componentes/controlador_animacion.gd:309-457` | 3,0→2,0 reduce ~44 % de píxeles por viewport; 4x→2x reduce ~50 % de muestras MSAA; `UPDATE_ALWAYS` solo cuando se ve/anima puede quitar trabajo en reposo | Medio: cambios compartidos con `heroe` y `efectos`; A/B visual obligatorio | Alto: pixelado, bordes y look del Abade; no aplicar sin capturas y medición por número de cuerpos (1, 2, 3, 4) | Pendiente de medición y permiso |
| 4 | Aligerar `escena.gd`: cachear `ocluye` y sus hijos, escribir shader solo al cambiar y limitar `_tapa` a sprites que intersecan | `scripts/escena.gd:43-96` | Quitar `get_nodes_in_group` y escrituras redundantes por frame; reducir comprobaciones de 438 sprites. Ganancia CPU no cuantificada | Bajo/medio; contrato de oclusión | Medio: `tests/oclusion.gd` y A/B visual; no cambiar el comportamiento de la ventana | Pendiente de medición y permiso |
| 5 | Carga threaded y precarga de la escena destino | `scripts/viaje.gd:12-14`, `scripts/salida.gd:19-23`; posible área exterior en `tools/<escena>/` (agente `escenas`) | Eliminar el hitch de `change_scene_to_file` al entrar en nardiz/santa; mostrar fundido/progreso mientras carga | Medio: estado de llegada, entrada acumulada y memoria de dos escenas | Medio: posición/mirada al llegar, doble escena en RAM; tests de colisiones y transición | Pendiente de medición y permiso |
| 6 | Revisar la fusión de formas estáticas en el pipeline | `tools/plaza/*` y regeneración de `scenes/plaza.tscn` (agente `escenas`) | Menos entradas de broadphase que 1043; ganancia de `TIME_PHYSICS_PROCESS` desconocida | Medio: regenerar y validar el mapa | Alto: cualquier cambio de colisión es gameplay; `tests/colisiones.gd` y `tests/distancias_perspectiva.gd` obligatorios | Pendiente de medición y permiso |
| 7 | Micro-CPU de HUD y sombras: redibujar solo al cambiar; cachear luces y evitar diccionarios/orden por frame | `scripts/hud/atenuador.gd`, `scripts/hud/barra_recurso.gd`, `scripts/sombra_dinamica.gd` | Pequeña reducción constante de CPU; no cambia el aspecto si se hace con cuidado | Bajo | Bajo/medio: dueños `hud` y `efectos`; A/B visual de barras y sombras | Pendiente de medición y permiso |
| 8 | Opciones de calidad reales (escala de resolución, MSAA, sombras, calidad de cuerpos 3D) | `project.godot`, `scripts/paneles/`, `scripts/estado.gd` | Permite al jugador bajar el coste sin tocar el look por defecto | Alto: UI, persistencia y coordinación con `paneles` | Medio: no duplicar lógica; medir cada opción | Futuro, tras 1-3 |

## Cambios aplicados

Ninguno. Esta auditoría no ha modificado código, escenas, recursos, `project.godot`, `tools/`, tests ni assets. Solo se ha escrito este informe. No hay commit.

## Experimentos descartados

| Experimento | Resultado | Motivo del descarte |
|---|---|---|
| Optimizar `_build_frames` (sprites legacy) | No se ejecuta en los personajes actuales | Todos usan `modelo_3d`; `ruta_sprites = ""` en `abade.tres`, `enemigo.tres`, `sparring.tres` y `warrok.tres` |
| Deduplicar los 1043 `CollisionShape2D` | Ya comparten 50 `RectangleShape2D` | No hay duplicación de recursos; solo se puede reducir el número de formas/broadphase, y eso requiere medir física |
| Desactivar sombras de las luces 2D | Las escenas no activan `shadow_enabled` | Ya están en el valor por defecto (false); no hay ganancia que sacar |
| Desactivar MSAA o luces de forma global | Sería una pesimización estética | Prohibido sin A/B visual y sin medir el coste real; solo tiene sentido como opción de calidad |
| Atlas 2D a ciegas | 601 sprites y 48 texturas; draw calls desconocidos | Sin medición no se sabe si el Y-sort ya batchea o si el cuello es otro; medir antes de tocar el pipeline |
| Borrar `assets/moves` | Es la fuente de `generar_brute.py`, `generar_warrok.py` y `generar_desde_fbx.py` | Se conserva; la propuesta es `.gdignore` para que Godot no lo importe, no borrar las fuentes |
| `escena.gd` como problema de RAM por las `Image` | 8 texturas pequeñas; la mayor 564×679 | No es un hotspot de memoria; solo el hitch del primer `get_image()` y el coste por frame del bucle |

## Regresiones y verificación

No hay cambios aplicados, así que no hay regresión que atribuir a esta auditoría. Lo que sí queda registrado es que **la verificación estándar no es ejecutable ahora mismo**:

| Test / comprobación | Resultado | Notas |
|---|---|---|
| `git status --short` | Árbol sucio | 21 modificados, 40+ sin seguimiento; snapshot 16:53 |
| `godot --headless --path . --quit` | No completa en 30 s | Proceso matado; `stdout` vacío; log de usuario creciendo varios GB en menos de un minuto |
| `godot --headless --path . --quit-after 1 --verbose` | Se queda tras `WorkerThreadPool` | No llega a frame útil |
| `godot --headless --path . --script tests/aceleracion.gd` | No completa en 25 s | Proceso matado |
| Suite de tests | No ejecutada | Bloqueada por el entorno; el informe de 16:30 recoge los últimos resultados estables (16:26) |
| Comprobación visual | No realizada | Sin ventana real no se puede validar; no se ha tocado nada visual |
| FPS / draw calls / VRAM / RAM | No medidos | Headless no sirve para GPU y la ventana real no era viable en este snapshot |

## Pendiente

Ordenado por dependencia y ganancia/coste:

1. **Limpiar el entorno de medición** (requiere permiso del usuario): cerrar los procesos Godot huérfanos con `taskkill /T`, rotar/eliminar los 48,8 GB de logs y dejar espacio libre; no medir con el editor abierto ni con otras suites en marcha.
2. **Esperar a que el árbol esté quieto** y comprobar que `godot --headless --path . --quit` termina con exit 0. Sin esto, cualquier cifra de este informe sería de un árbol roto.
3. Aprobar el **arnés de perfilado** y guardar la línea base JSON con la plaza en reposo y con sparring/Warrok activos.
4. Aprobar el **`.gdignore` de `assets/moves`** y la limpieza de sus 1,62 GB importados (sin tocar las fuentes).
5. Medir 1, 2, 3 y 4 cuerpos 3D y hacer A/B de `resolucion`/MSAA/`UPDATE_*`; después decidir.
6. Perfilar `escena.gd` (oclusión) y las sombras dinámicas con la plaza quieta y en combate; solo entonces optimizar.
7. Medir el hitch de transición plaza → nardiz → santa_eufemia y el coste de física de las 1043 formas; después proponer carga threaded o fusión de formas.
8. Dejar HUD y opciones de calidad para cuando exista una línea base; no se tocan por intuición.
