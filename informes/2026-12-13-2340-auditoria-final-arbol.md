# Auditoría — árbol de trabajo final (IA 8.2, paneles, efectos, Warrok/UAL1)

- Fecha: 2026-12-13 23:37 (instantánea de las 23:34:54; ver «Árbol en movimiento»)
- Commit auditado: `798f9e1` (HEAD) + árbol de trabajo sin commitear
  (`git diff` = `7b7838cd133d41827364100e8d7e9217d241b6d2`, 193 entradas en
  `git status --short`, 88 tests)
- Alcance: todo el árbol (IA 8.2, paneles, efectos, optimización, UAL1/Arissa,
  Warrok), con foco en el aviso de parry borrado, `definiciones/sparring.tres`/
  `enemigo.tres`, los `tests/_tmp_*` y las referencias entre escenas, recursos,
  tests y documentación.

> **Árbol en movimiento.** El encargo indicaba 5 minutos quieto, pero durante
> la auditoría hubo ediciones concurrentes: `hoja_ruta.md` y
> `roadmap_ia_enemiga.md` cambiaron a las 23:26, `capa_navegacion.gd` a las
> 23:28 y entre las 23:30 y las 23:34 se migraron 54 tests y
> `tools/plaza/gen_tscn.py` de `Mundo/Enemigo` a `Mundo/Warrok2`. Los hallazgos
> se han revalidado contra la instantánea de las 23:34; a las 23:37 el hash del
> diff ya era `5fc7e16c7df16fbec93419dec52a6b08ab9f0d4b` y los dos defectos de
> tests seguían presentes (los archivos afectados no habían cambiado). El hash
> identifica la foto; si el árbol sigue cambiando, hay que repetir la suite.

## Resumen

El proyecto carga sin errores de parseo y la migración a la ficha única de
Warrok está prácticamente cerrada: 54 tests y el generador ya usan
`Mundo/Warrok2`, y el aviso de parry no se ha perdido (se sustituyó por el
tinte azul del atacante, documentado y con tests). Quedan dos defectos de
tests: `ia_variedad_ataques` llama a `_elegir_ataque`/`_lanzar_ataque` sin el
argumento `dist` y **cuelga la suite**, y `parry_bloqueo` no gira al enemigo
hacia el héroe, por lo que imprime expectativas incumplidas y sale con 0. La
mayor deuda de higiene son las tres fichas legacy ya muertas
(`sparring.tres`, `enemigo.tres`, `ia/sparring.tres`), que la hoja de ruta dice
que ya no existen pero siguen en disco y en el panel.

## Hallazgos

