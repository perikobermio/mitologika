# Roadmap de combate Soulslike isométrico — Mitologika

- **Fecha de revisión:** 2026-12-14
- **Ámbito:** Artzai, Warrok, sparring de la plaza, combate compartido y base de IA enemiga.
- **Proyecto:** Godot 4.7; simulación de personajes en `CharacterBody2D`, modelos 3D renderizados en `SubViewport`.
- **Documento histórico:** `roadmap_combate_soulslike_isometrico.pdf`. Este Markdown conserva sus ocho fases como referencia, pero sustituye el plan genérico por el inventario comprobado del proyecto y una propuesta de siguientes pasos.
- **Relación con otros documentos:** `hoja_ruta.md` es la hoja viva general; `roadmap_ia_enemiga.md` desarrolla la fase IA 8; `roadmap_optimizacion.md` cubre rendimiento. El PDF de HUD (`roadmap_hud_soulslike_isometrico.pdf`) sigue siendo su fuente específica.

## Cómo leer los estados

- ✅ **Implementado y verificable:** el sistema existe en el código y hay escena, definición o test que lo respalda.
- 🟡 **Parcial:** hay una base funcional, pero falta al menos una parte importante del comportamiento Soulslike propuesto.
- ⬜ **Pendiente/propuesto:** no está implementado. La fase es una propuesta para revisión, no una autorización para cambiar código ni un compromiso de calendario.
- **P0–P3:** prioridad sugerida para planificar, no severidad ni decisión aprobada.

**Límite de esta auditoría:** el árbol de trabajo ya estaba modificado antes de iniciar la documentación. La comprobación de estado corresponde al árbol actual, no solo a `HEAD`. `git status --short` mostraba cambios ajenos a este encargo en código, escenas, recursos y documentos, además de tests nuevos sin seguimiento. No se han editado ni limpiado esos cambios. Las marcas ✅ describen el estado visible en el árbol examinado; donde el respaldo está sin commit, se señala.

---

## 1. Pilares de diseño

1. **Compromiso comprensible, no rigidez por sí misma.** El jugador debe poder leer startup, impacto y recuperación, y entender qué entradas se guardan. La recuperación no se cancela libremente; el sistema reserva excepciones explícitas para combos.
2. **Una acción tiene una causa y un único resolutor.** `Jugador`/`Enemigo` deciden qué pedir; `MaquinaEstados` autoriza la acción; los componentes compartidos la ejecutan; `Cuerpo3D` la representa. La hitbox, no el VFX ni el clip, confirma el daño.
3. **Lectura primero en el mundo.** Silueta, orientación, animación y telegraph deben preceder al HUD. Para el plano pequeño y la composición nocturna de Mitologika, no depender únicamente de diferencias de color.
4. **Distancias coherentes con el plano de juego.** La simulación y las zonas de impacto son 2D en píxeles de pantalla; los ángulos se resuelven sobre el suelo isométrico mediante `ControladorMovimiento`. No mezclar metros del modelo con unidades lógicas.
5. **Ventajas con contrajuego.** Parry, bloqueo, rodar, magia, área y ataques no-parryables han de tener coste, riesgo y respuesta legibles. No añadir una mecánica únicamente porque aparezca en un referente.
6. **Datos editables sin esconder el contrato.** Tiempos y zonas viven en `DefinicionAtaque`; secuencias en `DefinicionCombo`; personaje en `DefinicionPersonaje`; perfil táctico en recursos de IA. Evitar valores duplicados entre escena, ficha y script.
7. **Alcance actual acotado.** Hoy la prueba útil es Artzai contra Warrok y el sparring. No hay evidencia de balance para armas, armaduras, arquetipos o jefes aún inexistentes.

### Referencias de diseño y adaptación

Las referencias siguientes sirven para comparar principios, no como requisitos automáticos. Los datos sobre cada juego se resumen; los principios que siguen son interpretación de diseño.

| Referente | Aporte útil | Adaptación posible a Mitologika |
|---|---|---|
| **Curse of the Dead Gods** | Economía de stamina concisa; esquivar y parry como decisiones con riesgo y recompensa; esquiva perfecta/parry pueden sostener el recurso. | Considerar, en una fase futura, recompensa mesurada por defensa precisa; no copiar la regeneración ni la penalización del juego. El proyecto ya cobra stamina por acciones, pero no premia el parry con stamina. |
| **Hades** | Referente de acción rápida; sus notas oficiales documentan iteración del dash y ajustes de input buffering. La importancia de leer señales es aquí una interpretación de diseño, no una regla publicada por el estudio. | Mantener entradas responsivas sin deshacer compromisos: revisar el buffer de una sola acción y las ventanas de encadenamiento, no introducir cancelación indiscriminada. |
| **Death’s Door** | Acción isométrica con conjunto compacto de ataques y habilidades; énfasis en aprender patrones y esquivar. Su dodge no es un patrón obligatorio de i-frames universales. | Referencia para no multiplicar botones/sistemas antes de tener más enemigos. Confirmar con playtest qué amplitud de evasión necesita la composición 2.5D. |
| **TUNIC** | Fijado de objetivo como herramienta importante de combate isométrico; el manual enseña técnicas gradualmente. | Artzai ya tiene lock-on y selección direccional. Mejorar su lectura y configuración antes de añadir automatismos de cámara o selección agresiva. |
| **UNSIGHTED** | Telegraph rojo reconocible, parry con premio de aturdimiento y libertad de rutas/equipamiento; el control de dificultad se separa del diseño base. | La señal rojo/blanco de Warrok y el parry actual ya forman una base. Reutilizar la lógica de “señal → lectura → ventana” para telegraphs nuevos; no copiar tiempos ni nivel de complejidad. |
| **No Rest for the Wicked** | Combate de acción isométrico con peso, animaciones y movesets particulares por arma; el juego continúa en Early Access y el estudio ajusta la dificultad. | Referencia para diferenciar futuros movesets, no para añadir equipo a Artzai sin contrato de datos. Registrar versión/fecha antes de tomar sus números como ejemplo: está en desarrollo activo. |
| **Dark Souls / Elden Ring** | Acciones comprometidas, entradas almacenadas brevemente, stamina, rodar con i-frames, bloqueo/parry y ventanas de castigo. La guía oficial de Elden Ring explica que se encolan entradas y que la animación puede impedir una esquiva inmediata. | Es coherente con la máquina de acciones y buffer actuales. Mantener el buffer corto y singular, y especificar con tests cuándo una entrada guardada se ejecuta. |
| **Sekiro** | El conflicto se puede organizar alrededor de postura: atacar y desviar acumulan presión hasta exponer al enemigo. | No equiparar el anti-stunlock actual con postura. Si se propone posture, debe diseñarse como recurso acumulable y legible, distinto de vida, aturdimiento y ventana de inmunidad. |
| **Bloodborne** | Rally transforma una reacción defensiva en una oportunidad breve de recuperar vida atacando. | Alternativa de diseño futura, incompatible por defecto con la fantasía de defensa cauta. Evaluarla solo con datos de dificultad y recuperación, no incorporarla como expectativa. |

### Principios que no se trasladan literalmente

- No tomar como meta los tiempos exactos, daño, número de i-frames, costes, poise, builds o dificultad de otro juego. Son sistemas calibrados en otro movimiento, animación, cámara y densidad de enemigos.
- Mitologika no es simulación 3D de combate: los personajes se dibujan con modelos 3D, pero movimiento, distancias, colisiones y daño se resuelven sobre `CharacterBody2D` y `Vector2`.
- “Más opciones” no equivale automáticamente a mejor combate. La prueba debe conservar lectura, identidad del Artzai y utilidad del sparring.

---

## 2. Resumen del estado real

