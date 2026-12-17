# Roadmap de IA enemiga — Mitologika

**Versión:** 1.0 · **Fecha:** 2026-12-11
**Alcance:** inteligencia artificial de enemigos y jefes. No cubre el HUD, el
arte, la narrativa ni las mecánicas del héroe.
**Documento base:** este roadmap **expande la fase 8** de
`roadmap_combate_soulslike_isometrico.pdf` («IA enemiga»). Conserva sus seis
puntos (8.1–8.6) y añade los sistemas que hacen falta para que **cada tipo de
enemigo tenga su propia IA parametrizable** sin duplicar código.

---

## 0. Resumen ejecutivo

La IA actual del enemigo es un cerebro mínimo de ~180 líneas: si el héroe está
cerca, persigue; si está a distancia de ataque y el cooldown lo permite, golpea;
si no, deambula. Funciona para el sparring de la plaza, pero no permite crear
tipos de enemigo con personalidad propia, no coordina grupos, no percibe con
conos de visión, no usa navegación, no tiene fases de jefe y no se puede
balancear desde el Inspector.

Este roadmap propone una IA **híbrida, data-driven y legible**:

```text
Percepción → Memoria → Modo (HFSM) → Intención (pila) → Selección de ataque
(utilidad + tokens) → Acción (MaquinaEstados existente) → Movimiento (2D)
```

La idea vertebral es la misma que usa FromSoftware en Dark Souls/Elden Ring:
**una pila de objetivos, pesos que dependen del contexto y un puñado de
interrupciones**, no un planificador complejo. Encima se añaden las piezas que
el género exige: telegrafía legible, compromiso de animación, ventanas de parry,
poise, ataque por turnos en grupos y fases de jefe.

**Decisión de arquitectura:** no se adopta GOAP ni un árbol de comportamiento
completo en la primera versión. Se usa **HFSM de modos + utilidad para elegir
ataque + pila de intenciones + director de grupo**. Es más fácil de autorar,
depurar y testear, y encaja con la `MaquinaEstados` que ya existe. Si el juego
crece hasta necesitar planes de varios pasos, se podrá añadir un planificador
sin tirar nada (ver §5.7).

**Resultado esperado:** un `.tres` de `DefinicionIA` por arquetipo (soldado,
bruto, arquero, escudero, élite, jefe) que cambia percepción, spacing, ataques,
reacciones, coordinación y fases sin tocar GDScript.

---

## 1. Principios de diseño

La IA de un soulslike isométrico no debe ser «lista» en el sentido de un
shooter táctico. Debe ser **legible, justa, persistente y explotable con
conocimiento**. El jugador tiene que perder por no leer, no por no adivinar.

| Principio | Qué significa en este juego | Qué implica técnicamente |
|---|---|---|
| **Legibilidad** | Cada ataque se anuncia con cuerpo, sonido o VFX antes de dañar. | `anticipacion` ≥ 0,35 s, telegrafía distinta por ataque, VFX/SFX obligatorios. |
| **Compromiso** | El enemigo no cancela su ataque a mitad para esquivar o girar 180°. | La acción la manda `MaquinaEstados`; la IA solo decide antes de empezar. |
| **Justicia** | Nada golpea fuera de cámara, desde el suelo o sin aviso. | Sin ataques offscreen, sin tracking perfecto, sin leer botones. |
| **Predictibilidad** | El jugador puede aprender patrones y castigar recuperaciones. | Pesos con cooldowns, `max_consecutivos`, patrones de jefe estables. |
| **Variedad** | Dos enemigos del mismo tipo no se sienten clones. | RNG determinista por enemigo, pequeñas variaciones de spacing y pausa. |
| **Presión** | El enemigo no se queda mirando; amenaza, rodea y obliga a moverse. | Spacing táctico, strafes, roles de grupo, ataques de castigo. |
| **Legibilidad del grupo** | Varios enemigos no atacan a la vez sin orden. | Tokens de ataque, anillos cerca/lejos, roles. |
| **Autoría** | El diseñador ajusta sensaciones desde datos, no desde código. | `DefinicionIA` y subrecursos con curvas, pesos y validación. |
| **Depurabilidad** | Cualquier comportamiento raro se explica en pantalla. | Overlay de IA, puntuaciones de ataque, memoria, tokens y rutas. |
| **Rendimiento** | 20–50 enemigos sin tirones. | Tick escalonado, LOD de IA, caché de objetivos, navegación throttle. |

**Regla de oro del proyecto:** el HUD solo escucha y dibuja; la IA solo decide
intenciones; `Personaje`/`MaquinaEstados` ejecutan y comprometen. Ninguna capa
se salta a la otra.

---

## 2. Punto de partida real del código

### 2.1 Lo que ya existe

| Pieza | Archivo | Estado |
|---|---|---|
| Raíz común | `scripts/personaje.gd` | Componentes, orden de frame, hooks de cerebro. |
| Cerebro enemigo | `scripts/enemigo.gd` | Persecución, ataque por distancia/cooldown, deambular, sparring. |
| Máquina de acciones | `scripts/componentes/maquina_estados.gd` | Locomoción + acción, tabla de transiciones, interrupciones. |
| Combate | `scripts/componentes/controlador_combate.gd` | Ataques por `DefinicionCombo`/`DefinicionAtaque`, hitbox por datos, stamina, onda. |
| Movimiento | `scripts/componentes/controlador_movimiento.gd` | Isométrico 2D, orientación continua, aceleración/frenado, voltereta. |
| Defensa | `scripts/componentes/controlador_defensa.gd` | Bloqueo, parry con ventana, esquiva con i-frames. |
| Objetivo | `scripts/componentes/controlador_objetivo.gd` | Target lock del héroe, selección y marcador; admite visibles o alertados. |
| Detector | `scripts/componentes/detector_objetivos.gd` | Candidatos en pantalla: visibles o alertados (`Enemigo.esta_alerta`). |
| Datos | `scripts/definiciones/definicion_personaje.gd` | Movimiento, cuerpo, stats, combos, magias. |
| Ataques | `scripts/definiciones/definicion_ataque.gd` | `anticipacion`, `activo`, `recuperacion`, zona, daño, onda. |
| Zonas | `scripts/definiciones/definicion_zona.gd` | Círculo, cono, rectángulo, en píxeles de pantalla. |
| Escena | `scenes/personaje.tscn` | Componentes base reutilizables. |
| Enemigo de datos | `definiciones/warrok.tres` | Única ficha: tres golpes, IA, guardia y esquiva. |

### 2.2 Lo que la IA actual no hace

- No tiene cono de visión ni línea de visión propia.
- No oye, no recuerda la última posición, no sospecha.
- No navega: persigue en línea recta y se queda enganchado en paredes.
- No elige ataques: siempre el índice 1.
- No mide ángulo, no respeta compromiso de giro, no tiene spacing.
- No coordina grupos: si hubiera diez enemigos, los diez atacarían a la vez.
- No distingue estados del jugador (curando, atacando, rodando, bloqueando).
- No tiene poise, hiperarmadura, huida, curación ni fases.
- No es parametrizable por tipo: todo son `@export` del script `enemigo.gd`.

### 2.3 Restricciones que hay que respetar

1. **El mundo es 2D** (`CharacterBody2D`), aunque los personajes se rendericen
   en 3D dentro de un `SubViewport`. La IA vive en 2D.
2. **Las zonas de golpe están en píxeles de pantalla**. Las distancias de
   combate deben medirse igual; los ángulos deben convertir con
   `pantalla_a_suelo()` para no torcerse por el factor isométrico `ISO = 0.5`.
3. **El movimiento usa `Vector2` de pantalla** y aplasta la Y al moverse.
   La navegación también es 2D de pantalla; no mezclar metros 3D.
4. **La `MaquinaEstados` manda sobre la acción**. La IA no puede «cancelar» un
   ataque: solo puede pedir la siguiente intención cuando el personaje está
   libre o dentro de las transiciones permitidas.
5. **Los tests existentes manipulan enemigos** (`set_physics_process(false)`,
   `sparring`, `estatico`, posiciones). La nueva IA no puede romperlos.
6. **Sin dependencias nuevas obligatorias**. Si se usa LimboAI/Beehave, debe
   ser opcional y no bloquear el arranque headless.
7. **Sparring de la plaza** debe seguir funcionando: `estatico = true` (sin
   desplazamiento), IA pura con percepción, giro y ataque, y revivir al morir.
   `atacar = false` lo deja como maniquí que percibe pero no golpea.

---

## 3. Estado del arte: cómo se construyen estas IA

### 3.1 Arquitecturas posibles

| Arquitectura | Idea | Ventajas | Costes | ¿Encaja aquí? |
|---|---|---|---|---|
| **FSM** | Estados y transiciones explícitas. | Trivial de leer y depurar. | Explosión combinatoria al crecer. | Sí para modos simples; no para todo. |
| **HFSM** | FSM con subestados anidados. | Escala sin duplicar transiciones. | Más disciplina de diseño. | **Sí**, capa de modos. |
| **Pila de objetivos (PDA)** | Objetivos apilados; el de arriba decide; éxito/fallo hace pop. | Anidamiento natural, interrupciones limpias, muy autorable. | Hay que definir bien el contrato de cada goal. | **Sí**, para combate y jefes. |
| **Behavior Tree** | Árbol de secuencias/selectores/decoradores. | Modular, visual, buen ecosistema en Godot. | Puede ser rígido y difícil de balancear; dependencia/editor. | Opcional si el árbol crece mucho. |
| **GOAP / HTN** | Planificador que busca una secuencia de acciones. | Comportamiento emergente y planes largos. | Coste de depuración y de autoría; overkill para 6–10 enemigos. | No en v1; revisar si hay muchos sistemas interactivos. |
| **Utilidad (IAUS)** | Cada acción se puntúa con curvas 0..1; gana la mejor. | Balance por sliders, personalidad por pesos, fácil de testear. | No modela secuencias por sí sola; necesita cooldowns/histéresis. | **Sí**, para elegir ataque y postura. |
| **Director de grupo** | Sistema externo reparte tokens/roles. | Evita dogpiling, crea turnos legibles. | Estado compartido y limpieza de tokens. | **Sí**, obligatorio con 2+ enemigos. |

### 3.2 Lo que hacen los referentes

#### FromSoftware (Demon's Souls → Elden Ring)

La IA de la saga no es un behavior tree ni un GOAP. Es un **autómata de pila
(pushdown automaton)** con objetivos («Goals») que contienen callbacks
`activate`, `update` e `interrupt`. Cada goal puede apilar subgoals; `update`
devuelve `Continue`, `Success` o `Failure`. Al fallar, se desapila el subgoal y
todos sus hijos, y el padre vuelve a elegir.

La decisión de ataque vive en `activate`: se construye un array de pesos según
distancia, salud, cooldown y estado, y se hace una **selección aleatoria
ponderada**. Los ataques en cooldown tienen peso 0. Las interrupciones
(recibir daño, detectar una curación, notar al jugador detrás) suben por la pila
y pueden cortar el goal actual.

Lecciones para Mitologika:

- No hace falta un planificador para que la IA parezca inteligente.
- La **predictibilidad** es una virtud: el jugador aprende el patrón y lo
  castiga. La dificultad viene de la combinación de reglas simples, no de un
  cerebro opaco.
- La **pila de objetivos** es perfecta para combos y jefes: `Combatir` apila
  `Acercarse`, `Atacar`, `Reposicionar`; si un ataque falla, se desapila y se
  vuelve a decidir.
- Los **interrupts** permiten reaccionar a curas, ataques cargados o daño sin
  ensuciar la FSM.

#### Dark Souls III: anatomía de un ataque

Un ataque se diseña en tres fases: **opening pose / telegraph → attack signal →
active → recovery**. La pose inicial debe leerse en silueta y expresar peso. La
señal de ataque y el ataque deben durar al menos ~340 ms para que el jugador
pueda reaccionar; si el movimiento es nuevo, más. La recuperación es la
recompensa del jugador que leyó bien.

Lecciones:

- `anticipacion` no es solo un número: es animación, sonido y VFX.
- Cada ataque debe tener una pose inicial distinta; si dos ataques comparten
  los primeros 15 frames, el jugador no puede distinguirlos.
- La recuperación debe ser GENEROSA y castigable; sin ella, el jugador no tiene
  ventana de contraataque.

#### Hades

Hades usa FSMs por enemigo y **exagera muchísimo la anticipación**: un destello
blanco avisa del golpe. También permite que varios enemigos ataquen a la vez
porque el juego es rápido y la lectura es muy clara; la dificultad está en el
caos controlado, no en el turno estricto.

Lecciones:

- La telegrafía visual puede ser más importante que la animación en un
  isométrico con personajes pequeños.
- Un enemigo puede ser simple (FSM de 3 estados) y aun así sentirse bien.
- El ritmo del juego decide si conviene turnos estrictos o caos legible.

#### DOOM (2016) y Kingdoms of Amalur: tokens y capacidad

DOOM reparte **tokens por tipo de ataque**: un demonio pide permiso para atacar
y lo devuelve al terminar. Kingdoms of Amalur usa una **capacidad de rejilla**
(cuántos pueden acercarse) y una **capacidad de ataque** (cuántos y cuáles
pueden golpear), con pesos por criatura y ataque. La dificultad se ajusta
cambiando el tamaño del pool, no los números de cada enemigo.

Lecciones:

- Un director global es más barato y más legible que intentar que cada FSM
  «sepa» que hay otros enemigos.
- El pool de tokens es el knob de dificultad más directo para grupos.

#### DmC / juegos de acción: anillos cerca/lejos

