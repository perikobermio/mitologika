class_name Enemigo3D
extends Combatiente3D
## Enemigo de pruebas de las fases 1-4: se mantiene quieto, mira al jugador y
## recibe golpes con reacción. La IA de combate llegará en la fase 8.

func _ready() -> void:
	es_jugador = false
	super._ready()


func _control(delta: float) -> void:
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	if jugador != null:
		movimiento.orientar_hacia(jugador.global_position, delta)
	movimiento.detener(delta)
