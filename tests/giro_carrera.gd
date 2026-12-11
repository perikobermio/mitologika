extends SceneTree
## Comprueba que cambiar de dirección mientras se corre usa los clips de giro
## y que, al terminar, se vuelve a la carrera normal.

var fallos := 0
var heroe: Node
var cuerpo: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(1200, 800)
	heroe.global_position = Vector2(600, 420)
	cuerpo = heroe.get("_cuerpo")

	# Arrancar a correr hacia la derecha sin giro inicial.
	_mover(Vector2.RIGHT)
	Input.action_press("correr")
	await create_timer(0.50).timeout
	_check(cuerpo.get("_anim") == "run", "correr recto usa run")

	# Cambio de 180: giro corto.
	_mover(Vector2.LEFT)
	await physics_frame
	await physics_frame
	_check(cuerpo.get("_anim") == "run_turn_180",
		"el cambio de 180 usa run_turn_180")
	await create_timer(0.85).timeout
	_check(cuerpo.get("_anim") == "run", "tras el giro vuelve a run")

	# Cambio de 90: cambio de dirección amplio.
	_mover(Vector2.UP)
	await physics_frame
	await physics_frame
	_check(cuerpo.get("_anim") == "change_direction",
		"el cambio de 90 usa change_direction")
	await create_timer(2.30).timeout
	_check(cuerpo.get("_anim") == "run", "tras el cambio vuelve a run")

	Input.action_release("correr")
	_mover(Vector2.ZERO)
	print("giro_carrera: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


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


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
