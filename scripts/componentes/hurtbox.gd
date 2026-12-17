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
## Personaje dueño de la hurtbox (lo usa la marca debug para su perspectiva).
var personaje
## Marca roja de la zona en el modo debug (F2); null si el autoload no existe.
var _marca_debug: MarcaHurtbox


func configurar(p) -> void:
	personaje = p
	_crear_marca_debug()


## Crea la ayuda visual si está disponible el autoload del modo debug. La marca
## se muestra u oculta sola con F2 y sigue la zona viva de esta hurtbox.
func _crear_marca_debug() -> void:
	if _marca_debug != null or not is_inside_tree():
		return
	var modo := get_node_or_null("/root/ModoDebug")
	if modo == null:
		return
	_marca_debug = MarcaHurtbox.new()
	add_child(_marca_debug)
	_marca_debug.configurar(self, modo)


## Garantiza una zona por defecto si la definición no trae ninguna.
func asegurar_zona() -> void:
	if zona == null:
		zona = DefinicionZona.new()
