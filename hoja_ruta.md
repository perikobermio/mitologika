# Hoja de ruta — Juego isométrico Pixel Art en Godot 4

## Fase 1. Definición visual

- Perspectiva: isométrica clásica 2:1 o perspectiva libre.
- Resolución interna y tamaño de sprites.
- Estilo: pixel art refinado, paleta, iluminación y nivel de detalle.
- Escala coherente entre personajes, puertas, edificios y mobiliario.
- Cámara fija, seguimiento o desplazamiento entre escenarios.
- Movimiento en cuatro u ocho direcciones.

Establecer estas reglas antes de generar grandes cantidades de arte mediante IA.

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
