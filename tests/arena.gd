extends SceneTree
## Arena de práctica: comprueba que la escena generada es un recinto cerrado
## con 4 columnas, Abade y Warrok móvil en extremos opuestos despejados, y que
## la cámara calcula sus límites desde el Fondo liso de 1344x756.

var _fallos := 0


func _comprobar(nombre: String, ok: bool, detalle := "") -> void:
	var linea := ("OK: " if ok else "FALLO: ") + nombre
	if detalle != "":
		linea += " -> " + detalle
	print(linea)
	if not ok:
		_fallos += 1


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/arena.tscn")
	_comprobar("scenes/arena.tscn carga", packed != null)
	if packed == null:
		quit(1)
		return
	var escena: Node2D = packed.instantiate()
	root.add_child(escena)
	# Listas ya en el árbol pero antes del primer tick de física: así se mide
	# la orientación inicial que deja puesta arena.gd._ready().
	await escena.ready
	var mundo: Node2D = escena.get_node_or_null("Mundo")
	var abade: Node2D = escena.get_node_or_null("Mundo/Abade")
	var warrok: Node2D = escena.get_node_or_null("Mundo/Warrok")
	var muros: StaticBody2D = escena.get_node_or_null("Muros")
	var fondo: Sprite2D = escena.get_node_or_null("Fondo")
	_comprobar("Mundo con Y-sort", mundo != null and mundo.y_sort_enabled)
	_comprobar("Abade presente en Mundo", abade != null)
	_comprobar("Warrok presente en Mundo", warrok != null)
	_comprobar("Muros en Capas.MUNDO", muros != null and muros.collision_layer == Capas.MUNDO)
	_comprobar("Fondo isométrico de 1344x756",
		fondo != null and fondo.texture != null
		and fondo.texture.get_size() == Vector2(1344, 756) and not fondo.centered)
	if abade == null or warrok == null or muros == null or mundo == null:
		quit(1)
		return

	# Orientación inicial antes de que la IA mueva a Warrok.
	var mov = warrok.get("movimiento")
	var dir_inicial: int = mov.dir if mov != null else -1
	_comprobar("Warrok es el enemigo móvil con IA",
		warrok.get("estatico") == false and warrok.get("atacar") == true
		and warrok.get("sparring") == false)
	_comprobar("Warrok mira al Abade al arrancar", dir_inicial == 6,
		"dir=%d (esperado 6, oeste)" % dir_inicial)
	# Congelar el movimiento para medir las posiciones de partida tal cual.
	abade.set_physics_process(false)
	warrok.set_physics_process(false)

	var columnas: Array[Node2D] = []
	for hijo in mundo.get_children():
		if hijo is Node2D and hijo.name.begins_with("Columna"):
			columnas.append(hijo)
	_comprobar("exactamente 4 columnas", columnas.size() == 4,
		"encontradas=%d" % columnas.size())
	for col in columnas:
		var sprite := col.get_node_or_null("Sprite") as Sprite2D
		_comprobar("columna %s visible y en ocluye" % col.name,
			sprite != null and sprite.texture != null
			and col.is_in_group("ocluye"))

	var formas: Array[CollisionShape2D] = []
	for hijo in muros.get_children():
		if hijo is CollisionShape2D:
			formas.append(hijo)
	_comprobar("8 formas de colisión (4 muros + 4 columnas)",
		formas.size() == 8, "encontradas=%d" % formas.size())
	var con_shape := 0
	for col in columnas:
		for forma in formas:
			if forma.global_position.distance_to(col.global_position) < 0.5:
				con_shape += 1
				break
	_comprobar("cada columna tiene colisión sólida",
		con_shape == columnas.size(), "con colisión=%d" % con_shape)

	await physics_frame
	await physics_frame
	await process_frame

	var dist := abade.global_position.distance_to(warrok.global_position)
	_comprobar("extremos opuestos con distancia de combate", dist >= 600.0,
		"distancia=%.1f" % dist)
	_comprobar("pies de Abade y Warrok despejados de muros y columnas",
		_pies_libres(abade) and _pies_libres(warrok))

	var cam := Camara.de(escena)
	_comprobar("Camara activa con límites de 1344x756",
		cam != null and cam.limites == Rect2(0, 0, 1344, 756),
		"limites=%s" % (cam.limites if cam != null else Rect2()))

	escena.queue_free()
	await process_frame
	print("arena: fallos=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _pies_libres(nodo: Node2D) -> bool:
	var pies := nodo.get_node_or_null("Pies") as CollisionShape2D
	if pies == null or pies.shape == null:
		return false
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = pies.shape
	consulta.transform = pies.global_transform
	consulta.collision_mask = Capas.MUNDO
	consulta.exclude = [nodo.get_rid()]
	consulta.collide_with_areas = false
	consulta.collide_with_bodies = true
	return nodo.get_world_2d().direct_space_state.intersect_shape(consulta, 8).is_empty()
