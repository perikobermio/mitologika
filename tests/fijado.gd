extends SceneTree
## Comprueba el fijado de objetivo: persistencia, rayo/golpe centrados y R3
## para pasar al siguiente enemigo.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node_or_null("Mundo/Warrok2")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Enemigo")
	var estado: Node = root.get_node("Estado")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(800, 420)
	await process_frame

	Input.action_press("fijar")
	await create_timer(0.12).timeout
	Input.action_release("fijar")
	await create_timer(0.1).timeout
	print("fijado=", heroe.get("_fijado"), " mira=", heroe.get("_mira"))

	# Se mantiene fijado aunque el enemigo salga de pantalla.
	enemigo.global_position = Vector2(2200, 420)
	await create_timer(0.2).timeout
	print("fuera de pantalla: fijado=", heroe.get("_fijado"),
		" objetivo_vivo=", heroe.get("_objetivo") != null)
	enemigo.global_position = Vector2(800, 420)
	await create_timer(0.2).timeout

	Input.action_press("rayo")
	heroe.call("_empezar_lanzamiento")
	await create_timer(1.3).timeout
	Input.action_release("rayo")
	await create_timer(1.2).timeout
	print("rayo fijado: vida=", enemigo.get("vida"), " magia=", round(estado.magia))

	enemigo.global_position = Vector2(660, 420)
	enemigo.set("vida", 100.0)
	# El rayo anterior pudo dejar la ventana de invulnerabilidad post-golpe
	# abierta; con la física apagada no se agota sola.
	enemigo.set("_t_invulnerable", 0.0)
	await create_timer(0.3).timeout
	# Tras el rayo remata la invocación ("cast"): desde ahí no se puede atacar
	# (máquina de estados), así que se espera a que quede libre.
	var t := 0.0
	while heroe.get("_accion") != "" and t < 3.0:
		await create_timer(0.05).timeout
		t += 0.05
	heroe.call("_empezar_ataque", 1)
	await create_timer(0.6).timeout
	print("golpe fijado: vida=", enemigo.get("vida"), " (esperado < 100)")

	# Segundo enemigo visible para probar R3.
	var e2: Node = load("res://scenes/abade.tscn").instantiate()
	e2.set_script(load("res://scripts/enemigo.gd"))
	e2.set("sparring", true)
	e2.set_physics_process(false)
	e2.global_position = Vector2(1000, 420)
	escena.get_node("Mundo").add_child(e2)
	await create_timer(0.4).timeout

	# Soltar y volver a fijar (el más cercano), luego pasar al siguiente con R3.
	Input.action_press("fijar")
	await create_timer(0.1).timeout
	Input.action_release("fijar")
	await create_timer(0.1).timeout
	Input.action_press("fijar")
	await create_timer(0.1).timeout
	Input.action_release("fijar")
	await create_timer(0.1).timeout
	var primero = heroe.get("_objetivo")
	Input.action_press("fijar_siguiente")
	await create_timer(0.1).timeout
	Input.action_release("fijar_siguiente")
	await create_timer(0.1).timeout
	print("R3 cambia de objetivo=", heroe.get("_objetivo") != primero and heroe.get("_objetivo") != null)
	quit()