| Área | Estado | Evidencia principal |
|---|---|---|
| Arquitectura por componentes y estados | ✅ | `scripts/personaje.gd`, `scripts/componentes/maquina_estados.gd`, `scenes/artzai.tscn`; `tests/movimiento/maquina_estados.gd`, `tests/movimiento/arbol_animacion.gd`. |
| Movimiento isométrico, orientación y colisión | ✅ | `scripts/componentes/controlador_movimiento.gd`; `tests/escenas/movimiento_camara.gd`, `tests/movimiento/orientacion.gd`, `tests/escenas/colisiones.gd`. No hay altura lógica, salto jugable o gravedad. |
| Ataques, combos y ventana de daño | ✅ | `ControladorCombate`, `Hitbox`, `DefinicionAtaque`, `DefinicionCombo`; Artzai tiene `doble_tajo_y_salto`, Warrok `golpes_de_warrok`; tests de combate/combos. |
| Compromiso, buffer y recuperación | ✅/🟡 | Acciones comprometidas y buffer de una pulsación ✅; excepción intencional al encadenar el tercer golpe del Artzai. No hay buffer de comandos completo ni ventanas configurables de cancelación. |
| Stamina, bloqueo, parry y esquiva | ✅/🟡 | Costes, guardia direccional, ventanas de parry, i-frames durante toda la voltereta. No hay postura/guard break graduada ni subdivisión temporal de i-frames. |
| Target lock | ✅/🟡 | Fijar, cambiar por botón/stick, marcador, barra y relevo al morir ✅; selección es por distancia o dirección de stick, no por una evaluación táctica configurable. |
| IA de Warrok | ✅ en el árbol actual / 🟡 en alcance | Percepción, memoria, navegación, spacing, guardia, esquiva, selector por utilidad, cadenas y slots/tokens. Repertorio real solo Warrok; faltan poise, roles funcionales, jefes y varias fases de IA. |
| Feedback de impacto y legibilidad | 🟡 | Estelas, onda, destellos, tintes, hurt, block_react, temblor. No se encontró hitstop ni un sistema de sonido de impacto integrado con ataque. |
| Magia y consumible | ✅ básico | Rayo cargado/canalizado y poción de curación total tras 2 s. Sin inventario, usos consumibles configurables ni familias de magia probadas. |
| Armas, escalado y armadura | ⬜/🟡 | El hacha del modelo Brute y los ataques por datos existen; no existe sistema de equipo, armadura, resistencias o escalado de atributos por arma. |
| Bosses, fases y dificultad | ⬜ | No hay `CerebroJefe`, `DefinicionFaseJefe`, encuentro/boss bar o selector de dificultad. |

### Hallazgo de discrepancia documental

- La introducción y el apartado de “lo que la IA actual no hace” de `roadmap_ia_enemiga.md` aún describen un cerebro legado que siempre usa el primer ataque y carece de coordinación. En cambio, sus pasos 4–5 de 8.3 y el árbol actual contienen `SelectorAtaque`, `PerfilAtaqueIA`, cadenas de Warrok y reserva de token; `tests/ia/ia_seleccion_ataque.gd` y `tests/ia/ia_combos_enemigos.gd` lo verifican. La tabla de fases 8.4–8.10 sigue pendiente. Esta lectura se limita a este roadmap nuevo; no he editado `roadmap_ia_enemiga.md` ni `hoja_ruta.md`.
- El PDF original plantea movimiento 3D, `CharacterBody3D` y una hitbox `Area3D` sugerida. El código real usa un mundo de juego 2D con `CharacterBody2D`, geometría de ataque computada contra `DefinicionZona` y cuerpos 3D presentacionales. El documento presente sigue la arquitectura implementada.

---

## 3. Inventario detallado de mecánicas

### 3.1 Movimiento, orientación y estados

| Mecánica | Estado y contrato actual | Archivos / cobertura |
|---|---|---|
| Movimiento sobre plano isométrico | ✅ Entrada `Vector2`, movimiento en píxeles de pantalla y conversión suelo/pantalla con `ISO = 0.5`. El Artzai conserva velocidad uniforme sobre suelo; Warrok aplica perspectiva por profundidad. | `scripts/componentes/controlador_movimiento.gd`, `scripts/personaje.gd`, `tests/escenas/movimiento_camara.gd`, `tests/movimiento/ritmo_vertical.gd`. |
| Aceleración/frenado | ✅ `tiempo_aceleracion`/`tiempo_frenado` en `DefinicionMovimiento`; la velocidad real se conserva para transiciones. | `tests/movimiento/aceleracion.gd`, `tests/movimiento/locomocion.gd`. |
| Orientación libre / lock | ✅ 360° lógica; el modelo sigue el ángulo del controlador. En un ataque normal se conserva la dirección comprometida; la IA puede corregir dentro de arco/tiempo limitados. | `ControladorMovimiento`, `ControladorCombate`; `tests/movimiento/orientacion.gd`, `tests/ia/ia_compromiso_ataque.gd`. |
| Locomoción y acciones separadas | ✅ `MaquinaEstados` mantiene locomoción y acción; interrupciones `hurt`, `aturdido`, `die` tienen prioridad. La raíz avanza componentes en orden fijo. | `maquina_estados.gd`, `personaje.gd`; `tests/movimiento/maquina_estados.gd`, `tests/combate/interrupciones.gd`. |
| Salto y niveles de altura | ⬜ El tercer golpe de Artzai puede elevar el modelo visualmente; hitbox y cuerpo lógico siguen en suelo. No hay altura lógica, gravedad o estados de caída/aterrizaje. | `hoja_ruta.md` §1.4 y `scenes/artzai.tscn`; falta una decisión de diseño. |
| Cámara al fijar | 🟡 Cámara estable, pixelada y con límites; lock-on no reencuadra específicamente al objetivo. Temblor existe como feedback puntual. | `scripts/camara.gd`; `tests/escenas/camara.gd`, `tests/escenas/movimiento_camara.gd`. |

### 3.2 Ataques, combos y movesets

- **Datos actuales:** `DefinicionAtaque` define `id`, animación, `dano`, `coste_stamina`, `zona`, `anticipacion`, `activo`, `recuperacion`, `curva_carga`, `parryable`, `parry_inicio`, `parry_duracion`, alias legados, telegraph, propiedades de onda/efecto y seguimiento. `DefinicionCombo` agrupa ataques, escala de daño y recuperación final.
- **Artzai:** `definiciones/artzai.tres` declara el combo `doble_tajo_y_salto`: primer tajo 18 de daño / 10 stamina; segundo 22 / 12; remate 30 / 25 y escala de daño 1,2. `attack3_simple` hace 26 / 12 sin la onda del remate. Las duraciones estándar son respectivamente `0,35 + 0,10 + 0,15 s`, `0,30 + 0,12 + 0,30 s`, `0,45 + 0,12 + 0,75 s` y `0,30 + 0,12 + 0,30 s`.
- **Warrok:** los ataques definidos tienen startup/active/recovery `0,50/0,12/0,35 s`, `0,60/0,15/0,45 s` y `0,60/0,12/0,40 s`. El tercero no admite parry. La ficha de IA puede elegir perfiles y combina 1→2 o 1→2→3.
- **Referencias de escenas:** `scenes/warrok.tscn` es el sparring estático; `scenes/warrok_enemigo.tscn`, el enemigo móvil. Las pruebas de la plaza pueden resolver `Mundo/Warrok2` o `Mundo/Warrok` según la escena cargada; `Warrok2` no es una ficha nueva de personaje.
- **Ventana activa:** el cuerpo anuncia contacto según el tiempo del clip retimado; el controlador abre una ventana corta, muestrea la hitbox y recuerda objetivos ya alcanzados para no duplicar daño durante el barrido. El test debe cubrir duración, duplicados, paredes, zona y hurtbox.
- **Fases:** con ventanas estándar, startup + active + recovery son segundos; `Cuerpo3D` retima la animación y sincroniza golpe con señales. Compatibilidad mantiene datos legados basados en `retardo`, `ventana_golpe` o fracciones de clip.
- **Movesets:** hay secuencias propias de Artzai y Warrok, así como animaciones de ataque diferenciadas. No hay clase/recurso de `Arma`, equipamiento que sustituya moveset, cadenas de entrada múltiples por arma ni repertorio de modelos/arquetipos. No documentar “sistema de armas” como implementado.

