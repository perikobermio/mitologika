extends SceneTree
## Comprueba el parry: anula el golpe, aturde al enemigo y permite contraatacar.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	var estado: Node = root.get_node("Estado")
	enemigo.set("sparring", true)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	# El enemigo móvil pudo girarse durante los primeros frames de la plaza;
	# el ataque debe salir hacia el héroe para probar el parry de frente.
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))

	heroe.call("_empezar_parry")
	# La ventana del sparring está pegada al contacto: se golpea enseguida.
	await create_timer(0.01).timeout
	enemigo.call("_empezar_ataque", 1)
	enemigo.call("_al_golpear")
	await create_timer(0.10).timeout
	print("parry: ps=", estado.ps, " enemigo_aturdido=", enemigo.get("_aturdido"),
		" enemigo_accion=", enemigo.get("_accion"))

	# Durante el aturdimiento se le puede golpear.
	enemigo.set("sparring", false)
	enemigo.set("vida", 100.0)
	heroe.call("_empezar_ataque", 1)
	await create_timer(0.6).timeout
	print("contraataque: enemigo_vida=", enemigo.get("vida"), " (esperado 82)")
	quit()
