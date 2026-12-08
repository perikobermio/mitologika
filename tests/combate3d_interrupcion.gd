extends SceneTree

func _initialize() -> void:
	var escena: Node = load("res://escenas/combate/arena_plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 8:
		await process_frame
	var jugador: Node = get_first_node_in_group("jugador")
	var enemigo: Node = get_first_node_in_group("enemigo")
	var stats_j: Estadisticas3D = jugador.get("stats")
	var stats_e: Estadisticas3D = enemigo.get("stats")
	jugador.global_position = Vector3(-4.0, 0.0, 3.5)
	jugador.rotation.y = PI * 0.5
	enemigo.global_position = Vector3(-2.25, 0.0, 3.5)
	enemigo.rotation.y = -PI * 0.5
	await process_frame

	jugador.get("combate").intentar_ataque()
	jugador.recibir_golpe(10.0, enemigo)
	print("interrumpido: accion=", jugador.get("maquina").nombre_accion(),
		" vida=", stats_j.vida,
		" stamina=", stats_j.stamina,
		" ataque_activo=", jugador.get("combate").en_ataque())
	await create_timer(0.90).timeout
	print("tras el golpe: vida_enemigo=", stats_e.vida, " (esperado 160)",
		" accion_jugador=", jugador.get("maquina").nombre_accion())
	quit()