Los enemigos se dividen en un **anillo cercano** (los que rodean y amenazan) y
un **anillo lejano** (esperan, flanquean o usan rangos). Solo los cercanos
atacan; los lejanos esperan su turno. Esto reduce el dogpiling y hace que pocos
enemigos llenen una sala.

#### The Last of Us y percepción graduada

Cono de visión **variable con la distancia** (más ancho de cerca, más estrecho
de lejos), radio de audición por tipo de sonido, **medidor de consciencia** que
sube rápido y baja lento, y **última posición conocida** en lugar de la posición
real. La asimetría (sube rápido, baja lento) es lo que hace que romper la línea
de visión sea una decisión, no un reset.

#### F.E.A.R. y GOAP

F.E.A.R. es el ejemplo clásico de GOAP: acciones con precondiciones y efectos,
planificador que encuentra la secuencia. Es potente, pero para un juego de
melee con 6–10 arquetipos y combates de 30–90 segundos, el coste de autoría y
depuración supera el beneficio. Se deja como evolución futura, no como base.

#### Frameworks comerciales (Rigbak, Soulslike Framework)

Los frameworks de soulslike de Unreal suelen ofrecer: percepción (vista, oído,
sospecha), territorio/patrulla/leash, movimiento táctico (strafe, circling,
backoff), set de acciones puntuadas por distancia/ángulo/salud/cooldowns/combos,
telegrafía, trazas de arma, defensa enemiga (parry/dodge/counter), roles de
combate (Attacker, Flanker, Waiter, Supporter, Elite) y tokens. No son doctrina,
pero confirman que **estas son las piezas que el género espera** y que se pueden
modelar con datos.

### 3.3 Qué se adopta y qué no

| Se adopta | Se adapta | No se adopta (aún) |
|---|---|---|
| Pila de objetivos ligera | Goals con `activate/update/interrupt` en GDScript | Planificador GOAP/HTN |
| Selección ponderada por utilidad | Curvas de respuesta 0..1 + cooldowns + histéresis | Árbol de comportamiento completo |
| Percepción graduada y memoria | Cono variable, oído lógico, última posición | Percepción 3D con huesos y luz |
| Tokens y roles de grupo | Pool por objetivo + anillos cerca/lejos | Simulación de multitudes a gran escala |
| Telegrafía y compromiso | `anticipacion` + VFX/SFX + giro limitado | Ataques que leen el input del jugador |
| Fases de jefe | Umbrales de vida + sets de ataque + arena | Cinemáticas y scripting de niveles complejos |
| Datos en Resources | `DefinicionIA` + subrecursos + presets | Editor visual de IA (de momento) |

---

## 4. Arquitectura propuesta

### 4.1 Capas

```text
┌──────────────────────────────────────────────────────────────────┐
│ DirectorEnemigos (autoload)                                      │
│  · tokens de ataque por objetivo                                 │
│  · roles (atacante, flanqueador, espera, apoyo, élite)           │
│  · anillos cerca/lejos · alertas entre aliados · oleadas         │
└───────────────────────────────┬──────────────────────────────────┘
                                │ consulta / reserva
┌───────────────────────────────▼──────────────────────────────────┐
│ CerebroIA (nodo de la raíz Enemigo)                              │
│  · pipeline: percibir → recordar → modo → intención → ataque     │
│  · máquina de modos (HFSM)                                       │
│  · pila de intenciones (goal stack)                              │
│  · selector de ataque (utilidad)                                 │
│  · ejecuta mediante hooks de Personaje                           │
└───────┬───────────────┬───────────────┬───────────────┬──────────┘
        │               │               │               │
┌───────▼──────┐ ┌──────▼───────┐ ┌─────▼──────┐ ┌──────▼────────┐
│ Percepción   │ │ Memoria      │ │ Navegación │ │ Depuración IA │
│ vista/oído   │ │ objetivo,    │ │ path,      │ │ overlay,      │
│ consciencia  │ │ última pos,  │ │ avoidance, │ │ telemetría    │
│ estímulos    │ │ confianza    │ │ stuck      │ │               │
└──────────────┘ └──────────────┘ └────────────┘ └───────────────┘
        │
┌───────▼──────────────────────────────────────────────────────────┐
│ Personaje + MaquinaEstados + ControladorCombate + Movimiento     │
│  · compromiso de acción · hitbox · stamina · animación · giro    │
└──────────────────────────────────────────────────────────────────┘
```

### 4.2 Responsabilidades

| Nodo / clase | Responsabilidad | No debe hacer |
|---|---|---|
| `CerebroIA` | Orquestar el pipeline y emitir intenciones. | Mover el cuerpo directamente ni saltarse la FSM. |
| `PercepcionEnemigo` | Producir estímulos y consciencia. | Decidir ataques. |
| `MemoriaEnemigo` | Guardar creencias, última posición, confianza, cooldowns. | Leer el mundo directamente cada frame. |
| `MaquinaModosIA` | Estados de alto nivel y transiciones. | Ejecutar animaciones de combate. |
| `PilaIntenciones` | Anidar objetivos (`Combatir` → `Acercarse`/`Atacar`). | Duplicar la `MaquinaEstados` de acciones. |
| `SelectorAtaque` | Puntuar ataques y elegir el mejor válido. | Reservar tokens sin el director. |
| `NavegacionEnemigo` | Calcular ruta, seguirla, evitar, detectar atasco. | Decidir a quién atacar. |
| `DirectorEnemigos` | Repartir tokens, roles y alertas. | Controlar la animación de cada enemigo. |
| `CerebroJefe` | Fases, arena, patrones y transiciones. | Romper las reglas de legibilidad. |
| `DepuracionIA` | Dibujar y volcar estado. | Afectar a la simulación. |

### 4.3 Orden de actualización por frame

La raíz `Personaje._physics_process()` ya marca un orden fijo. La IA se
engancha así:

```text
1. Personaje: buffer, perspectiva, empezar_frame, decidir_orientacion
2. CerebroIA.tick_lento(delta)        ← 10–20 Hz, escalonado
   a. PercepcionEnemigo.actualizar()  ← vista/oído, si toca
   b. MemoriaEnemigo.actualizar()     ← decaimiento, última posición
   c. MaquinaModosIA.actualizar()     ← sospecha/alerta/combate/huida
3. Personaje: _paso_logico(delta)
   a. muerte/aturdimiento/retroceso/magia
   b. si acción en curso → seguirla y salir
   c. CerebroIA._actualizar_control(delta) ← decide intención y ataque
4. Personaje: girar, terminar_frame, ritmo
5. NavegacionEnemigo.seguir(delta)    ← cada frame, si hay intención de mover
```

**Por qué un tick lento separado:** la visión con raycasts y la selección de
ataque no necesitan 60 Hz. Se ejecutan a 10–20 Hz, escalonadas por enemigo con
un offset (`indice % N`), para que 30 enemigos no hagan 30 raycasts el mismo
frame. El movimiento y el seguimiento de ruta sí van cada frame.

### 4.4 Separación modo / acción

No confundir:

- **Modo IA:** `dormido`, `patrulla`, `sospecha`, `investigar`, `combate`,
  `reposicionar`, `huir`, `aturdido`, `muerto`. Decide *qué quiere hacer*.
- **Acción de personaje:** `""`, `attack`, `block`, `roll`, `hurt`, `die`…
  Decide *qué está haciendo ahora* y la compromete.

La IA propone; la `MaquinaEstados` dispone. Si la IA quiere atacar y la FSM
está en `hurt`, el ataque se descarta o se guarda como intención pendiente
según la política del arquetipo.

### 4.5 Pila de intenciones (goal stack ligero)

Para combate y jefes se añade una pila pequeña, inspirada en FromSoftware:

```gdscript
class_name IntencionIA
extends RefCounted

enum Resultado { CONTINUAR, EXITO, FALLO }

var id: String
var datos: Dictionary
var al_activar: Callable
var al_actualizar: Callable   # devuelve Resultado
var al_interrumpir: Callable  # devuelve true si consume el evento
```

Reglas:

- Solo se actualiza la intención de arriba.
- `EXITO`/`FALLO` hacen pop; `FALLO` desapila también los hijos hasta el padre.
- Un `interrupt` sube por la pila; el primero que lo consume corta la
  propagación.
- Las intenciones no sustituyen a la FSM de acciones: piden acciones a
  `Personaje` y esperan a que terminen.

Ejemplo de combo de jefe:

```text
[ AtacarCombo3 ]  ← actual
[ Acercarse    ]
[ Combatir     ]
```

Si el primer golpe falla, `AtacarCombo3` devuelve `FALLO`, se desapila y
`Combatir` vuelve a puntuar ataques.

**Cuándo usarla:** a partir de la fase de combate (8.3), para secuencias de
ataque y reposicionamiento. Para el deambular y la patrulla basta la HFSM.

**Implementación (8.3 paso 5):** `scripts/ia/intencion_ia.gd` y
`scripts/ia/pila_intenciones.gd`; `CerebroIA.pila` se actualiza cada frame
(con `CerebroIA.actualizar`, también durante `attack`) y `Enemigo` apila una
intención `"combo"` cuando el perfil elegido tiene `cadena`.

### 4.6 Máquina de modos (HFSM)

```text
DORMIDO
  └─ (estímulo) → SOSPECHA
SOSPECHA
  ├─ consciencia ≥ alerta → COMBATE
  ├─ consciencia baja → PATRULLA
  └─ tiempo → INVESTIGAR
PATRULLA
  ├─ estímulo → SOSPECHA
  └─ ruta terminada → DORMIDO/PATRULLA
INVESTIGAR
  ├─ ve al objetivo → COMBATE
  ├─ encuentra rastro → SOSPECHA
  └─ presupuesto agotado → PATRULLA
COMBATE
  ├─ objetivo muerto/perdido (confianza 0) → INVESTIGAR/PATRULLA
  ├─ salud baja y puede huir → HUIR
  ├─ fuera de leash → VOLVER (placeholder de 8.2)
  └─ (siempre) reposicionar/atacar
REPOSICIONAR
  └─ termina → COMBATE
HUIR
  ├─ salud recuperada o refugio → COMBATE
  └─ sin ruta → COMBATE
ATURDIDO / MUERTO
  └─ vuelve a lo anterior al salir
```

Cada modo tiene un **presupuesto** (tiempo máximo) y una **condición de
salida**. Los modos no son animaciones: pueden durar frames o minutos.

### 4.7 Por qué no un Behavior Tree ahora

Un BT sería razonable si la IA tuviera que componer rutinas largas y
heterogéneas (patrulla → diálogo → combate → huida → refuerzos). En este juego
la mayoría de enemigos son «guardia que patrulla y lucha». La combinación
HFSM + utilidad + pila cubre eso con menos piezas y sin dependencia externa.
Si en el futuro hay 15 arquetipos con rutinas muy distintas, LimboAI (BT + HSM,
GDExtension, editor y debugger) o Beehave (BT en nodos, GDScript) son las
opciones naturales; el resto del sistema (percepción, tokens, datos) se
reutilizaría igual.

---

## 5. Modelo de datos parametrizable

### 5.1 Dónde se guarda

Se añade una referencia opcional a `DefinicionPersonaje`:

```gdscript
## Ficha de IA del personaje. Null = comportamiento heredado (compatibilidad).
@export var ia: DefinicionIA
```

Ventajas:

- Un enemigo sigue siendo **un solo `.tres`** (`definiciones/warrok.tres`) con
  stats + cuerpo + ataques + IA.
- La IA se puede compartir entre enemigos con stats distintos (mismo
  `definiciones/ia/soldado.tres` para dos variantes de color).
- `Enemigo` conserva sus `@export` actuales (`atacar`, `estatico`,
  `distancia_ataque`, etc.) como *fallback* si no hay `DefinicionIA`.

### 5.2 Árbol de recursos

```text
DefinicionIA
├── DefinicionPercepcion
├── DefinicionCombateIA
│   └── Array[PerfilAtaqueIA]  (cada uno referencia un DefinicionAtaque/Combo)
├── DefinicionMovimientoIA
│   └── Array[DefinicionRuta]
├── DefinicionGrupoIA
├── DefinicionJefeIA (opcional)
│   └── Array[DefinicionFaseJefe]
└── Array[ReglaIA] (opcional, para excepciones)
```

### 5.3 `DefinicionIA`

| Campo | Tipo | Por defecto | Para qué |
|---|---|---|---|
| `id` | `String` | `"enemigo"` | Identificador estable. |
| `nombre` | `String` | `"Enemigo"` | Depuración/HUD. |
| `arquetipo` | `enum` | `SOLDADO` | Soldado, bruto, arquero, escudero, élite, jefe, animal, invocador. |
| `percepcion` | `DefinicionPercepcion` | — | Vista, oído, memoria. |
| `combate` | `DefinicionCombateIA` | — | Spacing, ataques, reacciones. |
| `movimiento` | `DefinicionMovimientoIA` | — | Patrulla, leash, navegación. |
| `grupo` | `DefinicionGrupoIA` | — | Roles y tokens. |
| `jefe` | `DefinicionJefeIA` | `null` | Fases y arena. |
| `rutas` | `Array[DefinicionRuta]` | `[]` | Patrullas. |
| `reglas` | `Array[ReglaIA]` | `[]` | Condiciones especiales. |
| `semilla` | `int` | `0` | 0 = desfase por instancia; != 0 = determinista (tests). |
| `etiquetas` | `Array[String]` | `[]` | `"nocturno"`, `"inmune_fuego"`, `"guardia"`. |
| `depuracion_color` | `Color` | `Color.CYAN` | Overlay. |