| # | Severidad | Archivo:línea | Hallazgo | Evidencia |
|---|---|---|---|---|
| 1 | BLOQUEANTE | `tests/ia_variedad_ataques.gd:53,74,96`; `scripts/enemigo.gd:535,596` | El test llama `enemigo.call("_elegir_ataque")` y `("_lanzar_ataque")` sin el argumento obligatorio `dist` (la firma actual es `_elegir_ataque(dist: float)` / `_lanzar_ataque(dist: float)`). La asignación del `null` devuelto a un `int` aborta `_initialize`, no se ejecuta `quit()` y el proceso queda vivo: **la suite se cuelga**. | `SCRIPT ERROR: Invalid call to function '_elegir_ataque (via call) ... Expected 1 argument(s).` repetido; con `--quit-after` sale, sin él no termina. Es el único test que sigue colgado tras la migración a `Warrok2`. |
| 2 | REGRESIÓN | `tests/parry_bloqueo.gd:16-17,32` | El test coloca al enemigo junto al héroe pero no lo gira hacia él (a `parry.gd` se le añadió `movimiento.encarar(...)` en este mismo trabajo; a `parry_bloqueo.gd` no). `_al_golpear()` falla el cono, no llega daño y las comprobaciones de parry no se cumplen: imprime `accion=parry (esperado block)`, `enemigo=attack (esperado aturdido)` y `ps=100`. Como solo usa `print()` y `quit()` sin código 1, la suite lo da por bueno. | Salida real del test en el repo (23:34). En una copia temporal, añadiendo `enemigo.movimiento.encarar(...)` pasan las cinco expectativas (`block`, `aturdido`, `levantarse`, neutral, `block`). No hay regresión de juego: `parry_ventana_enemigo`, `parry_ventana_tiempo`, `parry.gd` y `parry_bloqueo` con el giro pasan. |
| 3 | RIESGO | `tools/plaza/gen_tscn.py:81`; `scenes/plaza.tscn:239`; tests | El contrato de nombre del segundo Warrok se movió de `Mundo/Enemigo` a `Mundo/Warrok2` **durante** la auditoría. A las 23:30 el generador emitía `Enemigo`, 45 tests usaban `get_node("Mundo/Enemigo")` estricto y todos abortaban con `Cannot call method 'set' on a null value`; a las 23:34 el generador y 54 tests ya usan `Warrok2` y `bloqueo.gd` pasa. El riesgo residual es que cualquier documento, test o herramienta que aún espere `Enemigo` falle, y que se regenere la plaza desde una versión antigua del pipeline. | Antes: `scenes/plaza.tscn:239` `Warrok2` vs `gen_tscn.py:80` `Enemigo`; `bloqueo.gd` y `aceleracion.gd` con `Node not found: "Mundo/Enemigo"`. Después: `gen_tscn.py:81` y 54 tests con `Warrok2`; `bloqueo.gd` = OK (96.8 mitigado, contraataque 82). |
| 4 | RIESGO | `scripts/cuerpo_3d.gd:308,758` | `_crear_estocada()` sigue añadiendo a cualquier modelo sin `estocada` una animación con pistas del esqueleto del pastor (`world/root/hips/...`, `staff`). En Warrok no existen: 7 avisos `AnimationMixer: 'estocada', couldn't resolve track` por cuerpo y arranque. Ya se reportó en la auditoría anterior; no se ha corregido. | `godot --headless --path . --quit` termina con exit 0 pero imprime los 7 avisos; mismo patrón en todos los tests que montan un cuerpo 3D. |
| 5 | DEUDA | `definiciones/sparring.tres`, `definiciones/enemigo.tres`, `definiciones/ia/sparring.tres`; `hoja_ruta.md:915` | Fichas legacy sin uso: `enemigo.tres` no lo carga nadie; `sparring.tres` solo referencia `ia/sparring.tres`; ninguna escena, script ni test los usa (el fallback de `Enemigo` es `warrok.tres`). La hoja de ruta dice literalmente que «ya no existe … las fichas `sparring.tres`/`enemigo.tres`/`ia/sparring.tres`», pero siguen en disco y el panel las lista (`ServidorPanel._listar_tres()` recorre `res://definiciones`). Además se les añadieron los campos nuevos `tipo/peso/prioridad/cooldown` en este mismo trabajo: datos muertos mantenidos. | Búsquedas por nombre, por ruta `res://` y por UID: solo aparecen en sí mismos, en `hoja_ruta.md` y en informes. `ServidorPanel._listar_tres()` las devuelve. |
| 6 | DEUDA | `tests/_tmp_desatasco.gd` + `.uid` | En la foto inicial (22:38) existían; a las 22:46 ya no estaban. No los borró el auditor (no ejecuté ningún borrado). No queda ningún `_tmp_*` ni `.uid` huérfano. | `git status` inicial con `?? tests/_tmp_desatasco.gd`; estado final sin `_tmp`; barrido de `.uid` = 0 huérfanos. |
| 7 | DEUDA | `assets/Dodging Back.fbx`, `assets/Dodging Back_0..2.png` (+ `.import`), `assets/moves/.gdignore` | Arte sin referencias: el pipeline de Warrok hornea las esquivas desde `assets/moves/Brute/Standing Dodge *.fbx` (`generar_warrok.py`), no desde `assets/Dodging Back*`. `.gdignore` de `assets/moves` está sin trackear (la regla `!assets/moves/.gdignore` de `.gitignore` no tiene efecto hasta añadirlo). `assets/characters/warrok/source/warrok.blend1` sigue trackeado y modificado. | Búsqueda de `Dodging Back` sin coincidencias en scripts/pipeline; `generar_warrok.py` usa `MOVES/Brute`; `git status --untracked-files=all` muestra `?? assets/moves/.gdignore`. |
| 8 | DEUDA | `tests/parry_bloqueo.gd:34,42,55` (patrón general) | Varios tests de integración solo imprimen valores `esperado` y terminan con `quit()` sin `quit(1)`/`_check` (`parry_bloqueo`, `aceleracion`, `bloqueo`, `colisiones`, `pocima`, `rayo_carga`, `verifica_ataque`, `ritmo_vertical`). Un fallo de valores o un aborto por `SCRIPT ERROR` puede quedar como exit 0 (o colgarse), como demuestra el hallazgo 2. | `parry_bloqueo` sale 0 con tres expectativas incumplidas; `aceleracion`/`bloqueo` abortaban con `null` y `--quit-after` devolvía 0. |
| 9 | OK | `scripts/componentes/controlador_combate.gd` (tinte); `scripts/enemigo.gd:284`; `hoja_ruta.md:865` | El aviso de parry **no se ha perdido**: `scripts/aviso_parry.gd` se eliminó y ya no hay ninguna referencia; la señal es ahora el tinte azul del atacante (`senal_parry_visual`), con entrada/salida suavizada, veto por instancia/arquetipo (`senal_parry`) y restauración exacta del color. Está documentado y probado. | Sin coincidencias de `aviso_parry` en código; `parry_ventana_enemigo.gd:89-179` y `parry_ventana_tiempo.gd:135-172` comprueban la señal, el tinte y el apagado; ambos pasan. |
| 10 | OK | `definiciones/warrok.tres:31-32,54-55,77-78`; `scenes/warrok*.tscn:21-23,29-31` | Las ventanas de parry nuevas son coherentes con las legacy: el impacto real es `anticipacion` (0.50/0.60/0.45 s, porque `Cuerpo3D` usa ventanas estándar, no fracciones), y las ventanas resueltas salen `[0.42,0.50]`, `[0.54,0.60]`, `[0.38,0.45]`, es decir 0.08/0.06/0.07 s antes del contacto, los mismos valores que `ventana_parry`. | Script temporal contra `warrok_enemigo.tscn`: `tiempo_impacto` = 0.5/0.6/0.45; `ventana_parry` = los rangos anteriores; `parry_ventana_tiempo` y `parry_ventana_enemigo` pasan. |
| 11 | OK | `scripts/panel/panel_vivo.gd:20`; `project.godot` | El autoload `PanelVivo` no arranca el servidor en headless (`DisplayServer.get_name() == "headless"`) ni en release; los tests no abren el puerto 8787. `tests/panel_vivo.gd` pasa. | `godot --headless ... --quit` sin “Panel de Mitologika” y sin errores de puerto; `panel_vivo: OK`. |
| 12 | OK | Todo el repo | Sin `.uid` huérfanos y sin rutas `res://` rotas: los `.uid` de scripts, escenas y tests tienen dueño, y todas las referencias `path="res://..."` de `.tscn`/`.tres`/`.gd` existen. | Barrido recursivo: `uid huérfanos = 0`, `refs rotas = 0`. |

