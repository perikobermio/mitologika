class_name DatosAtaque
extends Resource
## Datos de un ataque del sistema Soulslike. Todo se ajusta desde el inspector:
## ventanas temporales, daño, stamina, alcance, combo siguiente y reacción.

@export_group("Identidad")
@export var nombre := "Ataque"
@export var animacion := "attack1"

@export_group("Tiempos")
## Preparación: desde que empieza la animación hasta que la hitbox se activa.
@export var inicio := 0.45
## Ventana activa: la hitbox hace daño durante este tiempo.
@export var activo := 0.25
## Recuperación obligatoria: no se puede iniciar otra acción.
@export var recuperacion := 0.55
## Ventana en la que se puede bufferizar el siguiente golpe del combo.
@export var combo_inicio := 0.35
@export var combo_fin := 0.70

@export_group("Combate")
@export var dano := 20.0
@export var coste_stamina := 15.0
@export var siguiente: DatosAtaque
## Alcance hacia delante y radio de la esfera de golpe.
@export var alcance := 1.10
@export var radio_golpe := 0.80
## Fuerza del retroceso y tiempo de aturdimiento del objetivo.
@export var retroceso := 2.0
@export var aturdimiento := 0.35


func duracion_total() -> float:
	return inicio + activo + recuperacion