En 8.0/8.1 solo existen `id`, `nombre`, `arquetipo`, `percepcion`, `semilla` y
`depuracion_color`. `combate`, `movimiento`, `grupo` y `jefe` son TODO de 8.3,
8.2, 8.5 y 8.6; `rutas`, `reglas` y `etiquetas` llegarán con ellas. La tabla
describe el contrato objetivo, no campos ya implementados.

### 5.4 `DefinicionPercepcion`

| Campo | Tipo | Por defecto | Notas |
|---|---|---|---|
| `vision_rango` | `float` | `420.0` | Píxeles de pantalla. |
| `vision_angulo` | `float` | `100.0` | Grados totales (no semiángulo). |
| `vision_rango_cercano` | `float` | `90.0` | Burbuja que ignora el cono (evita «me veo por la espalda»). |
| `vision_intervalo` | `float` | `0.12` | Segundos entre chequeos (10–20 Hz). |
| `vision_puntos` | `Array[Vector2]` | `[Vector2(0,-20), Vector2.ZERO, Vector2(0,12)]` | Cabeza, torso, pies en píxeles. |
| `requiere_linea_vision` | `bool` | `true` | Raycast contra `Capas.MUNDO`. |
| `mascara_vision` | `int` | `Capas.MUNDO` | Qué bloquea la vista. |
| `oido_radio` | `float` | `260.0` | Sonidos normales. |
| `oido_radio_correr` | `float` | `380.0` | Héroe corriendo. |
| `oido_radio_ataque` | `float` | `300.0` | Golpes/armas. |
| `oido_radio_magia` | `float` | `420.0` | Hechizos. |
| `oido_intervalo` | `float` | `0.5` | Segundos entre chequeos de oído. |
| `sospecha_umbral` | `float` | `0.30` | Pasa a `SOSPECHA`. |
| `alerta_umbral` | `float` | `1.0` | Pasa a `COMBATE`. |
| `reaccion_retardo` | `float` | `0.25` | Retardo humano antes de reaccionar. |
| `perdida_gracia` | `float` | `0.8` | Tiempo antes de empezar a olvidar. |
| `memoria_segundos` | `float` | `12.0` | Conserva la última posición. |
| `olvido_segundos` | `float` | `8.0` | Baja la confianza hasta 0. |
| `velocidad_subida` | `float` | `2.0` | Unidades de consciencia por segundo al ver. |
| `velocidad_bajada` | `float` | `0.5` | Unidades por segundo al perder de vista. |
| `aggro_por_dano` | `float` | `1.0` | Recibir daño da consciencia plena. |
| `aggro_por_aliado` | `float` | `0.6` | Un aliado alertado contagia. |
| `radio_alerta_aliados` | `float` | `420.0` | Radio de grito. |
| `heredar_objetivo` | `bool` | `true` | Si un aliado ya tiene objetivo, lo adopta. |
| `ver_a_traves_de_paredes` | `bool` | `false` | Solo jefes/scripts concretos. |
| `ignorar_muerto` | `bool` | `true` | No reacciona al héroe muerto. |

### 5.5 `DefinicionCombateIA`

| Campo | Tipo | Por defecto | Notas |
|---|---|---|---|
| `distancia_preferida` | `float` | `95.0` | Píxeles de pantalla. |
| `tolerancia_distancia` | `float` | `20.0` | Banda muerta para no vibrar. |
| `distancia_minima` | `float` | `55.0` | Si el jugador está más cerca, retrocede/rodea. |
| `distancia_maxima` | `float` | `220.0` | Si está más lejos, se acerca. |
| `agresividad` | `float` | `0.6` | 0 = pasivo, 1 = presión constante. |
| `tiempo_entre_ataques` | `Vector2` | `(1.2, 2.6)` | Min/max de pausa tras atacar. |
| `cooldown_global` | `float` | `0.6` | Pausa mínima entre acciones ofensivas. |
| `stamina_minima_ataque` | `float` | `15.0` | No ataca por debajo. |
| `gestion_stamina` | `enum` | `NORMAL` | Ahorrar / normal / gastar. |
| `poise` | `float` | `0.0` | Resistencia a interrupción. |
| `hiperarmadura` | `Array[String]` | `[]` | Ids de ataque que no se interrumpen. |
| `reaccion_al_dano` | `enum` | `CONTRATACAR` | Huir / contraatacar / bloquear / rodar / nada. |
| `bloquear_probabilidad` | `float` | `0.0` | Solo si el clip existe. |
| `parry_probabilidad` | `float` | `0.0` | Solo si el clip existe. |
| `esquivar_probabilidad` | `float` | `0.0` | Solo si el clip existe. |
| `solo_si_ve_el_ataque` | `bool` | `true` | No reacciona a golpes por la espalda. |
| `huir_salud` | `float` | `0.0` | 0 = nunca. Fracción 0..1. |
| `curar_salud` | `float` | `0.0` | 0 = nunca. |
| `curar_usos` | `int` | `0` | Pociones/curas. |
| `pedir_refuerzos_salud` | `float` | `0.0` | 0 = nunca. |
| `persecucion_max_segundos` | `float` | `12.0` | Antes de volver al leash. |
| `distancia_leash` | `float` | `360.0` | Radio desde el punto de origen. |

### 5.6 `PerfilAtaqueIA`

Cada entrada referencia un ataque real del `DefinicionPersonaje` (por `id`,
combo e índice) y añade las condiciones de uso.

| Campo | Tipo | Por defecto | Notas |
|---|---|---|---|
| `ataque_id` | `String` | `""` | Id del `DefinicionAtaque`. |
| `combo_id` | `String` | `""` | Combo al que pertenece (vacío = legado). |
| `indice` | `int` | `1` | Golpe 1..n. |
| `cadena` | `Array[int]` | `[]` | Índices siguientes del combo a encadenar, en orden. Vacío = ataque suelto. |
| `rango_min` | `float` | `0.0` | Píxeles de pantalla. |
| `rango_max` | `float` | `110.0` | Píxeles de pantalla. |
| `angulo_max` | `float` | `60.0` | Grados respecto a la mirada. |
| `peso_base` | `float` | `1.0` | Peso inicial. |
| `curva_distancia` | `CurvaRespuesta` | lineal | Cómo cae el peso con la distancia. |
| `curva_angulo` | `CurvaRespuesta` | lineal | Cómo cae el peso con el ángulo respecto a la mirada (añadida al implementar el paso 4). |
| `curva_salud` | `CurvaRespuesta` | constante | Peso según salud propia. |
| `curva_salud_objetivo` | `CurvaRespuesta` | constante | Peso según salud del jugador. |
| `cooldown` | `float` | `2.0` | Segundos tras usarlo. |
| `cooldown_aleatorio` | `float` | `0.4` | ± para no sincronizar. |
| `max_consecutivos` | `int` | `2` | -1 = ilimitado. |
| `coste_token` | `int` | `1` | Cuántos slots ocupa. |
| `rol_requerido` | `String` | `""` | `""` = cualquiera. |
| `solo_apertura` | `bool` | `false` | Solo al iniciar combate. |
| `requiere_linea_vision` | `bool` | `true` | No golpea a través de pared. |
| `condiciones` | `Dictionary` | `{}` | `objetivo_curando`, `objetivo_bloqueando`, `objetivo_rodando`, `objetivo_atacando`, `objetivo_de_espaldas`. |
| `condiciones_continuar` | `Dictionary` | `{}` | Condiciones bool que deben cumplirse en cada eslabón para seguir la `cadena`. |
| `telegrafia_color` | `Color` | `Color(1,0.9,0.7)` | Para VFX. |
| `telegrafia_sonido` | `AudioStream` | `null` | Para SFX. |
| `interrumpible` | `bool` | `true` | Si el daño lo corta. |
| `hiperarmadura` | `bool` | `false` | Ignora interrupciones. |
| `es_agarre` | `bool` | `false` | No se puede bloquear/parar. |
| `es_proyectil` | `bool` | `false` | Requiere línea de visión y token de rango. |
| `peso_por_fase` | `Array[float]` | `[]` | Multiplicador por fase de jefe. |

### 5.7 `DefinicionMovimientoIA`

| Campo | Tipo | Por defecto | Notas |
|---|---|---|---|
| `usar_navegacion` | `bool` | `true` | Si no hay `NavigationRegion2D`, cae a steering. |
| `radio_agente` | `float` | `10.0` | RVO/avoidance. |
| `velocidad_max` | `float` | `0.0` | 0 = la del personaje. |
| `tiempo_repath` | `float` | `0.35` | Segundos entre recálculos. |
| `path_max_distance` | `float` | `80.0` | Recalcular si se aleja. |
| `evitar_agentes` | `bool` | `true` | RVO. |
| `patrullas` | `Array[DefinicionRuta]` | `[]` | Rutas. |
| `pausa_patrulla` | `Vector2` | `(1.0, 3.0)` | Pausa en cada punto. |
| `leash_radio` | `float` | `360.0` | Radio desde el origen. |
| `leash_tiempo` | `float` | `12.0` | Tiempo máximo persiguiendo. |
| `velocidad_volver` | `float` | `1.0` | Multiplicador al volver. |
| `hacer_strafe` | `bool` | `true` | Rodear al objetivo. |
| `strafe_radio` | `float` | `90.0` | Distancia de órbita. |
| `strafe_cambio` | `Vector2` | `(1.5, 3.5)` | Cada cuánto cambia de sentido. |
| `strafe_pausa` | `Vector2` | `(0.2, 0.8)` | Pausas. |
| `retroceder_si_cerca` | `bool` | `true` | Si el jugador se pega. |
| `separacion_aliados` | `float` | `55.0` | Distancia mínima entre enemigos. |
| `giro_max` | `float` | `540.0` | Grados/s. |
| `giro_ataque_max` | `float` | `180.0` | Grados/s durante el anticipo. |
| `umbral_atasco` | `float` | `1.5` | Segundos sin avanzar. |
| `teleport_atasco` | `bool` | `false` | Reposicionar si se atasca (solo debug). |

### 5.8 `DefinicionGrupoIA`

| Campo | Tipo | Por defecto | Notas |
|---|---|---|---|
| `roles_permitidos` | `Array[String]` | `["atacante"]` | Atacante, flanqueador, espera, apoyo, élite. |
| `prioridad_rol` | `int` | `0` | Más alto = reclama antes. |
| `coste_token` | `int` | `1` | Slots que ocupa al atacar. |
| `max_ataques_simultaneos` | `int` | `1` | Presupuesto del director. |
| `radio_cerca` | `float` | `260.0` | Anillo interior. |
| `radio_lejos` | `float` | `520.0` | Anillo exterior. |
| `radio_alerta` | `float` | `420.0` | Compartir objetivo. |
| `compartir_objetivo` | `bool` | `true` | Heredar el target del aliado. |
| `flanco_angulo` | `float` | `60.0` | Grados a los lados. |
| `flanco_radio` | `float` | `110.0` | Distancia de flanqueo. |
| `espera_min` | `float` | `0.8` | Antes de reintentar token. |
| `espera_max` | `float` | `2.0` | — |
| `pedir_refuerzos_al_morir` | `bool` | `false` | — |
| `radio_refuerzos` | `float` | `600.0` | — |

### 5.9 `DefinicionJefeIA`

| Campo | Tipo | Notas |
|---|---|---|
| `fases` | `Array[DefinicionFaseJefe]` | Al menos 1. |
| `umbrales` | `Array[float]` | Fracciones de vida, p. ej. `[0.66, 0.33]`. |
| `transicion_invulnerable` | `float` | Segundos. |
| `transicion_vfx` | `PackedScene` | Explosión, aura, cambio de color. |
| `transicion_sonido` | `AudioStream` | — |
| `barra_nombre` | `String` | Para el HUD de jefe. |
| `barra_marcas` | `Array[float]` | Marcas de fase en la barra. |
| `arena_trigger` | `String` | Ruta al nodo/área que abre la pelea. |
| `bloquear_salidas` | `bool` | — |
| `musica` | `AudioStream` | — |
| `adds` | `Array[DefinicionOleada]` | Invocaciones. |
| `patron_fijo` | `bool` | «Business as usual»: orden estable por fase. |
| `no_repetir_ultimo` | `bool` | Evita el mismo ataque dos veces. |

`DefinicionFaseJefe`: nombre, ataques permitidos (ids), multiplicador de
velocidad, multiplicador de cooldown, nuevos ataques, estado de arena, música y
VFX. **Regla:** la última fase no introduce mecánicas nuevas; recombina lo ya
enseñado (teach → test → twist).

### 5.10 `CurvaRespuesta`

```gdscript
class_name CurvaRespuesta
extends Resource

enum Tipo { LINEAL, CUADRATICA, LOGISTICA, LOGIT, NORMAL, SENO, ESCALON }

@export var tipo := Tipo.LINEAL
@export var m := 1.0      # pendiente / fuerza
@export var k := 1.0      # exponente / altura
@export var b := 0.0      # desplazamiento Y
@export var c := 0.5      # centro / desplazamiento X

func evaluar(x: float) -> float:
    # x ya normalizado 0..1; devuelve 0..1
    ...
```

Reglas de utilidad:

- **Toda consideración devuelve 0..1.** Mezclar rangos hace que un factor
  domine a los demás.
- Se combinan **multiplicando** (un 0 veta la acción).
- Con muchas consideraciones, usar **factor de compensación**
  `1 - 1/n` o media geométrica para que las acciones con más factores no
  pierdan siempre.
