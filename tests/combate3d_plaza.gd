extends SceneTree

func _initialize() -> void:
	var escena: Node = load("res://escenas/combate/arena_plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 10:
		await process_frame
	var jugador: Node = get_first_node_in_group("jugador")
	var enemigo: Node = get_first_node_in_group("enemigo")
	var camara: Camera3D = jugador.get_viewport().get_camera_3d()
	var vp: SubViewport = jugador.get_viewport()
	print("jugador=", jugador.global_position, " enemigo=", enemigo.global_position)
	print("camara=", camara.global_position, " sigue=", camara.get("seguir"),
		" tamano=", camara.size)
	print("subviewport=", vp.size, " transparente=", vp.transparent_bg)
	print("plaza hijos=", escena.get_node("PlazaVisual").get_child_count())
	print("anim=", jugador.get("animador").get("parameters/playback").get_current_node())
	print("modelo=", jugador.get("_modelo").name)
	print("estados_anim=", jugador.get("animador").get("_mapa").keys())
	print("estela configurada=", jugador.get("estela").get("_mat") != null)
	quit()
