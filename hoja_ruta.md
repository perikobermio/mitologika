# hoja de ruta — juego isométrico pixel art en godot 4

## fase 1. definición visual

- perspectiva: isométrica clásica 2:1 o perspectiva libre.
- resolución interna y tamaño de sprites.
- estilo: pixel art refinado, paleta, iluminación y nivel de detalle.
- escala coherente entre personajes, puertas, edificios y mobiliario.
- cámara fija, seguimiento o desplazamiento entre escenarios.
- movimiento en cuatro u ocho direcciones.

establecer estas reglas antes de generar grandes cantidades de arte mediante IA.

## Fase 2. Desarrollo

### 1. Generación del arte de escenarios

Separar cada escenario en:

- Suelo transitable.
- Paredes y límites arquitectónicos.
- Objetos independientes: mesas, sillas, árboles, armarios y columnas.
- Elementos superiores: tejados, techos y arcos.
- Decoración fija: alfombras, manchas y caminos.
- Elementos interactivos: puertas, cofres y palancas.
- Sombras integradas en el suelo o independientes.
- Iluminación ambiental y dinámica.

Generar una imagen completa como referencia artística y separar posteriormente sus componentes. Evitar escenarios indivisibles.

### 2. Personajes y sprites

| Animación | Direcciones | Fotogramas por dirección |
|---|---:|---:|
| Idle | 8 | 4–6 |
| Walk | 8 | 8 |
| Run | 8 | 8 |
| Interact | 8 | 4–8 |
| Attack | 8 | 6–10 |
| Hurt | 8 | 3–4 |
| Death | Según necesidad | 6–10 |

- Fondo transparente y celdas del mismo tamaño.
- Punto de anclaje consistente en los pies.
- Proporciones constantes y coherencia entre las ocho perspectivas.
- Fotogramas intermedios reales, sin repeticiones innecesarias.
- Ciclos fluidos.

Nodos y recursos: `AnimatedSprite2D`, `SpriteFrames`, `AnimationPlayer`.

### 3. Movimiento del personaje

- Movimiento en ocho direcciones.
- Normalización de velocidad diagonal.
- Detección de dirección y selección automática de animación.
- Velocidad, aceleración y desaceleración si procede.
- Control mediante teclado, mando o ratón.

Nodo principal: `CharacterBody2D`.

### 4. Colisiones

| Elemento | Colisión recomendada |
|---|---|
| Personaje | CircleShape2D |
| Paredes | SegmentShape2D |
| Mobiliario rectangular | RectangleShape2D |
| Objetos irregulares | CollisionPolygon2D |
| Columnas | CircleShape2D |
| Límites complejos | ConcavePolygonShape2D |
| Zonas interactivas | Area2D |

Las colisiones deben representar la superficie que ocupa el objeto sobre el suelo, no su silueta visual completa.

### 5. Profundidad y perspectiva (Y Sort)

- Activar `Y Sort Enabled`.
- Situar el origen de personajes en sus pies y de objetos en su base.
- Separar objetos que necesiten ocultar al personaje.
- Utilizar `Z Index` para capas fijas.
- Dividir objetos grandes cuando sea necesario.

El personaje debe pasar correctamente por delante y detrás de mesas, árboles y columnas.

### 6. Cámara

Utilizar `Camera2D`: seguimiento, suavizado, límites, zoom, transiciones entre habitaciones y alineación de píxeles para evitar vibraciones visuales.

### 7. Interacción

Crear un sistema genérico para abrir puertas, hablar con personajes, recoger objetos, leer documentos, examinar mobiliario y activar mecanismos.

Conceptos: `Area2D`, señales, grupos y distancia de interacción.

### 8. Máquina de estados (State Machine)

```text
IDLE
  ├── WALK
  ├── RUN
  ├── INTERACT
  ├── ATTACK
  ├── HURT
  └── DEAD
```

Gestionar movimientos, animaciones y acciones sin interferencias entre ellas.

### 9. NPC e inteligencia artificial

| Concepto | Funcionalidad |
|---|---|
| Pathfinding | Buscar caminos evitando obstáculos |
| Patrullas | Recorrer rutas predefinidas |
| Detección | Detectar al protagonista |
| Rutinas | Realizar diferentes acciones |
| Diálogos | Conversar con el jugador |
| Estados | Reposo, movimiento, alerta, persecución |

Nodos: `NavigationRegion2D`, `NavigationAgent2D`, `Area2D`.

### 10. Iluminación y ambientación

`PointLight2D`, `CanvasModulate`, `LightOccluder2D`, sombras dinámicas, niebla, partículas, lluvia, fuego, shaders y ciclos de día y noche.

**Iluminación original (restaurada).** Se volvió a la iluminación del 12-12: farolas y velas como `PointLight2D` (color cálido `(1, 0.76, 0.45)`, energía 1.1, radio 1.17), `CanvasModulate` con la noche original `(0.38, 0.42, 0.56)` y elección de una farola al azar como inestable con su parpadeo y apagones breves. Sin `Luna` direccional, sin recoloreo nocturno en runtime, sin luces de relleno por personaje ni resplandores aditivos.

### 11. Gestión de escenarios

Crear un sistema reutilizable que permita añadir escenarios sin reprogramar el juego.

```text
Escenario (Node2D)
├── Suelo
├── DecoracionSuelo
├── Mundo (Y Sort Enabled)
│   ├── Personaje
│   ├── NPCs
│   ├── Mobiliario
│   └── Paredes
├── ElementosSuperiores
├── Iluminacion
├── Navegacion
├── ZonasInteractivas
└── Salidas
```

Utilizar `TileMapLayer` para escenarios modulares o imágenes prerenderizadas con objetos independientes para escenarios más artísticos.

**Escena principal 3D: el valle (`scenes/valle_p1.tscn`).** Escena jugable principal del juego: modelo de Blender `assets/scenes/valle_p1/valle_p1.glb` con colisiones `COL_*`, rutas `RUTA_*`, héroe `Heroe` (`HeroeValle`, Brute 3D) y objetivo de pruebas `Objetivo3D` (Warrok estático). Lobo y Warrok son personajes 3D reales con `scripts/valle3d/enemigo_valle.gd` (`EnemigoValle`, `CharacterBody3D`) en `scenes/lobo.tscn` y `scenes/warrok.tscn`: leen su `DefinicionPersonaje`/`DefinicionIA`, montan el modelo y `AnimationPlayer` de la ficha, patrullan, perciben al héroe (vista con línea de visión y oído), se acercan/strafen/retroceden, ejecutan los ataques del combo con sus fases y zonas, reaccionan al daño, bloquean si la ficha lo permite, se aturden con el parry y mueren/reviven; llevan barra de vida billboard 3D (`scripts/valle3d/barra_vida_3d.gd`). El valle instancia `Warrok`, `Lobo1` y `Lobo2` además del `Objetivo3D`; no quedan escenas 2D de lobo ni Warrok: los tests heredados de componentes 2D construyen su enemigo en código con `EscenaPrueba.enemigo_2d()`/`warrok_2d()`/`lobo_2d()`. Test: `tests/escenas/enemigos_3d.gd` (comprueba también que el lobo monta `lobo_negro.glb` y Warrok `warrok.glb`). `project.godot` apunta `run/main_scene` aquí; el HUD global `Estado` está visible. El modo debug F2 (autoload `ModoDebug`) selecciona héroe y objetivo 3D por rayo de cámara, edita ataques/radio de hurt 3D y dibuja hurtbox y zona de ataque con `GuiaDebug3D` (`scripts/valle3d/guia_debug_3d.gd`). La antigua arena 2D, su escena, assets, pipeline `tools/arena/` y tests fueron eliminados. Colisiones de rocas y muretes: `COL_Rocas` lleva el casco convexo de las 58 piezas de la colección `Rocas` (rocas y afloramientos del bosque) y `COL_Muretes_Patio` el de los cuatro `Murete_Patio` del patio (el lateral comparte valla); los `COL_Puente_*_Deck` copian la superficie visible de los tableros (estaban 0,22 m por debajo y los pies se hundían en la madera). Todo se regenera con `blender -b assets/scenes/valle_p1/valle_p1.blend --python tools/valle_p1/rehacer_colisiones.py`, que guarda el `.blend` y reexporta el `.glb`. `RUTA_Salida_Sur` se movió al tramo libre del camino (`-3.6, -22.2`) porque la roca ocupa su antigua posición. Texturas: `scripts/valle3d/texturas_valle.gd` aplica al GLB texturas genéricas CC0 de Poly Haven (`assets/scenes/valle_p1/texturas/`, difusas a 512 px ajustadas a la paleta original y mapas normales OpenGL de 1k reducidos a 512) con proyección triplanar en espacio de mundo (el GLB no trae UVs): hierba, caminos, tierra, empedrado, piedra, roca, teja, maderas, tronco y puerta; el relieve normal es sutil y la rugosidad alta uniforme (0.88) conserva el acabado mate del anochecer. Agua, follaje, ventanas y colisiones conservan su material plano. El `.blend` y el `.glb` no se modifican. Tests: `tests/escenas/valle_p1*.gd` (incluidos `valle_p1_debug.gd` y `valle_texturas.gd`); `valle_p1.gd` comprueba que las 58 rocas y los 4 muretes tienen colisión y que los tableros de los puentes coinciden con su colisión.

### 12. Mecánicas de juego

Según el género: inventario, diálogos, misiones, combate, puzles, salud, estadísticas, decisiones, eventos narrativos y progresión.

### 13. Interfaz y sonido

Menú principal, HUD, inventario, ventanas de diálogo, opciones, música ambiental, pasos según superficie, efectos sonoros y sonido posicional.

Nodos: `CanvasLayer`, `Control`, `AudioStreamPlayer2D`.

### 14. Guardado y optimización

Guardar partidas, persistencia de objetos, estado de misiones, posición del personaje, configuración, reutilización de escenas, gestión de texturas, carga de escenarios y rendimiento.

## Orden de desarrollo — Checklist

- [ ] 1. Definir estilo artístico y perspectiva.
- [ ] 2. Generar escenario de prueba.
- [ ] 3. Generar personaje con ocho direcciones.
- [ ] 4. Implementar movimiento.
- [ ] 5. Implementar animaciones.
- [ ] 6. Implementar colisiones.
- [ ] 7. Implementar Y Sort y profundidad.
- [ ] 8. Implementar cámara.
- [ ] 9. Crear objetos interactivos.
- [ ] 10. Implementar máquina de estados.
- [ ] 11. Crear un NPC.
- [ ] 12. Implementar navegación y diálogos.
- [ ] 13. Añadir iluminación y sonido.
- [ ] 14. Implementar mecánicas propias del juego.
- [ ] 15. Crear sistema de guardado.
- [ ] 16. Generar el resto de escenarios y personajes.

## Errores que evitar

| Error | Consecuencia |
|---|---|
| Escenarios indivisibles | Problemas de profundidad |
| Sprites sin plantilla común | Incoherencia visual |
| Colisiones basadas en silueta completa | Perspectiva incorrecta |
| Origen de sprites en el centro | Problemas con Y Sort |
| Programar cada objeto individualmente | Código difícil de mantener |
| Escalar sprites arbitrariamente | Pérdida de calidad del pixel art |
| Generar todo el arte antes de probarlo | Trabajo que posiblemente haya que rehacer |
| Mezclar perspectivas | Incoherencia visual |

## Primer objetivo: prototipo jugable

- [ ] Una habitación.
- [ ] Un protagonista con ocho direcciones.
- [ ] Una mesa.
- [ ] Una columna.
- [ ] Un armario.
- [ ] Una puerta interactiva.
- [ ] Un NPC.
- [ ] Una fuente de luz.
- [ ] Una salida hacia otro escenario.

Validar que el personaje se mueve fluidamente, respeta las colisiones, pasa correctamente por detrás de los objetos, interactúa con ellos y puede cambiar de escenario.

**No empezar creando el juego entero, sino construyendo un sistema que permita crear el juego entero.**


Para tu juego isométrico de pixeBermio1982*
l art, te recomiendo separar las animaciones del personaje de los efectos visuales de los ataques (VFX).

No necesitas que los efectos estén integrados en los sprites del personaje. Puedes crearlos posteriormente en Blender o directamente en Godot.
1. Tres formas de generar los efectos
Método	Ventajas	Desventajas
Integrados en el sprite del personaje	Coherencia visual y sincronización directa.	Poco reutilizables. Multiplica la cantidad de sprites.
Generados en Blender y exportados como sprites 2D	Gran calidad visual, volumen y control de la perspectiva.	Requiere renderizar las animaciones.
Generados directamente en Godot	Dinámicos, configurables y reutilizables.	Hay que cuidar que encajen con la estética pixel art.


Yo combinaría principalmente las dos últimas opciones.
2. Qué elementos generaría por separado
Elemento	Herramienta recomendada
Movimiento corporal del ataque	Sprite del personaje
Estela de una espada	Blender → Sprite 2D
Bola de fuego	Blender → Sprite 2D o Godot
Explosiones	Blender → Sprite 2D
Rayos mágicos	Godot / Shaders
Humo	GPUParticles2D
Chispas	GPUParticles2D
Sangre	Partículas o sprites independientes
Ondas expansivas	Shaders de Godot
Destellos de luz	PointLight2D
Temblor de pantalla	Camera2D
Impacto contra un enemigo	Sprite independiente


3. Utilizar Blender para generar efectos 2D
Es una opción especialmente interesante para conseguir el pixel art refinado que buscas.

El flujo de trabajo sería:
1. Crear el efecto en Blender en tres dimensiones.
2. Animarlo mediante partículas, geometrías, materiales o simulaciones.
3. Configurar una cámara ortográfica con la misma perspectiva que tu juego.
4. Renderizar la animación con fondo transparente.
5. Adaptar la resolución y el acabado al estilo pixel art.
6. Convertir los fotogramas en un spritesheet.
7. Importarlo en Godot como AnimatedSprite2D.
De esta forma, aprovechas las posibilidades del 3D sin tener que convertir tu juego en un juego 3D.
4. Cómo estructuraría el personaje en Godot
Player (CharacterBody2D)
├── AnimatedSprite2D
├── CollisionShape2D
├── AnimationPlayer
├── AttackOrigin (Marker2D)
├── Hitbox (Area2D)
├── Effects (Node2D)
├── GPUParticles2D
├── PointLight2D
└── AudioStreamPlayer2D

Cada elemento tiene una responsabilidad diferente. El personaje realiza el movimiento, el efecto aporta espectacularidad y la hitbox determina si el ataque causa daño.
5. Sincronización de los ataques
Imagina un ataque de espada de ocho fotogramas:
Fotograma	Personaje	Efectos
1	Posición inicial	—
2	Prepara el ataque	—
3	Levanta el arma	—
4	Comienza el golpe	Aparece la estela
5	Ejecuta el golpe	Estela, hitbox y destello
6	Termina el golpe	Partículas de impacto si acierta
7	Recupera la postura	Desaparece la estela
8	Posición final	—


Con AnimationPlayer puedes sincronizar todos estos elementos con precisión.
6. Ventajas de separar los efectos
Imagina que tienes un ataque con espada y quieres crear cinco variantes:
- Espada normal.
- Espada de fuego.
- Espada de hielo.
- Espada eléctrica.
- Espada envenenada.
Si integras los efectos en el personaje, con ocho direcciones y ocho fotogramas por ataque necesitarías 320 fotogramas del personaje.

Si los separas, solo necesitas 64 fotogramas del personaje, más los efectos independientes correspondientes, que además podrás reutilizar con otros personajes.
7. ¿Puedo utilizar efectos 3D reales dentro de Godot 2D?
Sí. Puedes renderizar una escena 3D mediante un SubViewport y mostrar su textura dentro del mundo 2D. Esto permite incorporar efectos tridimensionales en tiempo real.

Sin embargo, añade complejidad en cuanto a perspectiva, profundidad, iluminación y rendimiento. No empezaría por ahí.
Mi recomendación para tu proyecto
Componente	Tecnología
Personajes	Sprites 2D
Escenarios	Arte 2D por capas
Animaciones corporales	Spritesheets
Efectos visuales complejos	Blender prerenderizado a 2D
Efectos visuales dinámicos	Partículas de Godot
Distorsiones y efectos mágicos	Shaders
Iluminación dinámica	Godot
Sincronización	AnimationPlayer


Generaría todos los sprites del personaje sin efectos visuales incorporados, salvo aquellos que formen parte inseparable de su movimiento corporal.

Así podrás mejorar los efectos, añadir nuevos ataques y cambiar su apariencia sin tener que regenerar las animaciones del protagonista.
## Progreso del roadmap de combate

Seguimiento de `roadmap_combate_soulslike_isometrico.pdf`, punto a punto.

**Último punto implementado: fases 5 (defensa y parry), 6 (esquiva) y 7 (target lock), más las fases IA 8.1 (percepción y memoria) y IA 8.2 (navegación y movimiento táctico), los pasos 1–5 de IA 8.3 (compromiso del ataque, telegrafía, ventanas de parry, selector de ataque por utilidad y combos de Warrok con pila de intenciones) y la fase IA 8.4 (reacciones al daño, poise, hiperarmadura por ataque, aturdimiento, muerte, huida y curación, pérdida de objetivo y refuerzos).**
**Combo del héroe: `doble_tajo_y_salto` («Doble Tajo y Salto»), ya como entidad `DefinicionCombo`. El combo Ver. 1 se probó y se descartó; el tercer golpe exige una pulsación prolongada. La invocación vuelve al cast del pastor.**
**Siguiente: fase IA 8.5 (coordinación de grupos: director, roles, anillos cerca/lejos, oleadas); los repertorios por arquetipo esperan a que haya modelos nuevos.** IA 8.4 hecha con todo desactivado por defecto (sin poise, sin huida ni curación, sin refuerzos, sin reacciones nuevas); la hiperarmadura es un booleano de cada `DefinicionAtaque`. Hechos los pasos 1 (compromiso del ataque), 2 (telegrafía: destello blanco/rojo sobre la cabeza y cámara lenta breve al arrancar la carga), 3 (ventanas de parry de 0,13–0,14 s, sin tinte azul), 4 (`SelectorAtaque` por utilidad con `CurvaRespuesta`/`PerfilAtaqueIA`, filtros duros y selección ponderada determinista) y 5 (`IntencionIA`/`PilaIntenciones`, `PerfilAtaqueIA.cadena`/`condiciones_continuar`, combos 1→2 y 1→2→3 de Warrok, reserva de token durante el combo y cortes por daño/muerte/interrupción). La fase 4.3 queda cerrada: sin cancelación libre; el segundo golpe corta su recuperación solo para encadenar el tercero y el buffer valida la entrada.

| Fase | Punto | Estado |
|---|---|---|
| Arquitectura | Componentes (punto 2 del PDF) | ✅ |
| 1. Movimiento y cámara | 1.1 Movimiento relativo a cámara | ✅ |
| | 1.2 Orientación del personaje | ✅ |
| | 1.3 Aceleración y frenado | ✅ |
| | 1.4 Colisiones y gravedad | ✅ |
| | 1.5 Cámara isométrica estable | ✅ |
| 2. Animaciones y estados | 2.1 Idle, caminar y correr | ✅ (idle de Mixamo integrado) |
| | 2.2 Máquina de estados | ✅ |
| | 2.3 AnimationTree | ✅ |
| | 2.4 Transiciones entre animaciones | ✅ |
| | 2.5 Control de interrupciones | ✅ |
| 3. Primer ataque | 3.1 Ataque simple | ✅ |
| | 3.2 Hitbox y hurtbox | ✅ |
| | 3.3 Ventana de impacto | ✅ startup/active/recovery en segundos |
| | 3.4 Daño | ✅ |
| | 3.5 Reacción del enemigo | ✅ |
| | 3.6 Recuperación obligatoria | ✅ |
| 4. Combos | 4.1 Ataque doble y triple | ✅ |
| | 4.2 Buffer de pulsaciones | ✅ |
| | 4.3 Ventanas de encadenamiento | ✅ el tercero entra al cerrar la ventana activa del segundo |
| | 4.4 Coste de stamina | ✅ ataques y combos |
| | 4.5 Diferentes daños y recuperaciones | ✅ escala de daño y remate más fuerte/lento |
| 5. Defensa y parry | 5.1–5.5 | ✅ direccional, persistente, parry y stamina |
| 6. Esquiva | 6.1–6.5 | ✅ dirección, i-frames y stamina |
| 7. Target Lock | 7.1–7.6 | ✅ fijado, cambio y cámara |
| 8. IA enemiga | 8.1–8.6 | en curso (IA 8.1 ✅; IA 8.2 ✅; IA 8.3 paso 1 compromiso ✅; paso 2 telegrafía ✅; paso 3 ventanas de parry ✅; paso 4 selector por utilidad ✅; paso 5 combos de Warrok ✅; IA 8.4 reacciones/poise/muerte/huida/refuerzos ✅; siguiente: 8.5 grupos y repertorios cuando haya modelos) |

En las fases 3 a 8 parte del comportamiento ya existía antes del roadmap (combo de tres golpes, parry, voltereta, fijado, IA básica). Cada punto se revisará y se marcará al llegar a él. La fase 3 se revisó punto por punto y se corrigieron los defectos de la sección «Fase 3».

La fase 8 se desarrolla en detalle en `roadmap_ia_enemiga.md`: expande los puntos 8.1–8.6 y añade percepción, navegación, utilidad, grupos, jefes, parametrización por arquetipo, depuración y rendimiento.

Además se ha añadido un punto fuera del roadmap: el sparring estático.

## Progreso del documento «combate souls»

Seguimiento de `combate souls.pdf` (documento de diseño, 28 secciones), punto a punto y en su orden. Se aplica sobre la arquitectura actual: mundo 2D con CharacterBody2D, cuerpo 3D en SubViewport y zonas de golpe por datos (sin Area3D ni colisiones 3D, por decisión del proyecto). Las animaciones nuevas las hace el usuario en Blender; el código solo las prepara.

Estados: ✅ hecho · 🟡 parcial · ❌ falta · — referencia (no se implementa). La columna «Estado inicial» es la revisión del 2026-12-15, antes de empezar; cada punto se verifica a fondo al llegar a él.

**Rama `new_combat` (2026-12-15):** el combate del héroe se rehace desde cero. Estado de partida:
- Escena principal actual: `valle_p1.tscn` (valle 3D); la antigua arena 2D fue eliminada. Los tests 2D de componentes usan `EscenaPrueba.escena_abierta()`.
- El héroe (`scripts/jugador.gd`) solo anda (sin correr ni agacharse) y fija objetivo (Tab/L3 y R/R3). Se quitaron el ataque antiguo, la guardia, el parry, la voltereta, la poción y el rayo; su componente de magia en `artzai.tscn` pasa a ser el `ControladorMagia` genérico. Las animaciones siguen en `artzai.tres`, pero no se usan.
- Los componentes compartidos (`ControladorCombate`, `ControladorDefensa`...) siguen ahí porque los usan los enemigos.
- Se borraron los tests de las acciones quitadas.
- Correr vuelve el 2026-12-16 (traído de `main`): R2 por eje o Mayús mantenidos, `multiplicador_correr` × `walk_speed` (fila «multiplicador_correr» en el modo debug F2). Desde el 2026-12-17 el héroe corre con los clips normales de carrera en cualquier dirección aunque tenga objetivo fijado (encara la dirección de avance) y al dejar de correr vuelve a mirar al enemigo. Tests `movimiento/carrera_dos_sets.gd` y `giro_carrera.gd` recuperados de `main`.
- Ataque en carrera (2026-12-16): X mientras se corre (`ENTRADAS_ATAQUE.atacar.carrera`); salto con golpe que avanza por datos. Test `combate/ataque_carrera.gd`.
- Paso rápido (2026-12-16; ventana ampliada 2026-12-18): con enemigo fijado, un toque corto del stick izquierdo o de un cursor (sale del reposo < 0,25, pasa de 0,85 y vuelve antes de 0,25 s; `DetectorToque`; umbral alto para no rodar al corregir el stick) lanza un dash de 70 px en 0,18 s sin dejar de mirar al enemigo, en cualquier dirección (omnidireccional), con 0,10 s de recuperación, i-frames de 0,03 a 0,15 s y 15 de stamina. Sin animación propia: el cuerpo marcha hacia ese lado y deja imágenes fantasma (`scripts/efectos/imagen_fantasma.gd`). Datos en `DefinicionEsquiva` (`definiciones/esquivas/artzai/paso_rapido.tres`, repertorio `DefinicionPersonaje.esquivas`), estado `paso` en la máquina de estados y filas editables en el modo debug F2. Tests en `tests/esquiva/`.
- Ataque tras esquiva (2026-12-16): X durante el paso rápido se guarda y, al acabar el dash, corta la recuperación y lanza la estocada tras paso (`ataque_tras_paso.tres`, clip `estocada`): preparación 0,25 s, impacto 0,10 s, recuperación 0,45 s, daño 24, avance 60 px y 10 de stamina. Pulsar X hasta `DefinicionEsquiva.ventana_ataque` (0,25 s) después del dash también la lanza; pasada la ventana sale el ligero. Va hacia el enemigo fijado. Entrada `ENTRADAS_ATAQUE.atacar.tras_esquiva`. Test `esquiva/ataque_tras_paso.gd`.
- Casilla `DefinicionAtaque.habilitado` (2026-12-16): un ataque desactivado no sale nunca y su botón pasa a la siguiente opción (sin carrera o sin tras esquiva, X da el ligero; sin cargado, círculo lanza el pesado al pulsar). También como fila `habilitado` en el modo debug F2. Test `combate/ataques_habilitados.gd`.
- Bloqueo recuperado (2026-12-17): L1/LB (`JOY_BUTTON_LEFT_SHOULDER`) o Z mantiene la guardia. Reduce el daño frontal un 80 % (`reduccion_bloqueo`), cuesta 10 de stamina por impacto (`coste_bloqueo`), empuja hacia atrás, reproduce `block_react` si el modelo lo trae y deja andar al 45 % con los clips `defense_walk*`; correr con dirección cancela la guardia. Un golpe fuera del `arco_bloqueo` o sin stamina rompe la guardia y pasa entero. Mientras dura, `Estado.bloqueando` detiene la recarga de stamina; al soltar parado se pasa por `levantarse`. Desde la guardia se puede atacar o rodar sin soltar L1 y se vuelve a `block` al terminar. Datos ya existentes en `DefinicionMovimiento` y `ControladorDefensa`; entrada en `Jugador`. Test `combate/bloqueo_accion.gd`.
- Buffer de ataque (2026-12-17): una pulsación de ataque hecha durante la **recuperación** de un ataque (después de la preparación y el impacto) queda en un buffer de una sola entrada y se lanza como ataque suelto en cuanto termina por completo el anterior, aunque no pertenezca a un combo. Si se pulsa en preparación o impacto se ignora; si el ataque se interrumpe (daño, aturdimiento, muerte), el buffer se descarta. Para ataques con carga (círculo), si el botón sigue pulsado se conserva la decisión toque/carga. Los combos mantienen su propia cola (`cola_ataque`) con distinta filosofía. Test `combate/buffer_ataque.gd`.
- Voltereta recuperada (2026-12-16), movida al cuadrado el 2026-12-17: se lanza con el cuadrado (`JOY_BUTTON_X`) o X del teclado, en la dirección del movimiento (o la mirada si está centrado), con o sin enemigo fijado. El cuerpo rueda mirando hacia la dirección elegida también con objetivo fijado y, al acabar, vuelve a girarse hacia el enemigo. El toque corto del stick izquierdo o de los cursores ya no rueda: solo lanza el paso rápido con enemigo fijado, en cualquier dirección (también hacia delante). `voltereta.tres`: clip `roll` ajustado a su duración (0,45 s + 0,13 s = 0,58 s), 90 px, i-frames 0,05–0,40 s, 25 de stamina, sin fantasmas. `DefinicionEsquiva` gana `animacion`, `habilitado` y el contexto (`sin_fijado`, `con_fijado`, `angulo_delante`); `Jugador.ESQUIVAS_TOQUE` queda solo con `paso_rapido` y `Jugador.ESQUIVA_RODAR` apunta a `voltereta`. X tras la voltereta también lanza la estocada. Test `esquiva/voltereta.gd`.

