extends SceneTree
## Arena de práctica (escena inicial del juego): comprueba que es un recinto
## cerrado con 4 columnas, Artzai y Warrok móvil (sparring: revive) separados y
## despejados, que la cámara calcula sus límites desde el Fondo liso de
## 1344x756 y que esta Warrok es una instancia limpia de `warrok.tscn`: hereda
## solo de su definición (reacciones, hiperarmadura en la patada y refuerzos; sin poise ni huida) y la instancia
## únicamente escribe posición y `sparring`.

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
	var artzai: Node2D = escena.get_node_or_null("Mundo/Artzai")
	var warrok: Node2D = escena.get_node_or_null("Mundo/Warrok")
	var muros: StaticBody2D = escena.get_node_or_null("Muros")
	var fondo: Sprite2D = escena.get_node_or_null("Fondo")
	_comprobar("Mundo con Y-sort", mundo != null and mundo.y_sort_enabled)
	_comprobar("Artzai presente en Mundo", artzai != null)
	_comprobar("Warrok presente en Mundo", warrok != null)
	_comprobar("Muros en Capas.MUNDO", muros != null and muros.collision_layer == Capas.MUNDO)
	_comprobar("Fondo isométrico de 1344x756",
		fondo != null and fondo.texture != null
		and fondo.texture.get_size() == Vector2(1344, 756) and not fondo.centered)
	if artzai == null or warrok == null or muros == null or mundo == null:
		quit(1)
		return

	# Orientación inicial antes de que la IA mueva a Warrok.
	var mov = warrok.get("movimiento")
	var dir_inicial: int = mov.dir if mov != null else -1
	# Rama new_combat: la arena tiene un Warrok de sparring normal que se
	# desplaza (estatico = false por defecto) y conserva su IA.
	_comprobar("Warrok es el sparring móvil con IA",
		warrok.get("sparring") == true and not warrok.get("estatico")
		and warrok.get("atacar") == true
		and warrok.cerebro != null and not warrok.cerebro.usando_legado())
	_comprobar("es la escena inicial del juego",
		ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/arena.tscn")
	_comprobar_ficha_8_4(warrok)
	var hacia_artzai := ControladorMovimiento.dir_de(
		ControladorMovimiento.pantalla_a_suelo(artzai.global_position - warrok.global_position))
	_comprobar("Warrok mira al Artzai al arrancar", dir_inicial == hacia_artzai,
		"dir=%d (esperado %d)" % [dir_inicial, hacia_artzai])
	# Congelar el movimiento para medir las posiciones de partida tal cual.
	artzai.set_physics_process(false)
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

	var dist := artzai.global_position.distance_to(warrok.global_position)
	_comprobar("separados a distancia de combate", dist >= 200.0,
		"distancia=%.1f" % dist)
	_comprobar("pies de Artzai y Warrok despejados de muros y columnas",
		_pies_libres(artzai) and _pies_libres(warrok))

	var cam := Camara.de(escena)
	_comprobar("Camara activa con límites de 1344x756",
		cam != null and cam.limites == Rect2(0, 0, 1344, 756),
		"limites=%s" % (cam.limites if cam != null else Rect2()))

	escena.queue_free()
	await process_frame
	print("arena: fallos=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _comprobar_ficha_8_4(warrok: Node2D) -> void:
	var def: DefinicionPersonaje = warrok.get("definicion")
	_comprobar("Warrok no hereda de la escena del héroe",
		warrok.scene_file_path == "res://scenes/warrok.tscn"
		and not _hereda_de(warrok.scene_file_path, "artzai"))
	var mov_def: DefinicionMovimiento = def.movimiento if def != null else null
	_comprobar("walk_speed y velocidad de animación salen de la definición",
		mov_def != null
		and is_equal_approx(warrok.walk_speed, mov_def.walk_speed)
		and is_equal_approx(warrok.velocidad_anim_caminar, mov_def.velocidad_anim_caminar))
	_comprobar("Warrok usa su definición",
		def != null and def.resource_path == "res://definiciones/warrok.tres")
	_comprobar("ficha de IA warrok", warrok.cerebro.definicion.id == "enemy/strong_slow_lv2")
	var c: DefinicionCombateIA = warrok.cerebro.def_combate
	_comprobar("sin poise", is_zero_approx(c.poise))
	_comprobar("reacciones al daño activas",
		c.reaccion_contraatacar > 0.0 and c.reaccion_bloquear > 0.0
		and c.esquivar_tras_golpe > 0.0)
	_comprobar("nunca retrocede al recibir daño", is_zero_approx(c.reaccion_retroceder))
	var suma := c.esquivar_tras_golpe + c.reaccion_contraatacar \
		+ c.reaccion_bloquear + c.reaccion_retroceder
	_comprobar("las reacciones suman como mucho 1", suma <= 1.0, "suma=%.2f" % suma)
	_comprobar("ni huye ni se cura", is_zero_approx(c.huir_salud) and c.curar_usos == 0)
	_comprobar("pide refuerzos", c.pedir_refuerzos)
	var patada: DefinicionAtaque = warrok.combate.ataque_por_indice(3)
	_comprobar("la patada tiene hiperarmadura", patada != null and patada.hiperarmadura)
	# Valores de personaje: salen de la definición, no de la escena base.
	var m := def.movimiento
	_comprobar("walk_speed de la definición", is_equal_approx(warrok.walk_speed, m.walk_speed),
		"%.0f" % warrok.walk_speed)
	_comprobar("multiplicador_correr de la definición",
		is_equal_approx(warrok.multiplicador_correr, m.multiplicador_correr))
	_comprobar("vida de la definición", is_equal_approx(warrok.vida_max, def.vida_base))
	_comprobar("escala de la ficha de IA",
		is_equal_approx(warrok.escala_heroe, def.ia.ajustes.escala))
	_comprobar("la instancia solo sobrescribe posición y sparring",
		warrok.sobrescrito_en_escena(&"sparring")
		and not warrok.sobrescrito_en_escena(&"walk_speed")
		and not warrok.sobrescrito_en_escena(&"ps_max"))


func _hereda_de(ruta: String, nombre: String) -> bool:
	var estado := (load(ruta) as PackedScene).get_state()
	var base := estado.get_node_instance(0)
	return base != null and nombre in base.resource_path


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