### 3.3 Compromiso, cancelación y buffer

- ✅ Ataques y acciones se procesan por la máquina de estados. Recibir daño, aturdimiento y muerte puede interrumpir; no hay cancel libre a voltereta/parry durante ataque.
- ✅ `BufferEntrada` mantiene **una última pulsación** y su dirección de rodada durante `buffer_ventana` (Artzai: 0,18 s). Se puede restaurar si la acción no arrancó. Incluye ataque, parry, rodada, poción y magia.
- ✅ Una pulsación de ataque durante la rodada puede pedir una estocada posterior; no cancela la rodada.
- ✅ Artzai requiere mantener 0,35 s la tercera pulsación para el remate de poder; un click breve usa la variante corta si existe. El segundo→tercero tiene un atajo de recuperación intencional; no es cancelación general.
- ✅ Las cadenas de IA esperan a que termine el ataque entero, incluida su recuperación. El objetivo debe seguir vivo, visible y en el rango/ángulo del siguiente ataque.
- 🟡 No hay `startup_cancel`, `active_cancel`, `recovery_cancel`, lista de cancelaciones por ataque, buffer independiente por botón, ni command buffer con prioridades. No añadir sin decidir qué exige el jugador y cómo se evita que se reejecute una entrada caducada.

### 3.4 Stamina

- ✅ El héroe usa el autoload `Estado` como fuente de verdad; enemigos usan estadística local. Se controla coste, máximo, recarga y espera de regeneración.
- ✅ Costes del Artzai: ataques por `DefinicionAtaque`; parry 8; bloqueo al recibir golpe 10; voltereta 25. Bloqueo con stamina insuficiente rompe la guardia y pasa daño completo; la guardia detiene la regeneración del héroe. Una acción no arranca si no puede pagar coste.
- 🟡 No existe el estado mecánico de **stamina vacía / agotamiento** con recuperación forzada, animación o ventana de vulnerabilidad específica. No se ha medido el balance del ciclo de regeneración frente a la duración de ataques.
- ⬜ No hay modificadores de stamina por arma, peso, armadura, carga o equipamiento; tampoco un presupuesto de stamina compartido por cualquier nueva habilidad.

### 3.5 Bloqueo, parry y guard break

- ✅ Bloqueo del Artzai cubre arco frontal configurable (por defecto 180°), reduce daño (por defecto 80%), cobra stamina en impacto y puede andar a velocidad reducida. Guardia persistente mientras el botón siga presionado; correr con dirección la suelta. Un golpe trasero o falta de stamina rompe la guardia y pasa daño completo.
- ✅ Parry del jugador dura 0,45 s como acción, cuesta 8 y la ventana fija del defensor va de 0,06 a 0,24 s desde la pulsación. Acertar anula el golpe, aturde al atacante 2,2 s y libera respuesta; fallar deja al personaje expuesto. Mantener bloqueo vuelve a la guardia tras éxito.
- ✅ La ventana de ataque puede declarar `parry_inicio` + `parry_duracion`, recortada al contacto; hay compatibilidad con `ventana_parry` y fallback a ventana del defensor. Por ejemplo, Warrok 1 y 2: `[0,37, 0,50]` y `[0,46, 0,60]`; Warrok 3: no parryable. `AjustesEnemigo` ofrece ventana por defecto del arquetipo y señal visual opcional.
- ✅ Señales visuales: telegraph blanco cuando admite parry, rojo cuando no (sin tinte azul en la ventana: esa ayuda visual se eliminó). No se verificó sonido asociado.
- 🟡 “Guardia rota” no es estado ni recurso: solo suelta `block`, deja pasar daño y permite reacción estándar `hurt`. No hay barra de guardia, daño por impacto bloqueado por tipo, animación diferenciada de guard break ni contraataque garantizado.
- **Diferenciar:** la patada no-parryable puede seguir siendo bloqueable; `parryable = false` no equivale a romper toda defensa.

### 3.6 Esquiva, rodar e i-frames

- ✅ Rodada direccional (la dirección se captura al pulsar), con coste 25, distancia parametrizable (default 90 px de suelo), velocidad derivada de duración del clip e inercia de salida. Choques contra mundo y otros personajes siguen vigentes.
- ✅ Si `invulnerable_rodando` está activo, el héroe es invulnerable durante el **estado completo `roll`**. La IA de Warrok puede usar clips direccionales `dodge_*` sobre el mismo estado e i-frames.
- 🟡 No hay ventanas de i-frames exportadas (`inicio`/`fin`) ni diferencia entre recovery del dodge, roll, quickstep o esquiva por peso. La invulnerabilidad de rodar no está dividida por frames.
- ✅ Warrok tiene esquiva reactiva opcional a `attack` visto con retardo/cooldown y chance de esquivar después de daño; estática/sparring no esquiva ni se desplaza para no contaminar mediciones.

### 3.7 Target lock

- ✅ Fijar objetivo cercano/visible o alertado, cambiar siguiente/anterior y cambiar por flick del stick derecho; orientación instantánea al fijar; indicador en mundo; objetivo se releva si muere/desaparece.
- 🟡 La adquisición es por cercanía ordenada; la dirección de stick selecciona por producto angular; no hay puntaje Inspector por visibilidad, amenaza, distancia útil, ángulo de pantalla, boss-priority o estabilidad de selección.
- ✅ El modo de fijado mantiene al objetivo aunque se oculte; la detección inicial exige que esté en pantalla y visible o alertado. No pierde lock automáticamente al salir de vista.
- 🟡 `Camara` sigue al Artzai, no compone una cámara de combate alrededor de él y el target. La opción de encuadre dinámico queda pendiente.

### 3.8 Hitboxes, hurtboxes y colisiones

- ✅ `Hitbox` evalúa círculos, conos o rectángulos definidos en `DefinicionZona`; `Hurtbox` lleva una zona de cuerpo. Los ataques son geometría de datos, no `Area3D`. Evitan duplicados durante un ataque y consultan línea de visión contra `Capas.MUNDO`.
- ✅ El cuerpo lógico usa cápsula horizontal 2:1, mundo sin alturas y máscaras `MUNDO`, `HEROE`, `ENEMIGOS`; `tests/escenas/colisiones.gd` y `tests/movimiento/distancias_perspectiva.gd` fijan contratos.
- 🟡 Rectángulos de hurtbox se aproximan con círculo envolvente; `DefinicionZona` solo contempla círculo, cono y rectángulo. No hay puntos de golpe por hueso, hitbox real de arma, hitbox por varias partes ni daño separado por altura.
- ⬜ No hay protocolo genérico de ataques multigolpe que reinicie objetivos alcanzados por intervalo, ataques con múltiples frames/ventanas separadas, proyectiles o hitboxes persistentes reutilizables, salvo efectos concretos.

### 3.9 Daño, reacciones, hitstun, hitstop y knockback

- ✅ El daño básico es `DefinicionAtaque.dano × escala_combo`, con reducción por bloqueo cuando corresponde. No hay fórmula general de ataque/defensa/armadura/resistencia/escalado de atributos.
- ✅ Golpe normal interrumpe acción y pone `hurt` (si existe clip); el enemigo muestra flash rojo. Daño desde dirección puede escoger hurt lateral y muerte direccional. Parry causa `aturdir()`; bloquear puede producir `block_react` y retroceso.
- 🟡 El anti-stunlock de Warrok se llama `invulnerabilidad_post_golpe`: tras un golpe real impide recibir daño/reacción durante una ventana (Warrok: 0,3 s). Es una defensa temporal para dejar responder a la IA; **no** es poise/postura, no acumula impacto y no genera una ruptura.
- ⬜ No se encontró **hitstop** (pausa de uno o varios frames al contacto), recuperación automática de tiempo ralentizado, valores de hitstun por ataque, knockback para impactos normales ni una tabla de resistencia por enemigos.
- ⬜ `PerfilAtaqueIA.hiperarmadura` y `interrumpible` existen como datos de perfil, pero no se halló un consumidor que modifique interrupciones del ataque. No considerarlos funcionales.

