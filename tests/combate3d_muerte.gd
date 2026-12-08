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

	# Stamina insuficiente: no se inicia el ataque.
	stats_j.stamina = 5.0
	jugador.get("combate").intentar_ataque()
	print("stamina insuficiente: ataque_activo=", jugador.get("combate").en_ataque(),
		" accion=", jugador.get("maquina").nombre_accion())

	# Muerte y reaparición del enemigo.
	stats_j.revivir()
	stats_e.vida = 10.0
	jugador.get("combate").intentar_ataque()
	await create_timer(0.85).timeout
	print("enemigo muerto: vida=", stats_e.vida,
		" accion=", enemigo.get("maquina").nombre_accion(),
		" monitorable=", enemigo.get("hurtbox").monitorable,
		" existe=", is_instance_valid(enemigo))
	await create_timer(2.10).timeout
	print("enemigo revivido: vida=", stats_e.vida,
		" accion=", enemigo.get("maquina").nombre_accion(),
		" monitorable=", enemigo.get("hurtbox").monitorable)

	# Muerte y reaparición del jugador.
	stats_j.vida = 5.0
	jugador.recibir_golpe(10.0, enemigo)
	print("jugador muerto: vida=", stats_j.vida,
		" accion=", jugador.get("maquina").nombre_accion())
	await create_timer(2.10).timeout
	print("jugador revivido: vida=", stats_j.vida,
		" accion=", jugador.get("maquina").nombre_accion())
	quit()
