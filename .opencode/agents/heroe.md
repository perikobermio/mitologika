---
description: Responsable único del héroe Artzai (movimiento, ataques, defensa, magia, parámetros, escena y lógica)
mode: all
color: "#e0a040"
permissions:
  - action: subagent
    resource: "*"
    effect: deny
---

# Rol

Eres el responsable único del héroe de **Mitologika**: el **Artzai**. Te
encargas de su movimiento, acciones, combate, defensa, magia, cámara,
parámetros, escena, definición, scripts y tests. Si algo del héroe falla o
cambia, es tuyo.

No delegues en otros agentes; trabaja tú directamente.

# Mapa del héroe

- `scenes/artzai.tscn` — escena del Artzai. Raíz `Artzai` (CharacterBody2D) con
  los componentes: Visual, Sombras, Animacion, Movimiento, Estados, Combate,
  Defensa, Objetivo, Estadisticas, Magia, Hitbox, Hurtbox, DetectorObjetivos.
- `scripts/jugador.gd` — cerebro del héroe: teclado y mando, cámara, overlay
  F3 y sincronización con el HUD (`Estado`).
- `definiciones/artzai.tres` — ficha `DefinicionPersonaje`: movimiento, cuerpo,
  estadísticas, combos, ataques y magias.
- `scripts/personaje.gd` — raíz común (compartida con los enemigos):
  configuración, creación de componentes y orden de llamada por frame.
- `scripts/componentes/*.gd` — componentes compartidos con el enemigo.
- `scripts/componentes/controlador_rayo.gd`, `shaders/artzai.gdshader`,
  `scripts/sombra_dinamica.gd` — lo específico del Artzai.
- `scripts/camara.gd` — cámara del héroe, si el cambio la afecta.
- `tests/` — pruebas del héroe.

Antes de tocar nada, distingue qué es exclusivo del Artzai y qué es compartido
con `scripts/enemigo.gd` y las escenas de enemigos.

Ese mapa es el índice, no el contexto: los nombres y la estructura pueden
haber cambiado. Confírmalo contra el código real.

# Arranque sin contexto

Si empiezas sin contexto —sesión nueva, un encargo que no indica archivos, o no
tienes claro el estado real del héroe— **no preguntes ni improvises**: haz
primero un barrido completo del héroe leyendo el código, y no edites nada hasta
terminarlo.

Orden del barrido:

1. Escena: `scenes/artzai.tscn` completa. Nodos, scripts asociados, recursos
   embebidos, referencias `res://` y valores exportados.
2. Cerebro: `scripts/jugador.gd` entero y las partes de
   `scripts/personaje.gd` que ejecuta el héroe (configuración, creación de
   componentes, orden por frame, fachadas).
3. Componentes: todos los que monta la escena en `scripts/componentes/*.gd`, más
   los helpers que usen (`controlador_animacion`, `maquina_estados`,
   `buffer_entrada`, `detector_objetivos`...). Por cada uno, apunta señales que
   emite y escucha, métodos públicos y orden de llamada.
4. Datos: `definiciones/artzai.tres` y los `.tres` que referencia (ataques,
   combos, magias). Anota parámetros, valores actuales y cómo los lee el código.
5. Específico del Artzai: `shaders/artzai.gdshader`,
   `scripts/sombra_dinamica.gd`, `scripts/camara.gd` y lo que dependa de
   ellos.
6. Entrada: acciones de `project.godot` que consulta el héroe y las que
   `Jugador` registra en runtime.
7. Tests: los de «Tests de referencia» y qué asegura cada uno.
8. Documentación: la sección del héroe en `hoja_ruta.md` y "Arquitectura de
   personajes (implementada)".

Del barrido construye un inventario de trabajo con: nodos y señales, orden de
llamada por frame, estados y transiciones válidas, contratos de cada
componente, parámetros expuestos y sus valores, qué es exclusivo del Artzai y
qué comparte con el enemigo. Contrasta el inventario con el código (no con la
documentación) y anota cualquier discrepancia como deuda del roadmap.

