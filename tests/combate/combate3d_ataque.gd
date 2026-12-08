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
	_colocar(jugador, enemigo)

	print("--- ataque simple ---")
	jugador.get("combate").intentar_ataque()
	await create_timer(0.20).timeout
	print("stamina tras iniciar=", stats_j.stamina, " (esperado 85, sin regenerar aún)")
	await create_timer(0.55).timeout
	print("vida enemigo=", stats_e.vida, " (esperado 140)",
		" accion=", jugador.get("maquina").nombre_accion(),
		" enemigo_accion=", enemigo.get("maquina").nombre_accion())
	await create_timer(0.75).timeout
	print("tras recuperación: accion=", jugador.get("maquina").nombre_accion(),
		" stamina=", snappedf(stats_j.stamina, 0.1))

	# Repetir con combo completo.
	await _esperar_neutral(jugador)
	stats_j.revivir()
	stats_e.revivir()
	_colocar(jugador, enemigo)
	print("--- combo completo ---")
	jugador.get("combate").intentar_ataque()
	await create_timer(0.70).timeout
	jugador.get("combate").intentar_ataque()   # buffer ataque 2
	await create_timer(0.42).timeout
	print("encadenado 1: accion=", jugador.get("maquina").nombre_accion(),
		" vida_enemigo=", stats_e.vida)
	await create_timer(0.20).timeout
	jugador.get("combate").intentar_ataque()   # buffer ataque 3
	await create_timer(0.50).timeout
	print("encadenado 2: accion=", jugador.get("maquina").nombre_accion(),
		" vida_enemigo=", stats_e.vida)
	await create_timer(0.45).timeout
	print("final combo: vida_enemigo=", stats_e.vida,
		" stamina=", snappedf(stats_j.stamina, 0.1),
		" accion=", jugador.get("maquina").nombre_accion())
	quit()


func _colocar(jugador: Node, enemigo: Node) -> void:
	jugador.global_position = Vector3(-4.0, 0.0, 3.5)
	jugador.rotation.y = PI * 0.5
	enemigo.global_position = Vector3(-2.25, 0.0, 3.5)
	enemigo.rotation.y = -PI * 0.5
	jugador.velocity = Vector3.ZERO
	enemigo.velocity = Vector3.ZERO


func _esperar_neutral(jugador: Node) -> void:
	var t := 0.0
	while jugador.get("maquina").accion != MaquinaEstados3D.Accion.NEUTRAL and t < 4.0:
		await create_timer(0.05).timeout
		t += 0.05
