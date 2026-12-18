# Mitologika — instrucciones del proyecto

Juego isométrico en **Godot 4.7** con GDScript. Escena principal:
`scenes/valle_p1.tscn`.

## Estructura

- `scripts/componentes/`: componentes del personaje (movimiento, combate,
  defensa, magia, estadísticas, objetivo, animación, entrada).
- `scripts/definiciones/`: recursos de datos (`DefinicionAtaque`,
  `DefinicionCombo`, `DefinicionMagia`, etc.).
- `scripts/efectos/`: efectos visuales desacoplados (`estela_viento.gd`,
  `onda_expansiva.gd`).
- `scenes/`, `shaders/`, `definiciones/`: escenas y recursos.
- `tests/`: pruebas ejecutables con Godot headless.
- `hoja_ruta.md`: hoja de ruta viva. Si un cambio deja obsoleta una sección,
  actualízala en el mismo trabajo.

## Héroe (`heroe`)

El héroe es **Artzai** (`scenes/artzai.tscn`, `scripts/jugador.gd`,
`definiciones/artzai.tres`). Cuando la petición trate de él —movimiento,
acciones, ataques, defensa, magia, cámara, parámetros, scripts, escena o
tests—, valora usar el agente `heroe`, que es su responsable. La decisión de
delegar queda a criterio del agente principal según el alcance. Para una sesión
larga de trabajo sobre el héroe, se puede cambiar a ese agente como principal
(Tab).

El agente `heroe` se auto-contextualiza: si arranca sin contexto, barre y audita
todo lo del Artzai desde el código (escena, scripts, componentes, definiciones,
shaders, cámara y tests) antes de editar. No hace falta pasarle un resumen del
estado; sí conviene darle el objetivo concreto.

Si un cambio toca código compartido (`scripts/personaje.gd`,
`scripts/componentes/`), hay que comprobar que el enemigo y el sparring siguen
funcionando.

## Escenas (`escenas`)

La escena principal y jugable es `scenes/valle_p1.tscn` (el valle 3D). Las
pruebas 2D de componentes construyen su propia escena mínima con
`EscenaPrueba.escena_abierta()`. Para crear o ajustar escenas, valora usar el
agente `escenas`.

Si una escena se genera con pipeline, no edites a mano su `.tscn`: cambia las
capas o el `build.py` y regenera. Si cambias una salida, actualiza también la
escena de vuelta y `hoja_ruta.md`.

## HUD (`hud`)

El HUD de gameplay se define en `roadmap_hud_soulslike_isometrico.pdf`. Para
cualquier cambio de HUD (barras, atajos, barra de enemigo o jefe, avisos,
diálogos, pantalla de muerte), valora usar el agente `hud`. Regla: el HUD solo
escucha señales y dibuja; nunca decide lógica de combate.

## Efectos visuales (`efectos`)

Los efectos dinámicos —ondas, rayos, estelas, auras, impactos, partículas,
iluminación y temblor— son responsabilidad del agente `efectos` (lanza
`/efectos [alcance]`). Regla: un VFX decora y comunica, pero **no decide daño,
estados, objetivos ni balance**. La excepción heredada es la onda expansiva,
que ya reparte daño y está fijada por tests. Mantén la separación entre la
animación del personaje, la hitbox y el efecto; no ocultes la telegrafía
enemiga ni el aviso de parry. `scripts/efectos/`, los shaders de efectos y los
scripts de VFX son suyos; las escenas generadas y la colocación de luces son
del agente `escenas`.

## Paneles (`paneles`)

Pausa, menú principal, opciones e inventario son responsabilidad del agente
`paneles` (lanza `/paneles [alcance]`). Estilo gótico minimalista: un solo
acento dorado por pantalla, hueso y hierro sobre negro casi opaco, Cinzel como
única fuente y arte procedural de `scripts/hud/arte_hud.gd`. Los tokens viven
en un `EstiloPanel`, como `EstiloBarra` para las barras.

Como el HUD, un panel solo escucha y dibuja: emite intenciones (reanudar, salir
…) y no decide lógica de juego. La pausa tiene un único dueño
(`get_tree().paused`) y al reanudar no debe quedar entrada acumulada. No hay
sección `[input]` en `project.godot`: las acciones se registran en runtime en
`jugador.gd`, así que la pausa usa `ui_cancel`/Esc.

## IA enemiga (`ia`)

La IA de enemigos y jefes se define en `roadmap_ia_enemiga.md`. Para cualquier
cambio de percepción, navegación, spacing, selección de ataques, grupos, jefes
o parametrización por arquetipo, valora usar el agente `ia`, que es su
responsable. La IA solo decide; `Personaje` y `MaquinaEstados` ejecutan y
comprometen. Si toca código compartido (`scripts/personaje.gd`,
`scripts/componentes/`), debe comprobar que el héroe y el sparring siguen
funcionando.

## Rendimiento (`optimizacion`)

El rendimiento —arranque, carga y precarga, memoria, assets, render 2D/3D,
CPU, física y resolución— es responsabilidad del agente `optimizacion` (lanza
`/optimizar [alcance]`). Regla: **mide antes y después y no aplica cambios sin
permiso explícito**; primero propone con evidencia, ganancia esperada, coste y
riesgo. Solo escribe informes en `informes/` por su cuenta.

Nada de optimizar a costa del juego: los tiempos de combate, el Y-sort, la
oclusión, la perspectiva y el look pixel-art son intocables. Las escenas
generadas se cambian por el pipeline (`escenas`), los VFX son de `efectos` y
las opciones de calidad se exponen desde `paneles`, sin duplicar lógica. Los
presupuestos y hallazgos viven en `roadmap_optimizacion.md` e `informes/`.

## Verificación

- Un test suelto:
  `timeout 120 godot --headless --path . --script tests/<archivo>.gd`
- Suite completa:
  `for f in tests/*.gd; do echo "== $f"; timeout 120 godot --headless --path . --script "$f"; echo "exit=$?"; done`
  Ignora `tests/_tmp_*.gd`.
- Algunos tests terminan con `quit(1)` si fallan; otros solo imprimen líneas
  `OK:` y valores con `esperado`. Revisa la salida, no solo el código de salida.
- Comprueba que el proyecto carga sin errores:
  `timeout 60 godot --headless --path . --quit`

## Auditoría con `godot-tester`

Las auditorías son **siempre manuales**. El agente no se lanza por iniciativa
propia, ni al terminar un cambio ni al detectar archivos modificados.

- Lánzalo con `/auditar [alcance]`. El comando corre en segundo plano
  (`subagent: true`): la sesión principal queda libre mientras audita.
- Si no se indica alcance, audita el árbol de trabajo y los últimos commits.
- Además de auditar, **borra los ficheros huérfanos** que detecte (`.uid` sin
  dueño, scripts o recursos sin referencias, basura temporal) y deja constancia
  en el apartado "Limpieza de huérfanos" del informe. No toca el índice de git:
  las bajas aparecen como cambios del árbol de trabajo.
- Al terminar, muestra al usuario el resumen, los hallazgos graves, los
  ficheros borrados y la ruta del informe.