### 3.10 Poise/postura y guard break acumulable

- ⬜ No hay medidor de poise o postura, daño de postura, regeneración de postura, umbral de stagger, ventana de riposte, hiperarmadura funcional o ruptura escalonada de guardia.
- 🟡 `tests/ia/ia_poise.gd` comprueba la ventana anti-stunlock post-hit, no una barra de poise. El nombre del test no debe confundirse con mecánica de Sekiro/Elden Ring.
- **Decisión necesaria antes de implementar:** elegir si el stat aplica a Artzai, enemigos, ambos; si solo resiste interrupción, o acumula para postura-break; cómo se recupera; si bloqueo/parry consumen/cambian esa barra y qué feedback/HUD requiere. Mantener estas opciones abiertas hasta aprobación.

### 3.11 Magia, pociones, estados, equipo y progresión

| Sistema | Estado real |
|---|---|
| Magia de Artzai | ✅ Un `DefinicionMagia` de tipo rayo: carga, coste de maná, retardo, canalización con gasto, giro/apuntado y atracción visual/daño al objetivo. Usa `ControladorRayo`; tests `invocacion`, `rayo_carga`, `rayo_dano`, `rayo_iman`. Es una implementación específica del Artzai, no un framework de varias escuelas. |
| Efectos mágicos de datos | 🟡 `DefinicionMagia` expone tipo, coste, duración, efecto, alcance/daño e imán; `ControladorMagia` instancia un efecto genérico, pero no se verificó un conjunto de proyectil y área genéricos listos para juego. |
| Poción | ✅ Acción `pocima`, clip `item`, 2 s por defecto; al terminar cura toda la vida. El sistema no tiene cantidad/uso en inventario ni cooldown de consumible. El héroe mantiene la acción al recibir daño, por lo que curarse durante una animación larga requiere un riesgo definido en playtest. |
| Estados elementales | ⬜ No hay acumulación de veneno, fuego, sangrado, congelación, resistencia elemental o duración de estados.
| Atributos/escala | 🟡 Definición de personaje tiene stats base/crecimientos de vida, magia y stamina; no existe escalado del daño del arma por atributos en el resolver de hitbox. |
| Arma y moveset | 🟡 Brute incluye hacha en el GLB y cada personaje define ataques/combos. No hay `DefinicionArma`, ranuras, equipar/cambiar arma, peso ni moveset dinámico. |
| Armadura | ⬜ No hay inventario/equipo de armadura ni mitigación por pieza, peso de carga o estadística de poise. El bloqueo es la mitigación defensiva presente. |

### 3.12 Enemigos, IA y jefes

- ✅ Warrok cuenta con percepción por cono/rango, línea de visión, oído lógico, consciencia, memoria de última posición, sospecha/investigación, alertas, patrulla y leash.
- ✅ Navegación con `NavigationAgent2D`/capa opcional y fallback de steering; táctica de acercar, retroceder, orbitar, separación de aliados y desatasco.
- ✅ `DefinicionCombateIA` parametriza spacing, timing/cooldowns, selección de ataques, curvas/condiciones de `PerfilAtaqueIA`, guardia opt-in, esquiva reactiva y grupo. `AjustesEnemigo` expone escala/huella, distancias, cooldown y ventanas/aviso de parry con precedencia instancia > ficha > default.
- ✅ Coordinación parcial: `CoordinacionGrupoIA` reparte slots angulares, limita atacantes, reserva token durante un combo y lo libera al cerrar/interrumpir. Hay test `ia_grupo_tokens.gd`. No hay todavía `DirectorEnemigos` global, roles funcionales ni oleadas; el contexto de Warrok usa rol fijo `"atacante"`.
- 🟡 Repertorio efectivo de combate está concentrado en Warrok y un combo por personaje; no hay modelos confirmados de arquero/escudero/élite ni patrones verificados por arquetipo.
- ⬜ No hay jefe, fases por vida, arena, transición, adds, patrón fijo, barra de jefe o pruebas de boss.
- ⬜ No hay selector de dificultad. No ajustar alargar anticipación/cambiar cooldowns a escondidas ni “dificultar” leyendo directamente el botón del jugador.

### 3.13 Feedback, HUD, sonido y telegraph

- ✅ `Cuerpo3D` sincroniza golpes a animación y dibuja estelas; el remate genera onda, recortada contra mundo. `DestelloTelegrafia` sigue al atacante. El jugador tiene temblor de cámara en onda/parry.
- ✅ Hay barra del jugador (PS/magia/stamina), barra de enemigo y marcador de fijado; el HUD escucha señales/estado. Warrok expone barra al fijar o aturdir.
- 🟡 No se encontró SFX de contacto/guardia/parry como parte del contrato de ataque. `ControladorCombate.telegrafia` es un punto de conexión sin audio actual; `PerfilAtaqueIA.telegrafia_sonido` está declarado, pero no se halló reproducción.
- 🟡 No hay hitstop, número de daño, feedback específico de golpe confirmado/rechazado ni lectura HUD de estado de postura/guardia rota.
- ⬜ No hay barra de jefe, marcas de fase, barra de postura, loot/objeto rápido o HUD de equipo de combate. Consultar el roadmap HUD y sus responsables antes de proponer implementaciones de UI.

---

## 4. Pipeline de datos y animación

### Recursos que existen

| Recurso / escena | Papel | Estado |
|---|---|---|
| `scripts/definiciones/definicion_personaje.gd` | identidad/grupos, stats, movimiento/cuerpo/zona, combos, lista legada y magias | ✅ |
| `scripts/definiciones/definicion_ataque.gd` | animación, daño, coste, zona, tiempos, parry, telegraph, efecto y datos de seguimiento | ✅ |
| `scripts/definiciones/definicion_combo.gd` | ataques en orden, escala de daño, recuperación y tercera variante corta | ✅ |
| `scripts/definiciones/definicion_zona.gd` | círculo, cono, rectángulo, radio/ángulo/tamaño y desplazamiento | ✅ |
| `scripts/definiciones/definicion_movimiento.gd` | movimiento, rodada, defensa, stamina y perspectiva | ✅ |
| `scripts/definiciones/definicion_magia.gd` | costes/tipo/datos de magia y escena de efecto | ✅ |
| `scripts/ia/definiciones/ajustes_enemigo.gd` | escala/radio/distancias/cooldown y valores de parry por arquetipo | ✅ |
| `scripts/ia/definiciones/definicion_combate_ia.gd` | spacing, perfiles, selección/cooldown, stamina, guardia/esquiva y grupos | ✅ en árbol actual |
| `scripts/ia/definiciones/perfil_ataque_ia.gd` / `scripts/ia/selector_ataque.gd` | filtros/curvas/utilidad, cadenas y selección ponderada determinista | ✅ en árbol actual |
| `scripts/ia/definiciones/definicion_ia.gd` | referencia a percepción/movimiento/combate y `AjustesEnemigo` | ✅ |

### Precedencia y responsabilidad