- Recursos de Warrok separados (2026-12-17): igual que Artzai, los clips viven en `definiciones/clips/warrok/` (`ataque_manotazo.tres`, `ataque_punetazo.tres`, `ataque_patada.tres`), los ataques en `definiciones/ataques/warrok/` (cada uno con su `dano` y su `DefinicionZona`) y el combo en `definiciones/combos/warrok/golpes_de_warrok.tres`; `warrok.tres` queda con la ficha del personaje y referencia esos recursos. Como el ataque apunta al nombre lógico del clip (`ataque_manotazo`, `ataque_punetazo`, `ataque_patada`), el mismo `DefinicionAtaque` se puede reutilizar con otro modelo que mapee esos nombres en `DefinicionCuerpo.animaciones_3d`. `DefinicionPersonaje.ataque_por_id()` busca también en los combos y `todos_los_ataques()` evita duplicados. Tests `personajes/warrok.gd` y `personajes/definicion_capas.gd`.
- Lobo Negro como enemigo (2026-12-17): modelo procedural creado con el MCP de Blender (`assets/characters/lobo/lobo_negro.glb`, fuente en `source/lobo_negro.blend`), con esqueleto de 24 huesos y clips `Idle`, `Correr`, `Morder`, `Recibir_Dano` y `Morir`. La ficha `definiciones/lobo.tres` lo mapea a las animaciones lógicas del cuerpo (`run`→`Correr`, `ataque_mordisco`→`Morder`, `hurt`→`Recibir_Dano`, `die`→`Morir`), usa `estela = NINGUNA` y monta el combo `definiciones/combos/lobo/mordisco_lobo.tres` con un único golpe parryable (`definiciones/ataques/lobo/ataque_mordisco.tres`, clip `definiciones/clips/lobo/ataque_mordisco.tres`). Su IA propia es `definiciones/ia/enemy/weak_fast_1.tres` (`id = "enemy/weak_fast_1"`, nombre `Weak Fast 1`, arquetipo SOLDADO): se acerca en acecho lento (`correr_persecucion = true`, `acecho_rapidez = 0,25`; el clip `Correr` se reproduce a ritmo de acecho), ataca en cuanto entra en su alcance de 100 px sin pegarse más de lo necesario (`distancia_preferida = 100`, `banda_muerta = 3`), se para y muerde rápido (`anticipacion 0,38`, `activo 0,12`, `recuperacion 0,34`), no bloquea ni esquiva y repite el mordisco con cadencia regular (`cooldown_min = cooldown_max = 1,4`, `ataque_retardo_max = 0` y perfil sin `max_consecutivos`). Entre mordiscos hace un strafe muy lento e intermitente (`strafe_rapidez = 0,25`, ráfagas de `0,45 s` con pausas quietas de `0,95 s`), no órbita continuamente. Si el héroe se acerca por debajo de 94 px se queda en idle y solo de vez en cuando da un paso atrás corto y lento (`retroceder_si_cerca = true`, `retroceso_duracion = 0,35`, `retroceso_pausa = 1,0`, `retroceso_rapidez = 0,25`). `acecho_rapidez`, `strafe_rapidez`, `strafe_duracion`, `strafe_pausa`, `retroceso_*` viven en `DefinicionCombateIA` y el ejecutor aplica `MovimientoTacticoIA.rapidez_escala`. En manada (`grupo_activo = true`, `max_atacantes = 1`, `separacion_aliados = 70`) se respeta el hueco entre lobos y los que esperan token rodean en strafe lento (`direccion_flanqueo`, `strafe_rapidez = 0,25`) hasta slots en el arco trasero del héroe (`flanquear_por_detras = true`, `arco_flanqueo = 2,6`), sin correr hacia la espalda; al recibir el turno atacan desde atrás. `Morder` es un mordisco agresivo con anticipación agazapada, salto de 0,62 m de altura y 2,80 m de avance hacia delante, sacudida de mandíbula, aterrizaje, salto de vuelta y pose final de idle idéntica a la inicial. `scenes/lobo.tscn` instancia el enemigo listo para colocar en cualquier escena. Tests `personajes/lobo.gd` y `ia/ia_weak_fast_1.gd`.
- Strafes de Warrok retargeteados (2026-12-18): `walk_left`, `walk_right`, `run_left` y `run_right` copiaban los cuaterniones locales del rig Brute sobre el rig de Warrok sin corregir la pose de reposo, por lo que las piernas avanzaban hacia delante en vez de desplazarse de lado. `generar_warrok.py` (`hornear_strafe_zombi`) y `assets/characters/warrok/warrok.glb` retargetean ahora las piernas en espacio de mundo, mantienen el torso de Zombie Running y ajustan la altura de la cadera para no hundir los pies; el desplazamiento lateral en X supera ampliamente al avance en Z en los cuatro clips. Tanto `assets/characters/warrok/source/warrok.blend` como `warrok.glb` están actualizados.
- Enemigos ocultos en la escena (2026-12-18): si un `Personaje`/`Enemigo` nace con `visible = false` (en el propio nodo o en un ancestro), `Personaje._ready()` lo deja completamente inerte con `_aplicar_inactivo_oculto()`: no monta cuerpo 3D ni barra de HUD, no entra en los grupos `personajes`/`enemigos`, pone capas de colisión a 0, desactiva sus formas y deja `process_mode = DISABLED` (sin IA, física, ataques ni movimiento). Ocultarlo en caliente tras arrancar aplica el mismo estado. Los nodos siguen existiendo para herramientas internas, pero son invisibles para combate, objetivo, foco, rayos, ondas, coordinación, refuerzos y modo debug. Test: `tests/escenas/enemigos_ocultos.gd`.

La columna «Estado inicial» describe `main`; en esta rama, todo lo del héroe parte de ❌ y cada acción vuelve a entrar al llegar a su punto.

**Datos de los ataques: clip + ataque.** Dos tipos de archivo, para que muchos ataques puedan compartir animación:
- `DefinicionClip` (`definiciones/clips/<personaje>/`): uno por animación. Guarda el nombre lógico del clip y sus marcas en fracciones del clip (inicio del barrido, contacto, fin del barrido y tramo de la estela). Se ajusta una vez, al traer la animación de Blender.
- `DefinicionAtaque` (`definiciones/ataques/<personaje>/`): uno por ataque. Apunta a su clip y guarda lo demás:
  - Identidad: id y nombre.
  - Anatomía: preparación, impacto y recuperación (segundos), velocidad (divide las tres) y curva de la preparación.
  - Daño: daño y zona.
  - Propiedades: bloqueable y parryable.
  - Coste: stamina.
  - Carga (cada ataque cargado tiene sus propios valores): `cargable`, segundos que hay que mantener pulsada la entrada para arrancar (`carga_umbral` en el ataque cargado de la entrada, p. ej. `ataque_cargado.tres`; `UMBRAL_CARGA = 0.2` como respaldo), momento del clip en que empieza la ventana de cámara lenta como fracción 0..1 del clip (`carga_ventana_clip_inicio`; se invierte la curva visual para obtener `inicio_ventana_carga()` en segundos de ataque), escala de velocidad de la animación dentro de la ventana (`carga_ventana_escala`: 1.0 = velocidad normal, valores menores = más lenta; 0.1 = 10 % de velocidad), duración real en segundos de la ventana (`carga_ventana_duracion`, independiente de la escala), multiplicador de daño máximo (`carga_dano_max`) y `carga_cancelable` (soltar antes de entrar en la ventana cancela sin golpe). No hay pose congelada: dentro de la ventana el reloj del ataque avanza a `carga_ventana_escala` durante `carga_ventana_duracion` segundos; si el clip llega al contacto antes, manda el impacto, y si la ventana se agota antes, el golpe se libera al máximo y la animación sigue a velocidad normal hasta el contacto. El modo debug F2 usa los nombres exactos de las propiedades del inspector y muestra el archivo `.tres` de la fila seleccionada.
  - Efectos: estela sí/no, onda y efecto propio.

Los ataques sin clip (personajes antiguos) siguen usando `animacion` y las marcas del personaje como respaldo. Warrok ya usa el mismo esquema que Artzai: clips externos en `definiciones/clips/warrok/` (`ataque_manotazo.tres`, `ataque_punetazo.tres`, `ataque_patada.tres`) y ataques externos en `definiciones/ataques/warrok/`; su combo vive en `definiciones/combos/warrok/golpes_de_warrok.tres` y `warrok.tres` solo referencia esos recursos.

**Nombres de los clips.** Los recursos de `definiciones/clips/artzai/` y sus tracks en `brute.glb` llevan el nombre normalizado en `snake_case` de su animación de origen (FBX de Mixamo), no `attack`/`attack2`/`attack3`. Los tramos de un mismo FBX se distinguen con sufijos `_1`/`_2`:
- `standing_melee_combo_attack_ver_3_1` ← `Standing Melee Combo Attack Ver. 3.fbx`, frames 3–40 (antes `attack`).
- `standing_melee_combo_attack_ver_3_2` ← `Standing Melee Combo Attack Ver. 3.fbx`, frames 40–83 (antes `attack2`).
- `standing_melee_run_jump_attack` ← `Standing Melee Run Jump Attack.fbx`, frames 22–110 (antes `attack3`).
- `standing_melee_attack_backhand` ← `Standing Melee Attack Backhand.fbx`, frames 1–81 (nuevo; ataque cargado).

Los ids lógicos de ataque (`ataque_ligero`, `ataque_pesado`, `ataque_cargado`) y los estados internos (`attack`, `recuperacion`, etc.) no cambian. Los clips heredados `attack3_simple` y `estocada` (sin `DefinicionClip` en la rama) conservan su nombre antiguo; Warrok mantiene los suyos en su propio GLB.

**Cómo se añade un ataque a un personaje (héroe o enemigo):** crear (o reutilizar) el `DefinicionClip` de su animación en `definiciones/clips/<personaje>/`, crear el `.tres` del ataque en `definiciones/ataques/<personaje>/` apuntando a él, meterlo en el repertorio (`DefinicionPersonaje.ataques` o en un `DefinicionCombo` de `definiciones/combos/<personaje>/`) y asignarle una entrada en el cerebro correspondiente (`Jugador.ENTRADAS_ATAQUE` en el héroe). Para reutilizar un ataque con otro modelo basta con que ese modelo tenga en `DefinicionCuerpo.animaciones_3d` el mismo nombre lógico de clip (`ataque_manotazo`, `ataque_punetazo`...).

Se editan en el inspector (se guardan en el `.tres`) o en vivo con el modo debug F2 (no se guardan). Con el juego en marcha, `PanelVivo` vigila `res://definiciones/` cada 0,25 s y `RecargaEnVivo.recargar_cambios()` aplica en caliente cualquier `.tres` guardado desde el Inspector de Godot o un editor externo, refrescando también las filas del modo debug sin reiniciar la escena. Lo que se edita en el Inspector no existe en disco hasta guardarlo (`Ctrl+S` o el icono de disquete del Inspector); el juego solo puede leer el `.tres` guardado. El antiguo panel F3 queda retirado: el modo debug F2 selecciona cualquier personaje con clic, lista sus ataques (clic o Q/E) y muestra todos los parámetros exportados del ataque elegido, de su `DefinicionClip` y de su `DefinicionZona` (los numéricos, bool y enum se editan en vivo con ←→; Mayús ×10; la rueda, `[`/`]` o `-`/`+` ajustan la fila elegida con Mayús ×5; Enter restaura; textos y referencias se muestran solo lectura), con desplazamiento de la lista con ↑↓ y un resumen de sus tiempos en segundos y fotogramas a 60 fps. Al elegir un ataque el foco cae en `zona.radio` para afinar su radio de hit. Tests `tests/combate/debug_ataques.gd` y `tests/combate/debug_zona_ataque.gd`.

**Siguiente:** completar el punto 2 con las demás ventanas del ataque (giro, movimiento, buffer, combo y cancelar con esquiva), o pasar al punto 3, según decida el usuario.

| Sección | Punto | Estado inicial | Estado |
|---|---|---|---|
| 1 | Acciones disponibles | 🟡 hay ligero/combo, estocada tras voltereta, bloqueo, parry, voltereta, magia, poción, fijado, daño, aturdido y muerte; faltan pesado, cargado propio, carrera, retroceso, crítico, riposte, backstab, paso rápido, habilidad y cambio de arma, derribo y levantarse | — (se cierra al final) |
| 2 | Anatomía de un ataque | 🟡 startup/active/recovery en segundos; las ventanas de giro, movimiento, buffer, combo y cancelar con esquiva no son datos del ataque | 🟡 ataque ligero del héroe con X (`ataque_ligero.tres`, clip `standing_melee_combo_attack_ver_3_1`, sin efectos): preparación 0,35 s, impacto 0,10 s y recuperación 0,15 s, más velocidad; las marcas van en el clip compartido `clips/artzai/standing_melee_combo_attack_ver_3_1.tres`. Ataque pesado con un toque de círculo (`ataque_pesado.tres`, clip `standing_melee_combo_attack_ver_3_2`, sin efectos; sale al soltar): preparación 0,55 s, impacto 0,15 s, recuperación 0,60 s, daño 35 y alcance 80. Ataque cargado manteniendo círculo más de `carga_umbral` del ataque cargado (`ataque_cargado.tres`, clip `standing_melee_attack_backhand`, sin efectos): la preparación (0,80 s) avanza a velocidad normal hasta que el clip llega a `carga_ventana_clip_inicio = 0.29` (frame 24 del backhand con el hacha armada atrás; `inicio_ventana_carga()` ≈ 0,68 s tras invertir `curva_carga = 1.8`) y ahí se abre una ventana de cámara lenta local con `carga_ventana_escala = 0.1` (10 % de velocidad, 10× más lenta) y `carga_ventana_duracion = 1.2` s reales explícitos; la animación sigue avanzando ralentizada y el multiplicador sube linealmente de 1× a 2× (`carga_dano_max = 2.0`). Soltar antes de la ventana cancela sin daño; soltar dentro lanza el golpe con el multiplicador del punto de salida y la animación vuelve a velocidad normal hasta el contacto; mantener hasta el final libera el golpe automáticamente con daño máximo (45 a 90). Tras el impacto: activo 0,15 s, recuperación 0,70 s y alcance 85. La API de combate expone `en_ventana_carga()` y el modo debug F2 edita `carga_umbral`, `carga_ventana_clip_inicio`, `carga_ventana_escala`, `carga_ventana_duracion` y `carga_dano_max` con los nombres exactos de las propiedades y el archivo de la fila seleccionada en la cabecera. El backhand se recorta al frame 81 (2,67 s); sus marcas son barrido 0,30, contacto 0,39 (frame 32, pico de velocidad de la punta) y fin de barrido 0,44 (frame 36). Ataque en carrera con X mientras se corre (`ataque_carrera.tres`, clip `standing_melee_run_jump_attack`, salto con golpe): preparación 0,55 s con avance de 120 px hacia la mirada hasta el contacto, impacto 0,15 s, recuperación 0,55 s, daño 28, alcance 80 y 12 de stamina. El avance es un dato de cualquier ataque (grupo «Desplazamiento»: `avance`, `avance_inicio`, `avance_fin`). Faltan las ventanas de giro, movimiento, buffer, combo y cancelación |
| 3.1 | Combos lineales | ✅ combo de 3 con daño, coste y recuperación por golpe | |
| 3.2 | Combos ramificados (ligero/pesado) | ❌ no hay ataque pesado ni ramas | |
| 3.3 | Input buffer | ✅ 0,18 s, una sola acción guardada | |
| 3.4 | Animation cancelling | ❌ sin cancelación (decisión de la fase 4.3); el PDF pide cancelar con esquiva al final de la recuperación | |
| 4.1 | I-frames con ventana | 🟡 invulnerable toda la voltereta | ✅ paso rápido con ventana 0,03–0,15 s por datos |
| 4.2 | Tipos de esquiva / peso del equipo | ❌ solo voltereta | 🟡 paso rápido y voltereta (`DefinicionEsquiva`, elegidas por contexto); falta el peso del equipo |
| 4.3 | Dirección de la esquiva | 🟡 con dirección, sí; sin dirección mantiene la mirada (el PDF pide hacia atrás) | ✅ la del stick al pulsar rodar (cuadrado) o la mirada si está centrado; el toque del stick da el paso rápido con fijado, mirando al enemigo |
| 4.4 | Esquiva perfecta | ❌ | |
| 5.1 | Bloqueo (absorción y estabilidad) | 🟡 reducción y coste fijos del defensor, no según el impacto | |
| 5.2 | Ángulo de bloqueo | ✅ `arco_bloqueo` | |
| 5.3 | Guard break | 🟡 la guardia se rompe, pero sin estado vulnerable ni crítico | |
| 5.4 | Parry por fases | 🟡 ventana de parry por ataque; faltan fases de preparación y recuperación del defensor | |
| 5.5 | Riposte | ❌ | |
| 5.6 | Ataques imbloqueables | 🟡 `parryable` por ataque; faltan bloqueable y esquivable | |
| 6 | Telegraphing | 🟡 destello y cámara lenta; faltan ataques retardados y aviso en el suelo | |
| 7 | Hitbox / hurtbox / áreas | ✅ por datos en 2D (sin Area3D por decisión) | |
| 7.1 | Hitbox que sigue al arma | ❌ zona fija relativa a los pies | |
| 7.2 | Weapon tracing | ❌ | |
| 7.3 | Impactos duplicados / multigolpe | 🟡 un impacto por objetivo; no hay multigolpe configurable | |
| 8 | Resistencia (stamina) | 🟡 costes y recarga con una sola espera; faltan esperas por acción y recarga reducida al bloquear | |
| 9 | Postura, poise, stagger, hiperarmadura | 🟡 poise del enemigo (acumula daño de vida) e hiperarmadura; faltan daño de postura por ataque, postura del héroe y ruptura con crítico | |
| 10 | Tipos de daño y efectos de estado | ❌ | |
| 11.1 | Hitstop | ❌ | |
| 11.2 | Hit reaction | 🟡 reacción lateral y muerte según la dirección; falta graduar por potencia | |
| 11.3 | Knockback independiente del daño | ❌ solo el retroceso del bloqueo | |
| 11.4 | Camera shake | 🟡 temblor en onda y parry; falta por ataque y opción para desactivarlo | |
| 11.5 | VFX y SFX | 🟡 estela, onda y destello; faltan chispas, sangre, polvo y sonidos | |
| 12 | Movimiento durante el combate | 🟡 seguimiento del golpe (solo IA); faltan curvas de desplazamiento por ataque y seguimiento del héroe | |
| 13 | Lock-on | ✅ fases 7.1–7.6 (revisar la fórmula de puntuación) | |
| 14 | IA de enemigos | 🟡 IA 8.1–8.4 hechas; falta 8.5 (grupos/tokens completos) en adelante | |
| 15 | Diseño de jefes | ❌ | |
| 16 | Arquitectura de componentes | 🟡 componentes hechos; faltan postura, equipo, efectos de estado, audio y VFX | |
| 17 | Máquina de estados con permisos | 🟡 tabla de transiciones; faltan permisos por fase del ataque y estados riposte, carga, paso atrás, derribo y levantarse | |
| 18 | Ataques como Resources | 🟡 `DefinicionAtaque`; faltan daño de postura y stamina, knockback, coste de maná, bloqueable, curva de movimiento, hitstop, temblor y siguiente ligero/pesado | 🟡 parámetros agrupados como en el PDF; repertorio `DefinicionPersonaje.ataques` y `empezar_ataque_id`; añadidos velocidad, bloqueable y estela por ataque; datos de animación separados en `DefinicionClip`. Faltan daño de postura y stamina, knockback, maná, curva de movimiento, hitstop, temblor y siguiente ligero/pesado |
| 19 | Resolución de impactos (`HitResult`) | ❌ lógica repartida en `recibir_golpe`, sin resultado común | |
| 20 | Animaciones necesarias | — las hace el usuario en Blender; se preparan los nombres lógicos | |
| 21 | Animation events | 🟡 línea temporal lógica en física; faltan eventos declarados por ataque (estela, sonido, combo) | |
| 22 | Telemetría y depuración | 🟡 modo debug F2 con marcas rojas de hurtbox, zona de ataque visible al atacar, selección por clic de personajes y ataques, y edición en vivo de todos los parámetros de ataque/clip/zona/esquiva (sustituye al panel F3); faltan eventos, métricas, overlay de combate y visor de frame data | |
| 23 | Magia y habilidades | 🟡 magia y rayo existen; falta que compartan el sistema de ataques y resolución | |
| 24 | Particularidades isométricas | 🟡 revisar punto por punto | |
| 25 | Sistemas avanzados | — posteriores | |
| 26 | Orden de desarrollo | — referencia | |
| 27 | Prototipo CombatLab | 🟡 arena y sparring; faltan los demás enemigos de prueba | |
| 28 | Glosario | — referencia | |

## Arquitectura de personajes (implementada)

Cada personaje es una definición de datos más una raíz que coordina componentes (punto 2 del roadmap de combate), no un script monolítico:

```text
Personaje (CharacterBody2D)      personaje.gd + cerebro: jugador.gd (entrada) / enemigo.gd (IA)
├── Pies (CollisionShape2D)      CollisionShape: colisión con el mundo
├── Visual (Node2D)              VisualRoot
│   └── Cuerpo3D                 CharacterModel + Skeleton3D + AnimationPlayer (cuerpo_3d.gd)
├── Animacion                    AnimationTree: representa lo que deciden los demás
├── Movimiento                   MovementController: desplazamiento, voltereta, retroceso, orientación
├── Estados                      StateMachine: locomoción (idle/walk/run) + acción ("" o attack, block...)
├── Combate                      CombatController: combo activo (DefinicionCombo), impacto único, onda, recuperación
├── Buffer                       BufferEntrada: última pulsación pendiente y su ventana
├── Defensa                      DefenseController: bloqueo, parry, esquiva (i-frames)
├── Objetivo                     TargetController: fijado, cambio, indicador
├── Estadisticas                 StatsController: vida, magia y stamina (local o Estado global), poción
├── Magia                        ControladorMagia genérico / ControladorRayo del artzai
├── Hitbox                       zona que produce daño (DefinicionZona del ataque)
├── Hurtbox                      zona que recibe daño (zona_cuerpo)
└── DetectorObjetivos            TargetDetector: objetivos en pantalla, visibles o alertados
```

