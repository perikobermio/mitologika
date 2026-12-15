extends SceneTree
## Mientras el héroe mantiene la guardia, la stamina del Estado global no se
## recarga; al soltarla vuelve la recarga normal.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var estado: Node = root.get_node("Estado")
	# Sin enemigos activos: solo se mide la recarga.
	for e in get_nodes_in_group("enemigos"):
		e.set("atacar", false)
		e.set("estatico", true)
		e.set_physics_process(false)
		e.global_position = Vector2(9000, 420)
	heroe.global_position = Vector2(600, 420)
	estado.ps = estado.ps_max
	estado.stamina = estado.stamina_max
	await process_frame

	Input.action_press("bloquear")
	await create_timer(0.10).timeout
	_check(heroe.get("_accion") == "block", "la guardia arranca")
	estado.stamina = 50.0
	await create_timer(estado.espera_stamina + 0.5).timeout
	_check(is_equal_approx(estado.stamina, 50.0),
		"en guardia la stamina no se recarga (%.1f)" % estado.stamina)

	Input.action_release("bloquear")
	await create_timer(0.05).timeout
	_check(heroe.get("_accion") != "block", "al soltar se sale de la guardia")
	await create_timer(estado.espera_stamina + 0.5).timeout
	_check(estado.stamina > 50.0,
		"al soltar la stamina vuelve a recargarse (%.1f)" % estado.stamina)

	print("stamina_guardia: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