- Añadir **histéresis** (`+0.05` a la acción actual) para que el enemigo no
  parpadee entre dos ataques casi iguales.
- Añadir **cooldown** y `max_consecutivos`; sin ellos, la utilidad spammea.

### 5.11 Presets de arquetipo

| Arquetipo | Percepción | Spacing | Ataques | Grupo | Rasgo |
|---|---|---|---|---|---|
| **Soldado** | 420 px, 100° | 90 px, strafe | tajo rápido, estocada | atacante, 1 token | Base equilibrada. |
| **Bruto** | 320 px, 70° | 70 px, poca órbita | mandoble lento, embestida | atacante, 2 tokens | Hiperarmadura, poise alto. |
| **Arquero** | 520 px, 90° | 350–500 px | disparo, disparo cargado | apoyo, token de rango | Retrocede si < 200 px, busca cobertura. |
| **Escudero** | 380 px, 110° | 80 px | escudazo, tajo | atacante/espera | Bloquea, parry ocasional. |
| **Élite** | 500 px, 120° | 100 px | combo de 3, agarre | élite, 2 tokens | Fases simples, no se aturde fácil. |
| **Jefe** | 700 px, 140° | variable | sets por fase | élite, 3 tokens | Arena, fases, barra. |

El mismo `CerebroIA` produce estos comportamientos solo cambiando datos. Ese es
el criterio de aceptación de la parametrización.

### 5.12 Validación en el Inspector

Un `@tool` o validación al cargar (`_get_configuration_warnings`) debe avisar de:

- `PerfilAtaqueIA` cuyo `ataque_id` no existe en la definición del personaje.
- `rango_min > rango_max`.
- `vision_angulo` fuera de 0–360.
- `sospecha_umbral >= alerta_umbral`.
- `max_consecutivos == 0`.
- `coste_token > max_ataques_simultaneos`.
- `DefinicionJefeIA` con umbrales no decrecientes.
- Jefe sin `barra_nombre` o sin fases.
- Enemigo con `ia` pero sin `DefinicionPersonaje`.

---

## 6. Pipeline de decisión detallado

### 6.1 Pseudocódigo del cerebro

```gdscript
func _actualizar_control(delta: float) -> void:
    if estados.muerto:
        return
    tick_lento(delta)                    # percepción/memoria/modo
    var modo := modos.actual
    match modo:
        "dormido", "patrulla":
            _seguir_ruta(delta)
        "sospecha":
            _mirar_estimulo()
        "investigar":
            _ir_a_ultima_posicion(delta)
        "combate":
            _combate(delta)
        "reposicionar":
            _reposicionar(delta)
        "huir":
            _huir(delta)

func _combate(delta: float) -> void:
    var obj := memoria.objetivo
    if obj == null or obj.get("_muerto"):
        modos.cambiar("investigar")
        return
    _actualizar_spacing(obj)
    if not estados.libre():
        return
    if pila.esta_activa():
        pila.actualizar(delta)
        return
    var ataque := selector.elegir(obj, contexto())
    if ataque:
        if director.reservar_token(self, ataque.coste_token, obj):
            _ejecutar_ataque(ataque)
        else:
            _esperar_turno(delta)
    else:
        _reposicionar(delta)
```

### 6.2 Contexto de decisión

El selector recibe un diccionario inmutable (para testearlo sin escena):

```gdscript
{
    "distancia": 96.0,          # píxeles de pantalla
    "angulo": 0.42,             # radianes respecto a la mirada
    "salud_propia": 0.7,        # 0..1
    "salud_objetivo": 0.4,
    "stamina_propia": 0.8,
    "objetivo_bloqueando": false,
    "objetivo_curando": false,
    "objetivo_atacando": true,
    "objetivo_rodando": false,
    "objetivo_de_espaldas": false,
    "fase": 1,
    "tokens_libres": 1,
    "cooldowns": {"tajo": 0.0, "estocada": 1.2},
    "consecutivos": {"tajo": 1},
}
```

### 6.3 Selección de ataque

```gdscript
func elegir(ctx: Dictionary) -> PerfilAtaqueIA:
    var mejor: PerfilAtaqueIA = null
    var mejor_peso := 0.0
    for perfil in perfiles:
        if not _valido(perfil, ctx):
            continue
        var peso := _puntuar(perfil, ctx)
        if peso <= 0.0:
            continue
        if perfil == ultimo and rng.randf() > 0.15:
            peso *= 0.6          # no repetir sin motivo
        if peso > mejor_peso:
            mejor_peso = peso
            mejor = perfil
    # Selección ponderada: no siempre el máximo, para no ser predecible.
    return _elegir_ponderado(candidatos) if mejor_peso > 0.0 else null
```

### 6.4 Reglas de interrupción

| Evento | ¿Interrumpe? | Qué hace |
|---|---|---|
| Recibir daño | Sí, si no hay hiperarmadura. | Cancela ataque/magia; pasa a `hurt` o contraataca. |
| Parry recibido | Sí, siempre. | `aturdir(parry_aturdimiento)`; el atacante queda expuesto. |
| Objetivo muerto | Sí. | Suelta token, pasa a `investigar`/`volver`. |
| Aliado alertado | No interrumpe; sube consciencia. | Contagia objetivo. |
| Jugador cura | Probabilidad y cooldown. | Castiga si está cerca y el ataque es rápido. |
| Jugador ataca | Según `solo_si_ve_el_ataque`. | Bloquea/parry/rodar si tiene clip y probabilidad. |
| Cambio de fase | Sí, invulnerable. | Transición, limpia tokens, cambia set. |
| Fuera de leash | Sí. | Suelta token y vuelve. |
| Atasco | Sí. | Repath o teleport de debug. |

**Regla de fairness:** el enemigo no lee el botón del jugador. Reacciona a
estímulos del mundo (curar, atacar, lanzar magia) con una probabilidad y un
cooldown. Nunca a `Input.is_action_pressed`.

---

## 7. Fases de implementación

Cada fase es jugable y testeable por separado. No se avanza sin que la anterior
pase sus tests y la suite existente.

### Fase IA 8.0 — Auditoría, esqueleto y compatibilidad

**Estado:** ✅ hecha (2026-12-11).

**Objetivo:** preparar el terreno sin cambiar el comportamiento visible.

**Implementado:** `scripts/ia/` (DefinicionIA, DefinicionPercepcion, CerebroIA,
PercepcionEnemigo, MemoriaEnemigo, MaquinaModosIA y DepuracionIA),
`DefinicionPersonaje.ia`, `Enemigo.cerebro` actualizado antes de la lógica
legada, `definiciones/ia/enemy/strong_slow_lv2.tres` asignado a `warrok.tres` y
`tests/ia/ia_compatibilidad.gd`. En 8.0 el modo inicial y único era `LEGADO`:
`CerebroIA.actualizar()` no decidía, no movía y no atacaba. La fase 8.1 lo
activa para los enemigos con `DefinicionIA`.

Warrok es la única ficha de enemigo/sparring. Las escenas `scenes/warrok.tscn`
(sparring) y `scenes/warrok_enemigo.tscn` (enemigo) comparten cuerpo, combo,
IA móvil, valores efectivos y esquiva direccional; Warrok no tiene guardia
(`puede_bloquear = false`) y usa `dodge_*` para intentar esquivar los golpes.
La única diferencia entre escenas es `sparring` (revivir al morir). Warrok no
corre: `multiplicador_correr = 1.0` y la IA no pide carrera (`correr_persecucion`
y `correr_patrulla` en `false`), así que solo usa locomoción `walk`. Lo cubren
`tests/personajes/warrok.gd`, `tests/warrok_ia_compartida.gd` y `tests/personajes/sparring.gd`.

**Tareas**

1. Documentar la IA actual y sus números mágicos en una tabla.
2. Crear `scripts/ia/` con las clases vacías y `DefinicionIA` + subrecursos.
3. Añadir `DefinicionPersonaje.ia` y `Enemigo.definicion_ia` (fallback a los
   exports actuales).
4. Mantener `estatico`, `atacar`, `intervalo_estatico`, `distancia_ataque`,
   `distancia_persecucion`, `cooldown_ataque`, `pausa_min/max`,
   `probabilidad_parar` funcionando igual.
5. Añadir `DepuracionIA` básico (F3: modo, objetivo, distancia, acción).
6. Crear `tests/ia/ia_compatibilidad.gd` que compare el comportamiento actual con
   el del cerebro nuevo en la plaza.

**Archivos:** `scripts/ia/*`, `scripts/personaje.gd`,
`scripts/enemigo.gd`, `scripts/definiciones/definicion_personaje.gd`,
`definiciones/warrok.tres`, `tests/ia/ia_compatibilidad.gd`.

**Aceptación**

- `plaza.tscn` se comporta igual: el sparring no se mueve y, con `atacar`,
  golpea cada 3 s.
- Los tests `warrok_ia_compartida`, `combate`, `combos`, `dano_combo`,
  `estelas_brute`, `distancias_perspectiva` pasan.
- El proyecto carga headless sin errores.

**Estimación:** 1–2 sesiones.

---

### Fase IA 8.1 — Percepción y memoria (`8.1 Detección del jugador`)

**Estado:** ✅ hecha (2026-12-11). Siguiente: **8.2 — Navegación y movimiento
táctico**.

**Objetivo:** que el enemigo vea, oiga, sospeche, recuerde y busque.

**Implementado**

- `PercepcionEnemigo`: cono con rango, ángulo total y burbuja cercana; muestreo
  en `vision_puntos` con raycast a `mascara_vision` (solo `Capas.MUNDO`, los
  cuerpos de personajes no tapan); tick escalonado por `vision_intervalo` con
  desfase estable por `DefinicionIA.semilla` (0 = `instance_id`, != 0 para
  tests deterministas).
- Consciencia `0..1` con aporte según distancia/ángulo y asimetría
  `velocidad_subida` / `velocidad_bajada` tras `perdida_gracia`.
- `MemoriaEnemigo`: objetivo, última posición vista, confianza, reloj, estímulo
  y presupuesto de búsqueda. `olvidar()` conserva `ultima_pos` como rastro.
- Oído lógico **por polling del estado del héroe** (sin bus de eventos y sin
  tocar al héroe): ataque, magia, poción, correr y andar con sus radios. Tiene
  `oido_intervalo` para no disparar cada frame. En esta fase **no** se bloquea
  con paredes.
- HFSM con `DORMIDO`, `PATRULLA`, `SOSPECHA`, `INVESTIGAR`, `COMBATE` y `VOLVER`
  (placeholder). Los enemigos con `DefinicionIA` arrancan en `PATRULLA`; sin
  ficha siguen en `LEGADO`.
- `Enemigo._physics_process()` actualiza el cerebro antes de la raíz, así la
  percepción funciona también mientras ataca o está herido. Los muertos no
  gastan IA. El sparring `estatico` con `DefinicionIA` también percibe,
  reacciona y ataca; solo omite el desplazamiento. Sin ficha de IA conserva el
  control legado `_control_estatico`.
- Combate **placeholder** de 8.1: persecución recta y `empezar_ataque(1)` con
  `distancia_ataque`/`cooldown_ataque`. Si no ve al objetivo persigue
  `ultima_pos`, no su posición real. El estático no persigue: solo encara y
  ataca si ve, y conserva la memoria sin girarse hacia posiciones viejas.
  El leash y la navegación llegan en 8.2.
- Alertas entre aliados en `radio_alerta_aliados` con la última posición
  conocida, fuerza `aggro_por_aliado` y sin retransmisión. El receptor sospecha
  o investiga y, si `heredar_objetivo`, adopta la referencia **con confianza y
  rastro** (`MemoriaEnemigo.heredar`), de modo que caduca por `olvido_segundos`;
  nunca entra en `COMBATE` sin ver al héroe. El sparring estático también
  recibe las alertas.
- Daño: `Enemigo.recibir_golpe()` notifica a `CerebroIA.recibir_dano()`, que
  llena la consciencia, fija al atacante y entra en `COMBATE`. La onda expansiva
  y el rayo pasan al lanzador como atacante (`grupo_objetivos` del lanzador), así
  el aggro cubre también esos golpes. El sparring estático ejecuta el cerebro al
  recibir daño (fija objetivo y alerta a los aliados) pero sigue quieto y solo
  se gira si ve al atacante; reproduce `hurt`.
- `Enemigo.depurar_ia` imprime `DepuracionIA.resumen()` como máximo una vez por
  segundo (apagado por defecto).

**Integración del sparring (2026-12-13)**

Con `DefinicionIA`, `estatico` deja de ser un atajo al cerebro legado: `Enemigo`
despacha los modos también en estático y son `_deambular`, `_investigar`,
`_combatir` y `_mover_hacia` los que omiten la traslación. La IA es pura: en
`COMBATE` solo gira y ataca si ve, y sin vista conserva la memoria sin orientarse
hacia la posición real. Recibir daño y las alertas de aliados también alimentan
al estático. `atacar = false` mantiene la percepción y el giro, pero apaga los
golpes. `_control_estatico()` e `intervalo_estatico` quedan solo como fallback
sin IA. `tests/warrok_ia_compartida.gd` cubre la IA compartida actual y
`tests/ia/ia_compatibilidad.gd` fija el contrato del flag `estatico`.

**Correcciones de auditoría (2026-12-11)**

- La onda y el rayo pasan el lanzador como atacante; `OndaExpansiva` itera el
  `grupo_objetivos` del lanzador y `ControladorRayo._dano_rayo()` el del
  personaje. El aggro ya no depende solo del cuerpo a cuerpo.