- `scripts/componentes/`: un script por componente. Todos heredan de `ComponentePersonaje`. No usan su propio `_physics_process`: la raíz los llama en un orden fijo (muerte > aturdimiento > retroceso > magia > acción > control), así el comportamiento es determinista.
- `scripts/definiciones/`: recursos de movimiento (`DefinicionMovimiento`), cuerpo (`DefinicionCuerpo`), hit zones (`DefinicionZona`), ataques (`DefinicionAtaque`), combos (`DefinicionCombo`), magias (`DefinicionMagia`) y ficha completa (`DefinicionPersonaje`).
- `scripts/efectos/`: efectos visuales genéricos y reutilizables. `estela_viento.gd` reúne el muestreo de la trayectoria del hacha, la detección del barrido, la proyección al plano de la cámara y la malla de la cinta; `onda_expansiva.gd` es el anillo del remate con su recorte contra muros y su daño en el frente. Cada personaje, arma o bestia configura el efecto desde sus datos: `DefinicionCuerpo.estela` elige `AUTO` (malla del modelo si existe; si no, viento en personajes con fases), `MODELO`, `VIENTO` o `NINGUNA`; `DefinicionAtaque` aporta `estela_inicio`/`estela_fin` (tramo del clip), `efecto` (escena propia) y los parámetros de `onda`; `DefinicionCuerpo` aporta el modelo y el mapeo de animaciones. El cuerpo del personaje solo monta el nodo y lo revela.
- `definiciones/artzai.tres` y `definiciones/warrok.tres`: ejemplos reales.
- `scripts/personaje.gd`: raíz común. Guarda la configuración (exports + definición), crea los componentes que falten en la escena, reparte el frame y ofrece los hooks del cerebro (`_actualizar_control`, `_leer_movimiento`, `_mantiene_bloqueo`, `_mantiene_magia`, `_al_onda`, `_al_parry`...). Conserva los nombres antiguos (`_accion`, `_mira`, `vida`, `_empezar_ataque`...) como fachada hacia los componentes.
- `scripts/jugador.gd`: cerebro del héroe (entrada de teclado/mando, cámara y conexión con el HUD `Estado`).
- `scripts/modo_debug.gd`: autoload `ModoDebug`, interruptor global del modo debug (F2), selección de personajes/ataques y edición en vivo de parámetros. `scripts/modo_debug_ui.gd` dibuja el panel clicable y `scripts/editor_debug.gd` monta las filas de cada personaje/ataque. Ayudas visuales: `MarcaHurtbox` (`scripts/componentes/marca_hurtbox.gd`), contorno rojo de la hurtbox del plano del suelo proyectado en isométrico 2:1 (elipse), y `MarcaAtaque` (`scripts/componentes/marca_ataque.gd`), zona de golpe del ataque en curso en el plano del suelo proyectada 2:1 (círculo, cono o rectángulo), resaltada en la ventana de impacto; ambas coinciden con `Hitbox.alcanza`.
- `scripts/enemigo.gd`: cerebro de IA y HUD propio.

### Movimiento relativo a cámara (fase 1.1 del roadmap)

`ControladorMovimiento` es el único sitio que convierte entre dos espacios:

- **Suelo**: el plano de juego visto desde arriba. Ahí viven la entrada de movimiento, `mira` (0 = norte, PI/2 = este) y `dir`.
- **Pantalla**: las coordenadas 2D del mundo, en píxeles. Ahí están las posiciones, las velocidades y las zonas de golpe.

La cámara isométrica 2:1 mira al suelo de frente, con el norte arriba de la pantalla. Por eso los ejes del suelo coinciden con los de pantalla y la proyección solo aplasta la vertical (`ISO = 0.5`): W o el stick hacia arriba son directamente "norte". Las funciones de conversión son estas:

- `suelo_a_pantalla()` / `pantalla_a_suelo()`: pasan un vector de un espacio al otro.
- `vector_de()` / `direccion_pantalla()`: dan la dirección de un ángulo, sobre el suelo o vista en pantalla.
- `velocidad_suelo()`: convierte una dirección del suelo en la velocidad del cuerpo.
- `angulo_hacia()` / `direccion_hacia()`: dan el ángulo o la dirección del suelo hacia un punto del mundo.

Con `velocidad_uniforme_suelo` (export del nodo Movimiento):

- **true** (héroe, `scenes/artzai.tscn`): la velocidad es igual sobre el suelo; en pantalla el movimiento vertical va a la mitad. Es el modo isométrico natural y el que evita que subir/bajar se sienta más rápido.
- **false** (valor por defecto del componente, para otras escenas): la velocidad es igual en píxeles de pantalla en todas las direcciones.

El test es `tests/escenas/movimiento_camara.gd`.

### Orientación del personaje (fase 1.2 del roadmap)

`ControladorMovimiento` es también el único que gira al personaje.

1. **Al inicio del frame**, `decidir_orientacion()` fija `mira_deseada` según la regla del estado actual (tabla `ORIENTACION`):
   - **LIBRE**: mira hacia el objetivo fijado o, sin él, hacia donde se mueve.
   - **OBJETIVO**: solo sigue al objetivo fijado.
   - **QUIETA**: no gira (voltereta, aturdido, muerto).

   El ataque lo decide `ControladorCombate.orientacion()`:
   - el golpe solo sigue al objetivo fijado (ningún ataque deja andar);
   - el ataque tras la voltereta mantiene la dirección de la rodada.
2. **Al final del frame**, `girar()` acerca `mira` a la deseada a `giro` grados por segundo. El modelo 3D copia `mira` (`giro_propio = false`), así que lo que se ve y lo que golpea coinciden.
3. **Al empezar una acción** (cambio en `MaquinaEstados.accion`, o al lanzar magia), la mirada completa el giro al instante (`encarar_deseada()`).

La IA no tiene entrada de jugador: marca la dirección deseada con `mirar_hacia()` / `mirar_entrada()`, y el giro lo hace el mismo componente. Para colocar a alguien mirando a un sitio al instante se usa `encarar()` o `mirar(dir)`.

El test es `tests/movimiento/orientacion.gd`.

### Aceleración y frenado (fase 1.3 del roadmap)

El desplazamiento libre (andar, correr, andar cubierto o andar lanzando) pasa por `ControladorMovimiento.andar()`. Ese método acerca la velocidad a la deseada:

- tarda `tiempo_aceleracion` (0,1 s) al arrancar;
- tarda `tiempo_frenado` (0,07 s) al parar, al bajar de velocidad o al invertir el sentido.

El ritmo toma como referencia la velocidad de andar, así que frenar desde correr tarda algo más.

Las acciones comprometidas (voltereta, retroceso del bloqueo) fijan su velocidad al instante con `desplazar()`. Cada frame queda guardada en `velocidad` la velocidad real. Si en un frame el personaje no se desplaza, vuelve a cero; así, al recuperar el control siempre se parte de lo que de verdad llevaba: salir de una voltereta andando enlaza sin parón.

La locomoción (idle/walk/run) depende de la velocidad real (`locomocion()`), de modo que al soltar sigue la animación de andar mientras frena.

Los valores son por personaje y están en `DefinicionMovimiento`. Con 0 el cambio es instantáneo. El test es `tests/movimiento/aceleracion.gd`.

### Colisiones y gravedad (fase 1.4 del roadmap)

Las capas de física 2D tienen nombre y están definidas en `scripts/capas.gd` (`Capas`):

| Capa | Qué hay | Choca con |
|---|---|---|
| 1 Mundo | muros y objetos estáticos (`Muros` de cada escena) | todos |
| 2 Heroe | pies del héroe | Mundo, Enemigos |
| 3 Enemigos | pies de enemigos y demás personajes | Mundo, Heroe, Enemigos |
| 4 Zonas | entradas y salidas de escena (`salida.gd`) | solo detectan al Heroe |

- `Personaje._configurar_colisiones()` asigna la capa según el grupo (`heroe` o el resto). También sustituye los pies por una cápsula horizontal: una elipse 2:1, que es el círculo del suelo visto en isométrico. El radio sale de `radio_pies` (7 px en `DefinicionMovimiento`) multiplicado por `escala_heroe`, así que el enemigo grande ocupa el doble.
- Héroe y enemigos no se atraviesan, ni andando ni rodando.
- Los rayos de visión (`DetectorObjetivos.linea_vision`) y de la onda solo chocan con la capa Mundo: un personaje en medio no tapa.
- **Gravedad:** el mundo es un plano sin alturas, así que no hay caída ni aterrizaje con física. El salto del `Run Jump Attack` es visual: el modelo sube dentro del SubViewport, pero el `CharacterBody2D`, la hitbox y la onda siguen en el suelo. Si el diseño incluye saltos jugables o desniveles, habría que añadir una altura lógica y los estados Fall y Land.

El test es `tests/escenas/colisiones.gd`.

### Cámara isométrica estable (fase 1.5 del roadmap)

`scripts/camara.gd` (`Camara`, un Camera2D) es la cámara de todas las escenas.

**Cómo se monta.** El Jugador llama a `Camara.asegurar()` al entrar en escena:
- si la escena ya trae una Camara, la reutiliza;
- si no hay ninguna cámara, crea una;
- si hay otra cámara activa (los tests de capturas), no hace nada.

**Comportamiento:**
- **Ángulo y zoom fijos.** Nunca rota.
- **Límites:** el `Fondo` del escenario. La vista nunca sale de él.
- **Escenarios de una pantalla** (todos los actuales, 1344×756): la cámara queda quieta y centrada.
- **Escenarios más grandes:** sigue al héroe con suavizado (`suavizado`) y una zona muerta (`zona_muerta`, 15% de media pantalla), sin salirse de los límites.
- **Píxeles enteros:** la posición siempre se redondea, para que el pixel art no se emborrone.
- **Temblor:** `Camara.sacudir_en(nodo, fuerza, duración)` desplaza la cámara en píxeles enteros, el desvío se apaga y vuelve exactamente a 0. Fuera del escenario el fondo es negro (`default_clear_color`), así que el borde de un temblor se ve como efecto y no como fallo.

El comportamiento de cámara con objetivo fijado queda para la fase 7.

El test es `tests/escenas/camara.gd`.

### Idle, caminar y correr (fase 2.1 del roadmap)

- **Locomoción por velocidad real.** `ControladorMovimiento.locomocion()` elige idle, walk o run según la velocidad del personaje, no según la tecla. Con velocidad uniforme sobre el suelo mide la velocidad en coordenadas de suelo; si la escena usa velocidad de pantalla uniforme, mide los píxeles de pantalla:
  - pasa a correr por encima de 1,35 × `walk_speed`;
  - deja de correr por debajo de 1,15 × `walk_speed`, un margen que evita el parpadeo entre las dos;
  - al frenar desde la carrera pasa por walk antes de idle.
- **Ritmo del ciclo.** `ControladorAnimacion.actualizar_ritmo()` ajusta cada frame la velocidad de reproducción de walk, run y cast_walk a la velocidad real ÷ velocidad de referencia, entre 0,2 y 2,4. La velocidad se lleva antes a coordenadas de suelo (`pantalla_a_suelo(velocidad.normalizada()).length()`), porque la proyección aplasta la vertical (ISO = 0,5). Con el héroe en velocidad uniforme sobre el suelo, la distancia de suelo por segundo es la misma en todas las direcciones y el ciclo queda en ~1× también al subir, bajar o ir en diagonal; con velocidad de pantalla uniforme, subir/bajar recorrería el doble de suelo y el ciclo iría al doble. Así los pies no patinan ni al acelerar/frenar.
- **Idle actual.** El modelo trae una acción `idle` retargetada de Mixamo (`assets/source/Unarmed Idle.fbx`), que se detecta sola, se reproduce en bucle y se mezcla con 0,2 s. Ya no se usa la pose de caminar congelada; `pose_reposo` queda como respaldo para modelos sin idle.

**Cómo cambiar el idle:**
1. Editar o reemplazar la acción llamada exactamente `idle` en `assets/characters/pastor_animado/source/pastor_animado.blend`, que haga bucle (primer y último fotograma iguales).
2. Exportar de nuevo `pastor_animado.glb` con todas las acciones.
3. Listo. `cuerpo_3d.gd` (`_detectar_idle`) la detecta sola, la pone en bucle y la mezcla con caminar y correr (0,15 s).

  Si la acción tiene otro nombre, basta con indicarlo en `animaciones_3d["idle"]` de la definición (`artzai.tres` / `warrok.tres`).

El test es `tests/movimiento/locomocion.gd`.

### Retarget de Mixamo: idle y ataque (fase 2.1)

El pastor no es un esqueleto humanoide, sino una jerarquía de vacíos y mallas. Para usar animaciones de Mixamo se retargetean a esa jerarquía con `assets/characters/pastor_animado/source/generar_desde_fbx.py`: muestrea las rotaciones de mundo de los huesos Mixamo, las convierte a rotaciones locales de cada vacío y las hornea en acciones nuevas del `.blend`.

- **Idle:** `assets/source/Unarmed Idle.fbx` → acción `idle` (1,9 s, en bucle). El AnimationTree la detecta y sustituye a la pose de reposo. La usa el enemigo pastor (y el héroe Brute con su propio GLB).
- **Ataque:** `assets/source/Standing Melee Attack Horizontal.fbx` → acción `attack_fbx` (2,4 s). El enemigo usa el clip `attack` original del pastor; el héroe Brute usa su propio `attack` Mixamo (ver sección siguiente).
- **Fases del golpe:** `_datos_de_ataque()` busca `GOLPE_ATAQUE`/`IMPACTO_ATAQUE` por la animación real (`attack_fbx`, `estocada`, `attack2`...). Las fases concretas de Brute están en la sección siguiente.
- **Velocidad:** el pastor conserva sus valores; la velocidad del ataque de Brute se detalla en la sección siguiente.
- **Estela:** el pastor mantiene la estela de su ataque antiguo; Brute no trae malla y sus tres ataques usan estelas de viento procedurales (ver la sección del héroe).
- **Regenerar:** el script del pastor conserva el fps (24), remuestrea desde el fps del FBX, crea la acción copiando `attack` para mantener los slots y la enlaza en pistas NLA mudas para que el exportador de glTF la incluya.

```text
blender --background assets/characters/pastor_animado/source/pastor_animado.blend \
  --python assets/characters/pastor_animado/source/generar_desde_fbx.py -- \
  "assets/source/Unarmed Idle.fbx" idle \
  "assets/characters/pastor_animado/pastor_animado.glb"
```

El `.blend` fuente del pastor ya contiene `idle` y `attack_fbx`. El héroe usa Brute desde la sección siguiente; el enemigo/sparring usa la ficha única de Warrok (ver la sección de Warrok).

### Héroe Brute (modelo Mixamo con esqueleto)

El héroe usa `assets/characters/brute/brute.glb`: un personaje Mixamo completo con esqueleto de **72 huesos**, mallas con skin, texturas y un hacha (`BattleAxe_GEO`, colgada del hueso `mixamorig:Weapon`). El enemigo/sparring ya no usa el pastor: usa Warrok (`definiciones/warrok.tres`).

| Animación lógica | Clip del GLB | Origen |
|---|---|---|
| `idle` | `idle` | `Standing Idle.fbx` (`assets/moves/Brute`) |
| `idle_unarmed` | `idle_unarmed` | `Unarmed Idle.fbx` (`assets/moves/Brute`, idle ambiental en bucle) |
| `walk` | `walk` | Mixamo: `Standing Walk Forward` |
| `walk_back` | `walk_back` | Mixamo: `Standing Walk Back` |
| `run` | `run` | `Unarmed Run Forward.fbx` (sin objetivo) |
| `run_back` | `run_back` | `Unarmed Run Back.fbx` (sin objetivo) |
| `run_fijado` | `run_fijado` | `Standing Run Forward.fbx` (`assets/moves/Brute`, con objetivo) |
| `run_back_fijado` | `run_back_fijado` | `Standing Run Back.fbx` (`assets/moves/Brute`, con objetivo) |
| `walk_left`, `walk_right` | `walk_left`, `walk_right` | `Great Sword Strafe Left/Right.fbx` (strafe andando) |
| `run_left`, `run_right` | `run_left`, `run_right` | `Left Strafe.fbx`, `Right Strafe.fbx` (strafe corriendo sin objetivo) |
| `change_direction`, `run_turn_180` | `change_direction`, `run_turn_180` | `Change Direction.fbx`, `Running Turn 180.fbx` (giros de carrera) |
| `standing_melee_combo_attack_ver_3_1` | `standing_melee_combo_attack_ver_3_1` | `Standing Melee Combo Attack Ver. 3.fbx`, frames 3–40 (primer golpe; antes `attack`) |
| `standing_melee_combo_attack_ver_3_2` | `standing_melee_combo_attack_ver_3_2` | `Standing Melee Combo Attack Ver. 3.fbx`, frames 40–83 (segundo golpe; comparte el frame 40 con el primero; antes `attack2`) |
| `standing_melee_run_jump_attack` | `standing_melee_run_jump_attack` | `Standing Melee Run Jump Attack.fbx`, frames 22–110 (salto y golpe descendente; antes `attack3`) |
| `standing_melee_attack_backhand` | `standing_melee_attack_backhand` | `Standing Melee Attack Backhand.fbx` (`assets/moves/Brute`), frames 1–81 (revés con giro; recorta el reposo final; ataque cargado) |
| `attack3_simple` | `attack3_simple` | `Standing Melee Attack Downward.fbx` (golpe descendente simple, sin salto; clip heredado) |
| `estocada` | `estocada` | `Standing Melee Attack Kick Ver. 1.fbx` (clip heredado) |
| `block` | `block` | `Standing Block Idle.fbx` |
| `block_react` | `block_react` | `Standing Block React Large.fbx` (`assets/moves/Brute`) |
| `defense_walk`, `defense_walk_back` | `defense_walk`, `defense_walk_back` | Compuesto: torso de `Standing Block Idle` + piernas de `Standing Walk Forward/Back` |
| `defense_walk_left`, `defense_walk_right` | `defense_walk_left`, `defense_walk_right` | Compuesto: torso de `Standing Block Idle` + piernas de `Great Sword Strafe Left/Right` |
| `crouch_idle` | `crouch_idle` | `Crouch Idle.fbx` (`assets/moves/Brute`) |
| `crouch_walk` | `crouch_walk` | `Crouched Walking.fbx` |
| `crouch_walk_back` | `crouch_walk_back` | `Crouched Walking.fbx` invertido en el tiempo (misma zancada) |
| `crouch_walk_left`, `crouch_walk_right` | `crouch_walk_left`, `crouch_walk_right` | `Crouched Sneaking Left.fbx`, `Crouched Sneaking Right.fbx` (este horneado con giro de 180°) |
| `levantarse` | `levantarse` | `Crouch To Standing Idle.fbx` (20 frames, ~0,63 s) |
| `hurt` | `hurt` | `Standing React Large Gut.fbx` (`assets/moves/Brute`) |
| `hurt_left`, `hurt_right` | `hurt_left`, `hurt_right` | `Standing React Large From Left/Right.fbx` (`assets/moves/Brute`) |
| `roll` | `roll` | `Sprinting Forward Roll.fbx` |
| `item` | `item` | `Drinking.fbx`, escalado a 2 s |
| `cast`, `cast_walk` | `cast`, `cast_walk` | pastor retargeteado (`cast_magic` y `walk_cast`; no hay cast andando en Mixamo) |
| `die` | `die` | `Two Handed Sword Death.fbx` (Brute) |
| `die_forward` | `die_forward` | `Standing React Death Forward.fbx` (Brute, golpe por la espalda) |
| `die_back` | `die_back` | `Flying Back Death.fbx` (Brute, golpe frontal) |
| `walk_unarmed` | `walk_unarmed` | `Unarmed Walk Forward.fbx` (`assets/source`, ya horneado; ahora mapeado) |
| `standing_disarm_over_shoulder`, `standing_disarm_underarm` | `standing_disarm_over_shoulder`, `standing_disarm_underarm` | `Standing Disarm Over Shoulder/Underarm.fbx` (`assets/moves/Brute`) |
| `standing_idle_looking_ver_1`, `standing_idle_looking_ver_2` | `standing_idle_looking_ver_1`, `standing_idle_looking_ver_2` | `Standing Idle Looking Ver. 1/2.fbx` (`assets/moves/Brute`) |
| `standing_jump` | `standing_jump` | `Standing Jump.fbx` (`assets/moves/Brute`) |
| `standing_melee_attack_360_high`, `standing_melee_attack_360_low` | `standing_melee_attack_360_high`, `standing_melee_attack_360_low` | `Standing Melee Attack 360 High/Low.fbx` (`assets/moves/Brute`) |
| `standing_melee_attack_horizontal` | `standing_melee_attack_horizontal` | `Standing Melee Attack Horizontal.fbx` (`assets/moves/Brute`) |
| `standing_melee_attack_kick_ver_2` | `standing_melee_attack_kick_ver_2` | `Standing Melee Attack Kick Ver. 2.fbx` (`assets/moves/Brute`) |
| `standing_melee_combo_attack_ver_1`, `standing_melee_combo_attack_ver_1_1`, `standing_melee_combo_attack_ver_2` | `standing_melee_combo_attack_ver_1`, `standing_melee_combo_attack_ver_1_1`, `standing_melee_combo_attack_ver_2` | `Standing Melee Combo Attack Ver. 1.fbx`, `Ver. 1(1).fbx`, `Ver. 2.fbx` (`assets/moves/Brute`) |
| `standing_taunt_chest_thump` | `standing_taunt_chest_thump` | `Standing Taunt Chest Thump.fbx` (`assets/moves/Brute`) |
| `standing_turn_left_90`, `standing_turn_right_90` | `standing_turn_left_90`, `standing_turn_right_90` | `Standing Turn Left/Right 90.fbx` (`assets/moves/Brute`) |
| `standing_walk_left`, `standing_walk_right` | `standing_walk_left`, `standing_walk_right` | `Standing Walk Left/Right.fbx` (`assets/moves/Brute`) |
| `unarmed_equip_over_shoulder`, `unarmed_equip_underarm` | `unarmed_equip_over_shoulder`, `unarmed_equip_underarm` | `Unarmed Equip Over Shoulder/Underarm.fbx` (`assets/moves/Brute`) |
| `unarmed_idle_looking_ver_1`, `unarmed_idle_looking_ver_2` | `unarmed_idle_looking_ver_1`, `unarmed_idle_looking_ver_2` | `Unarmed Idle Looking Ver. 1/2.fbx` (`assets/moves/Brute`) |
| `unarmed_jump`, `unarmed_jump_running` | `unarmed_jump`, `unarmed_jump_running` | `Unarmed Jump.fbx`, `Unarmed Jump Running.fbx` (`assets/moves/Brute`) |
| `unarmed_turn_left_90`, `unarmed_turn_right_90` | `unarmed_turn_left_90`, `unarmed_turn_right_90` | `Unarmed Turn Left/Right 90.fbx` (`assets/moves/Brute`) |
| `unarmed_walk_back` | `unarmed_walk_back` | `Unarmed Walk Back.fbx` (`assets/moves/Brute`) |
| `closing`, `dodging`, `hit_to_body`, `injured_stumble_idle`, `standing_2h_magic_attack_01` | `closing`, `dodging`, `hit_to_body`, `injured_stumble_idle`, `standing_2h_magic_attack_01` | `Closing.fbx`, `Dodging.fbx`, `Hit To Body.fbx`, `Injured Stumble Idle.fbx`, `Standing 2H Magic Attack 01.fbx` (`assets/source`, Mixamo compatible con el rig `mixamorig:*`) |