- Artzai: `definiciones/artzai.tres` trae `DefinicionPersonaje` y subrecursos de ataques/combos; `scenes/artzai.tscn` aporta overrides de modelo/inspector; `Jugador` resuelve input.
- Warrok: `definiciones/warrok.tres` referencia `definiciones/ia/enemy/strong_slow_lv2.tres`; `scenes/warrok.tscn` es el sparring (`estatico = true`, `sparring = true`), `scenes/warrok_enemigo.tscn` la variante móvil.
- Parámetros de `AjustesEnemigo`: instancia de escena > recurso IA > defaults. Parámetros de `DefinicionAtaque` pueden ser sobreescritos en Inspector por el cuerpo/personaje para las fases de clip.
- `ControladorCombate` no lee input. `Jugador` consume el buffer; `Enemigo` decide su objetivo/ataque; la máquina de estados autoriza la transición.
- Godot 4.7 ofrece `Resource` serializable, anidable y editable; el patrón coincide con `DefinicionAtaque` y `DefinicionCombo` ya existentes. No es una razón por sí sola para añadir más niveles de recursos.

Referencias rápidas del código verificado: raíz y componentes en `scripts/personaje.gd:1-27`, orden de física `scripts/personaje.gd:542-603`, transiciones `scripts/componentes/maquina_estados.gd:22-55`, definición temporal `scripts/definiciones/definicion_ataque.gd:18-51`, arranque del ataque `scripts/componentes/controlador_combate.gd:162-232`, ventana de daño e impacto `scripts/componentes/controlador_combate.gd:267-310`, daño por zona `scripts/componentes/hitbox.gd:27-49`.

### Riesgos de datos

- Valores de ataques existentes combinan ventanas temporales estándar, alias legados y fracciones del clip; mantener los tres caminos puede provocar doble fuente de verdad. Una migración requiere tests de equivalencia.
- Recursos `.tres` compartidos pueden ser mutados por herramientas/tests en caliente; probar una copia o aislar fixture cuando se quiera ajustar perfiles.
- `AjustesEnemigo` usa ceros como “no declarado”; si una característica necesita cero válido, el sentinel ya no basta y hace falta contrato explícito.
- Varias propiedades de perfil parecen preparadas para el futuro (`hiperarmadura`, `interrumpible`, `es_agarre`); exponerlas en Inspector sin consumidor es una promesa falsa. Validar cada campo antes de autorizar nuevos arquetipos.

---

## 5. Matriz de brechas frente a referentes

| Dimensión | Mitologika actual | Brecha | Prioridad |
|---|---|---|---|
| Compromiso | Acción no-cancelable + recovery; buffer corto | Precisar excepciones y testear entrada al borde de cada estado | P0 |
| Stamina | Costes fijos y regeneración | Modelo de agotamiento/recompensa sin depender de un arma/armadura aún inexistente | P1 |
| Parry | Ventana por atacante, coste y stun | Confirmación sonora/visual consistente en gameplay y revisión de timing con jugadores | P1 |
| Dodge/i-frames | Rodada con invulnerabilidad completa | Ventana de i-frames configurable vs. toda la animación y respuesta por ataque | P1 |
| Hit feedback | Estela/onda/flash/tinte/temblor | Hitstop, sonido de contacto y reglas de reacción por peso de golpe | P1 |
| Poise/postura | Solo invulnerabilidad breve anti-stunlock de IA | Definir un modelo real o dejar explícitamente fuera del diseño | P1 |
| Telegráfica | Destello blanco/rojo y cámara lenta breve en la carga | Telegraph de áreas/ataques amplios, silueta y sonido redundante; no depender solo del color | P1 |
| Lock-on | Selección y cambio manual con marcador | Priorización espacial, mejor pérdida de lock y opción de cámara encuadrada | P2 |
| IA en grupo | Slots/tokens básicos | Director, roles, anillos y fairness a 3+ atacantes | P2 |
| Armas y builds | Un moveset por ficha/personaje | Abstracción real de arma, equipo, escalado y pruebas de balance | P2 |
| Boss | Warrok individual/sparring | Fases, arena, barra, patrón de aprendizaje y cobertura de tests | P3 |
| Accesibilidad/dificultad | Sin opciones específicas de combate | Ajustes medibles de telegraph, persistencia de lock, temblor y dificultad | P3 |

**Criterio para subir prioridad:** evidencia de playtest o fallo reproducible, no solo semejanza con el referente. Fases P2–P3 dependen de modelos y requisitos de contenido no presentes.

---

## 6. Roadmap por fases

Las fases son propuestas de trabajo. Cada ✅ describe el código existente; una fase puede tener puntos implementados y otros pendientes. Las pruebas que aparecen bajo “existentes” sí existen en el repositorio. Los nombres en “propuestas de cobertura” son ejemplos a crear, no archivos ya existentes.

### Fase 0 — Cerrar la línea base comprobable (P0)

**Objetivo:** que una futura decisión de balance parta de una compilación y reglas reproducibles. **Estado:** 🟡. Esta auditoría leyó los archivos base y ejecutó un subconjunto de pruebas, no la suite completa.

| Punto | Estado |
|---|---|
| PDF original leído completo y comparado con el estado del proyecto | ✅ |
| Separar `HEAD` del árbol de trabajo con modificaciones previas | ✅ |
| Probar selector IA, combos de Warrok y ventanas de parry en Godot 4.7.2 | ✅ |
| Afirmar que pasó la suite completa, interacción visual de 8 direcciones o profiling de combate | ⬜ No ejecutado en esta revisión |
| Actualizar los apartados resumen obsoletos de `roadmap_ia_enemiga.md` | ⬜ Fuera de este encargo; anotado como discrepancia |

**Sistemas/archivos:** `AGENTS.md`, `hoja_ruta.md`, `roadmap_ia_enemiga.md`, `scripts/`, `definiciones/`, `scenes/`, `tests/`.

**Aceptación:** proyecto carga sin error; tests relevantes de combate/defensa/IA pasan; el estado del árbol queda distinguido del estado commiteado; revisión visual de Artzai/Warrok no se reemplaza por resultado headless.

**Tests existentes recomendados:** `tests/combate/combate.gd`, `tests/combate/combos.gd`, `tests/combate/dano_combo.gd`, `tests/combate/buffer.gd`, `tests/combate/parry_ventana_tiempo.gd`, `tests/combate/parry_ventana_enemigo.gd`, `tests/ia/ia_seleccion_ataque.gd`, `tests/ia/ia_combos_enemigos.gd`, `tests/escenas/colisiones.gd`, `godot --headless --path . --quit`.

### Fase 1 — Resolver consistencia del combate de Artzai (P0)

**Objetivo:** fijar como contrato las ventanas/animación/entrada del moveset actual antes de añadir ataques.

| Punto | Estado |
|---|---|
| Attack startup/active/recovery por `DefinicionAtaque` | ✅ |
| Impacto sincronizado al clip/ventana activa, una resolución por objetivo y golpe | ✅ |
| Secuencia Artzai 1→2→3 + tercer golpe corto y umbral de mantener | ✅ |
| Buffer de una entrada, vigencia de 0,18 s, restauración si no arranca | ✅ |
| Documentar explícitamente la excepción de combo que adelanta el tercer golpe respecto a recovery | ✅ documentada en este roadmap y `hoja_ruta.md` |
| Medir con playtest la diferencia entre anticipación, frames de contacto y recovery percibida | ⬜ |
| Revisar que ajuste Inspector/ficha/clip no cause tres fuentes temporales divergentes | 🟡 |

**Sistemas/archivos candidatos:** `scripts/componentes/controlador_combate.gd`, `scripts/componentes/buffer_entrada.gd`, `scripts/cuerpo_3d.gd`, `scripts/definiciones/definicion_ataque.gd`, `scripts/definiciones/definicion_combo.gd`, `definiciones/artzai.tres`, `scenes/artzai.tscn`.

**Aceptación:** para cada golpe del combo, el test mide instante de entrada, instante de hitbox, ventana de daño, coste, recovery y transición; buffer no duplica ni ejecuta órdenes caducadas; la excepción del tercer golpe solo afecta al eslabón autorizado.

**Tests existentes:** `tests/combate/fase3_ataque.gd`, `tests/combate/combos.gd`, `tests/combate/dano_combo.gd`, `tests/combate/tercer_golpe.gd`, `tests/combate/buffer.gd`, `tests/combate/ataques_fijos.gd`, `tests/combate/ataque_tras_rodar.gd`, `tests/combate/estelas_brute.gd`.