- Un único reloj de salida de `COMBATE`: manda `memoria.objetivo/confianza`, no
  la consciencia. En `COMBATE`, un ruido sin ver lleva a `INVESTIGAR` con la
  posición del sonido; en `INVESTIGAR` el oído no mueve el destino.
- `MemoriaEnemigo.heredar()` fija objetivo, posición y confianza; la alerta ya
  no deja una referencia sin caducidad.
- Las fases de ataque se deciden por `DefinicionCuerpo.usar_fases_ataque`, no
  por el flag `sparring`. `definiciones/warrok.tres` lo activa.
- `recibir_golpe()` y `recibir_alerta()` del sparring estático sí llaman al
  cerebro; la reacción `hurt` y la ausencia de desplazamiento se mantienen.
  `_control_estatico()` queda solo como fallback sin `DefinicionIA`.
- Tick escalonado: se descuenta el intervalo en vez de reiniciar el acumulador,
  y el desfase con semilla 0 usa `get_instance_id()`.
- `terminar_busqueda()` limpia `tiene_rastro`, presupuesto y estímulo al volver
  a `PATRULLA`.
- `tools/plaza/gen_tscn.py` emite el contrato del sparring (`sparring`,
  `estatico`, `atacar = true`, stats, distancias, pausas y escala), para que
  regenerar la plaza no rompa al sparring con IA ni el revivir.

**Tareas**

1. `PercepcionEnemigo`:
   - Cono de visión con ángulo total, rango y burbuja cercana.
   - Varios puntos de muestreo (cabeza/torso/pies) y raycast a `Capas.MUNDO`.
   - Oído lógico: eventos `ruido(pos, radio, tipo)` desde el héroe
     (andar, correr, atacar, magia, poción).
   - Medidor de consciencia `0..1`: sube según distancia/ángulo/movimiento;
     baja con `perdida_gracia` y `olvido_segundos`.
2. `MemoriaEnemigo`:
   - Objetivo actual, última posición vista, tiempo, confianza.
   - `estimulo_pos`, `estimulo_tipo`, `estimulo_tiempo`.
   - Decaimiento y olvido; no lee la posición real si no hay estímulo.
3. Modos `dormido`, `patrulla`, `sospecha`, `investigar`, `combate`; `volver`
   queda como placeholder hasta 8.2.
4. Alertas entre aliados: al detectar, emitir `alerta(pos, objetivo, radio)`.
5. Debug: resumen de texto (`DepuracionIA.resumen`) con modo, consciencia,
   objetivo, última posición, si ve y estímulo. El overlay gráfico completo
   (cono, radio de oído, medidor) llega en 8.8.
6. Tests: `ia_percepcion.gd`, `ia_memoria.gd`, `ia_vision_cono.gd`,
   `ia_oido.gd`, `ia_alerta_aliados.gd`, `ia_combate_reloj.gd` y
   `ia_compatibilidad.gd`.

**Reglas**

- La percepción usa **distancia de pantalla** y **ángulo de suelo**
  (`pantalla_a_suelo`) para que el cono no se deforme por ISO.
- `vision_rango_cercano` ignora el cono: un enemigo no debe ser ciego a alguien
  pegado a su espalda.
- El enemigo no sabe dónde está el jugador si no lo ve/oYE; perseguir la
  posición real es hacer trampas.
- El medidor sube rápido y baja lento; si baja a la vez que sube, el jugador no
  puede jugar con la línea de visión.

**Aceptación**

- Un enemigo de espaldas no detecta al héroe hasta que entra en la burbuja o
  hace ruido.
- Tras perder de vista, va a la última posición y busca, no al jugador.
- Un aliado alertado contagia a los que estén en radio, con retardo.
- El sparring `estatico` con `DefinicionIA` percibe, se gira y ataca sin
  desplazarse; revive y vuelve a percibir. Sin IA conserva `_control_estatico`.
- Tests deterministas con semilla fija.

**Estimación:** 3–4 sesiones.

**Contrato de fijado «visible o alertado» (2026-12-13)**

`DetectorObjetivos.candidatos()` sigue exigiendo que el enemigo esté vivo y en
pantalla, pero ya no exige línea de visión cuando el enemigo está alertado. La
consulta vive en la IA: `Enemigo.esta_alerta()` devuelve true solo si está vivo,
con IA nueva activa y en `SOSPECHA`, `INVESTIGAR` o `COMBATE`, o con la
consciencia en `sospecha_umbral` o más. Sin `DefinicionIA` (LEGADO) devuelve
false y conserva el contrato antiguo. No ejecuta nada ni cambia de modo.

- Un alertado tapado por una pared **y fuera de pantalla** no se adquiere: el
  filtro de cámara se mantiene.
- Una vez fijado, el objetivo se conserva al perder la alerta, salir de pantalla
  o quedar tras una pared; solo se pierde al morir/desaparecer o al soltarlo.
- `Hitbox.golpear()` no cambia: el fijado no permite dañar a través del muro.
- Test: `tests/combate/fijado_alerta.gd` (PATRULLA sin visión → no; alertado por daño
  sin visión → sí; LEGADO → no; golpe a través del muro → sin daño).

---

### Fase IA 8.2 — Navegación y movimiento táctico (`8.2 Distancia de ataque`)

**Objetivo:** dejar de perseguir en línea recta y empezar a ocupar espacio.

**Estado:** ✅ hecha (2026-12-13). Implementados `NavegacionEnemigo`, la capa
de navegación opcional de runtime, `MovimientoTacticoIA`, patrulla, leash y los
tests `ia_navegacion`, `ia_atasco`, `ia_desatasco`, `ia_leash`, `ia_patrulla`,
`ia_spacing` e `ia_persecucion`. La navegación usa una máscara de distancias
generada por el pipeline (`assets/scenes/<escena>/navegacion.png`) para respetar
el tamaño real de los pies; el horneado desde colliders queda como fallback.
Siguiente: 8.3.

> **Desatasco implementado:** el atasco se detecta con velocidad real **y**
> progreso (desplazamiento neto frente a recorrido acumulado), lo que cubre el
> empuje/oscilación contra una cara aunque el cuerpo no llegue a velocidad 0.
> Al detectarlo se activa una maniobra de escape de `duracion_escape`
> (lateral/atrás o normal del contacto), se fuerza repath y, tras los
> reintentos, se busca un punto libre cercano con la cápsula real y se aplica un
> desplazamiento corto verificado. `evitar()` prueba 8/16/24/radio con un abanico
> fino, cachea el desvío y nunca devuelve la dirección bloqueada. La capa de
> navegación se reconstruye si se pide más radio y Warrok usa
> `radio_pies = 9` (27 px físicos a escala 3; hurtbox intacta). Test:
> `tests/ia/ia_desatasco.gd` (caja con y sin navmesh, radio y reconstrucción).

**Tareas**

1. `NavegacionEnemigo`:
   - `NavigationAgent2D` si hay `NavigationRegion2D`; si no, steering directo.
   - `NavigationRegion2D` en `plaza`, `nardiz` y `santa_eufemia` (o una capa
     de navegación generada en el pipeline de escenas).
   - La capa usa la máscara `navegacion.png` del pipeline: cada píxel vale la
     distancia al bloqueo y el navmesh exige la holgura del **cuerpo real**
     (`radio_pies × escala_heroe`) más un margen (6 px o 0,75 celdas). Así
     Warrok (pies de 54 px, radio 27) no mete la cápsula por pasos que el navmesh creía
     válidos y el centro del cuerpo no llega a rozar fachadas aunque el path
     following recorte esquinas. El horneado de fallback también usa ese radio
     real, no el `radio_agente` genérico.
   - Path following con `get_next_path_position()`, repath throttle,
     `path_max_distance`, avoidance RVO opcional. Los umbrales de avance
     (`target/path_desired_distance`) escalan con el radio del cuerpo: con un
     cuerpo grande y puntos de 16 px, un umbral fijo de 8 px hace que frene y
     oscile en cada esquina (p. ej. al rodear una farola).
   - Detección de atasco con la velocidad **real** de `move_and_slide()` (no la
     deseada) y con el progreso neto frente al recorrido. Si no avanza durante
     `umbral_atasco`, se activa una maniobra de escape (`duracion_escape`),
     repath y, si persiste, un desplazamiento corto a una posición libre
     verificada; solo si no hay hueco se vuelve a casa. `evitar()` desvía con
     `test_move` a 8/16/24/radio y un abanico fino, con caché breve.
2. Movimiento táctico:
   - Acercarse hasta `distancia_preferida` con banda muerta.
   - Strafe/orbitar a `strafe_radio`, cambiando de sentido cada
     `strafe_cambio`.
   - Retroceder si el jugador se pega (`retroceder_si_cerca`).
   - Separación de aliados (`separacion_aliados`).
3. Patrulla y leash:
   - Rutas con puntos, pausas y `ida_y_vuelta`.
   - `leash_radio`/`leash_tiempo`: si se aleja demasiado, vuelve a casa.
   - Al volver, se cura y resetea cooldowns.
4. Tests: `ia_navegacion.gd`, `ia_atasco.gd`, `ia_desatasco.gd`,
   `ia_leash.gd`, `ia_patrulla.gd`, `ia_spacing.gd` e `ia_persecucion.gd`
   (persecución real en la plaza con el cuerpo grande de Warrok, farola
   intermedia y comprobación de que el centro del cuerpo no entra en la máscara
   bloqueada).

**Reglas**

- La navegación es **2D de pantalla**, igual que el movimiento.
- Las distancias de combate son **píxeles de pantalla** (coinciden con
  `DefinicionZona.radio`). Las distancias de suelo se usan solo para
  percepción/navegación si hace falta, con `pantalla_a_suelo`.
- Si no hay navmesh, el enemigo debe seguir funcionando (steering + raycast de
  esquiva). Esto mantiene los tests y las escenas antiguas.
- El enemigo no debe vibrar entre acercarse y retroceder: banda muerta +
  histéresis.

**Aceptación**

- Un enemigo rodea una pared para llegar al héroe; no se queda pegado.
- Mantiene la distancia preferida sin oscilar.
- Si el héroe se aleja 2× el leash, vuelve a su punto de origen y se cura.
- 10 enemigos no se apilan en el mismo píxel.

**Estimación:** 4–6 sesiones.

---

### Fase IA 8.3 — Ataques enemigos y ventanas de parry (`8.3` + `8.4`)

**Objetivo:** que cada arquetipo tenga un repertorio con distancia, ángulo,
telegrafía, cooldown y compromiso.

> **Implementado ya (repertorio y defensa):** `DefinicionCombateIA` declara
> `ataques_pesos`, `cooldown_min/max`, `ataque_retardo_min/max`, guardia opt-in
> (`puede_bloquear`, `bloqueo_probabilidad`, `bloqueo_duracion`,
> `bloqueo_cooldown`, `bloqueo_distancia`) y esquiva reactiva
> (`probabilidad_esquiva`, `cooldown_esquiva`, `reaccion_esquiva`,
> `esquivar_tras_golpe`, `invulnerabilidad_post_golpe`). `Enemigo` elige el
> golpe por pesos, varía tiempos, se cubre con `block`/`block_react` si el
> modelo tiene los clips y esquiva al ver al héroe en `attack` con
> `dodge_back/forward/left/right` reutilizando el estado `roll` (i-frames y
> desplazamiento). La guardia solo se activa si el arquetipo lo pide; la
> protección post-golpe rompe el stunlock sin volver invulnerable al enemigo.
> Los maniquíes `estatico = true` quedan fuera de estas reacciones defensivas
> para no alterar las mediciones de daño.
> Tests: `tests/ia/ia_variedad_ataques.gd`, `tests/ia/ia_bloqueo.gd`,
> `tests/ia/ia_esquiva.gd`, `tests/ia/ia_poise.gd` y `tests/personajes/warrok.gd`.