- **Generación:** `assets/characters/brute/generar_brute.py` importa Brute, copia las animaciones Mixamo (comparten el rig `mixamorig:*`) y retargetea las del pastor con deltas de mundo, usando la pose del idle de Brute como referencia. El pastor aporta `cast` (`pastor_cast_magic`) y `cast_walk` (`pastor_walk_cast`); la muerte es del Brute (`Two Handed Sword Death.fbx`, 2,4 s). `attack3_simple` se hornea desde `Standing Melee Attack Downward.fbx` con `quitar_raiz_xz=True`. Las acciones de ataque se hornearon con el nombre normalizado en `snake_case` de su FBX (`standing_melee_combo_attack_ver_3_1`, `standing_melee_combo_attack_ver_3_2`, `standing_melee_run_jump_attack`, `standing_melee_attack_backhand`) y el mapeo `animaciones_3d` vive solo en `definiciones/artzai.tres` con esas mismas claves; `scenes/artzai.tscn` ya no lo duplica y el héroe lo hereda completo en capas. El backhand se hornea desde `assets/moves/Brute/Standing Melee Attack Backhand.fbx` con `src_fin=81` y `quitar_raiz_xz=True`. Los clips nuevos de Brute se leen de `assets/moves/Brute/` (constante `MOVES_BRUTE`; carpeta local en `.gitignore` de ~190 MB, necesaria para regenerar el GLB). Guarda `source/brute.blend` y exporta `brute.glb`. `hornear_mixamo` admite `src_ini`/`src_fin` (tramos), `target_frames`, `quitar_raiz_xz` (elimina el avance XZ de la cadera), `giro` (grados de yaw horneados solo en la cadera, por conjugación pre-multiplicada con el eje Y local) y `reversa` (muestrea el clip de fin a inicio). `hornear_compuesto` combina dos FBX por nombre de hueso: torso/brazos/hacha de un clip estático y cadera/piernas del clip de paso; se usa para `defense_walk*`. **Set completo (2026-12-15):** además se hornean los 26 FBX restantes de `assets/moves/Brute/` (todos los del set salvo los ya horneados y los duplicados de `assets/source/`) y los 5 Mixamo compatibles de `assets/source/` (`Closing`, `Dodging`, `Hit To Body`, `Injured Stumble Idle`, `Standing 2H Magic Attack 01`; sus rigs tienen 65–67 huesos y comparten el esqueleto Mixamo de Brute, faltándoles ojos/pelo/Weapon, que quedan en reposo). El nombre del FBX pasa a `snake_case` (`standing_melee_combo_attack_ver_1_1` para `Ver. 1(1)`), todos con `quitar_raiz_xz=True`: el avance horizontal lo pone el controlador y los giros/saltos conservan el giro y la altura en Y de la cadera. El GLB resultante tiene **74 clips** (los 43 anteriores + 31 nuevos) y todos tienen clave lógica en `definiciones/artzai.tres` (que `scenes/artzai.tscn` hereda en capas, sin duplicar el mapa); no se inventan ataques, combos ni estados nuevos. `tests/movimiento/animaciones_brute.gd` verifica los 74 clips del GLB, que la escena no declara `animaciones_3d`, que el héroe hereda el mapa completo de la definición, que no faltan pistas y que las 31 claves nuevas entran en el AnimationTree y se reproducen con `ControladorAnimacion.puede()`/`poner()`.
- **Locomoción direccional y carrera del héroe (2026-12-17):** `ControladorAnimacion._variante_locomocion()` elige el clip según el movimiento respecto a la mirada. **Sin objetivo** el cuerpo gira hacia la entrada y la carrera usa el set Unarmed: `run`, `run_back`, `run_left`/`run_right`. **Con objetivo fijado**, el héroe mientras corre encara la dirección de avance (`Jugador._corre_mirando_al_movimiento() = true`; `ControladorMovimiento.decidir_orientacion()` fija la mirada en la entrada) y usa esos mismos clips normales (`run`, `run_back`, `run_left`/`run_right`), nunca `run_fijado`/`run_back_fijado` ni `walk_left`/`walk_right` acelerados. Al dejar de correr, la mirada vuelve al enemigo y andando mantiene el fijado con `walk_back`/`walk_left`/`walk_right`. La IA y el sparring conservan el set Standing con foco (`run_fijado`, `run_back_fijado` y `walk_left`/`walk_right` de lado acelerados). Los clips `run_fijado`/`run_back_fijado` siguen mapeados. El GLB conserva `walk_unarmed`; para la marcha relajada basta mapear `"walk": "walk_unarmed"`.
- **Giros de carrera:** de momento están **suprimidos**. Cambiar de dirección mientras se corre no lanza `change_direction` ni `run_turn_180`; la carrera y la rotación normal de la raíz siguen funcionando. Los dos clips quedan mapeados y con velocidad preparada para retomarlos más adelante. `tests/movimiento/giro_carrera.gd` comprueba que una inversión de 180°, un cambio de 90° y un giro progresivo del stick **no** activan ningún giro.
- **Velocidad de los strafes:** los clips laterales tienen zancada propia. Su ciclo se ajusta a la zancada del `walk` con `walk_left = walk × 0,96` y `walk_right = walk × 0,88`; en carrera, `run_left`/`run_right = run × 0,62` para que el clip (más rápido de natural) no mueva las piernas de más al correr de lado. El héroe ya usa `run_left`/`run_right` al correr de lado (también con objetivo fijado, porque encara la dirección de avance); el resto con foco sigue con `walk_left`/`walk_right` acelerados a la carrera por `actualizar_ritmo()`.
- **Distancias por profundidad:** `ControladorAnimacion.factor_profundidad` (la escala de perspectiva sin `escala_heroe`) multiplica la velocidad de andar/correr, el retroceso y la voltereta, y `actualizar_ritmo()` lo usa como referencia para que los pies no patinen. Así una misma acción cubre las mismas "alturas" de personaje en todo el isométrico: en pantalla la distancia crece con la profundidad, pero relativa al cuerpo se mantiene. La voltereta, además, es uniforme sobre el suelo (`voltereta_uniforme_suelo`): recorre la misma distancia de suelo en todas las direcciones, así que en pantalla el eje vertical se ve a la mitad. `tests/movimiento/distancias_perspectiva.gd` lo mide a Y = 180, 401, 620 y 760 (variación <2 %).
- **Salida de la voltereta:** la velocidad se resuelve con `v·dur + v²/(2a) = distancia_voltereta × factor_profundidad`, donde `a` es el ritmo de frenado. Así la acción más la inercia de salida suman la distancia pedida; si se sigue andando al salir, el enlace es suave y la distancia total puede variar unos píxeles.
- **Fases del combo:** `fases_golpe`/`impactos_golpe` ya no se declaran en `scenes/artzai.tscn`. `Personaje._aplicar_definicion()` los construye con `DefinicionPersonaje.fases_golpe_desde_ataques()`/`impactos_golpe_desde_ataques()` a partir de los `DefinicionClip` de todos los ataques de `definiciones/artzai.tres`, y usa `DefinicionCuerpo.fases_golpe`/`impactos_golpe` como base para clips sin ataque (`attack3_simple`). Resultado efectivo: `standing_melee_combo_attack_ver_3_1 = [0.30, 0.44]` e impacto `0.40`; `standing_melee_combo_attack_ver_3_2 = [0.31, 0.62]` e impacto `0.46`; `standing_melee_run_jump_attack = [0.33, 0.43]` e impacto `0.37`; `standing_melee_attack_backhand = [0.30, 0.44]` e impacto `0.39`; `attack3_simple = [0.34, 0.43]` e impacto `0.39`; `estocada = [0.25, 0.35]` e impacto `0.30`. Si una escena escribe explícitamente alguno de esos diccionarios, se fusiona por claves sobre lo heredado (lo suyo pisa solo sus claves). `ControladorCombate._aplicar_marcas_clip` sigue inyectando las marcas del clip del ataque al arrancar el golpe. La estela de `attack3_simple` usa `[0.34, 0.43]`.
- **Cortes del combo:** el primer y el segundo golpe salen del mismo ataque doble (`Standing Melee Combo Attack Ver. 3`): `standing_melee_combo_attack_ver_3_1` son los frames 3–40 y `standing_melee_combo_attack_ver_3_2` los frames 40–83, compartiendo el frame 40; así la pose del hacha al final del primero y al inicio del segundo coincide exactamente. El tercero mantenido es `Standing Melee Run Jump Attack` (frames 22–110): se conserva la altura del salto, se elimina el avance horizontal y remata con la onda al caer. El tercero corto es `Standing Melee Attack Downward` (1–69): la punta del hacha mide su bajada principal en los frames ~25–29 (pico ~27, ~42 m/s); se usa el tramo `[0.34, 0.43]` para no revelar la estela en el backswing ni en la recuperación. El backhand (`Standing Melee Attack Backhand`, 1–81) se mide por la punta del hacha: se arma detrás de los hombros en el frame 24 (pose armada al entrar en la ventana de cámara lenta), barre al frente con pico de velocidad en el frame 32 (contacto 0,39) y termina el barrido en el frame 36 (0,44); la recuperación gira y vuelve a la guardia en el frame 81. Estos ataques cubren el combo `doble_tajo_y_salto` («Doble Tajo y Salto») y el repertorio de la rama `new_combat` (`ataque_ligero`, `ataque_pesado` y `ataque_cargado`). Los tiempos están en el modelo estándar (ver la sección de 4.1); `velocidad_animacion` ya no interviene. **Nota:** se probó un combo Ver. 1 de tres tajos con tercer golpe cargado; el usuario lo descartó y se revirtió por completo al combo anterior (animación, tiempos, daño, stamina y onda).
- **Arma y estela:** Brute no trae el bastón ni la malla `Estela` del pastor. El hacha es parte del modelo y sigue a la mano. El efecto vive en `scripts/efectos/estela_viento.gd`; `cuerpo_3d` solo monta el nodo, guarda la malla y la revela. En la rama `new_combat` los ataques del héroe llevan estela de viento: el cargado con `standing_melee_attack_backhand` tiene `estela = true`, su arco en `EstelaViento.ARCOS` y la trayectoria real del hacha en el tramo `[0.30, 0.44]` de su `DefinicionClip`; `tests/combate/estela_cargado.gd` comprueba que la estela se prepara, se revela durante el barrido y se apaga al terminar, y `tests/combate/ataque_cargado.gd` comprueba que `_estela_actual` existe desde el arranque. Para los ataques antiguos con estela se reconstruye la **trayectoria real de la hoja** con el `AnimationPlayer`: se muestrea el clip entero, se mide la **distancia de la punta al punto de contacto** (o la velocidad como respaldo) y el tramo de barrido va del **último máximo local antes del contacto** (fin del backswing) al **primero después** (fin del golpe). Así no entra el backswing y sí el barrido completo del primer ataque y el golpe del segundo, que sucede antes del contacto de la ventana. Se toma la mano que sujeta el arma y el vértice más lejano del hacha. La malla se reconstruye para el **rumbo actual**: la trayectoria se gira al yaw del héroe y se proyecta al plano de la cámara, para que el tajo se vea en las 8 direcciones. La cinta se traza perpendicular a la marcha de la punta (`EstelaViento.ANCHO`, 1,15 m, limitado al 55 % del recorrido para que un tajo corto no se pliegue) y se afina en los extremos. El revelado (`progreso`) va con la **posición real del clip dentro de ese tramo**: en el backswing no se ve nada; cuando la hoja empieza el barrido la estela crece con ella hasta el final; al pasar el final se apaga en `EstelaViento.FADE` (0,05 s). El tercer ataque (salto y hachazo) deja una gran franja vertical de arriba abajo. `unshaded` con alfa alto (0,85 en el centro), borde difuminado, filo algo más blanco, ruido/ondulación y cola visible del 80 % del recorrido. Las mallas viven en `_estela_verts` y comparten `_estela_vert`/`_estela_mat`; `_usar_estela` elige y reorienta la malla del golpe. Si no hay esqueleto se usan los abanicos de respaldo (`EstelaViento.ARCOS`). Si el modelo algún día trae `Estela`, se conserva la estela antigua. Los enemigos y la estocada no llevan esta estela.
- **Tamaño y colisión:** `radio_pies = 9` y `zona_cuerpo.radio = 9` para el cuerpo grande. `DefinicionMovimiento.pose_bloqueo = 0.0` en `definiciones/artzai.tres` congela la guardia del bloqueo de Brute; `scenes/artzai.tscn` ya no declara parámetros.
- **Velocidad de las piernas:** medida con la zancada real del Brute. `walk`/`walk_back` usan `velocidad_anim_caminar = 3.43` y la base de carrera `velocidad_anim_correr = 2.45` (base 110). El valor exacto para no patinar era 4.1; se fue bajando a 3.0 y ahora a 2.45 para que las piernas se vean más pausadas sin tocar `walk_speed` ni `multiplicador_correr`. Cada carrera aplica su factor de ciclo medido con la zancada real (velocidad de juego ≈ 8,20 m/s): `run` Unarmed 2,507 m/0,80 s → ×1,068; `run_back` Unarmed 1,865 m/0,77 s → ×1,381; `run_fijado` Standing 2,139 m/0,73 s → ×1,142; `run_back_fijado` Standing 1,792 m/0,80 s → ×1,494. Los antiguos ×1,14/×1,245 eran solo para Standing y quedan separados. `crouch_walk` usa el 81,6 % de la velocidad del walk y `crouch_walk_back` comparte clip/velocidad; los laterales agachados se ajustan por zancada: `crouch_walk_left = walk × 1,10` y `crouch_walk_right = walk × 1,03`. `defense_walk*` usa las mismas piernas que `walk*`, así que hereda su velocidad y el ritmo de `actualizar_ritmo()` la frena al 45 % de la guardia. Queda pendiente afinar a ojo las zancadas de `run*` y `defense_walk*` en la escena.
- **Guardia andando (compuesta):** `ControladorDefensa.seguir_bloqueo()` elige el clip según la entrada respecto a la mirada: `defense_walk` delante (o como respaldo), `defense_walk_right` a la derecha, `defense_walk_left` a la izquierda y `defense_walk_back` cuando la entrada va contra la mirada (`|rel| > 2,356`). Son clips compuestos por `hornear_compuesto` (torso/hacha de `Standing Block Idle` + piernas del paso), así que miran en la dirección de la mirada y el arma no baja al andar. Sin entrada vuelve a `block` (pose retenida). La velocidad es el 45 % de la guardia. **Reacción al golpe bloqueado:** `ControladorDefensa.amortiguar()` arranca `block_react` y `t_reaccion`; `seguir_bloqueo()` deja pasar su duración sin mover ni cambiar de clip y después vuelve a `block`/`defense_walk`. Soltar el bloqueo cancela la reacción.
- **Defensa persistente:** mientras L1 siga pulsado, desde `block` arrancan ataque, voltereta, poción, magia y parry (la tabla de `MaquinaEstados` lo permite y `Jugador._leer_acciones_en_guardia()` consume el buffer antes del frame común). Al terminar la acción, `_actualizar_control()` usa `Input.is_action_pressed("bloquear")` y vuelve a `block`; el parry acierta o falla y también retoma la guardia si L1 sigue pulsado.
- **Stamina de defensa y esquiva (fases 5 y 6):** `coste_bloqueo = 10`, `coste_parry = 8` y `coste_voltereta = 25`, ajustables en `Personaje` y `DefinicionMovimiento`. Bloquear un impacto paga `coste_bloqueo`; si no llega, la guardia se rompe (el daño pasa entero, se pierde la postura y la reacción de daño deja al héroe expuesto). El parry paga al arrancar y no empieza sin stamina. La voltereta paga al arrancar y no empieza sin stamina. La fuente de verdad del héroe sigue siendo el `Estado` global.
- **Bloqueo perfecto con el mismo botón de guardia (2026-12-17):** el héroe usa L1/LB/Z para bloquear y para el parry/bloqueo perfecto. La pulsación inicial entra en `block` y abre la ventana del ataque (mismos `parry_inicio/parry_duracion`/`ventana_parry` y `parryable`); si el golpe llega dentro de la ventana, es `intentar_parry` con el tiempo `t_bloqueo`: anula el daño, aturde al atacante `parry_aturdimiento` (2,2 s), no cobra stamina y mantiene la guardia. Si el golpe llega fuera de la ventana es bloqueo normal (80 % menos daño, `coste_bloqueo` y retroceso); si es no parryable o viene de espaldas no hay perfecto. Mantener el botón no renueva la ventana; al soltar se arma `bloqueo_perfecto_rearme` (0,18 s, en `Personaje`/`DefinicionMovimiento`) y volver a pulsar antes de tiempo deja solo bloqueo normal; retomar la guardia tras atacar con L1 pulsado tampoco abre ventana nueva. El camino `parry` heredado (`empezar_parry`, `t_parry`) se conserva para tests/IA/add-ons. Test: `tests/combate/bloqueo_perfecto.gd`; `bloqueo_accion.gd`, `bloqueo.gd`, `parry_ventana_*.gd` y `ia_bloqueo.gd` siguen pasando.
- **Idle ambiental:** a los 5 s de reposo real (de pie, sin entrada, sin acción, locomoción `idle` y sin objetivo fijado), `Jugador._actualizar_control()` llama `ControladorAnimacion.empezar_reposo_ambiental()` y el héroe entra en **`idle_unarmed` en bucle**. Se mantiene ahí indefinidamente; mientras `_ambiental` está activo, `poner("idle")` no pisa el clip. Cualquier entrada, cambio de locomoción, acción, daño, agacharse o fijar objetivo llama `detener_reposo()` (vuelve a `idle`/`crouch_idle` con mezcla de 0,25 s) y reinicia la espera, ajustable con `espera_idle_inicial` en el Inspector de `Jugador`. Si el modelo no trae `idle_unarmed`, se queda en `idle` normal sin errores.
- **Salida de la guardia (`levantarse`):** al soltar el bloqueo **parado y de pie**, `ControladorDefensa.salir_bloqueo()` pasa al estado `levantarse` y reproduce `Crouch To Standing Idle.fbx` (~0,63 s) antes de volver a idle. Si se suelta **andando o corriendo**, `_esta_moviendose()` lo detecta y no reproduce la incorporación: se devuelve el control a la locomoción en el acto. Si el toggle `agachado` sigue activo, tampoco se usa `levantarse`: se vuelve a `crouch_idle`/`crouch_walk`. La acción no deja moverse; al terminar, `accion_terminada` devuelve a neutral. Daño, aturdimiento y muerte la interrumpen como cualquier otra acción.
- **Crouch (toggle cuadrado/Ctrl):** `Personaje.agachado` es persistente y `Jugador._alternar_agachado()` lo cambia con `agacharse`. `ControladorAnimacion.poner()` remapea `idle` → `crouch_idle` y `walk`/`run` → `crouch_walk`; `_variante_lado()` elige `crouch_walk_back`/`crouch_walk_left`/`crouch_walk_right` según la mirada. La velocidad es `walk_speed × multiplicador_agachado` (0,45) y agachado no corre. Funciona con y sin objetivo fijado. Agachado **no** reduce daño: solo el estado `block` amortigua.
- **Correr cancela la guardia:** `ControladorDefensa.seguir_bloqueo()` comprueba `_quiere_correr()` (el Jugador lee la tecla de correr y no corre si está agachado; la IA no corre). Si hay entrada y correr, sale del bloqueo y el héroe queda expuesto. La defensa persistente no reentra en `block` mientras se siga corriendo con dirección, aunque L1 esté pulsado. Con objetivo fijado la carrera del héroe encara la dirección de avance con los clips normales de carrera y al dejar de correr vuelve a mirar al enemigo; el fijado se mantiene.
- **Voltereta:** `distancia_voltereta = 90` px de suelo por defecto, escalada por `factor_profundidad` y uniforme en todas las direcciones (`ControladorMovimiento.voltereta_uniforme_suelo`). La velocidad se deriva de la duración real del clip (`velocidad_anim_esquivar`) y de la inercia de salida, así que ajustar la distancia no rompe la animación y el total cuadra. En pantalla, el eje vertical se ve a la mitad por ISO. Solo se edita `distancia_voltereta` (en `Personaje`, `DefinicionMovimiento` y el inspector); `velocidad_voltereta` es un valor interno que calcula Defensa al empezar la voltereta.
- **El modelo manda:** el cuerpo de `definiciones/artzai.tres` define el modelo y las animaciones del héroe; `scenes/artzai.tscn` ya no los declara y los hereda en capas. El enemigo conserva `warrok.tres`.

```text
blender --background assets/characters/pastor_animado/source/pastor_animado.blend \
  --python assets/characters/brute/generar_brute.py
```

Pruebas: `tests/combate/stamina.gd`, `tests/combate/stamina_defensa.gd`, `tests/combate/stamina_guardia.gd`, `tests/combate/dano_combo.gd`, `tests/combate/combos.gd`, `tests/combate/buffer.gd`, `tests/combate/ataques_fijos.gd`, `tests/movimiento/locomocion.gd`, `tests/movimiento/locomocion_direccional.gd`, `tests/movimiento/carrera_dos_sets.gd`, `tests/movimiento/ritmo_vertical.gd`, `tests/movimiento/giro_carrera.gd`, `tests/movimiento/arbol_animacion.gd`, `tests/movimiento/transiciones_animacion.gd`, `tests/combate/movimiento_ataque.gd`, `tests/combate/fase3_ataque.gd`, `tests/combate/combo.gd`, `tests/combate/tercer_golpe.gd`, `tests/combate/onda_combo.gd`, `tests/combate/ataque_tras_rodar.gd`, `tests/combate/estelas_brute.gd`, `tests/combate/parry.gd`, `tests/combate/parry_bloqueo.gd`, `tests/combate/bloqueo.gd`, `tests/combate/bloqueo_direccional.gd`, `tests/combate/bloqueo_direccional_dano.gd`, `tests/combate/parry_ventana_enemigo.gd`, `tests/movimiento/agacharse.gd`, `tests/combate/defensa_persistente.gd`, `tests/combate/reacciones.gd`, `tests/movimiento/guarda_movimiento.gd`, `tests/combate/muerte_direccional.gd`, `tests/combate/pocima.gd`, `tests/movimiento/rodar_direccion.gd`, `tests/combate/fijado.gd`, `tests/combate/fijado_stick.gd`, `tests/combate/fijado_relevo.gd`, `tests/movimiento/distancias_perspectiva.gd`, `tests/combate/interrupciones.gd`, `tests/personajes/sparring.gd` y `tests/personajes/warrok.gd`. La IA la cubren `tests/ia/ia_compatibilidad.gd`, `tests/ia/ia_vision_cono.gd`, `tests/ia/ia_percepcion.gd`, `tests/ia/ia_memoria.gd`, `tests/ia/ia_oido.gd`, `tests/ia/ia_alerta_aliados.gd`,
		   `tests/ia/ia_variedad_ataques.gd`, `tests/ia/ia_bloqueo.gd`, `tests/ia/ia_esquiva.gd`,
		   `tests/ia/ia_poise.gd`, `tests/ia/ia_grupo_tokens.gd`, `tests/ia/ia_seleccion_ataque.gd`
		   y `tests/ia/ia_combos_enemigos.gd`.

### Máquina de estados (fase 2.2 del roadmap)

`MaquinaEstados` (`scripts/componentes/maquina_estados.gd`) es el árbitro de las acciones.

**Estados de acción:** neutral (`""`), attack, recuperacion, block, parry, roll, pocima, magia, cast, hurt, aturdido, **levantarse** y die. La magia, el aturdimiento y la muerte ya son estados de la máquina, no flags aparte.

**Tabla `TRANSICIONES`** (además de las interrupciones):

| Desde | Puede pasar a |
|---|---|
| neutral | attack, block, parry, roll, pocima, magia |
| attack | siguiente golpe, recuperacion, neutral |
| recuperacion | neutral (no se puede atacar) |
| block | parry, attack, roll, pocima, magia, **levantarse**, neutral |
| levantarse | neutral |
| parry, roll, pocima, cast, hurt, aturdido | neutral |
| magia | cast, neutral |
| die | nada (solo `revivir()`) |

- **Interrupciones** (hurt, aturdido, die): se permiten desde cualquier acción salvo la muerte. La voltereta no recibe golpes por sus i-frames, no por la tabla. La limpieza de la acción interrumpida está centralizada en `Personaje._cancelar_acciones()` (fase 2.5).
- **Un único punto de cambio:** todo pasa por `estados.cambiar(nueva)`; asignar `estados.accion` también se valida. Si una transición no está permitida, se rechaza, avisa con `push_warning` y se cuenta para depuración (`rechazos` y la última). Para salir de la muerte se usa `forzar()` o `revivir()`.
- **Movimiento por estado:** `permite_mover()` indica si la acción deja desplazarse (neutral, block y magia, sí; attack, no: ningún golpe deja caminar).
- **Bloqueo persistente:** mantener L1/Z y pulsar ataque, voltereta, poción, magia o parry inicia la acción desde la guardia; al terminar, `Jugador._actualizar_control()` vuelve a `block` mientras L1 siga pulsado. `_leer_acciones_en_guardia()` consume el buffer antes del frame común; el parry sigue gestionado por `ControladorDefensa`.

El test es `tests/movimiento/maquina_estados.gd`.

### AnimationTree (fase 2.3 del roadmap)

El cuerpo 3D ya no reproduce con el `AnimationPlayer` directamente: `ArbolAnimacion` (`scripts/arbol_animacion.gd`) construye por código un `AnimationTree` a partir de las animaciones de la definición. No crea animaciones; solo organiza las del modelo.

**Estructura** (BlendTree raíz):

```
[entrada por animación]  anim ─▶ seek ─▶ escala ─┐
[reposo]                                          ├─▶ accion (Transition) ─▶ output
```

- **`accion`**: un nodo Transition con una entrada por animación del modelo (walk, run, attack, die, estocada...). Cambiar de animación es pedir otra entrada, y cada cambio usa su propio tiempo de mezcla.
- **`seek` y `escala`**: en cada entrada, `seek` salta a un segundo concreto (el inicio, la pose de reposo o la posición del ataque por fases) y `escala` controla la velocidad (ritmo de locomoción, 0 para retener una pose).
- **`reposo`**: mientras el modelo no traiga idle, es la pose de caminar congelada en `pose_reposo`. Al ser una entrada más, pararse se mezcla sin salto. Cuando se añada un idle hecho en Blender, se detecta solo y sustituye a esta entrada.

**Mezclas:**
- Valores por defecto en `cuerpo_3d.gd`:

  | Animación | Mezcla |
  |---|---|
  | general (`*`) | 0,08 s |
  | idle | 0,2 s |
  | walk, run y cast_walk | 0,15 s |
  | ataques | 0,05 s |

- Se pueden ajustar por personaje con `mezclas_animacion` en la definición del cuerpo o en el inspector.

**Comportamiento igual que antes:**
- Los ataques por fases se siguen llevando a mano: el reloj del ataque fija la posición con `seek`.
- `accion_terminada` sigue avisando al acabar las acciones sin bucle (voltereta, golpe recibido...).
- `retener` y `liberar` congelan y sueltan la pose (el rayo).

**Ver el árbol en el editor:** el árbol no está en ninguna escena porque se genera al arrancar. Para inspeccionarlo:

```
godot --headless --path . -s tools/exportar_arbol_animacion.gd
```

Este comando guarda `tools/arboles/artzai.tscn` y `tools/arboles/enemigo.tscn`, con el modelo y su árbol, para abrirlas en el editor. Son solo copias para mirar: el juego no las usa y están en `.gitignore`.

El test es `tests/movimiento/arbol_animacion.gd`. `tests/combate/captura_ataque.gd` ahora salta el árbol en vez del AnimationPlayer.

### Transiciones entre animaciones (fase 2.4 del roadmap)

El `AnimationTree` de 2.3 ya mezclaba, pero con un tiempo por animación de destino. 2.4 añade transiciones por pareja y sincronía de fase.

**Mezclas por pareja.** `cuerpo_3d.gd` acepta claves `origen>destino` en `mezclas`; si existen, mandan sobre la clave del destino. Las que vienen de serie:

| Pareja | Mezcla |
|---|---|
| `idle>walk`, `walk>idle` | 0,20 s |
| `idle>run` | 0,15 s |
| `run>idle` | 0,20 s |
| `walk>run` | 0,10 s |
| `run>walk` | 0,15 s |
| `walk>walk_back` / `walk_back>walk` | 0,12 s |
| `walk>walk_left` / `walk_left>walk` | 0,12 s |
| `walk>walk_right` / `walk_right>walk` | 0,12 s |
| `walk_left>walk_right` / `walk_right>walk_left` | 0,10 s |
| `block>defense_walk` / `defense_walk>block` | 0,10 s |
| `defense_walk>defense_walk_back` / `defense_walk_back>defense_walk` | 0,15 s |
| `defense_walk_back>defense_walk_left/right` / `defense_walk_back>block` | 0,10 s |
| `defense_walk_left>defense_walk_right` / `defense_walk_right>defense_walk_left` | 0,10 s |
| `idle>idle_unarmed`, `idle_unarmed>idle` | 0,25 s |
| `attack>idle`, `attack2>idle`, `attack3>idle` (y sus equivalentes `standing_melee_*>idle` de Brute) | 0,15 s |
| `attack>attack2`, `attack2>attack3` (Brute: `standing_melee_combo_attack_ver_3_1>standing_melee_combo_attack_ver_3_2`, `standing_melee_combo_attack_ver_3_2>standing_melee_run_jump_attack`) | 0,05 s |
| `roll>idle`, `roll>walk` | 0,10 s |
| `hurt>idle` | 0,10 s |
| `block>idle` | 0,15 s |

Se pueden sobrescribir por personaje con `mezclas_animacion` en `DefinicionCuerpo`, usando la misma clave (`"walk>run": 0.07`). El artzai las declara en `DefinicionCuerpo.mezclas_animacion` de `definiciones/artzai.tres` con los nombres normalizados: `idle>standing_melee_combo_attack_ver_3_1` 0,10 s, `standing_melee_combo_attack_ver_3_1>idle` 0,25 s, `standing_melee_combo_attack_ver_3_1>standing_melee_combo_attack_ver_3_2` 0,02 s y `standing_melee_combo_attack_ver_3_2>standing_melee_run_jump_attack` 0,15 s (y `standing_melee_combo_attack_ver_3_2>attack3_simple` 0,08 s); `scenes/artzai.tscn` ya no las duplica. Si una escena escribe `mezclas_animacion`, se fusiona por claves sobre las de la definición. El corte del doble comparte pose, así que ese encadenado apenas necesita mezcla, pero el tercero empieza en la crouch del salto y necesita algo más.

**Sincronía de fase.** Al cambiar entre dos animaciones de locomoción (`CON_RITMO`), `poner()` calcula la fase normalizada del clip anterior y hace `seek` a la misma fase del nuevo. Así walk→run, run→walk o walk→walk_right no reinician el ciclo ni dan un tirón de pies. Las acciones (ataque, voltereta, daño) empiezan desde su inicio: no heredan la fase de la locomoción.

**El test** es `tests/movimiento/transiciones_animacion.gd`: comprueba las parejas principales, que walk→run y walk→walk_left conservan la fase, que walk→attack empieza en 0 y que una mezcla personalizada manda sobre la de serie.

### Control de interrupciones (fase 2.5 del roadmap)

La máquina de estados ya validaba las interrupciones; 2.5 añade la limpieza centralizada para que un golpe, un aturdimiento o una muerte no dejen magia activa, poción a medias, parry colgado o un combo con temporizadores viejos.

**Un único punto de limpieza.** `Personaje._cancelar_acciones()`:

- `combate.reiniciar()`: ataque, combo, cola, recuperación, ataque tras rodar y animaciones forzadas.
- `hechizos.reiniciar()`: rayo, aura, `cast_movil` y rayos fuera.
- `defensa.cancelar_parry()`: `t_parry` y pose retenida.
- `estadisticas.cancelar_pocima()`: `t_pocima` y vuelta a neutral si seguía bebiendo.
- `movimiento.parar_retroceso()` cuando el evento lo pide.
- `animacion.liberar()`: suelta la pose congelada (bloqueo, parry, rayo).

No cambia el estado ni la animación por sí solo: eso lo decide el evento.

**Quién interrumpe a quién:**

| Evento | Comportamiento |
|---|---|
| Golpe normal | Corta ataque, magia, parry, recuperación y voltereta sin i-frames. Pasa a `hurt`. |
| Golpe bloqueando | No interrumpe: reduce el daño y aplica retroceso. |
| Golpe con i-frames | Se ignora (voltereta). |
| Parry acertado | Anula el golpe y aturde al atacante; no pasa a `hurt`. |
| Aturdimiento | Corta todo (incluida magia y poción) y pasa a `aturdido`. |
| Muerte | Corta todo, pasa a `die` y deja el cuerpo listo para revivir. |
| Poción del héroe | Sigue bebiendo aunque reciba daño; si muere, no llega a curarse. |

**Reacción de daño.** `Personaje._reaccion_hurt(direccion)` elige el clip según de dónde venga el golpe respecto a la mirada: `hurt_left` si `direccion < -0,785`, `hurt_right` si `> 0,785` y `hurt` de frente; los tres comparten el estado `hurt`. `recibir_golpe()` calcula esa dirección con el atacante y la deja en `_hurt_direccion` para la reacción del cerebro. Si el modelo no tiene el clip, vuelve a neutral. El enemigo, que no define reacción propia, también corta su ataque al recibir un golpe.

**El test** es `tests/combate/interrupciones.gd`: magia cortada por golpe, poción que continúa, ataque y recuperación limpiados, aturdimiento y muerte que cortan la magia, bloqueo que absorbe, voltereta con i-frames y revivir sin rayo activo.

### Primer ataque (fase 3 del roadmap, auditada)

La fase 3 ya existía de antes; en la auditoría se revisó punto por punto y se corrigió lo que no cumplía el PDF.

**Reglas nuevas:**

- **El ataque compromete.** Ningún golpe deja caminar: `Jugador._permite_movimiento_ataque()` devuelve `false`, `MaquinaEstados.permite_mover()` lo consulta y el frame de acción anula la velocidad. Es la misma tabla de interrupciones de 2.2/2.5, no un flag aparte.
- **Combos siempre activos.** Ya no hay interruptor: `ControladorCombate.total_combo()` usa el combo de la definición (3 en el héroe y 1 en el enemigo). El encadenado se explica en la sección de 4.1.
- **Ventanas estándar del ataque.** Cada ataque declara tres tiempos en segundos, como pide el PDF (`startup/active/recovery`): `anticipacion` (desde que pulsas hasta que el arma contacta), `activo` (cuánto dura la hitbox) y `recuperacion` (compromiso posterior). El total es la suma y la animación se retima para encajar: `[0, contacto]` dura la anticipación, `[contacto, fin]` el tramo activo y `[fin, len]` la recuperación. El daño se abre al final de la anticipación y se muestrea cada frame durante el tramo activo; la `Hitbox` recuerda los objetivos ya alcanzados.
- **Compatibilidad.** `retardo` y `ventana_golpe` siguen existiendo como alias de `anticipacion` y `activo`; `duracion`, `fases_golpe`, `impactos_golpe`, `fraccion_carga` y `carga_primer_ataque` solo se usan en ataques antiguos sin ventanas. Al fijar `anticipacion` o `activo`, el ataque pasa al modelo estándar.
- **Inspector.** `DefinicionAtaque.anticipacion`, `activo` y `recuperacion` son los tres campos que se tocan; la calibración del clip (`Personaje.fases_golpe`) solo indica qué trozo de la animación es el barrido. Los tres ataques simples de `artzai.tres` están migrados (`0.30/0.10/0.20`, `0.28/0.12/0.25` y `0.40/0.12/0.35`) y el cargado añade `0.65/0.15/0.50`.
- **Modo debug (F2).** Autoload `ModoDebug`: F2 entra o sale del modo debug global (también con la pausa activa). Es el interruptor común para las ayudas visuales que se vayan añadiendo; se suscriben a `estado_cambiado` y leen `activo`. Ayudas visuales: cada personaje con `Hurtbox` muestra una marca roja translúcida con contorno sobre su zona de hurt, con la misma forma, desplazamiento y escala por perspectiva (`factor_perspectiva`) que usa `Hitbox.alcanza` en el plano del suelo y proyectada en isométrico 2:1 (el círculo de la hurtbox se dibuja como elipse achatada a la mitad); sigue al personaje, se adapta si cambia la zona y aparece también en personajes creados con el modo ya activo. Además, cada vez que un personaje ataca se dibuja la zona de golpe de su ataque en curso (`MarcaAtaque`): la misma forma, orientación hacia la mirada, desplazamiento y escala por profundidad (`factor_profundidad`) que comprueba `Hitbox.alcanza`, resaltada durante la fase de impacto, y se actualiza al instante si se cambia el radio u otro parámetro del ataque. Ninguna marca decide daño ni cambia la hurtbox/hitbox. Con el modo activo, el clic izquierdo selecciona un personaje (por su cuerpo o por el anillo; el elegido resalta la marca y el panel `DebugUI`, a la derecha, muestra su nombre, su hurt y sus ataques); un clic en vacío deselecciona. En el panel se elige un ataque con clic o Q/E; al elegirlo el foco pasa a `zona.radio` para afinar el radio de hit con la rueda o `[`/`]`/`-`/`+`. ↑/↓ recorre las filas (ajustes generales, hurt, esquivas y todos los parámetros del ataque, clip y zona), ←/→ ajusta el valor (Mayús ×10), la rueda o ± lo ajustan (Mayús ×5) y Enter restaura el original; los números, booleanos y enums se editan en vivo y textos/referencias se muestran solo lectura. Con un personaje seleccionado las flechas no mueven al héroe; WASD sigue disponible. El radio de hurt de la instancia se aísla duplicando su `DefinicionZona` al primer cambio para no pisar la definición compartida; los cambios de armas/ataques viven en memoria y no guardan los `.tres`. En modo debug, **todos los enemigos visibles** entran en modo **sparring estático** (sin exigir `estatico`/`sparring` en la escena): ignoran su IA de ataque, se quedan quietos mirando al héroe y van alternando todos sus ataques cada `intervalo_estatico` (3 s por defecto), volviendo al primero al terminar la lista; al salir del modo recuperan su IA normal sin que se les cambien los flags. Los enemigos ocultos siguen inertes. Si además se elige ese enemigo y un ataque concreto en el panel, la marca roja de hurt y la zona del ataque elegido quedan siempre visibles como vista previa (también entre ataques), y el sparring ejecuta siempre ese ataque en cada turno en lugar de rotar la lista; al cambiar de ataque la vista previa y el siguiente golpe cambian al instante. Tests `tests/personajes/modo_debug.gd`, `tests/combate/debug_ataques.gd`, `tests/combate/debug_zona_ataque.gd`, `tests/combate/debug_sparring_estatico.gd` y `tests/combate/hurtbox_vertical.gd` (regresión de alcance vertical: la marca de hurtbox y `Hitbox.alcanza` coinciden en pantalla).
- **Contacto visual.** `_posicion_ataque` convierte las fracciones del clip a segundos (`× len`) antes de hacer `seek` en el AnimationTree. Antes mezclaba fracciones y segundos: con un clip de 2,4 s, el golpe buscaba 0,40 s (16,7 % del clip) en vez del 40 %, así que el enemigo se iluminaba mientras el arma seguía cargando. Ahora el impacto y el contacto visual del arma coinciden (`tests/combate/fase3_ataque.gd` lo comprueba).
- **Alcance por profundidad.** La zona del ataque se escala con `factor_profundidad` del atacante (la misma referencia que movimiento y voltereta), y la hurtbox del objetivo con su `factor_perspectiva`. Así el alcance se mide en alturas de personaje y no en píxeles de pantalla: antes, a Y=620 el mismo ataque llegaba un 27 % menos lejos en relación al cuerpo. Tanto la zona de ataque como la hurtbox se miden en el plano del suelo (`pantalla_a_suelo`, `ISO = 0.5`) y se dibujan proyectadas 2:1: un círculo de radio R cubre R px de suelo en todas las direcciones (se ve como elipse R × 0,5R) y `MarcaHurtbox`/`MarcaAtaque` coinciden con `Hitbox.alcanza`; `tests/combate/hurtbox_vertical.gd` lo cubre. Además ambas zonas multiplican por la escala del nodo de la escena (`Personaje.factor_escala_nodo`: media de `global_scale`), así que cambiar el `scale` del personaje en `arena.tscn` las agranda proporcionalmente sin parámetros nuevos; las marcas de debug, el clic de selección y la onda expansiva usan el mismo factor.
- **Sin atravesar muros.** `Hitbox.golpear()` descarta los objetivos sin línea de visión, con el mismo rayo contra la capa Mundo que usan el fijado y la onda.
- **Recuperación.** En el modelo estándar la recuperación forma parte del total del ataque. El `recuperacion_tras_combo` del personaje solo se añade a los ataques antiguos sin ventanas.

**El test** es `tests/combate/fase3_ataque.gd`: ventanas estándar (anticipación/activo/recuperación), no hay daño al pulsar, el impacto abre la ventana y reparte el daño una sola vez, alcance por profundidad y muro que corta el golpe. `tests/combate/movimiento_ataque.gd` comprueba que el ataque no camina.

### Ataque doble y triple (fase 4.1)

El combo de tres golpes sigue activo: `ControladorCombate.total_combo()` lee la definición del personaje. El héroe tiene el combo `doble_tajo_y_salto` («Doble Tajo y Salto») de tres ataques; el enemigo, uno. El tercero mantenido solo arranca con una pulsación prolongada del tercer click; el corto usa `attack3_simple` (ver abajo).

**Datos de los tres golpes** (`artzai.tres`), ya en el modelo estándar:

| Golpe | Anticipación | Activo | Recuperación | Total | Daño |
|---|---:|---:|---:|---:|---:|
| `attack` (primer golpe del doble) | 0.35 | 0.10 | 0.15 | 0.60 s | 18 |
| `attack2` (segundo golpe del doble) | 0.30 | 0.12 | 0.30 | 0.72 s | 22 |
| `attack3` (salto + onda) | 0.45 | 0.12 | 0.75 | 1.32 s | 30 × 1,2 = 36 + onda 20 |
| `attack3_simple` (tercer click corto) | 0.30 | 0.12 | 0.30 | 0.72 s | 26 (sin onda ni escala 1,2) |

**Un doble cortado en dos.** `attack` y `attack2` son dos tramos del mismo clip `Combo Attack Ver. 3`. El corte está en el frame 40, que se incluye en los dos; la pose del hacha al final del primero y al inicio del segundo es la misma, así que el encadenado no tiene salto. El tercero mantenido empieza en la crouch previa al salto del `Run Jump Attack`; la mezcla `attack2>attack3` de 0,15 s cubre el paso del idle a la crouch, y el clip termina en idle. El tercero corto usa `attack3_simple` (Downward) con la mezcla `attack2>attack3_simple` de 0,08 s.

**Tercer golpe gateado.** El primer y el segundo golpe salen con pulsaciones normales. El tercero solo arranca si el tercer click se mantiene ≥0,35 s:

- `Personaje._permite_tercer_golpe()` devuelve `true` por defecto; la IA y el sparring no cambian.
- `Jugador` lo sobrescribe: exige `Input.is_action_pressed("atacar")` y `_t_ataque_pulsado ≥ 0,35`, un temporizador que se reinicia en cada `just_pressed` de ataque y avanza mientras se mantiene.
- `ControladorCombate.seguir_ataque()`, en cuanto termina la ventana activa del segundo y hay cola, arranca el tercer golpe: `attack3` si la pulsación llegó al umbral mantenido, o `ataque_corto` (`attack3_simple`) si fue corta, sin onda y con multiplicador 1,0 explícito para no heredar la escala 1,2 del remate. Si no hay tercer click, el combo termina en dos.
- `DefinicionCombo.ataque_corto` guarda la variante y `DefinicionPersonaje.todos_los_ataques()` la incluye para que el cuerpo 3D registre su velocidad y su estela.

**Combo Ver. 1 descartado.** Se probó un combo alternativo de tres tajos con tercer golpe cargado y se revirtió por completo: animación (`Combo Attack Ver. 1`), tiempos, daño, stamina, onda y tests vuelven al combo anterior. La invocación también vuelve al pastor: `cast` es `pastor_cast_magic` y `cast_walk` sigue siendo `pastor_walk_cast`; `pose_lanzar` y `retardo_rayo` vuelven a 0,9.

**Encadenado.** El primer golpe encadena al segundo al terminar su total. El tercero es la excepción: `seguir_ataque()` lo arranca en cuanto termina la **ventana activa** del segundo, durante su recuperación, para que los tres golpes vayan seguidos.

- `encolar_si_se_pide()` apunta el siguiente golpe en cualquier momento del ataque; una pulsación durante la recuperación se guarda.
- `fin_golpe()` solo cierra la ventana de daño.
- Al cerrar la ventana del segundo con cola, arranca el tercero: `attack3` (mantenido) o `attack3_simple` (corto). La recuperación del segundo se corta a propósito.
- Sin tercer click, el segundo reproduce su total y el combo termina en dos; el primer→segundo sigue esperando al total del primero.
- Si el héroe recibe daño durante la anticipación o la recuperación, `recibir_golpe()` interrumpe la acción y limpia la cola: el combo no continúa.
- El buffer es general desde la fase 4.2 (`BufferEntrada`): una pulsación durante la recuperación se guarda y la consume el encadenado o la siguiente acción; ver la sección «Buffer de pulsaciones».

**Duración.** El primer y el segundo golpe conservan su `DefinicionAtaque.duracion_total()` (anticipación + activo + recuperación). La excepción deliberada es el segundo con tercer golpe en cola: su recuperación se corta al cerrar la ventana activa. `tests/combate/ataques_fijos.gd` mide que el primer encadenado no se adelanta y que el segundo solo se corta con la cola; `tests/combate/combo.gd` y `tests/combate/tercer_golpe.gd` cubren las variantes corta y mantenida.

**El test** es `tests/combate/combo.gd`: 1→2→3 con tercer click corto (`attack3_simple`), sin pulsar no encadena, pulsación en la recuperación que arranca el segundo al acabar el primero, interrupción que corta el combo y reinicio al terminar. `tests/combate/tercer_golpe.gd` cubre los casos deterministas (tres taps → tres golpes simples; tercer click mantenido → `attack3` + onda; soltar antes de 0,35 s → `attack3_simple`; sin tercer click → dos golpes) y comprueba daño/stamina y que el corto no crea onda. `tests/combate/onda_combo.gd` comprueba los alcances y el daño de la onda del tercer golpe mantenido.

### Combos como entidades (implementado; ampliación futura)

Un combo es un `DefinicionCombo` con `id`, `nombre`, `entrada`, `ataques` y `recuperacion_final`. `DefinicionPersonaje.combos` guarda todos los combos del personaje y `combo_inicial` elige el de por defecto.

El héroe usa el combo:

| id | nombre | ataques |
|---|---|---|
| `doble_tajo_y_salto` | **Doble Tajo y Salto** | `attack` → `attack2` → `attack3` mantenido (salto + onda) o `attack3_simple` corto (Downward, sin onda) |

- `ControladorCombate.empezar_combo(id)` lanza el combo por id; `seleccionar_combo(id)` lo elige sin lanzarlo y `combo_actual_id()` lo consulta.
- `DefinicionPersonaje.combo` queda como compatibilidad para personajes de un solo combo (el enemigo): si `combos` está vacío, se usa esa lista.
- El nombre y el id se editan en `definiciones/artzai.tres`.

**Anotación para futuras actualizaciones:** cada combo nuevo debe ser su propio `DefinicionCombo` y añadirse a `combos`, sin compartir ataques ni parámetros con los demás. Queda pendiente por combo: reglas de encadenado (ventana/cancelación), selección por entrada y presencia en el HUD. El test `tests/combate/combos.gd` comprueba que una copia de un combo no comparte el daño de sus ataques.

### Buffer de pulsaciones (fase 4.2)

El buffer general es el componente `BufferEntrada` (`scripts/componentes/buffer_entrada.gd`). Guarda la **última pulsación** y su dirección durante `Personaje.buffer_ventana` (0,18 s por defecto; 0 lo desactiva y la entrada se lee directamente) y la consume cuando el estado permite ejecutarla.

- `Jugador._grabar_pulsaciones()` apunta parry, ataque, magia, voltereta y poción **antes** de la lógica común, así que la pulsación se guarda aunque el personaje esté en otra acción.
- Al quedar libre, `_actualizar_control()` consume la pulsación y ejecuta la acción; si no hay ninguna, sigue con movimiento/locomoción.
- El encadenado del combo sigue viviendo en `ControladorCombate.encolar_si_se_pide()`, pero ahora `_quiere_encadenar_ataque()` lee y consume del buffer.
- `_quiere_parry()` también consume del buffer: un parry pulsado durante el bloqueo entra en cuanto la máquina lo permite.
- Un ataque pulsado durante la voltereta se consume en `Jugador._physics_process()` para activar la estocada tras rodar.
- El buffer envejece cada frame de física, se limpia al morir/revivir y **no** se limpia al recibir daño: una pulsación durante el `hurt` puede ejecutarse al acabar si llega dentro de la ventana.
- Una pulsación en los últimos 0,18 s del último golpe del combo puede iniciar un combo nuevo al quedar libre; es el comportamiento del buffer, no un encadenado del combo anterior.
- La voltereta guarda la dirección del stick al pulsar. Si estaba centrado, guarda la mirada de ese momento; no usa la dirección que haya al ejecutarse.
- Si la acción no llega a arrancar (por ejemplo, magia sin maná o parry sin cuerpo 3D), la pulsación se devuelve al buffer con el tiempo que le queda y se reintenta mientras dure la ventana.
- Si se pulsan dos acciones en el mismo frame, manda la última registrada.
- El bloqueo no se bufferiza: es una postura que se mantiene. Así un parry fallido sigue dejando al héroe expuesto aunque el botón de cubrirse siga pulsado.
- El modo debug F2 permite ajustar los parámetros del ataque y ver su zona en vivo.

El test es `tests/combate/buffer.gd`: ventana y caducidad, consumo único, prioridad de la última pulsación, dirección de la voltereta, ejecución tras `hurt`, voltereta y poción bufferizadas, magia sin maná con reintento, ataque tras rodar, ataque al soltar el bloqueo, parry desde bloqueo, combo nuevo tras el último golpe, y ventana 0 tanto sin buffer como con entrada directa.

### Coste de stamina (fase 4.4)

La stamina es el recurso que limita las acciones ofensivas. En esta fase solo se cobra al **empezar cada golpe del combo**; el bloqueo, el parry y la voltereta no la gastan todavía (quedan para las fases 5 y 6).

**Datos** (`DefinicionPersonaje` / `Estado`):

| Campo | Valor |
|---|---:|
| `stamina_base` (máximo a nivel 1) | 100 |
| `recarga_stamina` (puntos/s) | 25 |
| `espera_stamina` (s sin gastar antes de recargar) | 0.8 |
| `crecimiento_stamina` (máximo por nivel) | 1.1 |

**Coste por golpe** (`DefinicionAtaque.coste_stamina`):

| Golpe | Coste | Combo completo |
|---|---:|---:|
| `attack` | 10 | |
| `attack2` | 12 | |
| `attack3` | 25 | 47 |

Warrok es la única ficha de enemigo/sparring: sus tres golpes (`ataque_manotazo`, `ataque_punetazo`, `ataque_patada`) no declaran coste de stamina, así que la IA ataca gratis. El héroe conserva sus costes en `definiciones/artzai.tres` (10/12/25).

**Reglas:**

- `ControladorCombate.empezar_ataque()` devuelve `bool` y paga el coste **una sola vez**, después de validar la animación y la transición de estado. Si no hay stamina, no se cobra nada y el golpe no arranca; la barra de stamina parpadea (mismo aviso que la magia).
- Al encadenar, el coste del siguiente golpe se paga al arrancarlo. Si no llega, el golpe actual **termina entero** (su duración fija sigue intacta) y el combo se corta al volver a neutral; nunca se corta la animación actual ni la stamina baja de 0.
- El ataque tras la voltereta también paga el coste del primer golpe; sin stamina no hay estocada ni marca de derrape.
- La fuente de verdad del héroe sigue siendo el autoload `Estado`: `ControladorEstadisticas` refleja `stamina`/`stamina_max` cada frame y delega en él `tiene_stamina()`/`pagar_stamina()`. Los enemigos usan su stamina local con `recarga_stamina` y `espera_stamina` de `Personaje`.
- `Estado` conserva la proporción de stamina al cambiar de nivel o `configurar(def)`, la recarga en `_process` tras la espera y la rellena al subir de nivel. `tiene_stamina()`, `gastar_stamina()` y `consumir_stamina()` dejan preparado el gasto continuo para defensa y esquiva.
- **HUD:** tercera barra `STAMINA` (amarillo-verde) debajo de PS y MAGIA, construida por `EsquinaJugador` con `BarraRecurso`; muestra el gasto y la regeneración, **permanece siempre visible** (llena, gastada o agotada) y avisa si un golpe no se puede pagar.
- **Debug F2:** la stamina del héroe se puede consultar en el HUD.

**El test** es `tests/combate/stamina.gd`: gasto, regeneración tras la espera, suelo en 0, ataque sin stamina que no arranca, coste por golpe, corte del combo sin stamina para el siguiente (con el actual reproducido entero), duración fija intacta y enemigo genérico con coste 0. `tests/combate/ataques_fijos.gd` rellena la stamina entre tramos porque mide tiempos, no economía.

### Defensa, parry y esquiva con stamina (fases 5 y 6)

| Acción | Coste | Sin stamina |
|---|---:|---|
| Bloquear un impacto (`coste_bloqueo`) | 10 | La guardia se rompe: daño entero y reacción `hurt`; no se descuenta nada. |
| Parry (`coste_parry`) | 8 | No arranca; la barra avisa de recurso insuficiente. |
| Voltereta (`coste_voltereta`) | 25 | No arranca; no se paga ni se mueve. |

