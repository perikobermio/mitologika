# Auditoría — Fase 4.2: buffer de pulsaciones (`BufferEntrada`)

- Fecha: 2026-12-11 09:55
- Commit auditado: `a95335a` (HEAD). El cambio de 4.2 está **sin commitear**: `M hoja_ruta.md`, `M scripts/jugador.gd`, `M scripts/personaje.gd`, y nuevos `scripts/componentes/buffer_entrada.gd` (+`.uid`) y `tests/buffer.gd`.
- Alcance: buffer de pulsaciones (4.2). `scripts/componentes/buffer_entrada.gd`, `scripts/jugador.gd` (`_grabar_pulsaciones`, `_actualizar_control`, `_quiere_encadenar_ataque`, `_quiere_parry`, F3), `scripts/personaje.gd` (`buffer_ventana`, nodo `Buffer`, envejecido/limpieza), `tests/buffer.gd` y la sección «Buffer de pulsaciones» de `hoja_ruta.md`. Pruebas de humo del resto del proyecto solo como regresión.

> **Nota de estado del árbol.** El árbol cambió mientras se auditaba. `personaje.gd` y `hoja_ruta.md` se modificaron a las 09:48 y `tests/buffer.gd` creció de 132 a 160 líneas a las 09:50:51. Todos los resultados de este informe corresponden al estado estable posterior (09:51–09:54):
> `jugador.gd` md5 `3c723800…`, `personaje.gd` md5 `5c5f81fe…`, `buffer_entrada.gd` md5 `16032958…`, `tests/buffer.gd` md5 `c94a3e34…`, `hoja_ruta.md` md5 `44489e28…`.
> Además, al cargar el proyecto para verificar, Godot generó `tests/buffer.gd.uid` (09:54:14). Es el único archivo que ha aparecido como efecto de la verificación; no se ha editado a mano ni se ha tocado código, escenas ni configuración.

## Resumen

Con la configuración por defecto (`buffer_ventana = 0.18`) el cambio es sólido: el proyecto carga sin errores, `tests/buffer.gd` pasa 16/16 y toda la suite relacionada (combos, ataque, defensa, parry, interrupciones, locomoción, sparring) sigue en verde. No hay doble consumo en el código: `consumir()` limpia siempre el buffer y los tres puntos que lo consumen (control libre, encadenado del combo, parry desde bloqueo) son excluyentes por estado. El fallo grave es el interruptor documentado «0 desactiva el buffer»: con `buffer_ventana = 0` el héroe pierde ataque, parry, voltereta, magia y poción, porque ya no existe ninguna lectura directa de `Input` para esas acciones. El resto son riesgos de comportamiento no documentado y debilidades del test nuevo.

## Hallazgos

