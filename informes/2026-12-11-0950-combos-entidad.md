# Auditoría — Combos como entidad (`DefinicionCombo`, Doble Tajo y Salto)

- Fecha: 2026-12-11 09:50
- Commit auditado: `a95335a` — «Combos como entidad: DefinicionCombo y Doble Tajo y Salto» (HEAD)
- Alcance: el commit citado; `scripts/definiciones/definicion_combo.gd`,
  `scripts/definiciones/definicion_personaje.gd`,
  `scripts/componentes/controlador_combate.gd`,
  `scripts/componentes/controlador_animacion.gd`,
  `scripts/personaje.gd`, `definiciones/abade.tres`, `definiciones/enemigo.tres`,
  `tests/combos.gd`, `tests/combo.gd` y la sección «Combos como entidades» de
  `hoja_ruta.md`. Prueba de humo: no se audita el resto del proyecto.

> **Nota de estado del árbol.** `a95335a` es HEAD, pero el árbol de trabajo no
> está limpio: `hoja_ruta.md`, `scripts/jugador.gd` y `scripts/personaje.gd`
> tienen cambios sin commitear (fase 4.2, buffer de pulsaciones). Los tests se
> han ejecutado sobre el **árbol de trabajo**, no sobre el commit puro. Las
> secciones y archivos de este commit no están afectados por ese diff: el
> cambio pendiente en `hoja_ruta.md` solo añade la sección 4.2 y actualiza el
> índice de fases, sin tocar «Combos como entidades».

## Resumen

El commit está sano: el proyecto carga sin errores, `tests/combos.gd` y
`tests/combo.gd` pasan completos y la migración de `abade.tres` a
`combos` + `combo_inicial` conserva los tres ataques, sus tiempos y el UID del
script. La sección «Combos como entidades» describe correctamente lo
implementado, salvo que no advierte de dos matices reales: `entrada` aún no lo
lee nadie y `recuperacion_final` no tiene efecto en un combo con ventanas
estándar (el del héroe). El riesgo principal para el siguiente trabajo (4.3,
ventanas de encadenamiento) es que `reiniciar()` borra el combo seleccionado,
así que la selección no sobrevive a un golpe, aturdimiento o muerte.

## Hallazgos

