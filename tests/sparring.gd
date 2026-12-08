extends SceneTree
## Comprueba el modo sparring: héroe y enemigo llegan a 0 PS, hacen el move de
## muerte y vuelven a la vida con la barra llena, sin desaparecer.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	var estado: Node = root.get_node("Estado")
	enemigo.set_physics_process(false)
	print("sparring heroe=", heroe.get("sparring"), " enemigo=", enemigo.get("sparring"))

	# Enemigo: muere y revive.
	enemigo.set("vida", 5.0)
	enemigo.call("recibir_golpe", 50.0, heroe)
	print("enemigo golpe: vida=", enemigo.get("vida"), " muerto=", enemigo.get("_muerto"),
		" accion=", enemigo.get("_accion"), " existe=", is_instance_valid(enemigo))
	await create_timer(0.4).timeout
	print("enemigo a 0.4s: muerto=", enemigo.get("_muerto"),
		" accion=", enemigo.get("_accion"))
	await create_timer(1.2).timeout
	print("enemigo revivido: vida=", enemigo.get("vida"), " muerto=", enemigo.get("_muerto"),
		" accion=", enemigo.get("_accion"))

	# Héroe: muere y revive con los PS globales.
	estado.ps = 5.0
	heroe.call("recibir_golpe", 50.0, enemigo)
	print("heroe golpe: ps=", estado.ps, " muerto=", heroe.get("_muerto"),
		" accion=", heroe.get("_accion"))
	await create_timer(0.4).timeout
	print("heroe a 0.4s: ps=", estado.ps, " muerto=", heroe.get("_muerto"),
		" accion=", heroe.get("_accion"))
	await create_timer(1.2).timeout
	print("heroe revivido: ps=", estado.ps, " max=", estado.ps_max,
		" muerto=", heroe.get("_muerto"), " accion=", heroe.get("_accion"))
	quit()