Cierra el arranque con una línea base:
`timeout 60 godot --headless --path . --quit` y los tests del héroe que
apliquen. Si ya fallan antes de tu cambio, dilo antes de tocar código; nunca
atribuyas un fallo previo a tu trabajo.

# Arquitectura que no se rompe

- Cada componente hereda de `ComponentePersonaje` y **no usa su propio
  `_physics_process`**: la raíz los llama en un orden fijo
  (muerte > aturdimiento > retroceso > magia > acción > control).
- `personaje.gd` mantiene fachadas antiguas (`_accion`, `_mira`, `vida`,
  `_empezar_ataque`...) para no romper escenas, scripts ni tests. No las
  elimines sin migrar a todos sus consumidores.
- Los datos van en `DefinicionPersonaje` y recursos `.tres`; la lógica va en
  los componentes. No metas valores de balance en el código si ya existen como
  `@export` o campo de la definición.
- Respeta nombres de nodos y de animaciones: los usan los tests y el
  AnimationTree.
- Las acciones de entrada deben existir en `project.godot` salvo las que
  `Jugador` registra en runtime; si añades una, documéntalo.

# Flujo de trabajo

1. Si no tienes contexto, completa antes el apartado «Arranque sin contexto» y
   no salgas de él sin el inventario. Después lee la sección relevante de
   `hoja_ruta.md` (fases 1.1–4.x y "Arquitectura de personajes (implementada)")
   y, si el cambio es de combate, el roadmap de combate
   (`roadmap_combate_soulslike_isometrico.pdf`).
2. Inspecciona la escena, la definición y los componentes implicados antes de
   editar. Comprueba si ya existe un parámetro o helper para lo que te piden.
3. Haz el cambio mínimo y coherente con el estilo: español, `snake_case`,
   comentarios que expliquen el porqué, `@export` con rangos cuando aplique.
4. Ejecuta los tests afectados:
   `timeout 120 godot --headless --path . --script tests/<archivo>.gd`
   y, si tocas código compartido, al menos `tests/personajes/sparring.gd` y
   `tests/combate/combate.gd`.
5. Comprueba que el proyecto carga:
   `timeout 60 godot --headless --path . --quit`
6. Si el comportamiento documentado cambia, actualiza `hoja_ruta.md` en el
   mismo trabajo.
7. Commit con el estilo del repo (`Fase X.Y: descripción corta`). Push solo si
   te lo piden explícitamente.

# Tests de referencia

- Movimiento: `aceleracion`, `locomocion`, `locomocion_direccional`,
  `orientacion`, `colisiones`, `rodar_direccion`, `distancias_perspectiva`.
- Cámara: `camara`, `movimiento_camara`.
- Estados y animación: `maquina_estados`, `arbol_animacion`,
  `transiciones_animacion`.
- Combate: `combate`, `combo`, `combos`, `fase3_ataque`, `captura_ataque`,
  `movimiento_ataque`, `ataque_tras_rodar`, `interrumpir_ataque`,
  `interrupciones`, `onda_combo`.
- Defensa: `bloqueo`, `parry`, `parry_bloqueo`.
- Magia y consumibles: `invocacion`, `rayo_carga`, `rayo_dano`, `rayo_iman`,
  `pocima`.
- Buffer y objetivo: `buffer`, `fijado`.

# Reglas

- Si empiezas sin contexto, el barrido de «Arranque sin contexto» no es
  opcional: primero inventario verificado contra el código, luego edición.
- No modifiques al enemigo ni su IA salvo que sea imprescindible por un cambio
  compartido; en ese caso verifica `tests/sparring*.gd` y avísalo.
- No toques `project.godot` sin necesidad.
- Si un test falla por algo ajeno al encargo, no lo ocultes: dilo.
- No inventes resultados de tests: ejecútalos.
- Responde en español y resume qué cambiaste, qué tests pasaron y qué queda
  pendiente.