| # | Severidad | Archivo:línea | Hallazgo | Evidencia |
|---|---|---|---|---|
| 1 | RIESGO | `scripts/componentes/controlador_combate.gd:379-382` (y `:344-347`) | `reiniciar()` pone `combo_def = null`, e `interrumpir()` llama a `reiniciar()`. Un combo elegido con `seleccionar_combo()` se pierde en el primer golpe, aturdimiento, muerte o revivir, y `combo_actual_id()` vuelve al id por defecto sin avisar. Con un solo combo es invisible; con dos (4.3+) es una trampa. | `interrumpir()` → `reiniciar()`; `combo_actual()` (`:43-51`) recae en `combo_por_defecto()`. `tests/combos.gd` no cubre la persistencia tras interrupción. |
| 2 | RIESGO | `definiciones/abade.tres:61` + `scripts/definiciones/definicion_combo.gd:17-18` | El combo declara `entrada = "atacar"`, pero ningún script lee `DefinicionCombo.entrada` (grep: solo aparece en el propio script y en el `.tres`). Además `"atacar"` no está en `project.godot`: la registra en tiempo de ejecución `Jugador` (`scripts/jugador.gd:17`), así que un cerebro que no sea `Jugador` no tendría esa acción. | `grep -rn "\.entrada\b"` sin consumidores; `project.godot` no tiene sección `[input]` con `atacar`. `definicion_combo.gd:9-11` lo reconoce como futuro, `hoja_ruta.md:721-735` no. |
| 3 | RIESGO | `scripts/definiciones/definicion_personaje.gd:33,52-59` | `combos` es `Array` sin tipar: el inspector admite cualquier recurso y `combos[0] as DefinicionCombo` devuelve `null` si el primero no es un `DefinicionCombo`, cayendo en silencio al combo legado (o a «sin combo») aunque hubiera combos válidos detrás. | `combo_por_id()` filtra por tipo (`:44-48`) pero `combo_por_defecto()` no valida el primero. |
| 4 | RIESGO | `scripts/componentes/controlador_combate.gd:73-86` | `empezar_combo()` asigna `combo_def` **antes** de saber si `empezar_ataque(1)` puede ejecutarse (estado o animación). Si falla, devuelve `false` pero deja el controlador apuntando a otro combo sin ataque en curso. | `:84` `combo_def = c`; `:85-86` `empezar_ataque(1)` y `return ataque_actual == 1` sin revertir. |
| 5 | RIESGO | `scripts/definiciones/definicion_combo.gd:21-23` + `scripts/componentes/controlador_combate.gd:308-323` | `recuperacion_final` se documenta como «recuperación final propia del combo», pero en `terminar_golpe()` solo se aplica a ataques **sin** ventanas estándar. El combo del héroe usa ventanas estándar, así que el campo es inerte hoy y la hoja de ruta no lo dice en su sección de combos (sí en el header del script). | `:311-314` `rec = 0.0` si `usa_ventanas()`; `abade.tres:26-47` (los tres ataques tienen `anticipacion`/`activo`). |
| 6 | RIESGO | `scripts/componentes/controlador_combate.gd:90-97,112-126` | `total_combo()` mantiene el respaldo histórico `return 3`. Con el nuevo contrato, un `DefinicionCombo` con `ataques` vacío (posible desde el inspector) no da error: `combo_actual()` devuelve `null` y se generan tres ataques sintéticos con los valores por defecto del personaje. Antes ese respaldo solo cubría personajes sin datos; ahora «combo mal configurado» es un caso nuevo. | `combo_actual()` exige `total() > 0` (`:44`), luego `total_combo()` cae en el legado y, si es 0, en `3`; `ataque_por_indice()` fabrica las definiciones en `:112-126`. |
| 7 | DEUDA | `tests/combos.gd:37-46` + `hoja_ruta.md:735` | El test de «no comparten el daño» es tautológico: duplica a mano con `duplicate(true)` y comprueba que la copia no comparte. Pasaría igual aunque `abade.tres` tuviera subrecursos compartidos. La hoja de ruta afirma que el test «comprueba que una copia de un combo no comparte el daño», lo que sobrevalora lo que protege. | `copia.ataques.append((a as DefinicionAtaque).duplicate(true))` y acto seguido se comprueba que el original no cambió. |
| 8 | DEUDA | `scripts/componentes/controlador_combate.gd:55-86`, `scripts/personaje.gd:650-656` | `empezar_combo`, `seleccionar_combo`, `combo_actual_id`, `_empezar_combo` y `_seleccionar_combo` no tienen ningún consumidor en el juego: solo los llama `tests/combos.gd`. Es API preparada (la hoja de ruta lo enmarca como ampliación), pero hoy es código muerto y sin uso real que valide el flujo completo. | `grep` de los cinco nombres fuera de tests: solo definiciones y wrappers. |
| 9 | DEUDA | `hoja_ruta.md:769` | La receta «Para crear un personaje nuevo: duplicar un `.tres` y cambiar … combo y magias» sigue hablando solo de `combo`; ahora la ficha tiene `combos` + `combo_inicial` (y `combo` es legado). | `definicion_personaje.gd:30-40`. |
| 10 | DEUDA | `scripts/definiciones/definicion_personaje.gd:78-99` | `ataque()` y `total_combo()` de la ficha solo ven el combo por defecto. Cualquier HUD o herramienta que quiera enumerar todos los combates debe usar `combos`/`todos_los_ataques()`; no está indicado en el sitio donde se declaran. | `ataque()` delega en `combo_por_defecto()`; `todos_los_ataques()` (`:62-75`) es el único que recorre todos. |
| 11 | OK | `definiciones/abade.tres` | Migración completa y coherente: `combo` legado desaparece del héroe, `combos = [Resource_combo_tajo]`, `combo_inicial = "doble_tajo_y_salto"`, y el UID del ext_resource (`uid://cqvudpnjch8sj`) coincide con `scripts/definiciones/definicion_combo.gd.uid`. El enemigo conserva `combo = [Resource_c6x8o]` y no declara `combos`. | `abade.tres:118-119`, `enemigo.tres` final; `tests/combos.gd` lo verifica (16 OK). |
| 12 | OK | `hoja_ruta.md:703-707` | La tabla de tiempos de los tres golpes coincide exactamente con `abade.tres`: 0.35/0.10/0.15/0.60, 0.30/0.12/0.30/0.72 y 0.45/0.12/0.55/1.12; el orden del array es `attack → attack2 → attack3` y el remate lleva `onda = true`. | `abade.tres:24-47` frente a la tabla de la hoja de ruta. |
| 13 | OK | `scripts/componentes/controlador_animacion.gd:248-256` | El registro de velocidades pasa de iterar el combo por índice a `todos_los_ataques()`. Para el héroe y el enemigo el resultado es idéntico (mismos tres / un ataque), y deja preparado el registro de combos adicionales. `tests/arbol_animacion.gd` sigue cuadrando. | Diff del commit; salida del test sin desviaciones respecto a los valores «esperado». |
| 14 | OK | Higiene del commit | No hay `.uid` huérfanos en `definiciones/` ni `scripts/definiciones/`; `tests/combos.gd.uid` acompaña a su script; ninguna referencia `res://` rota en los recursos tocados; los archivos del commit no tienen cambios sin commitear (el árbol sucio es de 4.2). | `git status --short definiciones scripts/definiciones …` vacío; comprobación de huérfanos sin resultados. |
| 15 | OK | `hoja_ruta.md:356-358,370` | El diagrama de componentes y la lista de `scripts/definiciones/` mencionan ya `DefinicionCombo` y el «combo activo», coherente con el código. | `hoja_ruta.md` frente a `controlador_combate.gd:39-57`. |