Los tres costes son `@export` en `Personaje` y `DefinicionMovimiento`. El bloqueo solo reduce daño con `estados.accion == "block"` y dentro del arco frontal. La defensa es persistente: mientras L1 siga pulsado, ataque, voltereta, poción, magia y parry arrancan desde `block` y al terminar se vuelve a `block`. La poción usa la cruceta arriba (el triángulo queda libre) y la cruceta ya no mueve: el movimiento es stick izquierdo o teclado.

**Guardia frontal.** `ControladorDefensa.amortiguar()` consulta `cubre(atacante)`: el golpe debe caer dentro de `arco_bloqueo` (180° por defecto, `@export` en `Personaje` y `DefinicionMovimiento`) alrededor de la mirada. Fuera del arco no se amortigua, no se paga stamina y la guardia se rompe, así que colocarse de cara forma parte del combate. Sin atacante (daño ambiental) se considera cubierto.

**Parry por enemigo y en tiempo del ataque.** Cada `DefinicionAtaque` expone en el Inspector un grupo **Parry** con tres formas de declarar la ventana, por orden de prioridad:

1. `parry_inicio` + `parry_duracion`, en segundos desde el inicio del ataque: la ventana es `[parry_inicio, parry_inicio + parry_duracion]` y se recorta al impacto.
2. `parry_inicio` con `parry_duracion = 0`: la ventana va de `parry_inicio` hasta el impacto.
3. `ventana_parry` legado (segundos antes del impacto), que se conserva para los ataques antiguos.

El impacto se mide en el mismo eje temporal: `anticipacion` con ventanas estándar o `impactos_golpe × duración del clip` en el modo de fracciones, siempre con el valor real que anuncia `Cuerpo3D.impacto_actual()`. Si el ataque no declara ninguna de las tres, mandan los ajustes del enemigo (`AjustesEnemigo.parry_inicio/parry_duracion`) y, si tampoco, la ventana fija del defensor `parry_ventana_inicio/fin`. `parryable = false` anula el parry siempre, y `AjustesEnemigo.parryable = false` veta además todos los golpes del arquetipo.

La comprobación ocurre al impactar: `t_parry` es el tiempo desde la pulsación, así que la pulsación se sitúa en el ataque en `tiempo_impacto − t_parry`. `ControladorCombate` expone `tiempo_impacto(def)` y `ventana_parry(def)` (ventana ya resuelta en segundos de ataque) para que `ControladorDefensa.en_ventana_parry(ataque, atacante)` no duplique la lógica. En el sparring, cada tajo tiene su propio momento de contacto: `attack` golpea a 0,40 s con 0,05 s de ventana, `attack2` a 0,34 s y `attack3_simple` a 0,36 s con 0,04 s; `attack3` golpea a 0,50 s, es el remate de poder y lleva `parryable = false`, de modo que no se puede parar (el bloqueo normal sí). Warrok declara además `parry_inicio/parry_duracion` equivalentes a su ventana (0,42/0,08; 0,54/0,06; 0,38/0,07) y conserva `ventana_parry` como respaldo. La `Hitbox` pasa la definición del golpe a `recibir_golpe` para que el defensor sepa qué ataque llega; la onda hereda la definición y, con ella, la condición de golpe de poder.

**Sin señal azul de parry.** La ventana de parry se resuelve solo por tiempos (y la estrella blanca/roja de `DestelloTelegrafia` indica si el golpe admite parry). El antiguo tinte azul del cuerpo durante la ventana se eliminó a petición del usuario; el enemigo conserva su color base rojizo en todo momento.

**Guardia y stamina.** Mientras `estados.accion == "block"`, `Jugador` marca `Estado.bloqueando` y el `Estado` no recarga stamina; al soltar la guardia vuelve la recarga con su espera normal. Test: `tests/combate/stamina_guardia.gd`.

**Tests:** `tests/combate/stamina_defensa.gd` (bloqueo con/sin stamina, guardia rota, parry y voltereta), `tests/combate/defensa_persistente.gd` (acciones desde L1 y retorno a `block`), `tests/movimiento/guarda_movimiento.gd` (salida andando/parada, cancelación por carrera y retorno a crouch), `tests/movimiento/agacharse.gd` (toggle, clips y daño), `tests/combate/bloqueo_direccional.gd` (clips de guardia), `tests/combate/bloqueo_direccional_dano.gd` (arco frontal y golpe por la espalda), `tests/combate/parry_ventana_enemigo.gd` (ventana por ataque, integración con el sparring y ausencia de tinte), `tests/combate/parry_ventana_tiempo.gd` (ventana `[parry_inicio, inicio + duración]`, duración 0, legado, prioridad y parry de Warrok) y `tests/combate/parry_bloqueo.gd`.

### Diferentes daños y recuperaciones (fase 4.5)

Cada golpe del combo tiene su propio daño base y una escala de combo en `DefinicionCombo.escala_dano`. El daño directo se multiplica por esa escala; la onda expansiva mantiene su `onda_dano` propio y no se escala.

| Golpe | Daño base | Escala | Daño final | Recuperación | Stamina |
|---|---:|---:|---:|---:|---:|
| `attack` | 18 | 1,0 | 18 | 0,15 | 10 |
| `attack2` | 22 | 1,0 | 22 | 0,30 | 12 |
| `attack3` | 30 | 1,2 | 36 + onda 20 | 0,75 | 25 |

El remate es más fuerte y más lento: sube a 36 de daño directo y su recuperación pasa a 0,75 s (total 1,32 s). La onda sigue en 20 y el poise queda para más adelante. `Hitbox.golpear()` recibe el multiplicador y lo aplica una sola vez por objetivo; `ControladorCombate.golpear()` lo obtiene del combo activo y del índice del golpe.

**El test** es `tests/combate/dano_combo.gd`: valores base, escala 1,0/1,0/1,2, daño final por golpe, una sola aplicación por ventana y daño del remate con la escala.

### Sparring y enemigo con la ficha única de Warrok

Warrok es la **única** ficha de enemigo/sparring: `definiciones/warrok.tres` y
su IA `definiciones/ia/enemy/strong_slow_lv2.tres`. Las escenas deciden el papel sin duplicar
datos: `scenes/warrok.tscn` es el sparring (`sparring = true`,
`estatico = false`, `atacar = true`) y `scenes/warrok_enemigo.tscn` la variante
de enemigo (`sparring = false`, `estatico = false`, `atacar = true`). Ambas
comparten modelo, combo, escala 3×, IA, valores efectivos de movimiento y
ataque, con esquiva direccional y un bloqueo muy ocasional; la única diferencia
es que el sparring revive al morir.

- El flag `estatico` de `Enemigo` se conserva para maniquíes de prueba (sin
  desplazamiento), pero ninguna de las dos escenas de Warrok lo activa: el
  sparring se mueve, persigue y esquiva igual que el enemigo móvil.
- La IA es **tonta pero dañina**: se mueve menos y con margen (patrulla más
  corta y pausada; strafe `0.35` y cambio cada `4.0` s), mantiene una distancia
  de maniobra (`distancia_preferida = 60`, `banda_muerta = 10`) y ataca con
  **todo su arsenal**: los tres golpes
  sueltos, los combos `1>2` y `1>2>3` y un perfil de emboscada `2>3` con peso
  `0.05` (muy muy raro). El cooldown se amplía a `2.5-4.0` s y
  `respiro_tras_ataque = true`: al terminar un ataque o combo se queda quieto
  en idle durante el cooldown restante, sin acercarse, orbitar, atacar ni
  bloquear, y solo después retoma el acercamiento/ataque; `ataque_retardo_max`
  sigue en `0.15` s. Los perfiles limitan el inicio del ataque a
  `rango_max = 70` para que no golpee en vano desde lejos. La coordinación de
  grupo está desactivada (`grupo_activo = false`): no hace flancos, no espera
  token ni se retira a un slot; ataca frontalmente.
- **Deja margen y retrocede si se le echan encima**: `retroceder_si_cerca = true`
  con `distancia_retroceso = 60` activa el retroceso táctico y la corrección
  radial de la órbita hacia fuera; a su distancia de maniobra orbita de lado sin
  avanzar de frente. La reacción al daño no añade retroceso
  (`reaccion_retroceder = 0.0`) y no huye (`huidas_max = 0`). Hace **muy poco bloqueo**: `puede_bloquear = true`,
  `bloqueo_probabilidad = 0.05`, `bloqueo_cooldown = 10.0`,
  `reaccion_bloquear = 0.05`, con `reduccion_bloqueo = 0.5` y
  `coste_bloqueo = 10.0` en `definiciones/warrok.tres`.
- La esquiva reactiva es la defensa ocasional de Warrok: `probabilidad_esquiva = 0.35`, `cooldown_esquiva = 4.0`, clips `dodge_back/forward/left/right`, i-frames y el estado `roll` reutilizado; se dispara al ver el ataque del héroe o tras recibir un golpe, con reacción (0,22 s) y `esquivar_tras_golpe = 0.15`. No huye ni se cura (`huir_salud = 0`, `huidas_max = 0`, `curar_usos = 0`) y prioriza contraatacar (`reaccion_contraatacar = 0.4`). La cadencia es más corta (`cooldown_min/max = 1.0/2.0`, `ataque_retardo_max = 0.15`).
- La táctica usa el alcance real de las zonas de ataque (`SelectorAtaque.alcance_maximo()` / `Enemigo._alcance_ataque_real()`), no `distancia_ataque`, para acercarse hasta donde de verdad puede golpear en lugar de orbitar fuera de rango. Test: `tests/ia/ia_agresividad.gd`.
- Warrok **no corre, solo camina**: `multiplicador_correr = 1.0`,
  `correr_persecucion = false` y `correr_patrulla = false`. Su locomoción es
  siempre `walk` (con `walk_back`/`walk_left`/`walk_right` según la dirección),
  nunca `run` ni `run_*`; la carrera queda reservada a ataques concretos que se
  añadirán más adelante. `tests/personajes/warrok.gd` comprueba los flags y el
  multiplicador.
- `invulnerabilidad_post_golpe` abre una ventana breve tras cada impacto para
  romper el stunlock sin volver invulnerable al enemigo.
- La coordinación de grupo (`grupo_activo`, `max_atacantes`, `radio_anillo`,
  `slots_grupo`, `tiempo_token`) reparte slots angulares y limita cuántos
  atacan a la vez; con un solo enemigo no tiene efecto.
- `atacar = false` deja un maniquí que percibe y gira, pero no golpea.
- `intervalo_estatico` y `_control_estatico()` quedan solo como fallback legado
  para enemigos sin `DefinicionIA`.
- La escena principal actual es `scenes/valle_p1.tscn` (el valle 3D); las pruebas 2D usan la escena sintética de `EscenaPrueba`. Las instancias de Warrok de los tests usan
  `scenes/warrok.tscn` (sparring, misma IA móvil). Ya no existe el Brute
  `Enemigo` ni las fichas `sparring.tres`/`enemigo.tres`/`ia/sparring.tres`.

La escena sintética de pruebas no repite valores de combate: la instancia solo fija la
posición y `sparring`, y escala, vida, daño, cooldown, movimiento, ataque y
defensa (esquiva y bloqueo raro) salen de `definiciones/warrok.tres` y
`definiciones/ia/enemy/strong_slow_lv2.tres`. El test es
`tests/personajes/warrok.gd` para ficha, clips, escenas, IA y variante de
enemigo. La variedad de ataques, la guardia genérica, la esquiva, el
antistunlock y el grupo tienen sus propios tests (`tests/ia/ia_variedad_ataques.gd`,
`tests/ia/ia_bloqueo.gd`, `tests/ia/ia_esquiva.gd`, `tests/ia/ia_poise.gd` y
`tests/ia/ia_grupo_tokens.gd`).

### Warrok: clips, guardia y esquiva

Warrok es el ogro cornudo de Mixamo (`assets/moves/Warrok`) y la referencia única de enemigo/sparring. Se genera con `assets/characters/warrok/generar_warrok.py` (mismo horneado que Brute: copia pose de hueso a hueso del rig `mixamorig:*`, 81 huesos, sin retargeting) y exporta `assets/characters/warrok/warrok.glb` (21 clips: incluye `block`, `block_react`, cuatro `dodge`, cuatro strafes y dos clips de retroceso) y `source/warrok.blend`. La ficha es `definiciones/warrok.tres` (vida 180; el modelo mide 2,38 m y ya igualaba al Brute a escala 1,0, y la escena lo lleva a `escala_heroe = 3.0`), la IA `definiciones/ia/enemy/strong_slow_lv2.tres` (arquetipo BRUTO, semilla 1) y la escena `scenes/warrok.tscn` (sparring/enemigo). **Colocación y tamaño:** la escena sintética de tests instancia `scenes/warrok.tscn` como `Mundo/Warrok` (sparring, misma IA móvil). La escala es `escala_heroe = 3.0`: el modelo ronda 140 px de alto, la colisión de pies sale de `radio_pies = 9` × 3 ≈ 27 px y la hurtbox efectiva de `zona_cuerpo.radio = 14` × `factor_perspectiva` (×3 con la perspectiva) ≈ 40 px, sin duplicar la escala en la ficha (`Hitbox.alcanza()` ya multiplica la hurtbox por `factor_perspectiva`). La barra de vida usa `distancia_cabeza` × `factor_perspectiva` y se queda sobre la cabeza, legible. Cada instancia crea su propio `CerebroIA` (percepción, memoria, modos, coordinación de grupo y decisiones propias) y lee `definicion.ia`. La colocación concreta la decide cada escena; los tests de IA no dependen de esas coordenadas.

**Clips.** `idle` (Zombie Idle), `walk` (Zombie Running remuestreado), `run` (Zombie Running), `walk_back` (ciclo de `walk` invertido en el tiempo) y `run_back` (ciclo de `run` invertido en el tiempo), `walk_left/right` y `run_left/right` (piernas de los ciclos laterales del set Brute combinadas en Blender con torso y brazos de Zombie Running para mantener la silueta encorvada del zombi), `ataque_manotazo` ← `attack` (Zombie Attack(1), 15..55), `ataque_punetazo` ← `attack2` (Zombie Punching, 20..55), `ataque_patada` ← `attack3` (Zombie Kicking, 8..50), `hurt` (Zombie Reaction Hit, 1..45), `die` (Zombie Death, 1..80), `levantarse` (Zombie Stand Up(1), 1..80), `block` (Standing Block Idle), `block_react` (Standing Block React Large) y `dodge_back/forward/left/right` (Standing Dodge*). Los clips de guardia, esquiva y piernas laterales vienen del set Brute (mismo rig Mixamo); en todos los clips locomotores se anula la raíz horizontal y el desplazamiento lo ejecuta el controlador 2D. Los FBX de inspección de retroceso (`Warrok Walk Back.fbx`, `Warrok Run Back.fbx`) y los cuatro FBX de strafe viven en `assets/moves/Warrok/` (carpeta local). La IA mira al héroe mientras retrocede, por lo que su locomoción normal elige `walk_back`; `run_back` queda disponible para el selector común, pero no se crea `run_back_fijado`: Warrok no usa fijado del jugador y la IA no corre.

**Guardia, esquiva y grupo.** La guardia es opt-in en `DefinicionCombateIA` (por defecto `puede_bloquear = false`); `bloqueo_probabilidad`, `bloqueo_duracion`, `bloqueo_cooldown` y `bloqueo_distancia` deciden cuándo cubrirse. Warrok la usa muy poco en su ficha (`puede_bloquear = true`, `bloqueo_probabilidad = 0.05`, `bloqueo_cooldown = 10.0`, `reaccion_bloquear = 0.05`, `reduccion_bloqueo = 0.5`, `coste_bloqueo = 10.0`). Su defensa principal es la esquiva reactiva ocasional con `probabilidad_esquiva = 0.35`, `cooldown_esquiva = 4.0`, `reaccion_esquiva = 0.22` y `esquivar_tras_golpe = 0.15`; el estado es `roll`, pero el clip es `dodge_*` y el desplazamiento/i-frames son los de la voltereta. El resto de reacciones reparte más peso a contraatacar (`0.4`) que a bloquear (`0.05`) o retroceder (`0.0`), y no huye ni se cura. `invulnerabilidad_post_golpe` (0,25 s por defecto) abre una ventana breve tras cada impacto para evitar el stunlock. La coordinación de grupo (`grupo_activo`, `max_atacantes`, `radio_anillo`, `slots_grupo`, `tiempo_token`) reparte slots angulares y limita los atacantes simultáneos; con un solo enemigo no tiene efecto. Los maniquíes de prueba con `estatico = true` (flag de `Enemigo`, no usado por las escenas de Warrok) no usan guardia, esquiva ni protección post-golpe: siguen siendo el blanco de las mediciones de daño y combos.

**Medición de parry.** Para cada ataque se importó el FBX en Blender y se midió la muñeca o el tobillo respecto a la cadera (`head` del hueso, 30 fps), contrastando la posición con el pico de velocidad del miembro. El contacto es la máxima extensión hacia delante (−Y) del miembro que golpea; `impactos_golpe = (frame_contacto − src_ini) / (src_fin − src_ini)` y `fases_golpe` va del inicio del barrido al final del seguimiento. La animación se retima con `anticipacion`/`activo`/`recuperacion`, así que el contacto visual cae en `anticipacion` y la ventana de parry se abre `ventana_parry` segundos antes.

| Golpe | Clip / recorte | Contacto | `anticipacion` / `activo` / `recuperacion` | `ventana_parry` | `fases_golpe` | `impactos_golpe` |
|---|---|---|---:|---:|---|---:|
| `ataque_manotazo` | Attack(1), 15..55 | f33 | 0,50 / 0,12 / 0,35 s | 0,08 s | [0,20, 0,62] | 0,450 |
| `ataque_punetazo` | Punching, 20..55 | f39 | 0,60 / 0,15 / 0,45 s | 0,06 s | [0,37, 0,69] | 0,543 |
| `ataque_patada` | Kicking, 8..50 | f27 | 0,45 / 0,12 / 0,40 s | 0,07 s | [0,17, 0,71] | 0,452 |

Los tres golpes son normales: `parryable = true`, sin `onda`, sin carga y sin variante corta; el combo `golpes_de_warrok` («Golpes de Warrok») tiene tres entradas. Las zonas son conos de radio 140/145/135 px y el cuerpo usa `radio_pies = 9` y hurtbox 14. El test es `tests/personajes/warrok.gd`: ficha, clips reales del GLB, ventanas, fases, IA y montaje de la escena.

### Arissa (modelo preparado, sin uso todavía)

Arissa es un personaje Mixamo de 1,80 m (73 huesos, mallas Body/Cloak/Skirt/Weapons y tres texturas de 1024²) que se usará más adelante. El FBX fuente vive en `assets/source/Arissa.fbx` y el pipeline `assets/characters/arissa/generar_arissa.py` limpia la acción de bind y exporta `assets/characters/arissa/arissa.glb` (4,5 MB, 4 mallas, 3 texturas incrustadas, sin animaciones) y `source/arissa.blend`. Todavía no hay ficha, escena ni clips: se prepararán cuando se vaya a usar. El test `tests/personajes/arissa_asset.gd` comprueba que el GLB importa, las cuatro mallas, el esqueleto de 73 huesos, las texturas y la altura. Regeneración: `blender --background --python assets/characters/arissa/generar_arissa.py`.

### Fase IA 8.0 — Esqueleto y compatibilidad (✅)

La IA nueva empezó a existir sin cambiar el comportamiento visible. `DefinicionPersonaje` acepta una ficha opcional `ia: DefinicionIA` (null = legado) y `Enemigo` crea su `CerebroIA` en `_ready()`, después de aplicar la definición. En 8.0 el cerebro se actualizaba desde `_actualizar_control()` (en 8.1 pasó a `_physics_process()`), pero el modo se quedaba en `MaquinaModosIA.LEGADO`: la persecución recta, el ataque por distancia/cooldown y el deambular seguían siendo los de siempre. En 8.0 el modo `estatico` devolvía antes a `_control_estatico()`; desde la integración del sparring, un estático con `DefinicionIA` pasa por los modos y solo omite la traslación.

- `scripts/ia/definiciones/definicion_ia.gd` y `definicion_percepcion.gd`: datos del arquetipo y de la percepción (visión, oído, consciencia y agresión) con los valores del roadmap. `combate`, `movimiento`, `grupo` y `jefe` quedan como TODO para sus fases.
- `scripts/ia/cerebro_ia.gd`, `percepcion_enemigo.gd`, `memoria_enemigo.gd`, `maquina_modos_ia.gd` y `depuracion_ia.gd`: en 8.0 eran un esqueleto sin lógica (`PercepcionEnemigo.visible()` devolvía false); la fase 8.1 los activa.
- `definiciones/ia/enemy/strong_slow_lv2.tres`: única ficha de IA (asignada desde `definiciones/warrok.tres`). El clon sin `ia` se usa en tests para conservar el cerebro LEGADO.

El test es `tests/ia/ia_compatibilidad.gd`: ficha, valores por defecto, modo inicial, `actualizar()` sin mover/atacar y sparring estático con IA (no se desplaza, recibe daño, alerta aliados y no usa `_control_estatico`). La fase 8.1 (percepción y memoria) lo sustituye por la IA activa.

### Fase IA 8.1 — Percepción y memoria (✅)

Los enemigos que tienen `DefinicionIA` dejan de estar en `LEGADO` y arrancan en `PATRULLA`. Sin ficha siguen exactamente con el cerebro antiguo. La percepción y la memoria se actualizan en `Enemigo._physics_process()` **antes** de la raíz, así siguen funcionando mientras el enemigo ataca o está herido. El sparring `estatico` con IA también percibe y reacciona; solo omite el desplazamiento. Los muertos no gastan IA. Sin ficha de IA, `estatico` conserva el control legado (`_control_estatico`) y el ritmo de `intervalo_estatico`.

- **Vista** (`PercepcionEnemigo`): cono de `vision_rango` píxeles de pantalla y `vision_angulo` grados totales, más la burbuja `vision_rango_cercano` que ignora el cono. El ángulo se mide sobre el suelo con `movimiento.angulo_hacia()` para que `ISO = 0.5` no deforme el cono. Se muestrean cabeza, torso y pies (`vision_puntos`) con un rayo por punto contra `mascara_vision` (solo `Capas.MUNDO`; los cuerpos de personajes no tapan). Basta con que un punto esté libre. `ignorar_muerto` descarta al héroe caído.
- **Tick escalonado**: `vision_intervalo` (0,12 s) descontando el intervalo del acumulador (el periodo efectivo se acerca al configurado) y un desfase estable por `DefinicionIA.semilla` (0 = `get_instance_id()`, único por enemigo; != 0 = determinista para tests), para que 30 enemigos no hagan raycasts el mismo frame. `visible(objetivo)` se puede llamar al instante; `actualizar(delta)` acepta deltas grandes y fuerza chequeo.
- **Consciencia** 0..1: el aporte combina distancia y ángulo; sube con `velocidad_subida` y, tras `perdida_gracia` sin ver, baja con `velocidad_bajada`. `sospecha_umbral` pasa a `SOSPECHA` y `alerta_umbral` a `COMBATE`.
- **Memoria** (`MemoriaEnemigo`): objetivo, `ultima_pos` vista, confianza y reloj interno. `recordar()` fija posición y confianza; `actualizar()` decae la confianza tras la gracia y `olvidar()` suelta el objetivo conservando el rastro. `presupuesto_busqueda` cierra `INVESTIGAR` y `terminar_busqueda()` limpia el rastro al volver a `PATRULLA` para no reinvestigar una posición vieja.
- **Oído lógico**: sondea el estado del héroe (sin bus de eventos y sin tocar al héroe). Atacar, lanzar magia, beber poción, correr y andar tienen radios distintos (`oido_radio_ataque/magia/correr`); `oido_intervalo` evita repetir el mismo sonido cada frame. En esta fase **no** se bloquea con paredes. El ruido deja `estimulo_pos`, sube la consciencia como mucho a `aggro_por_aliado` y lleva a `SOSPECHA` → `INVESTIGAR`; nunca a `COMBATE` por sí solo.
- **Modos**: `DORMIDO` (quieto), `PATRULLA` (deambular actual como placeholder), `SOSPECHA` (quieto mirando al estímulo), `INVESTIGAR` (va a `ultima_pos` y barre la mirada), `COMBATE` y `VOLVER` (placeholder de leash). Un `estatico` con IA recorre los mismos modos pero no se traslada: en `PATRULLA`/`DORMIDO` está quieto, en `SOSPECHA`/`INVESTIGAR` solo mira y en `COMBATE` encara/ataca sin perseguir. El combate de 8.1 sigue siendo persecución recta y `empezar_ataque(1)`, pero usa `memoria.objetivo` y, si no lo ve, persigue `ultima_pos`, nunca la posición real del héroe; el estático ni siquiera gira hacia esa posición. El límite `distancia_persecucion` queda solo para el modo legado.
- **Alertas entre aliados**: al entrar en `COMBATE` por vista o daño se avisa a los `enemigos` dentro de `radio_alerta_aliados` con la última posición conocida y `aggro_por_aliado`. El receptor sube a `SOSPECHA`, investiga esa posición, conserva su objetivo si ya lo tenía y no retransmite la alerta. Con `heredar_objetivo` adopta la referencia con `confianza` (`MemoriaEnemigo.heredar`), sin recibir la posición real; así caduca por `olvido_segundos` y nunca combate sin ver.
- **Salida de COMBATE**: manda la memoria, no la consciencia. Sin ver, se sale cuando `memoria.objetivo` es null o `confianza <= 0`; un ruido nuevo en `COMBATE` lleva a `INVESTIGAR` con la posición del sonido, y en `INVESTIGAR` el oído no mueve el destino.
- **Daño**: `Enemigo.recibir_golpe()` llama a `CerebroIA.recibir_dano()`, que llena la consciencia a `aggro_por_dano`, fija al atacante y entra en `COMBATE`. La onda del remate (`OndaExpansiva`) y el rayo pasan al lanzador como atacante y usan su `grupo_objetivos`. El sparring estático también lo recibe; la IA decide el modo y el personaje sigue quieto.
- **Depuración**: `Enemigo.depurar_ia` imprime `DepuracionIA.resumen()` como máximo una vez por segundo (apagado por defecto). El resumen incluye modo, consciencia, objetivo, última posición, si ve y último estímulo.

