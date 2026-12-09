class_name Hurtbox
extends Node2D
## Hurtbox del roadmap: zona del cuerpo que recibe daño.
##
## En lugar de un Area con CollisionShape, la forma es un DefinicionZona (datos)
## y la Hitbox del atacante comprueba la intersección (Hitbox.alcanza). La zona
## sale de la DefinicionPersonaje (`zona_cuerpo`); si no hay, un círculo por
## defecto. La raíz la expone como `zona_cuerpo` para quien golpea.

## Forma del cuerpo, relativa a los pies.
var zona: DefinicionZona


func configurar(_p) -> void:
	pass


## Garantiza una zona por defecto si la definición no trae ninguna.
func asegurar_zona() -> void:
	if zona == null:
		zona = DefinicionZona.new()