> **Paso 1 hecho: compromiso del ataque.**
>
> **El problema:** el cerebro del enemigo no se ejecuta durante el ataque, y el
> enemigo no fija objetivo. Por eso el golpe salía clavado en la dirección del
> primer frame, sin ningún seguimiento, y cualquier paso lateral durante la
> anticipación lo hacía fallar.
>
> **La solución:**
> - El golpe corrige la puntería durante la primera parte de la anticipación
>   (`DefinicionCombateIA.seguimiento_ataque`, 0,6 por defecto), a
>   `giro_ataque` (180°/s) y sin pasar de `giro_ataque_max` (60°) desde el
>   inicio.
> - Pasado ese tramo, la mirada queda bloqueada hasta el final del golpe: rodar
>   tarde esquiva y rodar pronto no.
> - Cada `DefinicionAtaque` puede sobrescribir esos valores en su grupo
>   «Compromiso» (`seguimiento`, `giro_seguimiento`, `giro_seguimiento_max`;
>   -1 = el de la ficha).
> - El héroe no tiene ficha de IA, así que no cambia.
>
> **Dónde está:** `ControladorCombate._seguir_objetivo()` y
> `ControladorMovimiento.girar()`. El cerebro elige a quién seguir con
> `_objetivo_ataque()` (el enemigo usa su memoria).
>
> **Test:** `tests/ia/ia_compromiso_ataque.gd`.
>
> **Prueba jugando y ajuste del zarpazo:**
> - Con los conos originales de Warrok (semiángulo de 98,6°, más de media
>   vuelta), el seguimiento no cambiaba nada: apartarse nunca servía.
> - La voltereta tampoco depende de él, porque es invulnerable de principio a fin.
> - Por decisión del usuario se estrechan los conos de Warrok (semiángulo,
>   evaluado en ángulos de pantalla):
>   - zarpazo (`attack`, «Zombie Attack»): 45°;
>   - puñetazo (`attack2`): 45°;
>   - patada (`attack3`): 30°.
> - **Resultado con entrada real**, en un punto despejado de la plaza:
>   - Los tres golpes alcanzan a un héroe quieto delante.
>   - Con el héroe debajo de Warrok, apartarse corriendo al empezar la carga
>     esquiva sin seguimiento y recibe el golpe con él. Para evitarlo hace falta
>     rodar.
> - **Ojo con las pruebas:** el golpe respeta la línea de visión. Junto a una
>   farola falla aunque el cono alcance.
>
> **Paso 2 hecho: telegrafía.**
> - **El destello:** al empezar la carga, el enemigo muestra un destello de
>   cuatro puntas sobre la cabeza (`DestelloTelegrafia`,
>   `scripts/efectos/destello_telegrafia.gd`), que dura 0,25 s.
>   - Es blanco si el golpe admite parry y rojo si no.
>   - Se coloca sobre la cabeza real del modelo (`Cuerpo3D.punto_cabeza()`,
>     medido con el hueso más alto del esqueleto), así que vale para enemigos de
>     cualquier tamaño.
>   - Compensa el `CanvasModulate` nocturno para leerse bien de noche.
> - **Datos:** cada `DefinicionAtaque` tiene el grupo «Telegrafía»
>   (`telegrafia`, `telegrafia_momento`, `telegrafia_duracion` y la cámara
>   lenta breve de la carga: `camara_lenta_duracion` y `camara_lenta_escala`).
> - **Señal:** `ControladorCombate` emite `telegrafia(ataque, parryable)`, el
>   enganche para el sonido cuando exista.
> - **Quién telegrafía:** solo los enemigos (hook `_muestra_telegrafia`).
> - **Aviso de margen:** `aviso_telegrafia()` y un `push_warning` (una vez por
>   ataque) si la carga baja de 0,35 s, o de 0,6 s en golpes graves (tipo
>   «fuerte» o sin parry).
> - **Warrok:** la patada (`attack3`) ya no admite parry (destello rojo) y su
>   carga sube de 0,45 a 0,6 s por la regla de los golpes graves. El clip se
>   retima solo.
> - El tinte azul de la ventana de parry se eliminó después: ya no hay ayuda
>   visual azul; solo la estrella blanca/roja y los tiempos.
> - **Cámara lenta de carga:** el autoload `CamaraLenta` ralentiza brevemente
>   el inicio de la carga de cada ataque enemigo (0,12 s reales a escala 0,35,
>   fundido de salida 0,10 s). Se omite en headless salvo que el test la fuerce.
>   Test: `tests/ia/ia_camara_lenta.gd`.
> - **Test:** `tests/ia/ia_telegrafia.gd`.
>
> **Paso 3 hecho: ventanas de parry.**
> - **Ventanas más amplias**, que terminan en el impacto (el contacto del
>   clip):
>   - zarpazo: 0,37–0,50 s (0,13 s; antes 0,08 s);
>   - puñetazo: 0,46–0,60 s (0,14 s; antes 0,06 s);
>   - patada: sin parry.
> - **Sin tinte azul (decisión posterior del usuario).** Se eliminaron el
>   tinte del cuerpo, `Enemigo.senal_parry`, `senal_parry_visual()` y
>   `AjustesEnemigo.senal_parry_adelanto`. La ventana se lee por tiempos y por
>   la animación; el cuerpo mantiene su color base.
> - **Test:** `tests/ia/ia_parry_ventana.gd`, con el parry real del héroe en cada
>   momento clave. Comprueba que:
>   - acierta dentro y falla fuera;
>   - la ventana dura al menos 0,12 s y acaba en el impacto;
>   - el cuerpo no se tiñe de azul;
>   - la patada no se para.
> - **Nota:** la resolución cuenta la pulsación un frame antes (`t_parry`
>   incluye el frame de la pulsación). En la práctica la ventana útil es un
>   frame más corta al principio; con 8 frames no se nota.
>
> **Paso 4 hecho: selector de ataque por utilidad.**
> - **Datos:** `CurvaRespuesta`, `PerfilAtaqueIA` y
>   `DefinicionCombateIA.perfiles` (+ `cooldown_global` y
>   `stamina_minima_ataque`). `SelectorAtaque` vive en el cerebro
>   (`CerebroIA.selector`) y se actualiza en `CerebroIA.actualizar()`.
> - **Filtros duros:** rango con el alcance real de `zona.radio`, ángulo con el
>   semiángulo real del cono, línea de visión (`DetectorObjetivos.linea_vision`
>   contra `Capas.MUNDO`), stamina (coste del ataque y mínimo del arquetipo),
>   cooldown propio por perfil y global, `max_consecutivos`, condiciones del
>   objetivo (`objetivo_bloqueando/curando/atacando/rodando/de_espaldas`),
>   `solo_apertura`, rol y token de grupo. El token se consulta a
>   `CoordinacionGrupoIA` y se pasa como `tokens_libres` (0/1); los perfiles con
>   `coste_token > 1` esperan al director de 8.5.
> - **Puntuación:** `peso_base × curva_distancia × curva_angulo × curva_salud ×
>   curva_salud_objetivo × peso_por_fase`, con consideraciones 0..1 y
>   compensación `producto^(1 - 1/n)` a partir de 3 factores. La histéresis
>   suma +0,05 al último ataque y repetir lo penaliza ×0,6 de forma determinista
>   (se elimina el sorteo de gracia del 15 % del pseudocódigo para que los tests
>   sean reproducibles). La selección final es ponderada con RNG sembrado.
> - **Decisiones reales:** la entrada de `curva_distancia` y `curva_angulo` es
>   la cercanía (1 en el mejor punto, 0 en el borde), de modo que la curva
>   lineal por defecto hace caer el peso; las de salud reciben la fracción
>   0..1. El contexto añade `linea_vision`, `stamina_actual`, `stamina_max`,
>   `apertura`, `rol` y `cooldown_global` a los campos de 6.2, y sigue siendo
>   inmutable. Un ataque elegido se compromete antes de arrancar; si el
>   `empezar_ataque_def()` falla no se cambia por otro.
> - **Compatibilidad:** sin `perfiles` (o sin `DefinicionIA`) se conserva
>   exactamente el camino legado de `Enemigo._elegir_ataque()` y
>   `ataques_pesos`. Warrok declara tres perfiles con `cooldown_global = 0` y
>   `stamina_minima_ataque = 0` para no cambiar su ritmo ni sus tests.
> - **Test:** `tests/ia/ia_seleccion_ataque.gd` (curvas, filtros, puntuación,
>   compensación, histéresis, determinismo, muro y token de grupo). La
>   regresión de 8.3 y del sparring sigue pasando.
>
> **Paso 5 hecho: combos de Warrok.**
> - **Pila de intenciones:** `IntencionIA` (`Resultado`: `CONTINUAR`, `EXITO`,
>   `FALLO`) y `PilaIntenciones` (`apilar`, `actualizar` solo de la cima,
>   `interrumpir` de arriba abajo, `retirar`/`limpiar`). `CerebroIA.pila` se
>   actualiza cada frame de física, también mientras el enemigo está en
>   `attack`; `Enemigo` apila una intención `"combo"` al empezar una cadena y
>   no vuelve a puntuar mientras el plan está activo.
> - **Datos:** `PerfilAtaqueIA.cadena` (índices siguientes del combo, en
>   orden) y `PerfilAtaqueIA.condiciones_continuar`. La clave del perfil incluye
>   la cadena (`attack>2`, `attack>2>3`) para que cooldowns y `max_consecutivos`
>   no choquen con el ataque suelto inicial. `SelectorAtaque` resuelve la
>   secuencia en el detalle de elección y expone `puede_ejecutar_ataque()` para
>   la continuación (radio y semiángulo reales de la zona, línea de visión,
>   stamina y condiciones) y `renovar_cooldowns_tras_uso()`.
> - **Encadenado:** `Enemigo._quiere_encadenar_ataque()` devuelve true solo si
>   el siguiente eslabón planificado sigue siendo válido (objetivo vivo y
>   visible, rango/ángulo/visión del golpe siguiente, stamina, condiciones de
>   continuación y `max_consecutivos`). El golpe actual termina siempre su
>   animación completa antes del siguiente: `Enemigo` define los hooks
>   `_espera_total_ataque()` y `_siguiente_indice_encadenado()`, que
>   `ControladorCombate` consulta, para saltar el adelanto del tercer golpe
>   corto del héroe y permitir cadenas con índices arbitrarios sin cambiar el
>   combo del héroe.
> - **Cortes:** si la continuación deja de ser válida, el golpe en curso acaba
>   y el plan se cierra como `cortado` sin lanzar el siguiente. Daño real,
>   aturdimiento (parry incluido), muerte, volver a casa o revivir propagan el
>   interrupt por la pila y cierran el plan en el acto.
> - **Token y cadencia:** el token de `CoordinacionGrupoIA` se **reserva** de
>   forma compartida (`reservar_token`/`liberar_token`) durante todo el combo y
>   se libera al terminar, cortar, morir o ser interrumpido; los aliados lo ven
>   ocupado y no inician ataque. El cooldown de ficha (`_cooldown`) se fija una
>   vez al empezar el combo y el global/propio del perfil se renueva al cerrarlo
>   (no entre golpes); `max_consecutivos` y cooldowns siguen contando.
> - **Warrok:** conserva los tres ataques sueltos y añade dos perfiles de
>   combo: `attack>2` (presión, peso 1,15, `cadena [2]`, `max_consecutivos 2`,
>   continuación si el objetivo no rueda) y `attack>2>3` (remate, peso 0,50,
>   `cadena [2, 3]`, `max_consecutivos 1`, condiciones de inicio y continuación
>   si el objetivo no bloquea ni rueda). La patada sigue sin parry y cada golpe
>   mantiene su telegrafía y ventana de parry.
> - **Test:** `tests/ia/ia_combos_enemigos.gd` (pila, datos/selector, 1->2,
>   1->2->3, cortes por condición/rango/stamina/daño/aturdir/muerte, token de
>   grupo y spam). Regresión de IA y héroe en verde.
>
> **Decisiones del usuario para los pasos siguientes:**
>
> **Orden acordado:**
> 1. Compromiso ✅
> 2. Telegrafía ✅
> 3. Ventanas de parry ✅
> 4. Selector por utilidad ✅
> 5. Combos de Warrok ✅
>
> Siguiente: repertorios por arquetipo cuando haya modelos nuevos. La fase
> 8.4 (reacciones, aturdimiento, muerte y huida) ya está hecha.

**Tareas**

1. `SelectorAtaque` con utilidad: ✅ (paso 4).
   - Filtros duros: rango, ángulo, línea de visión, stamina, cooldown,
     `max_consecutivos`, `condiciones`, token.
   - Puntuación: `peso_base × curva_distancia × curva_salud × ...`.
   - Selección ponderada (no siempre el máximo) + histéresis.
   - Cooldown global y pausa entre ataques.
2. Repertorios por arquetipo:
   - Soldado: tajo rápido + estocada.
   - Bruto: mandoble lento + embestida (hiperarmadura).
   - Arquero: disparo + disparo cargado (token de rango).
   - Escudero: escudazo + tajo (bloqueo).
   - Élite: combo de 3 + agarre.
3. Telegrafía:
   - `anticipacion` ≥ 0,35 s para ataques normales, ≥ 0,6 s para graves.
   - VFX/SFX al empezar el anticipo; color distinto por tipo.
   - El ataque no gira más de `giro_ataque_max` durante el anticipo.
4. Ventanas de parry:
   - Alinear `anticipacion` con la animación.
   - El golpe debe llegar dentro de la ventana de parry del héroe
     (`parry_ventana_inicio/fin`) si el jugador pulsa a tiempo.
   - Probar con `tests/ia/ia_parry_ventana.gd` y `parry_bloqueo`.
5. Combos enemigos: ✅ (paso 5).
   - `DefinicionCombo` en `DefinicionPersonaje.combos`.
   - `PerfilAtaqueIA` puede encadenar índices; la pila de intenciones espera
     al total del ataque.
6. Reacciones defensivas opcionales (si hay clips):
   - Bloquear, parry y rodar con probabilidad, cooldown y solo si ve el ataque.
   - Si no hay clips, el arquetipo no las usa (no fingir).
7. Tests: ✅ `ia_seleccion_ataque.gd`, `ia_telegrafia.gd`,
   `ia_parry_ventana.gd` y `ia_combos_enemigos.gd`.

**Reglas**

- El ataque se elige **antes** de empezar; una vez empezado, se compromete.
- No se ataca si el jugador está fuera de rango o detrás de una pared.
- No se repite el mismo ataque más de `max_consecutivos` veces.
- Los ataques con `es_agarre` no se pueden bloquear; se anuncian más.
- La dificultad no alarga ni acorta la telegrafía por debajo de 0,35 s.

**Aceptación**

- Cada ataque sale en su banda de distancia y ángulo.
- No hay spam: se respetan cooldowns y pausas.
- Un jugador que pulsa parry al ver el anticipo acierta; uno que pulsa tarde,
  no.
- El bruto no se interrumpe con el primer golpe si está en hiperarmadura.
- Tests deterministas con semilla.

**Estimación:** 5–7 sesiones.

---

### Fase IA 8.4 — Reacciones, aturdimiento, muerte y huida (`8.5`)

**Objetivo:** que el enemigo reaccione al combate y tenga un final legible.