### Fase 2 — Completar y medir el feedback de impacto (P1)

**Objetivo:** que el impacto confirmado, bloqueado, parryado, evadido y fallido se distingan en espacio/tiempo, sin trasladar lógica a VFX o HUD.

| Punto | Estado |
|---|---|
| Estelas de arma ligadas a trayectoria y ventana del clip | ✅ |
| Telegraph de ataque IA blanco/rojo y cámara lenta breve en la carga | ✅ |
| Reacción visual básica a hurt/block/parry y temblor del héroe | ✅ |
| Señal `ControladorCombate.telegrafia` disponible para audio | ✅ |
| Sonidos de contacto, guardia, parry y fallo conectados a datos de ataque | ⬜ No encontrados |
| Hitstop configurable por atacante/defensor o prueba de su necesidad | ⬜ |
| Números de daño/feedback de barra para combo o enemigos | ⬜ No están en el scope visual actual |
| Prueba de legibilidad sin color como canal único (tamaño, noche, modelos diferentes) | 🟡 |

**Sistemas/archivos candidatos:** `scripts/componentes/controlador_combate.gd`, `scripts/cuerpo_3d.gd`, `scripts/efectos/destello_telegrafia.gd`, `scripts/efectos/estela_viento.gd`, `scripts/camara.gd`, `scripts/hud/`, `tests/ia/ia_telegrafia.gd`, `tests/combate/estelas_brute.gd`.

**Aceptación:** primero definir en una revisión de diseño si hitstop y SFX son necesarios; si se aprueban, no cambian el instante real de daño, parry, hitbox ni animación lógica; pruebas separan evento de daño de su decoración visual; una captura/manual valida claridad sobre el fondo oscuro.

**Cobertura nueva sugerida:** test de un único impacto confirmado y de feedback de bloqueo/parry; nombres y alcance por acordar con responsables de `efectos`, `hud` y `heroe`.

### Fase 3 — Modelo defensivo: guardia, agotamiento y postura (P1)

**Objetivo:** decidir si Mitologika necesita guard break/poise real y modelarlo sin confundirlo con `hurt` o anti-stunlock.

| Punto | Estado |
|---|---|
| Bloqueo frontal con reducción y stamina por impacto | ✅ |
| Ruptura inmediata ante falta de stamina o golpe por detrás | ✅ básica |
| Aturdimiento después de parry | ✅ |
| Ventana temporal anti-stunlock de Warrok | ✅; no es poise |
| Medidor de stamina agotada con penalización diferenciada | ⬜ |
| Poise/postura con acumulación/umbral/regeneración | ⬜ |
| Hiperarmadura efectiva declarada por ataque | ⬜; perfil trae campo sin consumidor comprobado |
| Riposte/counterattack o ventana de castigo al romper guardia/postura | ⬜ |
| Barra/indicador de postura o guardia | ⬜ |

**Decisiones previas:** ¿habrá posture para jugador/enemigo o solo resistencia a stagger? ¿parry, bloqueo y daño pesado hacen cuánto posture? ¿la regeneración se pausa al atacar/defender? ¿qué coste de feedback consume una ruptura? No fijar valores numéricos antes de una decisión y prueba de ritmo.

**Sistemas/archivos candidatos:** `scripts/componentes/controlador_defensa.gd`, `scripts/componentes/controlador_estadisticas.gd`, `scripts/personaje.gd`, `scripts/enemigo.gd`, `scripts/ia/definiciones/definicion_combate_ia.gd`, `scripts/ia/definiciones/perfil_ataque_ia.gd`, HUD si se aprueba una barra. Coordinar `heroe`, `ia`, `hud`.

**Aceptación:** tests de daño bloqueado/frontal/trasero, stamina insuficiente, rotura, interrupción e inmunidad temporal; si se crea postura, probar acumulación, decaimiento, ruptura y castigo por separado; el test actual `ia_poise.gd` conserva su nombre solo por compatibilidad y no valida posture.

**Tests existentes:** `tests/combate/bloqueo.gd`, `tests/combate/bloqueo_direccional.gd`, `tests/combate/bloqueo_direccional_dano.gd`, `tests/combate/stamina_defensa.gd`, `tests/combate/stamina_guardia.gd`, `tests/ia/ia_poise.gd`, `tests/combate/parry.gd`, `tests/combate/parry_bloqueo.gd`, `tests/combate/interrupciones.gd`.

**Cobertura nueva propuesta (nombres por decidir):** rotura de guardia tras stamina agotada, recuperación de posture y ataque con hiperarmadura efectiva.

### Fase 4 — Política de evasión y contrajuego de ataques (P1)

**Objetivo:** decidir entre rodar, parry, bloqueo y colocación según lectura y coste.

| Punto | Estado |
|---|---|
| Rodada con dirección capturada, coste/distancia y colisiones | ✅ |
| Invulnerabilidad durante toda la acción de rodada | ✅ |
| I-frames definidos solo por la duración total del clip | 🟡 |
| Quickstep o estados de evasión distintos | ⬜ |
| Seguimiento de Warrok limitado a 60° y al primer 60% de startup | ✅ en ficha/datos actuales |
| Variación de seguimiento por clase de ataque/contra específico | 🟡 |
| Ataques de agarre, guard counters, proyectiles y ataques de área con reglas completas | ⬜ o datos sin consumidor; validar uno por uno |
| Ventanas de ataque enemigas con línea de visión, zona, stamina y condición en cada cadena | ✅ en selector/cadena actual |

**Sistemas/archivos candidatos:** `controlador_defensa.gd`, `controlador_movimiento.gd`, `controlador_combate.gd`, `scripts/ia/selector_ataque.gd`, `scripts/ia/definiciones/perfil_ataque_ia.gd`, `definiciones/warrok.tres`, `definiciones/ia/enemy/strong_slow_lv2.tres`.

**Aceptación:** cada ataque declara una respuesta practicable; variar una respuesta altera riesgo/beneficio sin que Warrok reaccione a `Input`; atacar fuera de visión/alcance/ángulo no causa daño; rodar temprano/tarde se demuestra con timing real; no activar poderes de perfil que no están implementados.

**Tests existentes:** `tests/movimiento/rodar_direccion.gd`, `tests/combate/parry_ventana_tiempo.gd`, `tests/ia/ia_compromiso_ataque.gd`, `tests/ia/ia_seleccion_ataque.gd`, `tests/ia/ia_telegrafia.gd`, `tests/ia/ia_esquiva.gd`.

### Fase 5 — IA en grupo y arquetipos reales (P2)

**Objetivo:** escalar de un Warrok a encuentros diferenciados y legibles.

| Punto | Estado |
|---|---|
| Percepción, memoria, investigación, patrulla y leash | ✅ |
| Spacing y navegación 2D con escape/desatasco | ✅ |
| Warrok de datos con combos/perfiles | ✅ en árbol actual |
| Slots y límite de atacantes, reserva/liberación para combo | ✅ base |
| Director global, roles atacante/flanqueador/apoyo/espera y anillos | ⬜/🟡; token local/slot no equivale a todos esos roles |
| Variantes de enemigo con modelos/ataques propios | ⬜ |
| Presets comprobables e Inspector con validación de referencias | ⬜ parcial; solo Warrok con `AjustesEnemigo` real |
| IA de jefe y oleadas | ⬜ |

**Sistemas/archivos candidatos:** `scripts/ia/`, `scripts/enemigo.gd`, `definiciones/ia/enemy/strong_slow_lv2.tres`, `definiciones/warrok.tres`, escenas de enemigos y pipeline de escena si se necesitan puntos de aparición. La geometría/escenas jugables generadas pertenecen a `escenas`.

