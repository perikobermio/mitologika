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

## Instancia la arena con Warrok visible/activo (aunque la escena lo traiga
## oculto) y oculta a los lobos para que no interfieran en pruebas centradas en
## Warrok. Los nodos ocultos quedan inertes como en el juego real.
static func arena_con_warrok() -> Node2D:
	var escena: Node2D = load("res://scenes/arena.tscn").instantiate()
	var mundo := escena.get_node_or_null("Mundo")
	if mundo != null:
		for hijo in mundo.get_children():
			if hijo is Node2D and String(hijo.name).begins_with("Lobo"):
				(hijo as Node2D).visible = false
		var w := mundo.get_node_or_null("Warrok") as Node2D
		if w != null:
			w.visible = true
	return escena