## Tests

Los 88 tests se ejecutaron con `godot --headless --path . --script tests/<x>.gd`.
Los cinco tests de captura (`captura_ataque`, `combate`, `invocacion`,
`rayo_dano`, `rayo_iman`) no se pueden verificar en headless porque esperan
`RenderingServer.frame_post_draw`; se excluyen, como indica el encargo.

| Test / grupo | Resultado | Notas |
|---|---|---|
| 33 tests sin `Mundo/Enemigo` (arissa, IA 8.2, paneles, HUD, cámara, luna, oclusión, sparring, warrok, stamina, fijado, parry_ventana_tiempo…) | 32 OK, 1 BLOQUEANTE | El único fallo es `ia_variedad_ataques` (se cuelga por el argumento `dist`, hallazgo 1). El resto pasa con sus valores: `ia_navegacion`, `ia_atasco`, `ia_patrulla`, `ia_poise`, `ia_grupo_tokens`, `ia_spacing`, `ia_leash`, `ia_bloqueo`, `ia_esquiva`, `ia_compatibilidad`, `ia_alerta_aliados`, `combos`, `sparring`, `sparring_estatico`, `warrok`, `stamina`, `stamina_guardia`, `panel_vivo`, `ual1_ia`, `fijado_alerta`, `fijado_relevo`, `arissa_asset`, etc. |
| 49 tests con `Warrok2`/`Enemigo` no-captura, en una copia temporal con el nodo unificado | 48 OK, 1 fallo silencioso | Se ejecutaron en una copia fuera del repo para aislar el bloqueo de nombre. Todos pasan (`aceleracion`, `agacharse`, `arbol_animacion`, `ataques_fijos`, `bloqueo`, `colisiones`, `combo`, `dano_combo`, `fijado_stick`, `ia_persecucion`, `maquina_estados`, `orientacion`, `parry`, `stamina_defensa`, `tercer_golpe`, etc.), salvo `parry_bloqueo`, que solo falla por no girar al enemigo (hallazgo 2). Con ese giro, también pasa. |
| `bloqueo.gd` en el repo actual (tras la migración) | OK | `ps=96.8` (16 mitigado), `defense_walk`, contraataque 82. Confirma que `Mundo/Warrok2` ya resuelve. |
| `parry_bloqueo.gd` en el repo actual | FALLO silencioso | Imprime `block`, `parry`, luego `parry`/`attack`/`ps=100` y `parry` donde espera `levantarse`; exit 0. |
| `ia_variedad_ataques.gd` en el repo actual | BLOQUEANTE | `SCRIPT ERROR ... Expected 1 argument(s)`; sin `quit()` se queda vivo. |
| 5 tests de captura | No verificables | `frame_post_draw` en headless; no se interpretan como fallo. |
| `godot --headless --path . --quit` | OK | Exit 0; solo los 7 avisos de `estocada` (hallazgo 4). |