**Aceptación:** con varios enemigos del mismo encuentro, los que esperan conservan movimiento/lectura; se liberan tokens tras muerte, interrupción, cambio de objetivo y fin de combo; pruebas deterministas con semilla y casos móviles/estáticos; ningún “arquero/bruto/jefe” se considera listo hasta tener modelo, clips, datos y test de integración.

**Tests existentes:** `tests/ia/ia_grupo_tokens.gd`, `tests/ia/ia_spacing.gd`, `tests/ia/ia_navegacion.gd`, `tests/ia/ia_desatasco.gd`, `tests/ia/ia_leash.gd`, `tests/ia/ia_alerta_aliados.gd`, `tests/sparring_estatico.gd`, `tests/personajes/sparring.gd`.

**Tests futuros sugeridos:** roles, oleadas, timeout/recovery de tokens y stress; nombres a decidir al definir esos contratos.

### Fase 6 — Movesets, equipo y atributos (P2, dependiente de diseño de progresión)

**Objetivo:** convertir el modelo único actual de Artzai/Warrok en una progresión de combate si el juego lo requiere.

| Punto | Estado |
|---|---|
| Animación/datos de ataque específicos por personaje | ✅ |
| Cambiar combo por ID mediante `empezar_combo`/`seleccionar_combo` | ✅ API interna |
| Equipar armas y cambiar combo/magia en juego | ⬜ |
| `DefinicionArma` / moveset, coste, peso y scaling | ⬜ |
| Armadura, peso, defensas y poise por pieza | ⬜ |
| Estado de inventario/consumibles con usos | ⬜ |
| Scaling de daño actual basado en atributos del jugador | ⬜ |

**Decisiones previas:** progresión RPG y equipo son requisitos de producto, no un hueco que deba rellenarse por analogía. Definir qué estadística crece, dónde persiste, si las armas cambian clips o solo parámetros y qué hace la armadura.

**Sistemas candidatos:** `DefinicionPersonaje`, `DefinicionAtaque`, `DefinicionCombo`, `DefinicionMovimiento`, `DefinicionMagia`, `scripts/estado.gd`, HUD/paneles, tests de combate y nuevas pruebas de guardado/datos si se aprueba persistencia.

**Aceptación:** comparar dos movesets del mismo Artzai sin duplicar la raíz de personaje; test de referencia/escala de daño por estadística, costes, equipo ausente y cambio de arma; HUD informa recursos/atajo correctamente y no toma decisiones de combate.

### Fase 7 — Jefe, dificultad, accesibilidad y cierre (P3)

**Objetivo:** empaquetar el combate como encuentros completos solo cuando los sistemas anteriores y contenido estén disponibles.

| Punto | Estado |
|---|---|
| Warrok como enemigo/sparring con muerte/revivir | ✅ |
| Jefe con barra, fases, entrada/salida de arena | ⬜ |
| Patrones por fase y transición invulnerable controlada | ⬜ |
| Selector de dificultad que ajusta reglas de forma transparente | ⬜ |
| Opciones de reducción de flashes/temblor, configuración de telegraph | ⬜ parcial: temblor/avisos existen pero no hay accesibilidad de combate completa |
| Telemetría de tasa de impacto, fallos de parry, daño por encuentro y turnos de grupo | ⬜ |
| Cierre con batería de regresión de combat loop | 🟡 existe amplia batería; no se ejecutó suite completa en esta revisión |

**Sistemas candidatos:** `scripts/ia/`, `scripts/enemigo.gd`, `scripts/hud/`, `scripts/camara.gd`, `scripts/efectos/`, `scripts/paneles/` y tests de boss/dificultad/accesibilidad todavía por crear.

**Aceptación:** cada fase de jefe se enseña, varía o recombina mecánicas aprendidas; ningún golpe unavoidable sin señal; tests sintéticos prueban estado, transición, muerte y pausa; HUD/VFX/audio respetan los responsables y la legibilidad.

---

## 7. Riesgos y deuda técnica

1. **Tiempos duplicados.** `DefinicionAtaque` permite startup/active/recovery y alias de datos anteriores; `Cuerpo3D` además mapea contacto/tramo del clip. Si se ajusta un valor sin conocer qué camino lo consume, el clip, la hitbox y el parry pueden divergir.
2. **Invulnerabilidad demasiado amplia.** Artzai es invulnerable durante todo `roll`; Warrok agrega anti-stunlock corto. Ambos son decisiones visibles de diseño; no inferir que sean los i-frames finales.
3. **“Poise” mal nombrada.** `tests/ia/ia_poise.gd` verifica anti-stunlock de Warrok. Implementar postura sin distinguir las dos cosas provocaría deuda en datos, tests, HUD y balance.
4. **Campo de datos no ejecutado.** `hiperarmadura`, `interrumpible` u otros campos preparados pueden parecer promesas de diseño. Antes de usarlos, comprobar su lectura efectiva, su precedencia y el resultado de tests.
5. **Recursos modificables compartidos.** Escenas y tests pueden cambiar en runtime recursos `.tres` cargados; evitar que un test o ajuste de depuración cambie silenciosamente las demás instancias.
6. **Daño sin capas RPG.** Daño base y bloqueo son simples; una futura capa de armas/resistencias debe mantener daño estable y evitar que el HUD, efecto o IA resuelvan daño por duplicado.
7. **Legibilidad nocturna y color.** Telegraph rojo/blanco tiene buena separación cromática, pero un jugador con daltonismo, modelos de valor visual bajo o un fondo brillante necesitan una segunda señal y contraste comprobado.
8. **Frecuencia de pruebas.** Headless prueba lógica; no garantiza que estelas, flashes, cámara, silueta, animación o telegraph se perciban bien. Para VFX y tiempos se requiere captura/playtest manual.
9. **IA con un solo caso real.** El selector y coordinación están comprobados con Warrok; usarlo como evidencia de arquetipos distintos sería extrapolación.
10. **Trabajo concurrente en el árbol.** Hay cambios no commiteados en combate/IA y un test nuevo. Antes de integrar un próximo cambio, su autor debe verificar qué pertenece a su rama y ejecutar su regresión; esta auditoría no juzga ni modifica dichos cambios.

---

## 8. Decisiones abiertas

1. ¿La postura va a ser mecánica central, resistencia a stagger simple o queda fuera?
2. ¿La rodada debe conservar i-frames durante todo el clip o exponer `roll_iframe_inicio`/`roll_iframe_fin` por acción?
3. ¿El jugador tendrá guard-break separado de `hurt`, y qué recompensa/castigo abre?
4. ¿Añadir hitstop, sonidos de impacto y sonido de aviso? ¿Qué intensidad y opción de reducción pide el estilo pixel art?
5. ¿La magia y la poción son habilidades de Artzai o se proyecta una economía de recursos/inventario general?
6. ¿Hay progresión por arma/armadura? Si sí, primero aprobar contrato de datos, ranuras, persistencia y balance.
7. ¿El target lock debe cambiar la cámara, o basta el indicador y la orientación actuales? ¿Qué sucede al salir el objetivo de pantalla?
8. ¿La IA adopta un `DirectorEnemigos` central cuando exista un encuentro real con varios enemigos, o se conserva el sistema local actual?
9. ¿Qué modelos y clips habilitan los siguientes arquetipos? `Warrok`, `Warrok2` y la ficha única actual no cubren todos.
10. ¿Dificultad debe modificar vida/daño, regeneración, timing de señales o densidad de grupo? No tocar anticipación para aumentar reto sin prueba de legibilidad.

---

## 9. Próximos pasos recomendados

