extends SceneTree
## Comprueba que un toque de rayo no dispara nada y que mantenerlo completa la
## carga, gasta magia y hace daño.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	var estado: Node = root.get_node("Estado")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(800, 420)
	heroe.call("mirar", 2)
	await process_frame

	var magia_inicial: float = estado.magia
	Input.action_press("rayo")
	await create_timer(0.20).timeout
	Input.action_release("rayo")
	await create_timer(1.2).timeout
	print("toque: magia=", round(estado.magia), " enemigo=", enemigo.get("vida"),
		" activa=", heroe.get("_magia_activa"), " rayos=", heroe.get("_rayos").size())

	Input.action_press("rayo")
	await create_timer(1.25).timeout
	Input.action_release("rayo")
	await create_timer(1.2).timeout
	print("mantener: magia=", round(estado.magia), " inicial=", round(magia_inicial),
		" enemigo=", enemigo.get("vida"), " activa=", heroe.get("_magia_activa"))
	quit()
