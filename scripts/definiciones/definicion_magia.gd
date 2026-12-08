class_name DefinicionMagia
extends Resource
## Magia de un personaje. El controlador decide cómo se ejecuta (rayo,
## proyectil, área...) pero los costes, daño y alcance viven aquí, para que
## cada personaje tenga las suyas sin tocar el código común.

enum Tipo { RAYO, PROYECTIL, AREA }

@export var id := "magia"
@export var tipo: Tipo = Tipo.RAYO
## Nombre lógico de la animación de lanzamiento.
@export var animacion := "cast"
## Coste inicial y coste por segundo (si se mantiene).
@export var coste := 10.0
@export var coste_por_segundo := 25.0
## Duración mínima de un toque y tiempo ya incluido en el coste inicial.
@export var duracion_min := 0.45
@export var tiempo_incluido := 0.45
## Tiempo hasta que sale el efecto y pose congelada del modelo.
@export var retardo := 0.32
@export var pose := 0.55
## Alcance, daño y ritmo de daño.
@export var alcance := 7.392
@export var dano := 18.0
@export var intervalo := 0.30
## Imán del rayo hacia enemigos cercanos.
@export var radio_iman := 0.30
@export var margen_radio_enemigo := 0.50
@export var fraccion_curva := 0.42
@export var angulo := 0.55
## Efectos secundarios del rayo.
@export var chispas_por_segundo := 28.0
@export var rayos_suelo := 2
## Efecto opcional para magias genéricas. Si existe, se instancia y se le
## llama ejecutar(personaje, definicion) si tiene ese método.
@export var efecto: PackedScene