1. Mantener esta versión como mapa de requisitos; no avanzar fases sin decisión del usuario.
2. Al cerrar el trabajo actual de IA, reconciliar la introducción/resumen de `roadmap_ia_enemiga.md` con sus pasos 4–5 ya presentes en código y tests.
3. Ejecutar regresión de combate/defensa/IA en un árbol de trabajo limpio y capturar Artzai contra Warrok desde 8 rumbos; revisar timing, ataque corto/largo, parry, rodada y bloqueo.
4. Decidir primero si hace falta posture real. No abrir una fase de poise por el nombre del test.
5. Priorizar feedback de impacto y solidez de tiempos antes de sistema de armas o jefe.
6. Si se aprueban hitstop/audio o rediseño de telegraph, coordinar con `heroe`, `efectos`, `ia` y `hud`; este documento no autoriza a esos agentes a cambiar sus sistemas.

---

## 10. Evidencia local y pruebas

### Fuentes locales revisadas

- `AGENTS.md` — arquitectura, responsables, ejecución de tests y estado real de la escena.
- `roadmap_combate_soulslike_isometrico.pdf` — texto extraído completo con `pdftotext -layout`.
- `hoja_ruta.md` — progreso del PDF, arquitectura de personajes, combo de Artzai y pruebas.
- `roadmap_ia_enemiga.md` — fases 8.0–8.10 y detalles de navegación, ataques, coordinación y postura pendiente.
- `roadmap_optimizacion.md` — límites de rendimiento relevantes: no cambiar tiempo de combate ni colisiones por optimización.
- `.opencode/agents/*.md` — responsabilidades de `organizator`, `heroe`, `ia`, `hud`, `efectos`, `paneles`, `escenas`, `optimizacion` y `godot-tester`.
- Código y datos: `scripts/personaje.gd`, `scripts/jugador.gd`, `scripts/enemigo.gd`, `scripts/componentes/`, `scripts/definiciones/`, `scripts/ia/`, `definiciones/artzai.tres`, `definiciones/warrok.tres`, `definiciones/ia/enemy/strong_slow_lv2.tres`, `scenes/artzai.tscn`, `scenes/warrok.tscn`, `scenes/warrok_enemigo.tscn`.
- Tests: combate, combos, daño, buffer, parry, bloqueo, stamina, evasión, target lock, IA utilidad, cadenas, telegraph, anti-stunlock y tokens.
- Historial visible: `git log -8 --oneline` terminaba en `d92cafb`; el árbol tenía cambios posteriores sin commit. Los cambios presentes no se consideran por ello aprobados o integrados.

### Tests ejecutados durante esta documentación

Se ejecutaron con Godot `4.7.2.stable.official.ed1daf0bf`:

| Test | Resultado |
|---|---|
| `tests/ia/ia_seleccion_ataque.gd` | ✅ Salida `ia_seleccion_ataque: OK` |
| `tests/ia/ia_combos_enemigos.gd` | ✅ Salida `ia_combos_enemigos: OK` |
| `tests/combate/parry_ventana_tiempo.gd` | ✅ Salida `parry_ventana_tiempo: OK` |
| `tests/combate/parry_ventana_enemigo.gd` | ✅ Salida `parry_ventana_enemigo: OK` |

Estos cuatro tests pasan también las salidas detalladas `OK:` de selector, cadenas 1→2/1→2→3, cortes y liberación de token, parry en/afuera de ventana y señal/tinte. **No se ha declarado resultado de suite completa.** Se inició una batería adicional de regresión; al cerrar esta revisión seguía en segundo plano, por lo que no se le atribuyen resultados.

---

## 11. Fuentes externas consultadas

Fuentes consultadas el **2026-12-14**. La documentación de mecánicas de juegos se trata como referencia, no como autoridad de balance para Mitologika. Se indican las fuentes secundarias cuando no son página oficial del desarrollador.

1. **Elden Ring — Combat Guide**, Bandai Namco Entertainment, 2023-07-19. Fuente oficial para queue de entrada, compromiso de animación, stamina, guardia, guard counters, parry, i-frames y poise. URL: https://www.bandainamcoent.com/news/elden-ring-introduction-part-4-combat-guide
2. **Sekiro: Shadows Die Twice — Game Mechanics**, Activision Support, 2019-03-22. Fuente oficial accesible; describe lock-on, ataques, postura, deflect, counter-slash y Deathblow. URL: https://support.activision.com/ko/sekiro/articles/sekiro-shadows-die-twice-game-mechanics
3. **Hades: The High Speed Update Patch Notes**, Supergiant Games, 2019-06-14. Fuente oficial para cambios de dash e input buffering; ejemplo de tuning iterativo, no de compromisos soulslike. URL: https://www.supergiantgames.com/blog/hades-the-high-speed-update-patch-notes/
4. **No Rest for the Wicked**, página oficial del juego en Steam, consultada 2026-12-14. Moon Studios la describe como combate Soulslike de precisión/peso, movimientos particulares por armas y dificultad ajustable; la página indica Early Access activo, por lo que su diseño y disponibilidad pueden cambiar. URL: https://store.steampowered.com/app/1371980/No_Rest_for_the_Wicked/
5. **TUNIC**, página oficial del juego en Steam, consultada 2026-12-14. Descripción del desarrollador: combate isométrico técnico que incluye dodge, block, parry y ataque. URL: https://store.steampowered.com/app/553420/TUNIC/
6. **Tunic’s devs reveal the secrets of the cutesy but mysterious Zelda-like**, Red Bull, entrevista a Andrew Shouldice, publicada 2019-05-10. El diseñador explica el lock-on como técnica importante enseñada por el manual dentro del juego. URL: https://www.redbull.com/us-en/tunic-video-game-developer-interview
7. **Death’s Door**, descripción oficial de Steam, consultada 2026-12-14; y **Review: Death’s Door Features Fast, Fun Combat and Great Design**, Third Coast Review, 2021-07-20. La segunda es crítica secundaria y sugiere leer Death’s Door como combate compacto de melee/rango y dodge, no como patrón universal de i-frames. URLs: https://store.steampowered.com/app/894020/Deaths_Door/ y https://thirdcoastreview.com/games-tech/review-games-tech/2021/07/20/review-deaths-door
8. **UNSIGHTED**, descripción oficial de Steam, consultada 2026-12-14; y **Unsighted Review**, RPG Site, 2021-10-03. La crítica secundaria describe la señal roja previa y el parry que deja al enemigo aturdido; usar solo como ejemplo comparativo, no como especificación normativa. URLs: https://store.steampowered.com/app/1062110/UNSIGHTED/ y https://www.rpgsite.net/review/11806-unsighted-review
9. **Combat Mechanics — Curse of the Dead Gods**, wiki comunitaria alojada en Fandom, consultada 2026-12-14. Detalla stamina para ataque/dodge y recompensas de perfect dodge/parry. No es documentación oficial del estudio; contrastar contra juego antes de tomar cifras o reglas exactas. URL: https://curseofthedeadgods.fandom.com/wiki/Combat_Mechanics
10. **Rally — Bloodborne Wiki**, wiki de terceros Fextralife, consultada 2026-12-14. Describe la recuperación temporal de vida al atacar después de recibir daño. Se cita solo para el principio de diseño de riesgo/recompensa agresiva. URL: https://bloodborne.wiki.fextralife.com/Rally
11. **Godot Engine 4.7 — `CharacterBody2D`**, documentación oficial. Confirma su uso para cuerpos controlados por script y `move_and_slide()`; la elección concreta del proyecto se verifica además en `scripts/personaje.gd`. URL: https://docs.godotengine.org/en/4.7/classes/class_characterbody2d.html
12. **Godot Engine 4.7 — `AnimationTree`**, documentación oficial. Define el nodo como sistema de transición avanzado sobre `AnimationPlayer`; el proyecto construye su árbol dinámicamente en `scripts/arbol_animacion.gd`/`scripts/cuerpo_3d.gd`. URL: https://docs.godotengine.org/en/4.7/classes/class_animationtree.html
13. **Godot Engine 4.7 — `Resource`**, documentación oficial. Confirma que `Resource` es serializable, anidable y almacenable como `.tres`; no prescribe la arquitectura de datos del juego. URL: https://docs.godotengine.org/en/4.7/classes/class_resource.html
