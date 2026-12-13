class_name AjustesEnemigo
extends Resource
## Ajustes comunes a todos los enemigos. Es el bloque de balance que cualquier
## arquetipo comparte, sin duplicar código ni campos del nodo `Enemigo`.
##
## **Precedencia** (de mayor a menor):
## 1. El valor de la instancia de escena, si se ha cambiado respecto de su
##    default. Así dos instancias del mismo enemigo pueden afinarse por
##    separado en el Inspector.
## 2. El valor de este recurso, en la ficha de IA (`DefinicionIA.ajustes`).
## 3. El default de `Personaje`/`Enemigo`.
##
## Los campos numéricos usan **0 como "no declarado"**: una ficha solo escribe
## lo que cambia del arquetipo, y los valores no usados no pisan nada. Así dar
## un valor nuevo por defecto a `Enemigo` no obliga a tocar cada `.tres`.

@export_group("Aspecto")
## Escala visual del arquetipo (1 = tamaño base). 0 = no sobrescribe: manda la
## instancia o la ficha de personaje (`DefinicionMovimiento.escala_heroe`).
@export_range(0.0, 10.0, 0.05) var escala := 0.0
## Radio de la huella de los pies (px, antes de la escala). 0 = no sobrescribe.
@export var radio_pies := 0.0

@export_group("Combate")
## Distancia (px de pantalla) a la que empieza a atacar. 0 = no sobrescribe.
@export var distancia_ataque := 0.0
## Distancia (px de pantalla) a la que empieza a perseguir en el cerebro legado.
## 0 = no sobrescribe.
@export var distancia_persecucion := 0.0
## Segundos entre ataques. 0 = no sobrescribe.
@export var cooldown_ataque := 0.0

@export_group("Parry")
## Ventana de parry por defecto de los golpes del arquetipo, en segundos desde
## el inicio del ataque. Solo se usa cuando el `DefinicionAtaque` no declara la
## suya (`parry_inicio`, `parry_duracion` o `ventana_parry`). 0 = no declara.
@export var parry_inicio := 0.0
@export var parry_duracion := 0.0
## Veto del arquetipo: con `false`, ningún golpe de este enemigo se puede parar
## aunque su ataque diga `parryable = true`. `true` deja mandar a cada ataque.
@export var parryable := true
## Señal visual de la ventana de parry: con `true` (y la instancia también en
## `true`) el cuerpo del atacante se tiñe de azul mientras está dentro de su
## ventana. Con `false` no hay señal para este arquetipo. Precedencia: manda la
## conjunción instancia × ficha, así que basta con que cualquiera de las dos
## esté apagada para suprimirla.
@export var senal_parry := true