Parámetros nuevos de `DefinicionPercepcion`: `oido_intervalo` (0,5 s) y `ver_a_traves_de_paredes` (false). El resto ya existía en 8.0.

Tests: `tests/ia/ia_vision_cono.gd` (delante/lateral/detrás, borde, burbuja, muro, ángulo isométrico, héroe muerto), `tests/ia/ia_percepcion.gd` (sube/baja la consciencia, `SOSPECHA`/`COMBATE`, muro, daño), `tests/ia/ia_memoria.gd` (objetivo, última posición, presupuesto, limpieza del rastro, olvido por muerte), `tests/ia/ia_oido.gd` (ataque/correr/magia/andar lejos, sin llegar a `COMBATE`), `tests/ia/ia_alerta_aliados.gd` (radio, última posición, `heredar_objetivo`, caducidad, sin bucles), `tests/ia/ia_combate_reloj.gd` (salida por memoria y ruido nuevo), `tests/ia/ia_compatibilidad.gd` (el sparring con IA arranca en `PATRULLA`; el genérico sin IA sigue en `LEGADO`; el estático recibe daño y alertas, y alerta a los aliados) y `tests/sparring_estatico.gd` (sin desplazamiento, IA pura, alcance/cooldown, `atacar=false`, oído y revivir).

### Fase IA 8.2 — Navegación y movimiento táctico (✅)

**Objetivo:** dejar de perseguir en línea recta y ocupar espacio. La
navegación, el spacing, la patrulla y el leash están implementados; la
selección de ataques con utilidad y la telegrafía son de 8.3.

- **`NavegacionEnemigo`** (`scripts/ia/navegacion_enemigo.gd`): si hay una
  `NavigationRegion2D`, usa `NavigationAgent2D` con `get_next_path_position()`,
  repath cada `repath_intervalo` y `path_max_distance`. Sin navmesh cae a
  steering directo con un rayo de esquiva contra `Capas.MUNDO`. El atasco se
  mide con la velocidad real **y con el progreso**: se compara el
  desplazamiento neto con el recorrido acumulado en `umbral_atasco`, así se
  detecta el empuje/oscilación contra una cara aunque el cuerpo no llegue a
  velocidad 0. Al detectarlo se activa una **maniobra de escape** de
  `duracion_escape` (0,45 s) hacia la normal del contacto o lateral/atrás, se
  fuerza repath y, si persiste tras `reintentos_atasco`, se busca una posición
  libre cercana con la cápsula real y se deja pendiente un desplazamiento corto
  (sin atravesar muros). Solo si no hay hueco se entra en `VOLVER`.
- **`NavegacionEnemigo.evitar()`**: prueba la dirección original a 8/16/24/radio
  real con un abanico fino de ángulos (±15°, ±30°…180°) y usa `test_move` con
  la cápsula real. Si todo está bloqueado devuelve una dirección de
  retroceso/lateral, no la original; el resultado se cachea 0,12 s para no
  repetir el abanico cada frame. El lado de rodeo es persistente para que un
  cuerpo grande no alterne arriba/abajo en la misma cara. El steering directo
  usa ese mismo lado.
- **Capa de navegación opcional** (`scripts/ia/capa_navegacion.gd`): las escenas
  generadas no se editan a mano. La primera vez que un enemigo móvil necesita
  navegar se crea en runtime un `NavigationPolygon` con el rectángulo del
  `Fondo` y se hornea usando los `StaticBody2D` de `Capas.MUNDO` (los `Muros`)
  como obstáculos. Si no hay fondo/malla, se usa el fallback. El navmesh usa el
  radio real de los pies (`radio_pies × escala_heroe`, con margen de 6 px) o
  `radio_navegacion` si se declara; si ya existía una región creada por esta
  capa con un radio menor, se reconstruye al pedir uno mayor. Limitación: el
  navmesh es una capa de runtime, no un recurso horneado en el `.tscn`.
  Warrok usa `radio_pies = 9` a escala 3 → **27 px físicos** (cápsula de 54 px
  de alto); la hurtbox del torso no cambia.
- **`MovimientoTacticoIA`** (`scripts/ia/movimiento_tactico_ia.gd`): spacing con
  `distancia_preferida` y `banda_muerta` (histéresis, sin vibrar), retroceso si
  el objetivo entra en `distancia_retroceso`, strafe/orbita con
  `strafe_radio`/`strafe_cambio` y separación de aliados con caché de 4 Hz.
  Todas las distancias son píxeles de pantalla; las direcciones se calculan en
  suelo (`pantalla_a_suelo`).
- **Patrulla y leash** (`Enemigo` + `CerebroIA`): rutas con
  `patrulla_puntos` relativos al hogar, pausas e ida/vuelta; si no hay puntos,
  circuito determinista con la semilla. `leash_radio`/`leash_tiempo` llevan a
  `VOLVER`; al llegar se cura, se reinician cooldowns y se vuelve a `PATRULLA`.
- **Animaciones**: `Personaje._aplicar_definicion()` parte del mapping del
  enemigo (duplicado) y rellena claves vacías con `artzai.tres`
  (`DefinicionCuerpo.animaciones_3d`). El fallback solo aporta el **nombre
  lógico**: el cuerpo 3D comprueba `tiene(clip)`; si el GLB del enemigo no trae
  ese clip, `animacion.puede()` es false y la IA cae a walk/idle. Para
  esqueletos distintos hay que retargetear o usar el modelo Brute (sparring).
- **Tests:** `tests/ia/ia_navegacion.gd` (horneado, path following, rodear pared),
  `tests/ia/ia_atasco.gd` (velocidad 0 → repath → VOLVER), `tests/ia/ia_desatasco.gd`
  (Warrok 3× contra una caja con y sin navmesh, radio y reconstrucción),
  `tests/ia/ia_leash.gd` (radio y tiempo, curación y cooldown),
  `tests/ia/ia_patrulla.gd` (ruta, pausas, ida/vuelta y circuito determinista) e
  `tests/ia/ia_spacing.gd` (banda muerta, separación, no apilarse y retroceso). Los
  `ia_*` de 8.1 siguen pasando.

### Fase IA 8.3 — Ataques y parry (pasos 1–5 hechos; siguiente: 8.4)

- **Paso 1 — Compromiso del ataque:** `DefinicionCombateIA.seguimiento_ataque`,
  `giro_ataque` y `giro_ataque_max`; el golpe corrige solo la primera parte de
  la anticipación y después bloquea la mirada. Test: `ia_compromiso_ataque.gd`.
- **Paso 2 — Telegrafía:** `DestelloTelegrafia` sobre la cabeza (blanco con
  parry, rojo sin parry), `telegrafia_momento/duracion` y aviso si la
  anticipación baja de 0,35 s (0,6 s en graves). Test: `ia_telegrafia.gd`.
- **Paso 3 — Ventanas de parry:** ventanas amplias que terminan en el impacto.
  Sin tinte azul en el cuerpo: esa ayuda visual se eliminó. Test:
  `ia_parry_ventana.gd`.
- **Cámara lenta de carga:** al arrancar un ataque enemigo, el autoload
  `CamaraLenta` (`scripts/efectos/camara_lenta.gd`) baja `Engine.time_scale`
  brevemente según `DefinicionAtaque.camara_lenta_duracion` (0,12 s reales por
  defecto) y `camara_lenta_escala` (0,35) y funde de vuelta en 0,10 s reales.
  No altera el instante de impacto ni las ventanas; el héroe no la activa.
  Test: `ia_camara_lenta.gd`.
- **Paso 4 — Selector por utilidad:** `CurvaRespuesta` (`scripts/ia/definiciones/`),
  `PerfilAtaqueIA`, `SelectorAtaque` (`scripts/ia/selector_ataque.gd`),
  `DefinicionCombateIA.perfiles`, `cooldown_global` y
  `stamina_minima_ataque`. `CerebroIA.selector` decide el ataque; `Enemigo`
  construye un contexto inmutable (distancia, ángulo de suelo, salud, stamina,
  estado del objetivo, tokens de `CoordinacionGrupoIA`, cooldowns, consecutivos,
  línea de visión de `DetectorObjetivos` contra `Capas.MUNDO`, apertura y rol).
  Filtros duros con el alcance/semiángulo reales de la zona; puntuación
  multiplicativa con curvas 0..1, compensación `producto^(1 - 1/n)`,
  histéresis +0,05, penalización ×0,6 por repetir y selección ponderada con
  semilla. Sin perfiles o sin `DefinicionIA` se conserva el camino legado.
  Warrok declara perfiles compatibles (`cooldown_global = 0`,
  `stamina_minima_ataque = 0`). Test: `tests/ia/ia_seleccion_ataque.gd`.
- **Paso 5 — Combos de Warrok y pila de intenciones:** `IntencionIA` y
  `PilaIntenciones` (`scripts/ia/`), `CerebroIA.pila` y una intención `"combo"`
  en `Enemigo` que espera al total de cada golpe sin volver a puntuar.
  `PerfilAtaqueIA` añade `cadena` (índices en orden, clave `attack>2`,
  `attack>2>3`) y `condiciones_continuar`; `SelectorAtaque` resuelve la
  secuencia y expone `puede_ejecutar_ataque()`/`renovar_cooldowns_tras_uso()`.
  `Enemigo._quiere_encadenar_ataque()` decide la continuación (objetivo vivo y
  visible, rango/ángulo/visión del siguiente golpe, stamina, condiciones y
  `max_consecutivos`); `Enemigo` define los hooks `_espera_total_ataque()` y
  `_siguiente_indice_encadenado()`, consultados por `ControladorCombate`, para
  evitar el adelanto del tercer golpe corto del héroe en los combos de IA y
  permitir índices arbitrarios sin cambiar el combo del héroe. Datos de Warrok: ataques sueltos + `attack>2` (presión,
  1,15, `max_consecutivos 2`) y `attack>2>3` (remate, 0,50, condiciones de no
  bloqueo/rodada, `max_consecutivos 1`). El token de `CoordinacionGrupoIA` se
  reserva durante todo el combo y se libera al terminar, cortar, morir o ser
  interrumpido; el cooldown global/propio se renueva al cerrar el combo y el de
  ficha se fija una vez al conjunto. Test: `tests/ia/ia_combos_enemigos.gd`.

### Fase IA 8.4 — Reacciones, aturdimiento, muerte y huida ✅

Decisiones del usuario: por defecto los enemigos no tienen poise, ni huyen ni
se curan; la hiperarmadura es un booleano de cada ataque. Todo lo nuevo está
apagado por defecto y Warrok no cambia de comportamiento.

- **Hiperarmadura:** `DefinicionAtaque.hiperarmadura`. `Personaje.recibir_golpe`
  pregunta `_resiste_interrupcion()`: con hiperarmadura el daño entra pero no
  hay `hurt` ni cancelación (héroe y enemigos). Se quitó el campo sin uso de
  `PerfilAtaqueIA`.
- **Poise** (`DefinicionCombateIA.poise`, 0 = sin poise): los golpes suman sin
  interrumpir; al llegar al umbral la postura se rompe y aturde
  `poise_aturdimiento`; se vacía tras `poise_reinicio` s sin golpes.
- **Reacción al daño:** `reaccion_contraatacar/bloquear/retroceder` (más la
  esquiva existente `esquivar_tras_golpe`), un sorteo por golpe, con
  `reaccion_dano_retardo` y caducidad. Contraatacar ignora el cooldown pero
  respeta el turno de grupo.
- **Aturdimiento:** el aturdido (parry o postura) suelta el turno de ataque
  (`CoordinacionGrupoIA._disponible`), olvida reacciones y guardia.
- **Muerte:** `_al_morir_ia()` corta el combo, suelta token y reserva, vacía la
  pila, emite `murio` y pide refuerzos; vale también para el sparring, que al
  revivir recarga todo.
- **Huida y curación:** modo `HUIR` (`huir_salud`, `huir_distancia`,
  `huir_duracion`, `huidas_max`, `curar_usos`, `curar_cantidad`,
  `curar_distancia`, `curar_tiempo`). Se cura quieto con destello verde (sin
  clip) solo a `curar_distancia` o más; la huida acaba al curarse o al agotar
  el tiempo, y un golpe no la corta.
- **Pérdida de objetivo:** al acabar la investigación lejos de casa entra en
  `VOLVER` (y se cura al llegar); cerca de casa, patrulla.
- **Refuerzos:** `pedir_refuerzos` / `radio_refuerzos`: los aliados acuden a
  investigar el sitio de la muerte y heredan al asesino.
- **Tests:** `ia_poise` (ampliado), `ia_hiperarmadura`, `ia_reaccion_dano`,
  `ia_aturdimiento`, `ia_muerte`, `ia_revivir`, `ia_huida`, `ia_refuerzos`,
  `ia_perdida_objetivo`.
- **Escena principal (valle 3D):** `run/main_scene` apunta a
  `scenes/valle_p1.tscn` (`Heroe`, `Objetivo3D`, `Camara`, `Mundo` GLB y HUD global
  `Estado`). El modo debug F2 está integrado en el valle (`GuiaDebug3D`, selección
  por rayo 3D, editor de ataques y radio de hurt 3D). La antigua arena 2D y su
  pipeline fueron eliminados; `tests/ia/arena_ia.gd` usa la escena sintética.
  Tests: `valle_p1`, `valle_p1_combate`, `valle_p1_animaciones` y `valle_p1_debug`.
- **IA por definiciones de nivel (2026-12-17):** se retiró `nivel_ia` de
  `DefinicionIA` y toda la escala numérica `NivelIA` (`scripts/ia/nivel_ia.gd`
  y `tests/ia/ia_nivel.gd`): cada `.tres` de `definiciones/ia/` es un nivel o
  conducta completa (perfiles, reacciones, guardia, grupo y trayectoria tal
  cual) y el enemigo elige una ficha ya creada en `DefinicionPersonaje.ia`.
  La extinta ficha de Warrok pasa a `definiciones/ia/enemy/strong_slow_lv2.tres`
  (`id = "enemy/strong_slow_lv2"`), referenciada por `definiciones/warrok.tres`. Sus perfiles
  son genéricos por índice del combo por defecto (`1`, `2`, `3`, `1>2`,
  `1>2>3`), sin ids de ataques ni de combo de Warrok, para reutilizarlos con
  otros enemigos; conserva el repertorio activo de antes (sin perfil de
  emboscada). `PerfilAtaqueIA` ya no tiene `nivel_minimo` ni `es_poder`;
  `es_emboscada` queda solo como condición situacional (objetivo de espaldas o
  apertura). Los componentes leen directamente los datos de la ficha.
- **Héroe renombrado a Artzai:** `scenes/artzai.tscn`, `definiciones/artzai.tres`,
  `shaders/artzai.gdshader`, `assets/characters/ARTZAI/` (sprites
  `ARTZAI_*`), `assets/ui/avatar_artzai.png` y el nodo `Artzai` en las escenas.
  Los informes antiguos de `informes/` conservan el nombre anterior.
- **Un solo enemigo:** se borraron UAL1 (`definiciones/ual1.tres`,
  `ia/ual1.tres`, `scenes/enemigo_ual1.tscn`), `scenes/warrok_enemigo.tscn`
  y las fichas `warrok_arena`. Solo queda Warrok (`warrok.tscn` +
  `warrok.tres` + `ia/enemy/strong_slow_lv2.tres`); los tests usan `warrok.tscn`.
- **Siguiente:** fase 8.5 (coordinación de grupos); repertorios por arquetipo
  cuando haya modelos nuevos.

El mundo sigue siendo 2D (`CharacterBody2D`, colisiones 2D, Y-sort) con el cuerpo 3D renderizado en un SubViewport; el roadmap habla de `CharacterBody3D`/`Area3D`, pero se mantiene el mundo 2D para no romper escenarios ni colisiones. Las hitbox/hurtbox se resuelven por datos en lugar de con Area.

Para crear un personaje nuevo:

1. Duplicar un `.tres` y cambiar movimiento, cuerpo, estadísticas, hurtbox, combo y magias.
2. Partir de una escena de personaje existente (`scenes/artzai.tscn` o `scenes/warrok.tscn`, que ya traen `Visual`, `Pies` y todos los componentes), cambiar el script de la raíz al cerebro (`Jugador`, `Enemigo` o uno propio) y asignar `definicion`. Si falta algún componente en la escena, la raíz lo crea al arrancar.
3. Si necesita un comportamiento especial, usar `DefinicionAtaque.efecto` o `DefinicionMagia.efecto`, sustituir el script de un componente por una subclase (como `ControladorRayo` en `Magia`) o sobrescribir los hooks del cerebro (`_actualizar_control`, `_al_onda`, `_al_parry`...).

Hit zones: se resuelven por datos (círculo, cono o rectángulo), sin Area2D. Cada ataque define su zona y cada personaje su hurtbox (`zona_cuerpo`).

Ajustes por escena (herencia por capas, todos los personajes): la definición manda en todo lo que declara y solo la escena gana si escribe ese campo explícitamente (en la escena propia o en la que instancia al personaje); los defaults del script no cuentan. `scenes/artzai.tscn` ya no declara parámetros: `walk_speed`, velocidades de animación, `pose_bloqueo`, `pose_lanzar`, `multiplicador_velocidad_ataque`, `duracion_ataque`, `recuperacion_tras_combo`, `carga_primer_ataque`, `modelo_3d`, `animaciones_3d`, `mezclas_animacion`, `fases_golpe`, `impactos_golpe`, `velocidad_uniforme_suelo` y el resto de la locomoción salen de `definiciones/artzai.tres` (y sus ataques/clips/esquivas). En los enemigos hay además la capa de `DefinicionIA` (comportamiento y `ajustes`): la instancia manda sobre la ficha y esta sobre los defaults (ver «Ajustes de enemigo por capas»). `Personaje._aplicar_capa()` recorre **todos** los campos exportados de cada recurso de definición con el mismo nombre en el nodo (más alias como `vida_base → vida_max` y `escala → escala_heroe`); añadir un campo exportado a `DefinicionMovimiento`, `DefinicionCuerpo`, `DefinicionPersonaje` o `DefinicionIA` lo aplica sin tocar `Personaje`. También cuentan como override los `set` hechos por código antes de `_ready` (distintos del default del script), no solo los serializados en escena.

Fijado de objetivo: L3 (click del stick izquierdo) o Tab (teclado) fija al enemigo **visible o alertado** más cercano y lo mantiene fijado hasta volver a pulsar; en el sistema 2D (`Jugador`) R3 o R pasa al siguiente visible o alertado. El stick derecho (incluido su click) no cambia de objetivo ni lo suelta: queda reservado para rotar la cámara, también con un enemigo fijado; en el valle 3D (`scripts/camara_valle.gd`) gira la cámara de forma orbital alrededor del héroe (rumbo con el eje X, elevación con el eje Y), manteniéndolo como punto de referencia y girando también las direcciones de movimiento del héroe. Cómo cambiar de objetivo en el valle 3D con uno ya fijado queda pendiente de decisión (no hay atajo de «siguiente objetivo» por ahora); tests `valle_fijado.gd` y `valle_camara.gd`. Sus acciones de InputMap son `camara_izquierda`, `camara_derecha`, `camara_arriba` y `camara_abajo`, enlazadas a `JOY_AXIS_RIGHT_X/Y`. Un enemigo con `DefinicionIA` alertado (SOSPECHA, INVESTIGAR o COMBATE, o consciencia ≥ `sospecha_umbral`) se puede adquirir aunque una pared corte la línea de visión, pero debe seguir en pantalla: un alertado fuera de cámara no se adquiere. Los enemigos sin ficha de IA (LEGADO) mantienen el requisito de visión. Una vez fijado, el objetivo se conserva aunque pierda la alerta, salga de pantalla o quede tras una pared; solo se abandona al soltarlo. Si el objetivo muere o desaparece y queda al menos otro candidato, el relevo es automático al más cercano pasando por `fijar()` (mirada, barra y marcador), sin soltar el modo fijado ni dejar huérfano el marcador anterior; si no queda ninguno, el fijado sigue activo sin objetivo ni marcador y no se reengancha cuando aparezca otro más tarde. En el sparring la muerte es temporal: se releva igual al morir y al revivir ya no recupera el fijado salvo que se vuelva a fijar. El fijado no permite golpear a través del muro: `Hitbox` sigue comprobando la línea de visión. Tests: `tests/combate/fijado_alerta.gd` y `tests/combate/fijado_relevo.gd` (relevo por muerte y desaparición, sin candidatos, respeto a la lista y sparring). El héroe mira al enemigo fijado, puede moverse en cualquier dirección y dirige hacia él sus golpes y magias. El héroe usa el modelo Brute con esqueleto y hacha; el maniquí y el enemigo comparten la ficha única de Warrok (`warrok.tres`). Ambos van por el mismo cuerpo 3D isométrico y orientación continua de 360°.

Rayo: se carga manteniendo **L2** o C; un toque corto cancela la carga sin gastar magia ni disparar. Parry: R1 o V; cuesta 8 de stamina y, si coincide con la ventana del golpe enemigo, lo anula y aturde al enemigo 2,2 s. Si el parry acierta y se sigue manteniendo cubrirse, vuelve al bloqueo en lugar de quedar en idle; si falla, la defensa persistente también retoma `block` mientras L1 siga pulsado. Cubrirse: L1 o Z; reduce el daño, se puede andar al 45 % con los clips compuestos `defense_walk*` y el golpe lanza al héroe hacia atrás; cada impacto cuesta 10 de stamina y sin ella la guardia se rompe. Al soltar la guardia estando de pie y parado se reproduce `levantarse`; agachado se vuelve a cuclillas. Agacharse: cuadrado o Ctrl (toggle persistente, no corre, no reduce daño). Poción: **cruceta arriba** o E; 2 s bebiendo e indefenso, y al terminar recupera todos los PS. La cruceta ya no mueve: el desplazamiento es el stick izquierdo o WASD/flechas. Correr con R2; atacar con X/cruz; rodar con círculo (dirección del stick izquierdo; cuesta 25 de stamina y sin ella no arranca). Desde la guardia arrancan ataque, voltereta, poción, magia y parry, y al terminar se vuelve a `block` si L1 sigue pulsado. La arena tiene Warrok: `Mundo/Warrok` es el sparring (`sparring = true`, revive), usa la misma IA móvil (`estatico = false`) y lleva `atacar = true` (golpean cuando perciben al héroe, dentro de `distancia_ataque` y con `cooldown_ataque`). Warrok bloquea muy poco (5 % con cooldown de 10 s) y usa sobre todo la esquiva direccional (`dodge_*`) para intentar esquivar los golpes. Con `atacar = false` siguen percibiendo y girando, pero no golpean.

El stick izquierdo se lee por ejes crudos, no por acciones digitales, para conservar el ángulo analógico. El primer golpe de Brute arranca con el 60 % de la carga (`carga_primer_ataque = 0.6`) y, desde la fase 3, el ataque compromete al personaje: no se camina mientras dura. Los combos están siempre activos: pulsar dentro de la ventana encadena el revés y el giro bajo, y el tercero remata con la onda expansiva.

Ajustes de combate del héroe Brute (en `DefinicionMovimiento` de `definiciones/artzai.tres`, no en la escena): `walk_speed = 75`, `velocidad_anim_ataque = 4.0`, `multiplicador_velocidad_ataque = 1.15`, `duracion_ataque = 0.85` s (base; el modelo estándar de los ataques usa anticipación/activo/recuperación, así que `velocidad_animacion` ya no interviene en ellos), `carga_primer_ataque = 0.6` (legado), `pose_bloqueo = 0.0`, `pose_lanzar = 0.9` y `recuperacion_tras_combo = 0.8` s. El primer y el segundo golpe salen del ataque doble `Combo Attack Ver. 3`; el tercero mantenido es el `Run Jump Attack` y el corto es `attack3_simple` (Downward). El enemigo/sparring usa la ficha de Warrok, independiente de la del héroe y con su propio multiplicador.

Oclusión: la ventana de transparencia vuelve a aplicarse al edificio entero (no tira a tira). No se abre hasta que el artzai está al menos `margen_oclusion = 12` px (a escala 1) por detrás de la base del edificio, para no transparentar casas que quedan detrás del héroe.

Sparring: activo en la arena con `sparring = true` en el héroe y en `Mundo/Warrok` (el sparring de Warrok, con la misma IA móvil que el enemigo). Al llegar a 0 PS ambos reproducen el move de muerte y, tras `tiempo_revivir = 2.0` s en la arena, vuelven a la vida con la barra llena; no desaparecen. Warrok comparte ficha, valores efectivos e IA con bloqueo muy ocasional y esquiva direccional (`dodge_*`). El antiguo Brute `Enemigo` ya no existe.

Ataque tras voltereta: si se pulsa ataque mientras se rueda, al terminar el rodar el héroe ejecuta una patada (`Standing Melee Attack Kick`) en la misma dirección de la rodada y deja una marca de derrape en el suelo. Ese golpe tiene una fase de reposo forzada y no deja mover al héroe. Brute no trae la estela recta del pastor, así que se ejecuta sin ella.