Los tests que solo imprimen se revisaron por valores, no solo por código de
salida. `pocima` (30→100), `rayo_carga` (100/180 y 77/162), `ritmo_vertical`
(29.2/15.3), `verifica_ataque`, `efectos_luna` y `oclusion` son coherentes.

## Limpieza de huérfanos

| Archivo | Motivo | Acción |
|---|---|---|
| `tests/_tmp_desatasco.gd` | Temporal; presente en la foto de las 22:38, ausente a las 22:46 | **No borrado por el auditor** (ya no existía). Sin acción. |
| `tests/_tmp_desatasco.gd.uid` | Ídem | **No borrado por el auditor** (ya no existía). Sin acción. |
| `assets/Dodging Back.fbx`, `assets/Dodging Back_0..2.png` (+ `.import`) | Arte sin referencias; el pipeline usa `assets/moves/Brute/Standing Dodge *.fbx` | Conservado (DEUDA; arte intocable) |
| `definiciones/sparring.tres`, `definiciones/enemigo.tres`, `definiciones/ia/sparring.tres` | Fichas legacy sin referencias, contradicen `hoja_ruta.md:915` | Conservado (DEUDA; el encargo prohíbe borrar `.tres`) |
| `assets/moves/.gdignore` | Necesario para que `.gitignore` ignore el set de moves; está sin trackear | Conservado; recomendar `git add` |
| `.uid` huérfanos | Barrido global | Ninguno; nada borrado |

No se modificó ningún código, escena, recurso ni configuración. No se tocó el
índice de git.

## Estado del roadmap

- **Combate (fases 1–7):** vigente. El combo de Warrok, el parry por ataque, el
  bloqueo/esquiva y la señal por tinte coinciden con `hoja_ruta.md` (sección de
  parry, línea 865) y con los tests. El aviso en anillo ya no existe y la
  documentación lo refleja; la eliminación de `scripts/aviso_parry.gd` es
  correcta.
- **IA 8.2 (navegación y movimiento táctico):** implementada según
  `roadmap_ia_enemiga.md` (sección «Estado: ✅ hecha»): `NavegacionEnemigo`,
  `CapaNavegacion` con `navegacion.png` del pipeline, `MovimientoTacticoIA`,
  patrulla, leash, guardia, esquiva y coordinación de grupo. Los tests de IA
  pasan, incluida la persecución real con Warrok. Siguiente: 8.3.
- **Warrok como ficha única:** escena, generador, tests y hoja de ruta ya usan
  `Mundo/Warrok2`; `Mundo/Enemigo` solo sobrevive como fallback en 9 tests.
  Queda la contradicción de las tres fichas legacy (hallazgo 5).
- **Optimización:** `roadmap_optimizacion.md` y los informes de rendimiento
  están presentes; no se auditó el detalle de las mediciones (fuera del alcance
  de esta pasada). `tests/oclusion.gd` y `tests/efectos_luna.gd` pasan.
- **Arissa/UAL1:** el asset de Arissa importa y su test pasa; UAL1 tiene ficha,
  IA y escena listas para arrastrar, usadas por `ual1_ia`/`panel_vivo`, como
  documenta la hoja de ruta. Sin uso jugable todavía, es lo esperado.

## Recomendaciones

1. **Arreglar `ia_variedad_ataques`** (prioridad 1): pasar `dist` a
   `_elegir_ataque`/`_lanzar_ataque` o darle un valor por defecto (`INF`) en
   `Enemigo`. Es lo único que cuelga la suite.
2. **Arreglar `parry_bloqueo`**: añadir
   `enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))`
   tras colocarlo, y convertir los `print` en `_check` con `quit(1)`.
3. **Cerrar la deuda de las fichas legacy**: borrar (o mover a `legacy/` y
   documentar) `sparring.tres`, `enemigo.tres` e `ia/sparring.tres`, o
   corregir `hoja_ruta.md:915`. Hoy el panel las ofrece como si fueran datos
   vivos.
4. **Gatear `_crear_estocada()`** por la jerarquía real del modelo (o por
   `_staff`/tipo de cuerpo) para eliminar los 7 avisos por arranque.
5. **Añadir `assets/moves/.gdignore`** al índice y decidir qué hacer con
   `Dodging Back*` y `warrok.blend1` (DEUDA de arte, no borrar sin permiso).
6. **Repetir la suite con el árbol quieto** y anotar el hash del diff; esta
   pasada convivió con la migración `Mundo/Enemigo` → `Mundo/Warrok2`.