## Tests

| Test | Resultado | Notas |
|---|---|---|
| `tests/combos.gd` | OK (exit 0) | 16 líneas `OK:`, ninguna línea `esperado` ni `FALLO`. Cubre combo declarado, id/nombre/entrada, tres golpes, combo por defecto, `empezar_combo`, `combo_actual_id`, copia sin daño compartido, `seleccionar_combo`, `total_combo`/`ataque_por_indice` sobre el combo activo y el legado del enemigo. |
| `tests/combo.gd` | OK (exit 0) | 15 líneas `OK:`, ninguna `esperado`. Combo 1→2→3, daño único por golpe + onda, sin pulsar no encadena, pulsación en recuperación, interrupción que limpia la cola y reinicio. |
| `tests/arbol_animacion.gd` (extra, por el cambio en `controlador_animacion.gd`) | OK (exit 0) | Todos los valores impresos coinciden con sus `esperado` (`existe/activo/ap_activo`, entradas, idle/walk, rodar, retener, exportar). |
| Carga del proyecto (`godot --headless --quit`) | OK (exit 0) | Sin errores de parseo ni recursos rotos. |

## Estado del roadmap

- Fase 4.1 («Ataque doble y triple») sigue vigente y ahora se apoya en
  `DefinicionCombo`: la sección de 4.1 y la de «Combos como entidades» son
  coherentes con el código y con `abade.tres`.
- «Combos como entidades (implementado; ampliación futura)» es correcta en lo
  esencial (campos, `combos`/`combo_inicial`, legado, API y test). Le faltan dos
  avisos: `entrada` no lo consume nadie y `recuperacion_final` no afecta a
  combos con ventanas estándar. La frase sobre lo que comprueba el test
  sobrevalora la prueba (hallazgo 7).
- La lista de fases del árbol de trabajo ya marca 4.2 ✅ y 4.3 como siguiente;
  eso pertenece a cambios sin commitear y no contradice este commit.
- La receta «cómo crear un personaje» (línea 769) es el único punto claramente
  desactualizado por este commit: debe hablar de `combos` y `combo_inicial`.

## Recomendaciones

1. Decidir si `seleccionar_combo()` debe sobrevivir a `reiniciar()`: o se
   conserva el combo elegido (y `reiniciar()` no lo borra), o se documenta que
   la selección es de un solo ataque. Antes de 4.3, añadir un test de
   persistencia tras `interrumpir()`.
2. Añadir a la sección de combos de la hoja de ruta las dos salvedades:
   `entrada` es solo declarativa y `recuperacion_final` no aplica a combos con
   ventanas estándar.
3. Tipar `combos: Array[DefinicionCombo]` y `ataques: Array[DefinicionAtaque]`
   (reserializando los `.tres` desde el editor) o, como mínimo, validar en
   `combo_por_defecto()` que `combos[0]` sea un `DefinicionCombo` y registrar un
   aviso si un combo no tiene ataques.
4. En `empezar_combo()`, revertir `combo_def` si `empezar_ataque(1)` no llega a
   arrancar; o comprobar el estado antes de asignarlo.
5. Reforzar `tests/combos.gd`: comprobar que los ataques de `abade.tres` no son
   el mismo objeto entre combos (comparar `get_instance_id()` de los subrecursos
   reales) en vez de duplicar a mano, o rebajar la afirmación de la hoja de ruta.
6. Actualizar la receta de personaje nuevo (línea 769) con `combos` y
   `combo_inicial`.
