extends SceneTree
## Comprueba que, con objetivo fijado, andar/correr hacia atrás usan los clips
## walk_back/run_back, y que avanzar usa walk/run.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	enemigo.set("sparring", false)
	enemigo.global_position = Vector2(700, 420)
	heroe.global_position = Vector2(600, 420)
	heroe.call("_fijar", enemigo)
	var cuerpo = heroe.get("_cuerpo")

	# Alejarse del objetivo (izquierda) andando: walk_back.
	Input.action_press("mando_izquierda")
	await create_timer(0.5).timeout
	print("atras andando: loc=", heroe.get("estados").locomocion, " entrada=", cuerpo.get("_entrada"),
		" (esperado walk, walk_back)")

	# Alejarse corriendo: run_back.
	Input.action_press("correr")
	await create_timer(0.4).timeout
	print("atras corriendo: loc=", heroe.get("estados").locomocion, " entrada=", cuerpo.get("_entrada"),
		" (esperado run, run_back)")
	Input.action_release("correr")

	# Acercarse al objetivo (derecha) corriendo: run normal.
	Input.action_release("mando_izquierda")
	Input.action_press("mando_derecha")
	Input.action_press("correr")
	await create_timer(0.5).timeout
	print("adelante corriendo: loc=", heroe.get("estados").locomocion, " entrada=", cuerpo.get("_entrada"),
		" (esperado run, run)")
	Input.action_release("correr")
	Input.action_release("mando_derecha")

	# Con objetivo fijado, desplazarse de lado mantiene la marcha de frente
	# y el personaje mira al objetivo; atrás usa walk_back/run_back.
	Input.action_press("mando_abajo")
	await create_timer(0.5).timeout
	print("lado derecho: clip=", cuerpo.get("_anim"), " (esperado walk_right)")
	Input.action_release("mando_abajo")
	Input.action_press("mando_arriba")
	await create_timer(0.5).timeout
	print("lado izquierdo: clip=", cuerpo.get("_anim"), " (esperado walk_left)")
	Input.action_release("mando_arriba")

	quit()