Interrupción por impacto: el primer golpe que impacta cancela el ataque que el rival tuviera en curso. Si el héroe golpea al enemigo mientras este carga un ataque, ese ataque ya no sale; y lo mismo al revés.

### Ajustes de enemigo por capas (parametrización)

Cada arquetipo de enemigo comparte el bloque `AjustesEnemigo`
(`scripts/ia/definiciones/ajustes_enemigo.gd`), asignado en
`DefinicionIA.ajustes`. Es el mismo esquema para todos; los campos no usados se
quedan en 0 y se ignoran.

| Campo | Tipo | Uso |
|---|---|---|
| `escala` | `float` | Tamaño visual (equivale a `escala_heroe`). 0 = no sobrescribe. |
| `radio_pies` | `float` | Huella de la colisión de los pies (px antes de la escala). 0 = no sobrescribe. |
| `distancia_ataque` | `float` | Distancia (px de pantalla) a la que ataca. 0 = no sobrescribe. |
| `distancia_persecucion` | `float` | Distancia de persecución del cerebro legado. 0 = no sobrescribe. |
| `cooldown_ataque` | `float` | Segundos entre ataques. 0 = no sobrescribe. |
| `parry_inicio` | `float` | Ventana de parry por defecto de sus ataques (segundos desde el inicio). 0 = no declara. |
| `parry_duracion` | `float` | Duración de esa ventana por defecto. 0 = hasta el impacto. |
| `parryable` | `bool` | `false` veta el parry de todos los golpes del arquetipo. |

**Precedencia: instancia > ficha > default.**

1. El valor escrito en la instancia de escena manda siempre que se haya cambiado
   respecto de su default (`Enemigo.DISTANCIA_ATAQUE`, `Personaje.radio_pies`,
   etc.). Dos instancias del mismo enemigo pueden afinarse por separado en el
   Inspector.
2. Si la instancia sigue en su default, se aplica `DefinicionIA.ajustes`.
3. Sin ajustes, se mantienen los defaults de `Personaje`/`Enemigo`.

`Enemigo.parry_inicio/parry_duracion` son los overrides de instancia de la
ventana por defecto (0 = usar la ficha o el modo legado del ataque).
**Herencia por capas (todos los personajes, héroe incluido; 2026-12-16):** un
personaje hereda **solo** de su definición. `Personaje._aplicar_definicion()` en
modo capas (`Personaje._usa_capas_definicion()` devuelve `true`; `Enemigo` lo
mantiene) pone cada valor de la definición salvo que la escena lo escriba
explícitamente: la raíz de la propia escena del personaje (`scenes/artzai.tscn`,
`warrok.tscn`) o la escena que lo instancia (`arena.tscn`),
leídas con `SceneState`; por código, con `sobrescribir(propiedad, valor)`. Los
defaults del script no cuentan; revertir el valor en el inspector devuelve el
control a la definición. En diccionarios (`animaciones_3d`, `mezclas_animacion`,
`fases_golpe`, `impactos_golpe`) lo explícito de la escena se fusiona por claves:
pisa solo sus claves y el resto se hereda. `scenes/artzai.tscn` ya no declara
parámetros: conserva solo estructura; el modelo, `animaciones_3d`, `pose_reposo`,
`mezclas_animacion`, `walk_speed`, velocidades de animación, poses, ajustes de
ataque base, marcas y la uniformidad de velocidad (`velocidad_uniforme_suelo`)
salen de `definiciones/artzai.tres` y de sus ataques, clips, esquivas y magias.
El modo debug F2 muestra `definiciones/artzai.tres` como archivo de las filas
generales del héroe. Al guardar cualquier `.tres` de definición con el juego en
marcha, `RecargaEnVivo` refresca todos los parámetros del nodo y recalcula los
derivados del cuerpo/sprite (velocidades, fases, mezclas, carga, estela) sin
reiniciar la escena.
`fases_golpe`/`impactos_golpe` se derivan de los clips de todos los ataques
(`DefinicionPersonaje.fases_golpe_desde_ataques()`/`impactos_golpe_desde_ataques()`),
usando `DefinicionCuerpo` como base para clips sin ataque (`attack3_simple`).
`Enemigo._aplicar_definicion()` aplica encima los ajustes de la ficha de IA
(escala, pies, distancias, cooldown, parry) con la misma regla, todo antes de
montar el cuerpo; `Enemigo.ventana_parry_defecto()` devuelve la ventana ya
resuelta para `ControladorCombate`. Warrok es una escena independiente y no
hereda nada de `artzai.tscn`. Test: `tests/personajes/definicion_capas.gd`
(herencia, overrides y fusión de diccionarios en Warrok y en el héroe);
`tests/movimiento/animaciones_brute.gd` comprueba el mapeo heredado del héroe.

Ficha actual única: `definiciones/ia/enemy/strong_slow_lv2.tres` (escala 3.0, 120/320 px, 2.8 s).
`scenes/warrok.tscn` es independiente (no hereda de `artzai.tscn`) y solo
declara script y definición. Las instancias de la
escena solo fijan posición y `sparring`.

El test es `tests/ia/ia_ajustes.gd`: fichas, capas instancia/ficha/default, dos
instancias con valores distintos, tamaño de los pies, ventana de parry por
defecto en `ControladorDefensa` y veto `parryable`.

## Progreso del roadmap de HUD

Seguimiento de `roadmap_hud_soulslike_isometrico.pdf`. La HUD es una capa de
presentación: escucha señales y dibuja; no decide combate ni balance. El estado
sigue en `Estado` y su API pública no cambia.

### Fase 1. Base del HUD y barras del jugador (✅)

- **Estado y HUD separados.** `scripts/estado.gd` conserva PS, magia, stamina,
  nivel y la API (`configurar`, `danar`, `curar`, `subir_nivel`, `gastar_magia`,
  `tiene_magia`, `consumir_magia`, `gastar_stamina`, `tiene_stamina`,
  `consumir_stamina`, señales `cambio`, `danado` y `recurso_insuficiente`). El
  HUD es un nodo hijo
  (`HUDJuego` en `scripts/hud/hud.gd`) que solo escucha `cambio` y
  `recurso_insuficiente`. Si se borra el HUD, el juego sigue funcionando.
- **Barra reutilizable.** `BarraRecurso` (`scripts/hud/barra_recurso.gd`) pinta
  relleno real sin interpolar, rastro de daño retardado (~0,5 s), recuperación
  continua y aviso breve; el fondo oscuro es opcional (`mostrar_fondo`).
  `EstiloBarra` (`scripts/hud/estilo_barra.gd`) expone colores, grosor,
  `px_por_punto`, `largo_max`, tiempos, fondo/adornos y números opcionales en el
  Inspector.
- **Vida con daño retardado y magia con aviso.** El relleno baja al instante;
  el rastro crema permanece y luego baja. `Estado` emite
  `recurso_insuficiente("magia"|"stamina")` en lugar de tocar barras.
- **Píxeles enteros.** Tamaños y tramos de barra se redondean en pantalla; el
  retrato del héroe Brute (`assets/ui/avatar_brute.png`) usa filtro linear para
  que su escalado no se vea dentado.
- **Números solo en PS.** La barra de vida muestra `actual/máximo` por
  defecto, sin etiqueta (el color ya identifica el recurso). Magia y stamina
  no escriben cifra: heredan el bloque y no reservan ancho extra
  (`ancho_extra_numeros()` devuelve 0), así que la esquina no deja huecos
  huérfanos. El texto de PS usa **Cinzel** (`assets/ui/fonts/Cinzel.ttf`,
  SIL OFL) con MSDF y un engrosado sintético; sin fondo va a la derecha de la
  barra (`numeros_fuera`) con contorno oscuro de 2 px para leerse sobre el
  juego. Se puede apagar con `BarraRecurso.mostrar_numeros` o
  `EstiloBarra.mostrar_numeros`; ambos flags se respetan.

### Fase 2. Stamina (✅)

- Barra de stamina independiente, debajo de PS y magia.
- Gasto y regeneración visibles en `Estado` (ya existentes en la lógica de
  combate); la barra refleja cada `cambio`.
- Aviso de stamina insuficiente con el mismo evento que la magia.
- Agotamiento: con stamina a 0 el borde se vuelve rojo, sin parpadeo continuo.
- La stamina permanece visible siempre, también llena: se descartó la
  ocultación al llenarse para que el recurso esté siempre a la vista. La barra
  no lleva cifra, así que no queda un número flotando sin barra.

### Fase 3. Estado del personaje (🟡 parcial)

- Viñeta de daño: `Estado.danado` dispara un pulso rojo en los bordes.
  `Atenuador` usa un gradiente radial y no bloquea la entrada.
- Aviso de vida baja: por debajo del 25 % la viñeta respira despacio; es la
  única alarma continua permitida.
- Curación visible: la barra de vida sube de forma continua al curar.
- Pantalla de muerte: con PS a 0 se oculta el HUD de combate y queda solo
  (salvo en la arena, que la desactiva para revivir a los 2 s sin cartel)
  «HAS MUERTO»; al revivir (sparring o curación) se retira.
- Pendiente: estados alterados (veneno, sangrado, mejoras) y su acumulación.

### Fase 4. Atajos (🟡 parcial)

- `Atajos` (`scripts/hud/atajos.gd`) es una columna superior izquierda con tres
  ranuras compactas de **46 × 46 px** apiladas en vertical: **HACHA**, **RAYO**
  y **POCION**. Vive integrada dentro de `EsquinaJugador`, colgando justo bajo
  el medallón del avatar, con su mismo margen izquierdo y un pequeño enganche
  de oro desde el lauburu hasta el primer cuadro; se expone igualmente como
  `hud.atajos`, no bloquea la entrada y se oculta al morir junto al resto del
  HUD de combate.
- Iconos **procedurales** en `ArteHUD` (`icono_hacha`, `icono_rayo`,
  `icono_pocion`), etiquetas Cinzel en mayúsculas con contorno y **cuadros con
  relleno negro casi opaco** (`Color(0.02, 0.02, 0.02, 0.92)`): no hay placa
  contenedora, solo los tres cuadros. Las tres ranuras se dibujan exactamente
  iguales: mismo relleno negro, borde de hierro tenue, grosor y opacidad; no
  hay marca lateral ni selector de activa. La colocación, el tamaño y la escala
  son exports del Inspector.
- El coste del rayo se lee de `Estado.coste_rayo` si existe; sin `Estado` la
  pieza monta igual y simplemente no muestra cifra. No hay ciclo de selección,
  inventario ni contador de usos inventado.
- Pendiente: selección/ciclo real de armas y magias, usos de poción, cambio de
  atajo con transición y estado gris para atajos no disponibles.

### Fase 5. Enemigos (🟡 básico)

- `BarraEnemigo` (`scripts/hud/barra_enemigo.gd`) sustituye la HUD fija de la
  parte superior de la pantalla por una barra anclada sobre la cabeza del
  enemigo, en espacio de mundo y con la escala de perspectiva.
- Aparece al recibir daño o al fijar el objetivo; el fijado la mantiene visible
  y después se desvanece sola. Es una línea muy fina, sin números ni rastro,
  para no obstaculizar el combate.
- Pendiente: daño acumulado del combo, marcas de aturdimiento/ruptura de guardia
  y pulido de la transición.

### Estética gótica procedural (transversal)

La referencia visual es un HUD de fantasía oscura: hierro envejecido, piedra
casi negra, oro viejo, remaches, puntas, calaveras, gemas/orbes y relleno
líquido. No se copian assets: todo se dibuja con primitivas, shaders y texturas
de ruido generadas y cacheadas en `scripts/hud/arte_hud.gd`.

- **`ArteHUD`:** genera una sola vez texturas de hierro, piedra y arañazos con
  `FastNoiseLite`/`ImageTexture`; ofrece remaches, puntas, calaveras, filigrana,
  trenza circular, lauburu e iconos de hacha, rayo y poción reutilizables. No se
  regenera nada por frame.
- **`EsquinaJugador` (bloque gótico de barras):** sin placa de piedra ni fondo
  detrás de las barras; el estado se lee directamente sobre el juego. PS es la
  barra gruesa (16 px) y la única con cifra; magia y stamina son líneas finas
  (8 px) **pegadas** debajo, sin `separacion_barras`, con el mismo arranque y
  el mismo largo para que el bloque cierre a la derecha como una sola pieza.
  `hilo_superior`/`hilo_inferior` de `EstiloBarra` reparten los hilos: solo PS
  abre el borde superior y cada barra cierra el inferior, de modo que cada
  unión comparte una línea. Un raíl de hierro/oro con gemas en las uniones y
  un gablete apuntado sobre PS refuerzan el bloque como una pieza gótica. El
  medallón del avatar muestra el busto del héroe Brute
  (`assets/ui/avatar_brute.png`) dentro de una corona de **trenzado celta**
  procedural (dos hebras sinusoidales con sombra de hierro). Como única
  floritura lleva un **lauburu grande** (radio ~13 px) centrado abajo, trazado
  con la geometría tradicional de cuatro cabezas de coma (tres arcos SVG por
  brazo), relleno de oro con filo de hierro y pin central; no hay gemas, puntas
  cardinales, calavera ni otros adornos. El retrato queda libre dentro de su
  máscara circular. La columna de atajos se monta como hija justo debajo del
  medallón, con ranuras de 46 × 46 px en vertical, cada una con su relleno
  negro y sin placa contenedora, alineada con su margen izquierdo y unida por
  un enganche de oro, de modo que avatar, barras y atajos
  se leen como una sola pieza. La cifra de PS va fuera, a la derecha, en Cinzel
  11 con contorno de 2 px.
- **`BarraRecurso`:** sigue siendo la pieza reutilizable para jugador, enemigos
  y futuros jefes. El marco metálico con bisel, remaches, gema y rastro se
  conserva para enemigos y jefes; el fondo oscuro es configurable
  (`EstiloBarra.mostrar_fondo`) y el marco fino del jugador se activa con
  `usar_adornos_finos`: filo oscuro, hilos superior/inferior y arquería, sin
  gema de inicio ni remate en punta. El relleno por bandas (líquido), el menisco
  y el brillo lento no cambian.
- **`BarraEnemigo`:** línea de vida mínima (52 × 3 de diseño), sin números,
  marco metálico, remaches, gema, borde ni rastro. Mantiene su fondo oscuro
  semitransparente (`mostrar_fondo` activo) y el relleno de vida actual; a ese
  grosor un segundo color de rastro ensuciaba más que informaba. Conserva
  aparición por daño/fijado, desvanecimiento, ocultación al morir y
  compensación del `CanvasModulate` nocturno.
- **`Atenuador`:** viñeta de sangre más oscura y esquinas de hierro forjado,
  visibles solo con daño o vida baja.
- **`AvisoMuerte`:** panel central de piedra/hierro con remaches, puntas,
  calavera, título y subtítulo en Cinzel. Al morir se oculta también la barra
  de mundo mediante el grupo `hud_mundo`.
- **Paleta:** vida `#C41F28`, magia violeta `#7B3FC4` (sustituye al turquesa
  para acercarse al orbe de maná de la referencia), stamina `#8FB53E`, oro
  viejo `#A9833F` y texto hueso `#F0DEC0`. Los colores siguen siendo ajustables
  desde `Estado`/`EstiloBarra` en el Inspector.
- **Fuente:** Cinzel importada con MSDF, sin subpixel positioning, para que los
  números se mantengan nítidos al escalar la barra de mundo. La licencia está
  en `assets/ui/fonts/OFL.txt`.

### Pendiente

- **Fase 3:** estados alterados y acumulación (la viñeta, el aviso de vida
  baja, la curación visible y la pantalla de muerte ya están).
- **Fase 4:** ciclo real de atajos, usos de poción, transiciones y gris para
  atajos no disponibles (la tira de tres ranuras seleccionadas ya está).
- **Fase 6:** barra de jefe con nombre y marcas de fase.
- **Fase 7:** avisos de recogida, contador de moneda, interacción contextual,
  nombre de zona y objetos del suelo destacados.
- **Fase 8:** diálogos, texto progresivo, opciones y bocadillos.
- **Fase 9:** atenuación global, escala/opacidad, paletas para daltonismo y
  tamaño de subtítulos. Los números ya son opcionales con los flags actuales.
- Visibilidad contextual completa (exploración/combate/jefe/diálogo/muerte):
  la base está preparada, pero falta la señal de inicio/fin de combate y de
  diálogo.

### Pruebas de HUD

- `tests/hud/hud_barras.gd`: separación estado/HUD, API de `Estado`, rastro
  retardado, avisos de magia y stamina, agotamiento, stamina siempre visible
  al llenarse, píxeles enteros y números solo en PS con formato `actual/máximo`.
  Comprueba además el bloque: las tres barras del jugador sin fondo, PS de
  16 px frente a magia/stamina de 8 px, sin hueco entre ellas, mismo arranque
  y mismo largo, hilos compartidos, cifra externa legible (11 px) y ancho
  reservado solo para PS (magia y stamina devuelven 0).
- `tests/hud/hud_estado.gd`: viñeta de daño, aviso de vida baja, pantalla de
  muerte, número de vida actual/máximo y vuelta al estado normal al revivir.
- `tests/hud/hud_enemigo.gd`: barra de mundo sobre el enemigo, aparición al dañar,
  altura de 2–3 px, ausencia de números, borde, gema y rastro, compensación del
  `CanvasModulate`, ocultación al morir, fijado y desvanecimiento. Verifica que
  el rediseño del jugador no cambia su estilo: la barra de enemigo conserva
  fondo oscuro, sin adornos finos ni números externos.
- `tests/hud/hud_atajos.gd`: columna integrada en la esquina y expuesta como
  `hud.atajos`, colgando bajo el avatar en la mitad superior, alineada con el
  medallón, dentro de pantalla y sin solape con las barras; ranuras de 46 × 46
  px apiladas en vertical (misma x, cada una bajo la anterior, sin solaparse),
  tres cuadros con relleno negro y estilo uniforme, sin selector ni marca de
  activa, etiqueta más larga dentro de la ranura, coste del
  rayo leído de `Estado`, píxeles enteros, ocultación al morir, sin bloquear
  entrada y montaje correcto sin `Estado`.
- Las pruebas se ejecutan con
  `timeout 120 godot --headless --path . --script tests/<archivo>.gd`.
  `tests/combate/combate.gd` necesita renderizador (hace capturas) y no debe lanzarse
  con `--headless`.

## Progreso de paneles

Los paneles son presentación: escuchan señales y dibujan, emiten intenciones y
no deciden combate, HUD, IA ni escenas. Viven en su propia `CanvasLayer`
(`Paneles`, layer 20) montada por el autoload `Estado`, con
`PROCESS_MODE_ALWAYS` para seguir leyendo entrada con el árbol pausado.

### Fase 1. Pausa (✅)

- **Apertura:** Start del mando (`JOY_BUTTON_START`) o Esc. La acción `pausa`
  se registra en runtime desde `PanelPausa` (no hay sección `[input]` en
  `project.godot`), sin duplicar eventos si ya existiera. Círculo
  (`JOY_BUTTON_B`), Esc y `ui_cancel` cierran/retroceden.
- **Menú:** `scripts/paneles/pausa.gd` monta dos opciones, «Reanudar» y
  «Salir del juego». No hay opciones ni inventario inventados.
- **Dueño único de la pausa:** `get_tree().paused = true/false` solo desde
  `PanelPausa`; la capa y el panel son `PROCESS_MODE_ALWAYS`. La transición de
  0,15 s bloquea dobles toggles y el evento se marca como manejado.
- **Foco y navegación:** foco inicial en «Reanudar»; arriba/abajo e
  izquierda/derecha mueven en ciclo; la cruz/X (`JOY_BUTTON_A`), Enter y
  Espacio activan la fila enfocada; el ratón posa y pulsa. Foco = hilo dorado
  de 1 px + diamante de 3 px; «Salir» lleva un diamante de sangre mínimo como
  única marca destructiva. El cuadrado (`JOY_BUTTON_X`) no se usa.
- **Estilo:** `scripts/paneles/estilo_panel.gd` (`EstiloPanel`, Resource con
  `@export`) reúne velo 0,60, fondo `#0B0A09` al 0,92, hueso, oro viejo, filo
  de 1 px, corchetes, tres remaches, Cinzel y transición ease-out. Un solo
  adorno: una punta dorada sobre el marco.
- **Base reutilizable:** `scripts/paneles/panel.gd` (`PanelBase`) aporta velo,
  marco, layout, mensaje opcional, foco, navegación teclado/mando/ratón,
  apertura/cierre y la señal `opcion_elegida(id)`; las subclases solo declaran
  opciones y ganchos. Registra en runtime `panel_aceptar` (A/Enter/Espacio) y
  `panel_cancelar` (B/Esc/Retroceso), con `ui_accept`/`ui_cancel` como
  respaldo.
- **Muerte:** con `Estado.ps <= 0` la pausa no se abre; la pantalla de muerte
  conserva la prioridad.
- **Entrada compartida y despause diferido:** `atacar` y `panel_aceptar`
  comparten la cruz/X (`JOY_BUTTON_A`) y Espacio. `set_input_as_handled()` no
  limpia `Input.is_action_just_pressed("atacar")`, así que no se despausa
  dentro de `_input`: `PanelPausa` deja pasar un frame completo con el árbol
  detenido (contador en `_process`, que corre con `PROCESS_MODE_ALWAYS`), no
  reanuda mientras `atacar` siga recién pulsado y limpia el buffer antes y
  después de `paused = false`. Al reanudar con X o Espacio el héroe no ataca.
  La salida real de la aplicación sí despausa y llama a `quit()` sin esperar,
  porque no hay frame de gameplay.

### Fase 2. Confirmación de salida (✅)

- «Salir del juego» ya no cierra directo: abre
  `scripts/paneles/confirmacion.gd` (`PanelConfirmacion`), una modal
  reutilizable con señales `confirmado`/`cancelado` y textos exportados. No
  contiene lógica de salida: la pausa decide al confirmar.
- La modal titula «SALIR DEL JUEGO», muestra «Se cerrará la partida. ¿Seguro?»
  y ofrece «Salir» (destructiva, con diamante de sangre) y «Cancelar».
- Cruz/X confirma: emite `salir`, despausa, cierra modal y pausa y llama a
  `get_tree().quit()`. El flag `salir_cierra_aplicacion` permite a los tests y
  a un futuro menú decidir el destino sin cerrar el proceso.
- Círculo/Esc cancela: la modal se cierra, la pausa sigue abierta y detenida,
  y el foco vuelve a «Salir del juego».
- Con la modal abierta, la pausa no responde a Start, navegación ni activación:
  `PanelBase.modal` captura la entrada. La modal no dibuja otro velo a pantalla
  completa; refuerza solo el fondo de su propio panel para que no se lea el
  texto de detrás.

### Fase 3. Logo de Mitologika (✅)

- `scripts/paneles/logo.gd` (`LogoMitologika`) es un `Control` autodibujado y
  reutilizable. Exporta `texto`, `tamano_texto`, `escala`, `alineacion`,
  `con_lauburu` y `con_diamante`, y comparte los tokens de `EstiloPanel`.
- El wordmark «MITOLOGIKA» va en Cinzel hueso con contorno de 1 px. Encima
  lleva un lauburu pequeño en hueso con filo de hierro y debajo una línea fina
  hueso con un único diamante dorado. Sin imágenes, fuentes externas,
  degradados ni sombras.
- `PanelBase.cabecera` reserva un hueco opcional sobre el título y coloca el
  Control con `separacion_cabecera`; los paneles sin cabecera no cambian. Con
  cabecera se omite la punta superior del marco para dejar un solo adorno. El
  logo no captura ratón (`MOUSE_FILTER_IGNORE`).
- En la pausa se monta encima de «PAUSA», centrado. Cuando se abre la modal de
  salida, la pausa deja de dibujar su marco y oculta el logo: solo queda su
  velo y la modal dibuja su propio panel, sin apilar marcos.

### Pendiente de paneles

- Menú principal (continuar, nueva partida, opciones, salir).
- Opciones (volumen, pantalla, accesibilidad).
- Inventario cuando exista su contrato de datos; no se inventan objetos ni
  contadores.
- Reutilizar `PanelConfirmacion` para otras acciones destructivas cuando
  existan (borrar partida, salir desde el menú principal...).

### Pruebas de paneles

- `tests/hud/paneles_pausa.gd`: montaje en `Estado/Paneles/Pausa` con layer ≥ 20 y
  `PROCESS_MODE_ALWAYS`, acción `pausa` con Esc y Start, dos opciones exactas,
  acciones `panel_aceptar` (cruz/X = `JOY_BUTTON_A`, Enter, Espacio; no el
  cuadrado) y `panel_cancelar` (círculo = `JOY_BUTTON_B`, Esc), apertura/cierre
  real de `paused` con Esc, Start, X y círculo, foco inicial y navegación
  cíclica, ratón, «Reanudar» cierra, «Salir del juego» abre la modal sin emitir
  `salir`, círculo en la modal vuelve a la pausa con foco en Salir del juego,
  X en la modal confirma y cierra ambos paneles (con
  `salir_cierra_aplicacion = false`), la pausa no navega ni responde a Start
  por detrás, bloqueo con el héroe muerto, héroe inmóvil durante la pausa y
  vivo/móvil al reanudar, regresión del ataque compartido (X y Espacio sobre
  Reanudar, tras el despause diferido y al menos un frame de física, no
  arrancan `attack` ni dejan buffer), logo montado como cabecera, con texto
  MITOLOGIKA, sin capturar ratón, visible al abrir, dentro del panel, sin tapar
  la primera fila, oculto al cerrar y oculto con la modal abierta (recuperado
  al cancelar), buffer vacío y ausencia de nodos nuevos tras abrir/cerrar.
