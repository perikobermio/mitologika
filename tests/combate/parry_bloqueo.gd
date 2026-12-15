extends SceneTree
## Comprueba que un parry acertado mantiene la defensa si se sigue pulsando
## cubrirse, y que un parry fallido también vuelve a la guardia si L1 sigue
## pulsado (la defensa es persistente).

var fallos := 0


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
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))
	estado.ps = estado.ps_max

	# Cubrirse y, sin soltar, hacer parry.
	Input.action_press("bloquear")
	await create_timer(0.15).timeout
	_check(heroe.get("_accion") == "block",
		"bloqueo inicial (accion=%s)" % heroe.get("_accion"))
	Input.action_press("parry")
	await physics_frame
	Input.action_release("parry")
	await physics_frame
	_check(heroe.get("_accion") == "parry",
		"el parry arranca desde la guardia (accion=%s)" % heroe.get("_accion"))

	# Golpe enemigo dentro de la ventana (pegada al contacto): parry acertado.
	enemigo.call("_empezar_ataque", 1)
	enemigo.call("_al_golpear")
	await create_timer(0.10).timeout
	_check(heroe.get("_accion") == "block",
		"tras el parry vuelve a la guardia (accion=%s)" % heroe.get("_accion"))
	_check(enemigo.get("_accion") == "aturdido",
		"el enemigo queda aturdido (accion=%s)" % enemigo.get("_accion"))
	_check(is_equal_approx(estado.ps, estado.ps_max),
		"el parry anula el golpe (PS %.1f)" % estado.ps)

	# Al soltar la defensa se pasa por el clip de incorporarse antes de volver
	# a neutral, en vez de cortar la transición de cuclillas a de pie.
	Input.action_release("bloquear")
	await create_timer(0.06).timeout
	_check(heroe.get("_accion") == "levantarse",
		"al soltar se levanta (accion=%s)" % heroe.get("_accion"))
	await create_timer(0.75).timeout
	_check(heroe.get("_accion") == "",
		"tras levantarse queda neutral (accion=%s)" % heroe.get("_accion"))

	# Parry fallido (sin golpe enemigo): si L1 sigue pulsado, la guardia
	# persistente vuelve a entrar al acabar la acción.
	heroe.global_position = Vector2(600, 420)
	Input.action_press("bloquear")
	await create_timer(0.15).timeout
	Input.action_press("parry")
	await physics_frame
	Input.action_release("parry")
	await create_timer(heroe.get("duracion_parry") + 0.15).timeout
	_check(heroe.get("_accion") == "block",
		"el parry fallido retoma la guardia (accion=%s)" % heroe.get("_accion"))
	Input.action_release("bloquear")

	print("parry_bloqueo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
