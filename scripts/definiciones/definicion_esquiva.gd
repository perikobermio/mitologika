class_name DefinicionEsquiva
extends Resource
## Una esquiva por datos (punto 4 de «combate souls.pdf»). Hoy, el paso rápido
## del héroe: con un enemigo fijado, un toque corto del stick (o de los
## cursores) lanza un dash corto en esa dirección sin dejar de mirar al rival.
## No usa animación propia: el cuerpo sigue con su clip de marcha y deja
## imágenes fantasma (`scripts/efectos/imagen_fantasma.gd`).
##
## Para añadir otra esquiva: crear su .tres en `definiciones/esquivas/<personaje>/`
## y meterla en `DefinicionPersonaje.esquivas`.

@export_group("Identidad")
@export var id := "paso_rapido"
@export var nombre := ""

@export_group("Activación (toque)")
## Magnitud del stick por debajo de la cual se considera en reposo.
@export_range(0.0, 0.9, 0.01) var zona_reposo := 0.25
## Magnitud mínima que debe alcanzar el toque para contar.
@export_range(0.1, 1.0, 0.01) var umbral_toque := 0.7
## Segundos máximos entre salir del reposo y volver a él para ser un toque.
@export_range(0.03, 0.6, 0.01) var ventana_toque := 0.15
## Solo con un enemigo fijado.
@export var solo_fijado := true

@export_group("Movimiento")
## Distancia (px sobre el suelo) del dash, escalada por la profundidad.
@export_range(0.0, 400.0, 1.0) var distancia := 70.0
## Segundos que dura el desplazamiento.
@export_range(0.03, 1.0, 0.01) var duracion := 0.18
## Perfil del dash: 1 = velocidad constante; >1 = arranca rápido y frena.
@export_range(1.0, 4.0, 0.1) var curva := 2.0

@export_group("Compromiso")
## Segundos quieto tras el dash, sin poder atacar ni volver a esquivar.
@export_range(0.0, 1.0, 0.01) var recuperacion := 0.10

@export_group("Invulnerabilidad")
## Ventana de i-frames en segundos desde el inicio de la esquiva.
@export_range(0.0, 1.0, 0.01) var invulnerable_inicio := 0.03
@export_range(0.0, 1.0, 0.01) var invulnerable_fin := 0.15

@export_group("Ataque tras esquiva")
## Segundos, desde que acaba el dash, en los que atacar lanza la variante
## `tras_esquiva` de la entrada (`Jugador.ENTRADAS_ATAQUE`). Una pulsación
## durante el dash se guarda y sale al acabarlo.
@export_range(0.0, 1.0, 0.01) var ventana_ataque := 0.25
## El ataque tras esquiva corta la recuperación de la esquiva.
@export var ataque_cancela_recuperacion := true

@export_group("Coste")
@export var coste_stamina := 15.0

@export_group("Efecto")
## Imágenes fantasma durante el dash.
@export var fantasmas := true
## Segundos entre una imagen y la siguiente.
@export_range(0.01, 0.2, 0.005) var fantasma_intervalo := 0.03
## Segundos que tarda cada imagen en desvanecerse.
@export_range(0.05, 1.0, 0.01) var fantasma_vida := 0.2
## Opacidad inicial de cada imagen.
@export_range(0.0, 1.0, 0.01) var fantasma_opacidad := 0.5
@export var fantasma_color := Color(0.65, 0.8, 1.0)
@export_group("")


## Duración total de la esquiva (dash + recuperación).
func duracion_total() -> float:
	return duracion + recuperacion


## ¿Es invulnerable en el segundo `t` de la esquiva?
func invulnerable_en(t: float) -> bool:
	return t >= invulnerable_inicio and t <= invulnerable_fin


## Fracción del recorrido hecha al llegar a la fracción de tiempo `r` (0..1).
func recorrido(r: float) -> float:
	r = clampf(r, 0.0, 1.0)
	return 1.0 - pow(1.0 - r, maxf(curva, 1.0))


func nombre_visible() -> String:
	return nombre if nombre != "" else id