> **Implementado (fase IA 8.4 ✅):** todo apagado por defecto, por decisión
> del usuario (sin poise, sin huida ni curación, sin refuerzos, sin
> reacciones nuevas). La hiperarmadura es un booleano de cada ataque
> (`DefinicionAtaque.hiperarmadura`), válido para el héroe y los enemigos.
> Parámetros en `DefinicionCombateIA`: grupos «Reacción al daño», «Poise»,
> «Huida y curación» y «Refuerzos». Modo nuevo `MaquinaModosIA.HUIR`. El
> aturdido o el que huye no opta al turno de ataque; al morir se suelta token
> y reserva, se vacía la pila, se emite `murio` y se piden refuerzos si la
> ficha lo permite. La curación no tiene clip (destello verde) y solo ocurre a
> `curar_distancia` o más del objetivo o de su última posición conocida. Al
> acabar una búsqueda lejos de casa entra en `VOLVER`. Tests: `ia_poise`,
> `ia_hiperarmadura`, `ia_reaccion_dano`, `ia_aturdimiento`, `ia_muerte`,
> `ia_revivir`, `ia_huida`, `ia_refuerzos`, `ia_perdida_objetivo`.

> **Implementado ya (antistunlock y esquiva):** `invulnerabilidad_post_golpe`
> abre una ventana corta (0,25–0,4 s) tras cada impacto real; el segundo golpe
> inmediato no vuelve a quitar vida ni a repetir `hurt`. No es invulnerabilidad
> permanente. La IA puede además esquivar al ver al héroe en `attack` o tras
> recibir un golpe (`esquivar_tras_golpe`), con reacción y cooldown, usando los
> clips `dodge_*` desde el estado `roll` (i-frames y desplazamiento corto).
> Tests: `tests/ia/ia_poise.gd` y `tests/ia/ia_esquiva.gd`.

**Tareas**

1. Reacción al daño:
   - `reaccion_al_dano`: contraatacar, bloquear, rodar, huir o nada.
   - Poise: acumula daño; al superar `poise`, se aturde.
   - Hiperarmadura por ataque; no se interrumpe.
2. Parry recibido:
   - `aturdir(parry_aturdimiento)` ya existe; la IA debe soltar token y no
     atacar mientras dure.
   - Tinte/feedback ya existe en `Enemigo.aturdir`.
3. Muerte:
   - Suelta token, cancela intenciones, reproduce `die`, avisa al director.
   - Sparring: revive y resetea modo/cooldowns.
4. Huida y curación:
   - Si `salud < huir_salud`, busca distancia/refugio.
   - Cura `curar_usos` veces si el jugador está lejos.
   - Vuelve al combate al curarse o al agotar la huida.
5. Pérdida de objetivo:
   - Objetivo muerto/desaparecido → `investigar` → `volver`.
   - Fuera de leash → `volver` y curar.
6. Alertas y refuerzos:
   - Aliado muerto puede pedir refuerzos (si el arquetipo lo permite).
7. Tests: `ia_poise.gd`, `ia_aturdimiento.gd`, `ia_muerte.gd`,
   `ia_huida.gd`, `ia_revivir.gd`, `ia_refuerzos.gd`.

**Aceptación**

- El enemigo no sigue atacando mientras está aturdido o muerto.
- Al morir suelta el token y no bloquea a los demás.
- El sparring revive con vida llena y vuelve a su rutina.
- La huida termina: no hay enemigos corriendo indefinidamente.

**Estimación:** 3–4 sesiones.

---

### Fase IA 8.5 — Coordinación de grupos

**Objetivo:** que varios enemigos se turnen, flanqueen y no hagan dogpiling.

> **Implementado ya (coordinación ligera, sin autoload):**
> `scripts/ia/coordinacion_grupo_ia.gd` calcula una foto del grupo a 4 Hz
> (aliados con el mismo objetivo y dentro de un radio local), ordena por
> `instance_id` y reparte slots angulares (`slots_grupo`) alrededor del
> objetivo (`radio_anillo`). El token de ataque limita los que pueden iniciar
> golpe a `max_atacantes` (1–2) y rota cada `tiempo_token`; los que no tienen
> token se colocan en su slot y mantienen la mirada en el objetivo. Con un solo
> enemigo no hay slot ni restricción. Se reutiliza `separacion_aliados` del
> plan táctico y el radio del grupo se deriva de `radio_anillo`. Tests:
> `tests/ia/ia_grupo_tokens.gd`.

**Tareas**

1. `DirectorEnemigos` (autoload):
   - Pool de tokens por objetivo (`max_ataques_simultaneos`).
   - Reserva con `coste_token`; liberación al terminar, morir o interrumpir.
   - Timeout de seguridad (si un token no se libera en X s, se recupera).
2. Roles:
   - Atacante: pide token y presiona.
   - Flanqueador: busca un ángulo lateral (`flanco_angulo`) y espera.
   - Espera: se queda en el anillo lejano hasta que haya hueco.
   - Apoyo: rango/curación/buffs.
   - Élite: puede ocupar 2 tokens.
3. Anillos cerca/lejos:
   - `radio_cerca`: los que rodean y amenazan.
   - `radio_lejos`: los que esperan o flanquean.
   - Solo los cercanos atacan; los lejanos usan rango con token.
4. Alertas de grupo:
   - Compartir objetivo y posición; no teletransportar conocimiento.
   - Propagación con retardo y radio.
5. Encuentros y oleadas:
   - `DefinicionEncuentro`: puntos de spawn, oleadas, cap de activos,
     condiciones de refuerzo, boss.
6. Tests: `ia_grupo_tokens.gd`, `ia_roles.gd`, `ia_anillos.gd`,
   `ia_oleadas.gd`, `ia_sin_dogpile.gd`.

**Aceptación**

- Con 5 enemigos, nunca hay más de `max_ataques_simultaneos` golpeando a la
  vez.
- Los que no atacan se mueven/rodean; no se quedan congelados.
- Al morir un atacante, otro reclama el token.
- No se pierden tokens (test de timeout).

**Estimación:** 4–6 sesiones.

---

### Fase IA 8.6 — Comportamiento de jefe (`8.6`)

**Objetivo:** un jefe con fases, arena, patrones y barra propia.

**Tareas**

1. `CerebroJefe extends CerebroIA`:
   - Fases por umbral de salud o trigger.
   - Sets de ataque por fase (`peso_por_fase`).
   - Transición: invulnerable, VFX, sonido, limpieza de tokens, pausa.
   - `patron_fijo` o ponderado; `no_repetir_ultimo`.
2. Arena:
   - `Area2D`/trigger de entrada, bloqueo de salidas, música, cámara.
   - Cambios de arena por fase (una propiedad a la vez).
3. Barra de jefe:
   - Nombre, marcas de fase, integración con el HUD existente (solo señales).
4. Adds/oleadas:
   - Invocaciones con cap y tokens.
5. Reglas de fairness:
   - La última fase no introduce mecánicas nuevas.
   - Cada ataque tiene al menos un contra.
   - Nada offscreen; transiciones legibles.
   - Ventana de curación por fase.
6. Tests: `ia_jefe_fases.gd`, `ia_jefe_transicion.gd`,
   `ia_jefe_barra.gd`, `ia_jefe_arena.gd`.

**Aceptación**

- El jefe cambia de fase al cruzar el umbral, con pausa legible.
- Los ataques de la fase 3 son recombinações de lo aprendido, no nuevos.
- La barra muestra las marcas y el nombre.
- No se puede salir de la arena durante la pelea.
- Tests con un jefe de prueba en escena sintética.

**Estimación:** 5–7 sesiones.

---

### Fase IA 8.7 — Parametrización, arquetipos y balance

**Objetivo:** crear un enemigo nuevo sin escribir código.

> **Implementado ya (base de la parametrización):** `AjustesEnemigo`
> (`scripts/ia/definiciones/ajustes_enemigo.gd`), asignado en
> `DefinicionIA.ajustes`, reúne el bloque común del arquetipo (escala, radio de
> pies, distancias, cooldown y ventana de parry por defecto). La precedencia es
> **instancia > ficha > default**: `Enemigo._aplicar_ajustes()` solo escribe los
> campos que la escena dejó en su valor por defecto, así dos instancias del
> mismo enemigo se afinan por separado. Los campos a 0 no sobrescriben. Las
> fichas `definiciones/ia/enemy/strong_slow_lv2.tres` ya lo declara y
> `scenes/warrok.tscn` dejó de duplicar sus valores. Tests: `tests/ia/ia_ajustes.gd`
> y `tests/combate/parry_ventana_tiempo.gd` (ventana `parry_inicio`/`parry_duracion`).

**Tareas**

1. Presets `.tres` para soldado, bruto, arquero, escudero, élite y jefe.
2. Validación en Inspector (`_get_configuration_warnings`).
3. Herramienta de comparación: dos enemigos lado a lado con sus curvas.
4. Documentar cada knob en `hoja_ruta.md` y en el propio recurso.
5. Guía de 10 pasos para crear un enemigo:
   - Duplicar `definiciones/ia/soldado.tres`.
   - Asignar `DefinicionPersonaje`.
   - Elegir ataques y rangos.
   - Ajustar percepción y leash.
   - Asignar rol de grupo.
   - Probar en `tests/ia_gym.tscn`.
6. Tests: `ia_parametros.gd` (carga todos los presets, valida rangos,
   referencias y defaults).

**Aceptación**

- Un enemigo nuevo se crea en < 15 minutos sin tocar GDScript.
- El Inspector avisa de referencias rotas antes de ejecutar.
- Los presets se cargan en headless sin errores.

**Estimación:** 2–3 sesiones.

---

### Fase IA 8.8 — Herramientas de depuración y «AI gym»

**Objetivo:** poder diagnosticar cualquier comportamiento sin leer código.

**Tareas**

1. `DepuracionIA` (F3/F4):
   - Modo, objetivo, consciencia, última posición, leash.
   - Cono de visión, radio de oído, rango de ataque, token.
   - Puntuaciones de ataque (top 3) y motivo de descarte.
   - Ruta de navegación y siguiente punto.
   - Historial de los últimos 10 eventos.
2. `tests/ia_gym.tscn`:
   - Arena con obstáculos, spawns, héroe dummy y enemigos.
   - Botones/teclas para spawn, matar, forzar modo, congelar IA.
   - Semilla fija y replay determinista.
3. Telemetría opcional:
   - CSV/JSON por encuentro: tiempo a detección, tiempo a primer ataque,
     ataques/min, tasa de impacto, daño recibido, tiempo de muerte, tokens
     denegados, atascos.
4. Tests: `ia_determinismo.gd`, `ia_debug.gd` (no rompe la simulación).

**Aceptación**

- Cualquier enemigo se puede inspeccionar en pantalla.
- El mismo seed produce la misma secuencia de decisiones.
- La telemetría permite comparar dos builds.

**Estimación:** 3–4 sesiones.

---

### Fase IA 8.9 — Rendimiento y escalado

**Objetivo:** 30–50 enemigos sin tirones ni picos.

**Tareas**

1. Tick escalonado:
   - Percepción 10–20 Hz con offset por enemigo.
   - Selección de ataque solo cuando libre.
   - Navegación con repath throttle.
2. LOD de IA:
   - Cerca: todo.
   - Medio: sin avoidance, percepción 5 Hz.
   - Lejos: dormido, sin raycasts, sin animación de IA.
3. Caché:
   - Referencia al héroe cacheada; no `get_first_node_in_group` por frame.
   - Listas de enemigos del director actualizadas por señal.
4. Evitar allocations en `_physics_process`.
5. Stress test: `tests/ia_estres.gd` con 50 enemigos 30 s.
6. Perfilado con el monitor de Godot; presupuesto < 2 ms de IA por frame.

**Aceptación**

- 50 enemigos en la plaza mantienen 60 FPS en el hardware objetivo.
- No hay picos > 4 ms por frame.
- Los enemigos lejanos no consumen raycasts.

**Estimación:** 3–4 sesiones.

---

### Fase IA 8.10 — Cierre, documentación y aceptación

**Objetivo:** dejar la fase 8 cerrada y enlazada en la hoja de ruta.

**Tareas**

1. Actualizar `hoja_ruta.md`: marcar 8.1–8.6 y enlazar este documento.
2. Documentar cada `DefinicionIA` y sus campos.
3. Pasar la suite completa de tests.
4. Revisar rendimiento y telemetría.
5. Añadir el enemigo de prueba al gym y a la plaza.
6. Escribir un informe breve en `informes/` con métricas y decisiones.

**Aceptación**

- Suite completa en verde.
- Proyecto carga headless sin errores.
- Un enemigo nuevo se crea solo con datos.
- La fase 8 del roadmap de combate se puede marcar como cerrada.

**Estimación:** 1–2 sesiones.

---

## 8. Plan resumido

| Fase | Punto del roadmap de combate | Entregable | Sesiones |
|---|---|---|---|
| 8.0 | — | Esqueleto, compatibilidad, debug básico | 1–2 |
| 8.1 | 8.1 Detección | Percepción, memoria, sospecha, alertas | 3–4 |
| 8.2 | 8.2 Distancia | Navegación, spacing, patrulla, leash | 4–6 |
| 8.3 | 8.3 Ataques + 8.4 Parry | Utilidad, repertorios, telegrafía, parry | 5–7 |
| 8.4 | 8.5 Aturdimiento/muerte | Poise, reacciones, huida, revivir | 3–4 |
| 8.5 | — | Tokens, roles, anillos, oleadas | 4–6 |
| 8.6 | 8.6 Jefe | Fases, arena, barra, patrones | 5–7 |
| 8.7 | — | Presets, validación, guía | 2–3 |
| 8.8 | — | Overlay, gym, telemetría | 3–4 |
| 8.9 | — | LOD, tick, estrés | 3–4 |
| 8.10 | — | Cierre y documentación | 1–2 |

