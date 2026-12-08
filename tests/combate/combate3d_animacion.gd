extends SceneTree

func _initialize() -> void:
	var escena: Node = load("res://escenas/combate/arena_plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 8:
		await process_frame
	var jugador: Node = get_first_node_in_group("jugador")
	var anim: ControladorAnimacion3D = jugador.get("animador")
	print("inicial: ", _actual(anim))

	Input.action_press("ui_up")
	await create_timer(0.35).timeout
	print("andando: ", _actual(anim), " vel=", snappedf(jugador.get("movimiento").velocidad_actual(), 0.1))
	Input.action_press("correr")
	await create_timer(0.45).timeout
	print("corriendo: ", _actual(anim), " vel=", snappedf(jugador.get("movimiento").velocidad_actual(), 0.1))
	Input.action_release("correr")
	Input.action_release("ui_up")
	await create_timer(0.55).timeout
	print("parado: ", _actual(anim))

	jugador.get("combate").intentar_ataque()
	await create_timer(0.10).timeout
	print("atacando: ", _actual(anim), " accion=", jugador.get("maquina").nombre_accion())
	await create_timer(1.30).timeout
	print("tras ataque: ", _actual(anim), " accion=", jugador.get("maquina").nombre_accion())
	quit()


func _actual(anim: ControladorAnimacion3D) -> String:
	return anim.get("parameters/playback").get_current_node()
