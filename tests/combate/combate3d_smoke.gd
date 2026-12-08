extends SceneTree

func _initialize() -> void:
	var escena: Node = load("res://escenas/combate/arena_plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 10:
		await process_frame
	var jugador: Node = get_first_node_in_group("jugador")
	var enemigo: Node = get_first_node_in_group("enemigo")
	var camara: Camera3D = jugador.get_viewport().get_camera_3d()
	print("jugador pos=", jugador.global_position, " grupo=", jugador.is_in_group("jugador"))
	print("enemigo pos=", enemigo.global_position, " grupo=", enemigo.is_in_group("enemigo"))
	print("camara=", camara.global_position, " ortogonal=", camara.projection == Camera3D.PROJECTION_ORTHOGONAL)
	print("vida jugador=", jugador.get("stats").vida, "/", jugador.get("stats").vida_max)
	print("stamina jugador=", jugador.get("stats").stamina, "/", jugador.get("stats").stamina_max)
	print("anim actual=", jugador.get("animador").get("parameters/playback").get_current_node())
	print("ataques jugador=", jugador.get("ataque_1"), " ", jugador.get("ataque_2"), " ", jugador.get("ataque_3"))
	print("accion=", jugador.get("maquina").nombre_accion(),
		" locomocion=", jugador.get("maquina").nombre_locomocion())
	quit()
