extends SceneTree
## Comprueba el remate del combo: la onda del tercer golpe daña a distancia
## (2x alcance del bastón) y el héroe queda en recuperación antes de volver a
## moverse. Los tiempos salen del inspector del abade.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	heroe.call("mirar", 2)   # al este
	await process_frame

	# 100 px: fuera del bastón (70) pero dentro de la onda (140).
	enemigo.global_position = Vector2(700, 420)
	enemigo.set("_ps", 100.0)
	heroe.call("_empezar_ataque", 3)
	await create_timer(1.25).timeout
	print("100 px tras impacto: ps=", enemigo.get("_ps"), " (esperado 80 = sólo onda)")
	print("ondas en Mundo: ", _contar_ondas(escena))
	print("t=1.25 accion=", heroe.get("_accion"), " (esperado recuperacion)")
	await create_timer(0.50).timeout
	print("t=1.75 accion=", heroe.get("_accion"), " (esperado libre)")
	await create_timer(0.4).timeout
	print("t=2.15 accion=", heroe.get("_accion"), " (esperado libre)")

	# 200 px: fuera de la onda.
	await _esperar_libre(heroe)
	enemigo.global_position = Vector2(800, 420)
	enemigo.set("_ps", 100.0)
	heroe.call("_empezar_ataque", 3)
	await create_timer(1.3).timeout
	print("200 px tras impacto: ps=", enemigo.get("_ps"), " (esperado 100)")

	# 50 px: bastón (25) + onda (20).
	await _esperar_libre(heroe)
	enemigo.global_position = Vector2(650, 420)
	enemigo.set("_ps", 100.0)
	heroe.call("_empezar_ataque", 3)
	await create_timer(1.1).timeout
	print("50 px tras impacto: ps=", enemigo.get("_ps"), " (esperado 55)")
	quit()


func _contar_ondas(escena: Node) -> int:
	var n := 0
	for hijo in escena.get_node("Mundo").get_children():
		if hijo.get_script() == load("res://scripts/onda.gd"):
			n += 1
	return n


func _esperar_libre(heroe: Node) -> void:
	var t := 0.0
	while heroe.get("_accion") != "" and t < 4.0:
		await create_timer(0.1).timeout
		t += 0.1
