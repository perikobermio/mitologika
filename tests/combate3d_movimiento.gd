extends SceneTree

func _initialize() -> void:
	var escena: Node = load("res://escenas/combate/arena_plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 8:
		await process_frame
	var jugador: Node = get_first_node_in_group("jugador")
	var camara: Camera3D = jugador.get_viewport().get_camera_3d()
	var inicio: Vector3 = jugador.global_position
	Input.action_press("ui_up")
	await create_timer(0.50).timeout
	Input.action_release("ui_up")
	var avance: Vector3 = jugador.global_position - inicio
	var delante := -camara.global_transform.basis.z
	delante.y = 0.0
	delante = delante.normalized()
	print("mover arriba: delta=", avance, " y=", snappedf(jugador.global_position.y, 0.01),
		" dot_camara=", snappedf(avance.normalized().dot(delante), 0.01))
	print("rotacion=", snappedf(jugador.rotation.y, 0.01), " vel=", snappedf(jugador.get("movimiento").velocidad_actual(), 0.1))

	# Durante el ataque el personaje deja de avanzar.
	Input.action_press("ui_right")
	await create_timer(0.15).timeout
	var antes: Vector3 = jugador.global_position
	jugador.get("combate").intentar_ataque()
	await create_timer(0.55).timeout
	var durante: Vector3 = jugador.global_position - antes
	print("ataque: accion=", jugador.get("maquina").nombre_accion(),
		" avance_durante=", snappedf(durante.length(), 0.01),
		" vel=", snappedf(jugador.get("movimiento").velocidad_actual(), 0.1))
	Input.action_release("ui_right")
	quit()