| # | Severidad | Archivo:línea | Hallazgo | Evidencia |
|---|---|---|---|---|
| 1 | REGRESIÓN | `scripts/personaje.gd:136-140`, `scripts/componentes/buffer_entrada.gd:21-30`, `scripts/jugador.gd:163-210` | **Latente: solo si se pone a 0.** `buffer_ventana = 0` (documentado como «0 desactiva el buffer») deja al héroe **sin ataque, parry, voltereta, magia ni poción**. `pulsar()` limpia y no guarda cuando la ventana es 0, y `_actualizar_control()` ya no lee `Input.is_action_just_pressed` para esas cinco acciones: solo ejecuta lo que devuelve `buffer.consumir()`. Quedan operativos bloqueo, fijar y movimiento. | `buffer_entrada.gd:24-27` (`if ventana <= 0.0: limpiar(); return`); `jugador.gd:163-178` solo alimenta el buffer; `jugador.gd:182-210` solo ejecuta desde el buffer; no hay rama de respaldo con `Input` (`grep is_action_just_pressed` solo aparece en `_grabar_pulsaciones` y en bloqueo/fijar). `tests/buffer.gd:135-140` solo comprueba que no se guarda, no que se pueda jugar. |
| 2 | RIESGO | `scripts/componentes/controlador_combate.gd:197-201`, `scripts/jugador.gd:184-202`, `scripts/personaje.gd:466-472` | Un ataque pulsado en los últimos 0,18 s del **último** golpe del combo no lo consume `encolar_si_se_pide()` (guarda `ataque_actual < total_combo()`), pero sobrevive hasta que `terminar_golpe()` deja la acción en neutral; como `_paso_logico()` llama a `_actualizar_control()` en el mismo frame, arranca un **combo nuevo sin frame neutro**. Es defendible como buffer, pero no está documentado ni cubierto por `combo.gd`/`buffer.gd`. | `encolar_si_se_pide()` solo consume si `ataque_actual < total_combo()`; `terminar_golpe()` hace `p.estados.accion = ""`; `personaje.gd:466-472` ejecuta control en el mismo frame si la acción acaba de terminar. |
| 3 | RIESGO | `scripts/jugador.gd:184-202`, `scripts/componentes/controlador_defensa.gd:90-101`, `scripts/componentes/controlador_magia.gd:17-21` | `_actualizar_control()` **consume** la pulsación antes de saber si la acción puede arrancar. Si `hechizos.empezar()` no tiene magia/definición, `defensa.empezar_parry()` falla `puede_parry()` (p. ej. personaje sin `cuerpo` 3D) o `empezar_pocima()` no puede actuar, la pulsación se pierde; además el `return` impide procesar bloqueo/movimiento ese frame. Antes la pérdida era de un frame; ahora puede ser una pulsación de hasta 0,18 s. | `buffer_entrada.gd:49-54` limpia al consumir; los `empezar_*` pueden retornar sin efecto y `_actualizar_control` retorna igualmente (`jugador.gd:187-202`). |
| 4 | RIESGO | `scripts/componentes/controlador_defensa.gd:171-179`, `scripts/jugador.gd:176` | La «dirección guardada» de la voltereta solo se usa si al pulsar había stick/teclas. Si se pulsó sin dirección, `empezar_esquiva()` recae en el `_leer_movimiento()` del frame de ejecución (hasta 0,18 s después), no en la dirección de la pulsación. Funciona, pero el matiz de «dirección guardada» es parcial y el test no lo comprueba de verdad. | `empezar_esquiva()`: `if direccion == Vector2.ZERO: direccion = p._leer_movimiento()`; `tests/buffer.gd:47-55` valida el diccionario, y `:71-79` solo comprueba que la acción es `roll`, no `mira` ni el desplazamiento. |
| 5 | DEUDA | `tests/buffer.gd:58-67` | El check «no se ejecuta dos veces» no puede detectar una segunda ejecución del **primer** golpe: si el buffer se consumiera dos veces y llamara otra vez a `empezar_ataque(1)`, `ataque_actual` seguiría siendo 1 (solo se reinicia `t_ataque`). El test pasaría igual. | `empezar_ataque()` (`controlador_combate.gd:138-152`) fija `ataque_actual = indice` y `t_ataque = 0.0`. |
| 6 | DEUDA | `tests/buffer.gd:82-92` | El test «pulsación durante hurt» fuerza `hurt` y lo quita en el mismo frame (`forzar("hurt")` → `pulsar` → `forzar("")`), así que no prueba el caso real. La afirmación de `hoja_ruta.md:746` solo se cumple si el hurt acaba dentro de los 0,18 s de ventana, y eso no se verifica. | No se avanza ningún frame entre `forzar("hurt")` y `forzar("")`. |
| 7 | DEUDA | `tests/buffer.gd` | Cobertura incompleta para lo que pide la fase: no hay test de dos acciones en el mismo frame (gana la última), ni de poción/magia bufferizadas, ni del combo tras el último golpe, ni de que `buffer_ventana = 0` siga permitiendo jugar. | `_initialize()` (`:22-30`) solo encadena ventana, consumo, ejecución libre, roll, hurt, ataque tras rodar, ataque al soltar bloqueo, parry desde bloqueo y ventana 0. |
| 8 | DEUDA | `hoja_ruta.md:739` | La sección no menciona la prioridad cuando coinciden varias pulsaciones en el mismo frame: `_grabar_pulsaciones()` las pisa en orden y gana la **última** (poción > voltereta > magia > ataque > parry), mientras que antes ganaba la primera del `match` (parry > ataque > magia > bloqueo > voltereta > poción). Cambio menor, pero conviene documentarlo. | `jugador.gd:169-178`; orden de pulsos frente a `git show HEAD:scripts/jugador.gd:160-172`. |
| 9 | OK | `tests/buffer.gd.uid` | El `.uid` que faltaba al principio de la auditoría ya está presente (`uid://cnov5grjvg0bx`). Lo generó Godot al cargar el proyecto durante la verificación (mtime 09:54:14), no se ha editado a mano. | `ls -l tests/buffer.gd.uid`; estaba ausente en el `git status` inicial y ahora figura como `?? tests/buffer.gd.uid`. |
| 10 | OK | `scripts/personaje.gd:330-332`, `:437-440`, `:451-455` | El nodo `Buffer` se crea si falta, se configura y se envejece una vez por frame. `BufferEntrada` no tiene `_physics_process` propio (cumple la regla de componentes). | `_componente("Buffer", BufferEntrada)`; `buffer.actualizar(delta)` al inicio del frame; `configurar()` desactiva process/physics_process. |
| 11 | OK | `scripts/jugador.gd:288-289`, `scripts/personaje.gd:451-455` | Muerte y revivir limpian el buffer (además de `_grabar_pulsaciones`); `tests/interrupciones.gd` y `tests/sparring.gd` pasan. | `_al_revivir()` limpia; `_paso_logico()` limpia mientras `estados.muerto`. |
| 12 | OK | `scripts/jugador.gd:203-207` | El bloqueo no se bufferiza y sigue siendo postura (`_mantiene_bloqueo`); un parry fallido no vuelve a cubrir por mantener el botón. `tests/bloqueo.gd` y `tests/parry_bloqueo.gd` pasan. | Rama de bloqueo fuera del buffer, antes de la locomoción. |
| 13 | OK | `scripts/enemigo.gd` | El enemigo no usa el buffer: no llama a `pulsar()` y el nodo `Buffer` que hereda queda inerte. `tests/sparring_estatico.gd` y `tests/combos.gd` (enemigo sin combo) pasan. | `Enemigo._actualizar_control()` es IA; no hay `pulsar` en `enemigo.gd`. |
| 14 | OK | `hoja_ruta.md:311-336`, `:737-750` | El roadmap PDF lista 4.2 «Buffer de pulsaciones», 4.3 «Ventanas de encadenamiento», 4.4 stamina y 4.5 daños/recuperaciones; la hoja de ruta marca 4.2 como ✅ y deja 4.3–4.5 pendientes, coherente con el PDF. La sección nueva describe el flujo real (grabar antes de la lógica, consumir en control/encadenado/parry, ataque tras rodar, bloqueo fuera). | `pdftotext` del roadmap, pág. 3; tabla de fases 4.1–4.5. |

