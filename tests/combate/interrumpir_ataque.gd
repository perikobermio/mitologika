extends SceneTree
## Comprueba que un golpe que impacta primero corta el ataque pendiente del
## rival: ni el enemigo ni el héroe pueden cobrarse un golpe lanzado antes.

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
	enemigo.global_position = Vector2(660, 420)

	# El enemigo empieza un ataque y el héroe le golpea antes del impacto.
	enemigo.call("_empezar_ataque", 1)
	enemigo.call("recibir_golpe", 10.0, heroe)
	print("enemigo interrumpido: accion=", enemigo.get("_accion"),
		" vida=", enemigo.get("vida"))
	await create_timer(0.45).timeout
	print("heroe tras el ataque cancelado: ps=", round(estado.ps), " (esperado 100)")

	# El héroe empieza un ataque y el enemigo le golpea antes del impacto.
	await _esperar_libre(heroe)
	await _esperar_libre(enemigo)
	enemigo.set("vida", 100.0)
	heroe.call("_empezar_ataque", 1)
	heroe.call("recibir_golpe", 10.0, enemigo)
	await create_timer(0.45).timeout
	print("enemigo tras el ataque cancelado: vida=", enemigo.get("vida"),
		" (esperado 100)")
	quit()


func _esperar_libre(nodo: Node) -> void:
	var t := 0.0
	while nodo.get("_accion") != "" and t < 3.0:
		await create_timer(0.05).timeout
		t += 0.05
