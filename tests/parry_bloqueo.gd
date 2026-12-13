extends SceneTree
## Comprueba que un parry acertado mantiene la defensa si se sigue pulsando
## cubrirse, y que un parry fallido también vuelve a la guardia si L1 sigue
## pulsado (la defensa es persistente).

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	var estado: Node = root.get_node("Estado")
	enemigo.set("sparring", true)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	estado.ps = estado.ps_max

	# Cubrirse y, sin soltar, hacer parry.
	Input.action_press("bloquear")
	await create_timer(0.15).timeout
	print("bloqueo inicial: accion=", heroe.get("_accion"), " (esperado block)")
	Input.action_press("parry")
	await physics_frame
	Input.action_release("parry")
	await physics_frame
	print("parry: accion=", heroe.get("_accion"), " (esperado parry)")

	# Golpe enemigo dentro de la ventana (pegada al contacto): parry acertado.
	await create_timer(0.02).timeout
	enemigo.call("_empezar_ataque", 1)
	enemigo.call("_al_golpear")
	await create_timer(0.10).timeout
	print("parry acertado: heroe_accion=", heroe.get("_accion"), " (esperado block)",
		" enemigo_accion=", enemigo.get("_accion"), " (esperado aturdido)",
		" ps=", estado.ps)

	# Al soltar la defensa se pasa por el clip de incorporarse antes de volver
	# a neutral, en vez de cortar la transición de cuclillas a de pie.
	Input.action_release("bloquear")
	await create_timer(0.06).timeout
	print("tras soltar: accion=", heroe.get("_accion"), " (esperado levantarse)")
	await create_timer(0.75).timeout
	print("tras levantarse: accion=", heroe.get("_accion"), " (esperado neutral)")

	# Parry fallido (sin golpe enemigo): si L1 sigue pulsado, la guardia
	# persistente vuelve a entrar al acabar la acción.
	heroe.global_position = Vector2(600, 420)
	Input.action_press("bloquear")
	await create_timer(0.15).timeout
	Input.action_press("parry")
	await physics_frame
	Input.action_release("parry")
	await create_timer(heroe.get("duracion_parry") + 0.15).timeout
	print("parry fallido: accion=", heroe.get("_accion"), " (esperado block)")
	Input.action_release("bloquear")
	quit()
