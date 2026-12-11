extends SceneTree
## Comprueba que, con objetivo fijado, andar/correr hacia atrás usan los clips
## walk_back/run_back, avanzar usa walk/run y los lados usan los strafes
## walk_left/walk_right sin girar el cuerpo.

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
	_mover(Vector2.LEFT)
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
	_mover(Vector2.RIGHT)
	Input.action_press("correr")
	await create_timer(0.5).timeout
	print("adelante corriendo: loc=", heroe.get("estados").locomocion, " entrada=", cuerpo.get("_entrada"),
		" (esperado run, run)")
	Input.action_release("correr")

	# Con objetivo fijado, desplazarse de lado usa el strafe real y el
	# personaje sigue mirando al objetivo (no gira con el clip).
	_mover(Vector2.DOWN)
	await create_timer(0.5).timeout
	var mov = heroe.get("movimiento")
	var hacia: float = mov.angulo_hacia(enemigo.global_position)
	print("lado derecho: clip=", cuerpo.get("_anim"),
		" desvio_mirada=", snappedf(heroe.get("_mira") - hacia, 0.01),
		" (esperado walk_right, ~0)")
	_mover(Vector2.UP)
	await create_timer(0.5).timeout
	hacia = mov.angulo_hacia(enemigo.global_position)
	print("lado izquierdo: clip=", cuerpo.get("_anim"),
		" desvio_mirada=", snappedf(heroe.get("_mira") - hacia, 0.01),
		" (esperado walk_left, ~0)")

	# Los mismos lados, pero corriendo: deben usar los strafes de carrera.
	_mover(Vector2.DOWN)
	Input.action_press("correr")
	await create_timer(0.5).timeout
	hacia = mov.angulo_hacia(enemigo.global_position)
	print("lado derecho corriendo: clip=", cuerpo.get("_anim"),
		" desvio_mirada=", snappedf(heroe.get("_mira") - hacia, 0.01),
		" (esperado run_right, ~0)")
	_mover(Vector2.UP)
	await create_timer(0.5).timeout
	hacia = mov.angulo_hacia(enemigo.global_position)
	print("lado izquierdo corriendo: clip=", cuerpo.get("_anim"),
		" desvio_mirada=", snappedf(heroe.get("_mira") - hacia, 0.01),
		" (esperado run_left, ~0)")
	# Los strafes de carrera se reproducen más despacio que el run para que la
	# zancada coincida con el desplazamiento de lado y los pies no patinen.
	var velocidades: Dictionary = cuerpo.get("velocidades")
	print("escala strafes carrera: run_left/run=",
		snappedf(velocidades["run_left"] / velocidades["run"], 0.01),
		" run_right/run=",
		snappedf(velocidades["run_right"] / velocidades["run"], 0.01),
		" (esperado ~0.62)")
	Input.action_release("correr")
	_mover(Vector2.ZERO)
	quit()


## Entrada de stick izquierdo por eventos, como el resto de tests: evita
## depender del estado de las acciones y de mandos conectados.
func _mover(direccion: Vector2) -> void:
	var x := InputEventJoypadMotion.new()
	x.device = 0
	x.axis = JOY_AXIS_LEFT_X
	x.axis_value = direccion.x
	Input.parse_input_event(x)
	var y := InputEventJoypadMotion.new()
	y.device = 0
	y.axis = JOY_AXIS_LEFT_Y
	y.axis_value = direccion.y
	Input.parse_input_event(y)
