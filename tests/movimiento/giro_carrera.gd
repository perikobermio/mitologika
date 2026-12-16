extends SceneTree
## Los giros de carrera (`change_direction`/`run_turn_180`) están suprimidos:
## cambiar de dirección mientras se corre no debe lanzar ningún clip de giro
## ni bloquear la rotación normal de la raíz.

var fallos := 0
var heroe: Node
var cuerpo: Node
var mov: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(1200, 800)
	heroe.global_position = Vector2(600, 420)
	cuerpo = heroe.get("_cuerpo")
	mov = heroe.get("movimiento")

	# Correr recto.
	_mover(Vector2.RIGHT)
	Input.action_press("correr")
	await create_timer(0.50).timeout
	_check(cuerpo.get("_anim") == "run", "correr recto usa run")

	# Inversión inmediata de 180: no debe usar el giro de carrera.
	_mover(Vector2.LEFT)
	await physics_frame
	await physics_frame
	_check(not _es_giro(cuerpo.get("_anim")),
		"la inversión de 180 no lanza giro")
	_check(_es_run_normal(cuerpo.get("_anim")),
		"la inversión usa un clip normal de carrera")
	await create_timer(0.30).timeout
	_check(not _es_giro(cuerpo.get("_anim")),
		"la inversión sigue sin giro tras varios frames")
	_check(_es_run_normal(cuerpo.get("_anim")),
		"sigue con un clip normal tras la inversión")

	# Cambio brusco de 90: tampoco.
	_mover(Vector2.UP)
	await physics_frame
	await physics_frame
	_check(not _es_giro(cuerpo.get("_anim")),
		"el cambio de 90 no lanza giro")
	_check(_es_run_normal(cuerpo.get("_anim")),
		"el cambio de 90 usa un clip normal de carrera")

	# Giro progresivo del stick: tampoco.
	var lanzo := false
	for paso in range(1, 7):
		var theta: float = paso * PI / 12.0
		_mover(Vector2(sin(theta), -cos(theta)))
		await physics_frame
		if _es_giro(cuerpo.get("_anim")):
			lanzo = true
			break
	_check(not lanzo, "el giro progresivo no lanza giro")

	# Y la raíz sigue girando normalmente hacia la entrada, sin bloqueos.
	_mover(Vector2.RIGHT)
	await create_timer(0.35).timeout
	_check(_alineado(mov.mira, PI / 2.0),
		"la mirada sigue girando con la entrada (sin bloqueo)")

	Input.action_release("correr")
	_mover(Vector2.ZERO)
	print("giro_carrera: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _es_giro(nombre) -> bool:
	return nombre == "change_direction" or nombre == "run_turn_180"


func _es_run_normal(nombre) -> bool:
	return nombre in ["run", "run_back", "run_left", "run_right"]


func _alineado(a: float, b: float) -> bool:
	return absf(wrapf(a - b, -PI, PI)) < 0.05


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
