class_name EscenaPrueba
## Apoyo de tests: lo que un test necesita lo crea él, no lo busca en una
## escena que puede cambiar. Así, si alguien quita o renombra un nodo de la
## plaza o de la arena, los tests no se quedan colgados buscándolo.

const NOMBRE_WARROK := "WarrokPrueba"


## Warrok móvil (no sparring) para el test, dentro de `Mundo` (o de la raíz si
## la escena no tiene `Mundo`). Si ya se creó en esta escena, devuelve el mismo.
static func warrok_movil(escena: Node, pos := Vector2(900, 500)) -> Node2D:
	var mundo := escena.get_node_or_null("Mundo")
	if mundo == null:
		mundo = escena
	var existente := mundo.get_node_or_null(NOMBRE_WARROK) as Node2D
	if existente != null:
		return existente
	var w: Node2D = load("res://scenes/warrok.tscn").instantiate()
	w.name = NOMBRE_WARROK
	w.set("sparring", false)
	w.global_position = pos
	mundo.add_child(w)
	return w