## Tests

Todos ejecutados con `timeout 120 godot --headless --path . --script tests/<archivo>.gd` sobre el snapshot estable. No se ha modificado código, escenas ni configuración (el único cambio colateral es el `.uid` que generó Godot, anotado arriba).

| Test | Resultado | Notas |
|---|---|---|
| carga del proyecto (`--quit`) | OK (exit 0) | Sin errores de parseo ni avisos de recursos. |
| `tests/buffer.gd` | OK (16/16) | Incluye los tests añadidos en la última edición (roll bufferizado, ataque al soltar bloqueo). |
| `tests/combo.gd` | OK | 15 OK; combo 1→2→3, daño único, cola en la recuperación e interrupción. |
| `tests/combos.gd` | OK | 16 OK; combos como entidad y enemigo sin combo. |
| `tests/fase3_ataque.gd` | OK | 13 OK; ventanas, impacto y alcance. |
| `tests/onda_combo.gd` | OK | 4 OK. |
| `tests/movimiento_ataque.gd` | OK | 3 OK. |
| `tests/ataque_tras_rodar.gd` | OK | `accion=attack indice=1 mira=-1.57`, `tras el ataque: libre, ~1.57`: coincide con lo esperado. |
| `tests/bloqueo.gd` | OK | ps 97.6, cubierto 15.8 px, ataque tras soltar 75.0: coincide. |
| `tests/parry.gd` | OK | ps 100.0, aturdido 2.2, contraataque 75.0. |
| `tests/parry_bloqueo.gd` | OK | block→parry, parry acertado vuelve a block, fallido deja neutral. |
| `tests/interrupciones.gd` | OK | Magia/poción/ataque/recuperación/aturdimiento/muerte; revive limpio. |
| `tests/locomocion.gd` | OK | idle/walk/run y frenado. |
| `tests/sparring_estatico.gd` | OK | 6 OK; el maniquí no ataca. |
| `tests/pocima.gd` | OK | 18.0 a 1 s, 100.0 a 2.2 s. |
| `tests/rodar_direccion.gd` | OK | dx −26.1 (varía algo entre ejecuciones por frames), mira correcta. |
| `tests/maquina_estados.gd` | OK | 11/11 prohibidas, 7/7 permitidas, 6/6 interrupciones; los `WARNING` de transiciones son esperados. |
| `tests/arbol_animacion.gd` | OK | Árbol, entradas y retención. |
| `tests/transiciones_animacion.gd` | OK | Mezclas y sincronía de fase. |
| `tests/aceleracion.gd` | OK | Tiempos y voltereta instantánea. |
| `tests/colisiones.gd` | OK | Capas, pies, muro y visión. |
| `tests/distancias_perspectiva.gd` | OK | Relativos constantes y distancia de voltereta. |
| `tests/fijado.gd` | OK | Fijado, rayo y golpe. |
| `tests/interrumpir_ataque.gd` | OK | Interrupción de enemigo y héroe. |
| `tests/verifica_ataque.gd` | OK | Se omite el bastón en Brute, como indica el test. |
| `tests/orientacion.gd` | OK | Giro, rodada y fijado. |
| `tests/camara.gd` | OK | Plaza y temblor. |
| `tests/movimiento_camara.gd` | OK | Ejes y uniformidad. |
| `tests/oclusion.gd` | OK | Ventana de oclusión. |
| `tests/rayo_carga.gd` | OK | Toque y mantener. |
| `tests/sparring.gd` | OK | Muerte y revivir de héroe y enemigo. |
| `tests/locomocion_direccional.gd` | OK | 8 direcciones. |
| `tests/combate.gd`, `tests/invocacion.gd`, `tests/rayo_dano.gd`, `tests/rayo_iman.gd`, `tests/captura_ataque.gd` | No ejecutados | Captura/render (`RenderingServer.frame_post_draw`); pueden colgarse en headless, como advierte el encargo. No se consideran regresión. |
| `tests/_tmp_medir_estela.gd`, `tests/_tmp_visual.gd` | Ignorados | Temporales. |