**Total orientativo:** 34–49 sesiones. Se puede recortar a un «vertical slice» de
IA con 8.1–8.4 (~20 sesiones) y dejar grupos/jefes para después.

---

## 9. Tests y criterios de aceptación

### 9.1 Tests unitarios (sin escena completa)

- Matemáticas de visión: dentro/fuera de cono, burbuja cercana, oclusión.
- Consciencia: subida, bajada, umbrales, histéresis.
- Memoria: última posición, decaimiento, olvido.
- Utilidad: normalización, curvas, compensación, histéresis.
- Tokens: reserva, liberación, timeout, coste.
- Fases: umbrales, transición, set de ataques.
- Determinismo: mismo seed → misma secuencia.

### 9.2 Tests de integración (escena)

- `ia_navegacion`: ruta con obstáculo, atasco, leash.
- `ia_spacing`: distancia mantenida, no vibración.
- `ia_seleccion_ataque`: cada ataque en su banda, sin spam.
- `ia_telegrafia`: anticipo visible y parry posible.
- `ia_poise`: hiperarmadura vs interrupción.
- `ia_grupo`: N tokens, roles, sin dogpile.
- `ia_jefe`: fases, arena, barra.
- `ia_compatibilidad` y `sparring_estatico`: el sparring estático mantiene su
  contrato (sin desplazamiento, IA pura, ataque por percepción, revivir) y el
  enemigo sin `DefinicionIA` sigue en `LEGADO`.

### 9.3 Comandos

```powershell
# Un test
timeout 120 godot --headless --path . --script tests/ia/ia_percepcion.gd

# Suite de IA
Get-ChildItem tests/ia_*.gd | ForEach-Object {
    Write-Host "== $($_.Name)"
    timeout 120 godot --headless --path . --script $_.FullName
    Write-Host "exit=$LASTEXITCODE"
}

# Carga del proyecto
timeout 60 godot --headless --path . --quit
```

Revisar siempre las líneas `OK:`/`esperado`, no solo el exit code.

### 9.4 Métricas de calidad (telemetría)

| Métrica | Objetivo |
|---|---|
| Tiempo a detección | 0,2–1,5 s en campo abierto; 3–6 s en sigilo. |
| Tiempo a primer ataque | 1–3 s tras entrar en rango. |
| Ataques por minuto (1 enemigo) | 12–20. |
| Ataques simultáneos (grupo) | ≤ `max_ataques_simultaneos`. |
| Tasa de impacto | 35–65 % (depende del arquetipo). |
| Tiempo de muerte (jugador) | 4–10 s si no reacciona. |
| Tiempo de muerte (enemigo) | 3–8 s con el héroe actual. |
| Atascos por minuto | < 0,1. |
| Cambios de modo por segundo | < 1 (sin parpadeo). |
| Tokens perdidos | 0. |

---

## 10. Depuración y observabilidad

### 10.1 Overlay

`DepuracionIA` dibuja, por enemigo seleccionado:

- Modo actual y tiempo en él.
- Objetivo y última posición conocida.
- Medidor de consciencia (barra 0..1) y confianza.
- Cono de visión y burbuja cercana.
- Radio de oído y último estímulo.
- Rango del ataque elegido y su banda.
- Top 3 de ataques con puntuación y motivo de descarte.
- Token (reservado/libre) y rol.
- Ruta de navegación y siguiente punto.
- Leash y punto de origen.
- Historial de eventos (daño, parry, alerta, token).

### 10.2 `ia_gym`

Escena de pruebas con:

- Suelo, paredes, columnas y un foso.
- Héroe dummy con vida infinita y modos (quieto, correr, atacar, curar).
- Spawns de cada arquetipo.
- Botones: spawn, matar, forzar modo, congelar IA, cambiar seed.
- Panel de métricas en vivo.

### 10.3 Logs

- `push_warning` solo para transiciones rechazadas y datos inválidos.
- Un log opcional `ia.log` con eventos y decisiones, activable por
  `OS.has_feature("debug")`.
- No llenar la consola en release.

---

## 11. Rendimiento

| Medida | Objetivo |
|---|---|
| Percepción | 10–20 Hz, escalonada. |
| Selección de ataque | Solo cuando libre; < 0,1 ms. |
| Navegación | Repath 2–5 Hz; path following cada frame. |
| Raycasts | Máx. 3 por enemigo por chequeo. |
| Memoria | Sin allocations por frame. |
| IA total | < 2 ms/frame con 30 enemigos. |
| Enemigos dormidos | 0 raycasts, 0 path, 0 animación de IA. |

**LOD:**

```text
< 900 px  → IA completa
900–1800  → sin avoidance, percepción 5 Hz, animación normal
> 1800    → dormido (solo recibe daño y mantiene posición)
```

El LOD se decide por distancia al héroe y visibilidad en pantalla. Al volver,
el enemigo recuerda su última posición y estado; no se teletransporta.

---

## 12. Riesgos y mitigaciones

| Riesgo | Impacto | Mitigación |
|---|---|---|
| La IA se vuelve impredecible y «tramposa». | Frustración. | Telegrafía, cooldowns, tokens, reglas de fairness, tests. |
| Se sobreingeniería con GOAP/BT. | Tiempo perdido. | HFSM + utilidad + pila; revisar solo si duele. |
| El enemigo se atasca en paredes. | Se rompe el combate. | Navegación, stuck timeout, leash, tests con obstáculos. |
| Dogpiling en grupos. | Combate ilegible. | Director, tokens, anillos, roles. |
| La IA lee inputs. | Se siente tramposa. | Solo estímulos del mundo, probabilidad y cooldown. |
| El sparring se rompe. | Tests y plaza. | Compatibilidad y tests desde 8.0. |
| Los datos se desincronizan. | Ataques inexistentes. | Validación en Inspector y tests de presets. |
| El rendimiento cae. | Tirones. | Tick escalonado, LOD, caché, estrés. |
| El jefe es injusto. | Mala experiencia. | Fases teach/test/twist, contra para cada ataque, transiciones. |
| La IA es difícil de depurar. | Horas perdidas. | Overlay, gym, telemetría, determinismo. |

---

## 13. Anti-patrones

- **Cerebro monolítico** con `if` anidados para cada enemigo.
- **Leer `Input`** para decidir parry/esquiva.
- **Perseguir la posición real** aunque el jugador esté oculto.
- **Girar 180° instantáneamente** a mitad de anticipo.
- **Atacar sin telegrafía** o con anticipos < 0,35 s.
- **Sin recuperación**: el enemigo encadena infinito.
- **Sin cooldown**: spam del mismo ataque.
- **Sin tokens**: todos atacan a la vez.
- **Sin leash**: persecuciones infinitas.
- **Sin validación**: referencias rotas que explotan en runtime.
- **Datos en código**: números mágicos por arquetipo.
- **Depuración a ciegas**: probar sin overlay ni métricas.
- **Overengineering**: GOAP para un enemigo que solo persigue y golpea.

---

## 14. Glosario

| Término | Significado |
|---|---|
| **Awareness / consciencia** | Medidor 0..1 de cuánto sabe el enemigo del jugador. |
| **Leash** | Distancia máxima desde el origen antes de volver. |
| **Token de ataque** | Permiso del director para golpear; limita ataques simultáneos. |
| **Rol** | Papel en el grupo: atacante, flanqueador, espera, apoyo, élite. |
| **Anillo cerca/lejos** | Reparto espacial de enemigos alrededor del jugador. |
| **Telegrafía** | Aviso visual/sonoro antes del golpe. |
| **Anticipación** | Tiempo desde que empieza el ataque hasta que puede dañar. |
| **Poise** | Resistencia a ser interrumpido. |
| **Hiperarmadura** | Inmunidad a interrupción durante un ataque concreto. |
| **Pila de intenciones** | Objetivos anidados; el de arriba decide. |
| **HFSM** | Máquina de estados jerárquica. |
| **Utilidad** | Puntuación 0..1 de lo deseable que es una acción. |
| **Curva de respuesta** | Función que convierte un dato en utilidad 0..1. |
| **LOD de IA** | Nivel de detalle: menos cálculo cuando el enemigo está lejos. |
| **Gym** | Escena de pruebas con métricas y spawns. |

---

## 15. Referencias

### Arquitectura y decisiones

- FromSoftware / Elden Ring: pila de objetivos, `activate/update/interrupt`,
  selección ponderada y cooldowns. Análisis:
  <https://nega.tv/posts/low-tech-ai-of-elden-ring.html>
- Dark Souls (arquitectura de goals y «combat wheel»):
  <https://dspace.cuni.cz/bitstream/handle/20.500.11956/212751/120556262.pdf>
- Dark Souls III, anatomía de un ataque (windup/active/recovery, 340 ms):
  <https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3>
- Hades, FSM por enemigo y anticipación exagerada:
  <https://zezhongwang.wixsite.com/website/post/hades-melee-combat-system-breakdown>
- DOOM (2016): tokens de ataque; Kingdoms of Amalur: capacidad de rejilla y
  ataque; DmC: anillos cerca/lejos:
  <https://github.com/boscocp/game-ai-kit/blob/main/docs/concepts/action-combat-ai.md>
- F.E.A.R. y GOAP (alternativa):
  <https://www.gameaipro.com/GameAIPro/GameAIPro_Chapter09_An_Introduction_to_Utility_Theory.pdf>
- Percepción graduada, última posición y oído lógico:
  <https://gdad.wiki/wiki/programming/game-ai/npc-perception-systems>
- Cono variable y consciencia (The Last of Us):
  <https://gamedesignerx.com/blog/suspicious-alert-hunting-designing-enemy-ai-states-players-can-read>
- Utilidad: IAUS, curvas y factor de compensación:
  <https://gdad.wiki/wiki/programming/game-ai/utility-ai>
- Boss design: teach/test/twist, fases, ventanas y fairness:
  <https://gamedesignerx.com/blog/boss-fights-that-teach-phases-tells-and-the-numbers-behind-the-encounter>
- Godot 4 `NavigationAgent2D`, path vs avoidance y navigation layers:
  <https://docs.godotengine.org/en/latest/tutorials/navigation/navigation_using_navigationagents.html>
- LimboAI (BT + HSM) y Beehave (BT en GDScript), alternativas si crece:
  <https://github.com/limbonaut/limboai> ·
  <https://github.com/bitbrain/beehave>

### Frameworks del género (referencia de features, no doctrina)

- Rigbak, Soulslike Enemy Combat: roles, tokens, telegrafía, percepción,
  spacing y jefes:
  <https://rigbak.com/docs/soulslike-combat/soulslike-combat-ue5>
- Soulslike Framework: componentes de stats, AI behavior y combat:
  <https://soulslike-framework.isik.vip/workflow/creating-an-enemy>

---

## 16. Apéndice: prompt de implementación por fases

```text
Proyecto: Mitologika, Godot 4.7, GDScript, action RPG isométrico soulslike.
La raíz Personaje (CharacterBody2D) ya tiene componentes: Movimiento, Estados,
Combate, Defensa, Objetivo, Estadisticas, Hitbox/Hurtbox, Buffer, Animacion.
El enemigo actual (scripts/enemigo.gd) persigue, ataca por distancia/cooldown y
deambula. Los ataques son DefinicionAtaque/DefinicionCombo y las zonas son
datos en píxeles de pantalla.

Implementa la Fase IA <N> del roadmap_ia_enemiga.md. Antes de tocar código:
1. Lee scripts/personaje.gd, scripts/enemigo.gd, maquina_estados.gd,
   controlador_combate.gd, controlador_movimiento.gd,
   controlador_defensa.gd y definicion_personaje.gd.
2. Comprueba qué existe ya y no dupliques.
3. Propón archivos nuevos y cambios, y espera aprobación.

Reglas:
- No rompas los tests existentes ni el sparring de la plaza.
- La IA solo decide; MaquinaEstados ejecuta y compromete.
- Datos en Resources; nada de números mágicos por arquetipo.
- Sin dependencias nuevas obligatorias.
- Añade tests headless deterministas para la fase.
- Mide y documenta: no avances sin aceptación.

Entrega: código completo, configuración de nodos, señales, tests y comando
para verificar.
```

---

## 17. Checklist final de la fase 8

- [x] `DefinicionIA` y subrecursos creados y documentados.
- [x] `CerebroIA` integrado en `Enemigo` sin romper compatibilidad.
- [x] Percepción con vista, oído, consciencia y memoria.
- [x] Modos `dormido/patrulla/sospecha/investigar/combate/volver` (huir queda
      para 8.4).
- [ ] Navegación con fallback sin navmesh.
- [ ] Spacing, strafe y leash.
- [ ] Selección de ataques por utilidad con cooldowns y tokens.
- [ ] Telegrafía y ventanas de parry verificadas.
- [ ] Poise, hiperarmadura, aturdimiento y muerte.
- [ ] Huida, curación y revivir de sparring.
- [ ] Director de grupo con tokens, roles y anillos.
- [ ] Jefe con fases, arena y barra.
- [ ] Presets de arquetipo y validación en Inspector.
- [ ] Overlay de depuración y `ia_gym`.
- [ ] Telemetría y métricas.
- [ ] LOD y estrés con 50 enemigos.
- [ ] Suite completa en verde y proyecto headless sin errores.
- [ ] `hoja_ruta.md` actualizado y fase 8 enlazada.
