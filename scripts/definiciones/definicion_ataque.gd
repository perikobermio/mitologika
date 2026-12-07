class_name DefinicionAtaque
extends Resource
## Ataque de un personaje. Cada entrada del combo declara su animación, daño,
## hitbox, tiempos y efectos. El sistema común de Personaje lo ejecuta sin
## saber de qué personaje se trata.

## Identificador interno (para depuración y efectos).
@export var id := "ataque"
## Nombre lógico de la animación ("attack", "attack2", "attack3"...).
@export var animacion := "attack"
## Daño que reparte a cada objetivo alcanzado.
@export var dano := 25.0
## Forma de la hitbox del ataque, relativa a los pies del atacante.
@export var zona: DefinicionZona
## Momento del impacto, en segundos desde que empieza el ataque.
@export var retardo := 0.16
## Duración total de la fase de ataque (la que usa cuerpo_3d).
@export var duracion := 1.0
## Tiempo extra que el personaje queda expuesto al acabar este ataque. Si es 0,
## puede encadenar el siguiente golpe o recuperar el control.
@export var recuperacion := 0.0
## Multiplicador de velocidad de la animación del modelo.
@export var velocidad_animacion := 1.0
## Efecto visual opcional que se instancia en el impacto.
@export var efecto: PackedScene
## Onda expansiva al impactar (para remates).
@export var onda := false
@export var onda_dano := 20.0
## Radio de la onda como múltiplo del alcance de la hitbox.
@export var onda_radio_mult := 2.0
@export var onda_duracion := 0.9