## Estado del roadmap

- **Fase 4.2: implementada y bien descrita en lo esencial.** La sección nueva coincide con el código: grabación antes de la lógica común, consumo en control libre / encadenado / parry desde bloqueo, ataque tras rodar consumido en `Jugador._physics_process`, bloqueo fuera del buffer, envejecido por frame y limpieza en muerte/revivir.
- **Fase 4.3 («Ventanas de encadenamiento»)**: correctamente marcada como siguiente; el PDF confirma el orden 4.2 → 4.3 → 4.4 (stamina) → 4.5 (daños/recuperaciones).
- **Desactualizado/falso**: `hoja_ruta.md:739` afirma que «0 desactiva el buffer». En el código, 0 no lo desactiva: **anula las cinco acciones bufferizadas**. Hay que corregir el código (caer a `Input` cuando la ventana es 0) o, si se prefiere no soportar 0, quitar el rango y la afirmación.
- **Pendiente de documentar**: el combo nuevo tras el último golpe (hallazgo 2) y la prioridad «gana la última pulsación» del mismo frame (hallazgo 8).

## Recomendaciones

1. **Arreglar el modo 0** (prioridad alta): en `_grabar_pulsaciones()`/`_actualizar_control()`, si `buffer_ventana <= 0` o `buffer == null`, ejecutar la acción directamente con `Input.is_action_just_pressed` como antes. Mientras no se arregle, cambiar el comentario/rango para no ofrecer un ajuste que deja al héroe sin ataque.
2. Añadir a `tests/buffer.gd` un caso de `buffer_ventana = 0` que compruebe que el héroe **sí** ataca/rueda; y otro de dos acciones en el mismo frame (documentar que gana la última).
3. Reforzar el check «no se ejecuta dos veces»: contar llamadas a `combate.empezar_ataque` o comprobar que `t_ataque` no se reinicia, no solo `ataque_actual == 1`.
4. Decidir y documentar (y testear) qué pasa con un ataque pulsado durante el último golpe: hoy arranca un combo nuevo en cuanto acaba el clip, sin frame neutro.
5. Cubrir el caso real de `hurt` (avanzar frames dentro del hurt) o rebajar la afirmación de la hoja de ruta a «si el hurt acaba dentro de la ventana».
6. No consumir la pulsación hasta saber que la acción arranca (`hay()` → ejecutar → `consumir()` solo si tuvo efecto), al menos para magia y parry, que pueden fallar sin efecto.
7. Si se quiere, añadir un `buffer_ventana` por personaje en `DefinicionPersonaje` (hoy solo existe en la raíz).
