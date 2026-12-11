extends SceneTree
## Comprueba que solo una inversión inmediata de ~180° mientras se corre lanza
## `run_turn_180`: los cambios de 90° y los giros progresivos del stick no
## interrumpen la carrera. Además, que la raíz no duplica el giro y que se
## vuelve a `run` al terminar.

var fallos := 0
var heroe: Node
var cuerpo: Node
var mov: Node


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
	mov = heroe.get("movimiento")

	# Arrancar a correr hacia la derecha sin giro inicial.
	_mover(Vector2.RIGHT)
	Input.action_press("correr")
	await create_timer(0.50).timeout
	_check(cuerpo.get("_anim") == "run", "correr recto usa run")

	# Inversión inmediata de 180°: giro de 180.
	_mover(Vector2.LEFT)
	await physics_frame
	await physics_frame
	_check(cuerpo.get("_anim") == "run_turn_180",
		"la inversión inmediata de 180 usa run_turn_180")
	_check(mov.giro_bloqueado, "el giro bloquea la raíz")
	var mira_antes: float = mov.mira
	await physics_frame
	await physics_frame
	_check(is_equal_approx(mov.mira, mira_antes),
		"durante el giro la raíz no gira por su cuenta")
	await create_timer(0.85).timeout
	_check(cuerpo.get("_anim") == "run", "tras el giro de 180 vuelve a run")
	_check(not mov.giro_bloqueado, "al acabar el giro se libera la raíz")
	_check(_alineado(mov.mira, mov.mira_deseada),
		"al acabar la raíz queda alineada con la mirada deseada")

	# Cambio brusco de 90°: no debe usar ningún clip de giro.
	_mover(Vector2.UP)
	await physics_frame
	await physics_frame
	_check(not _es_giro(cuerpo.get("_anim")),
		"el cambio brusco de 90 no lanza ningún giro")
	await create_timer(0.60).timeout
	_check(cuerpo.get("_anim") == "run",
		"tras el cambio de 90 sigue corriendo")
	_check(not mov.giro_bloqueado, "el cambio de 90 no bloquea la raíz")

	# Giro progresivo: rotar el stick en pasos de 15° desde arriba hacia la
	# derecha. Ningún salto de entrada debe llegar a una inversión de 180°.
	var lanzo := false
	for paso in range(1, 7):
		var theta: float = paso * PI / 12.0
		_mover(Vector2(sin(theta), -cos(theta)))
		await physics_frame
		if _es_giro(cuerpo.get("_anim")):
			lanzo = true
	_check(not lanzo, "un giro progresivo del stick no lanza ningún giro")
	await create_timer(0.50).timeout
	_check(cuerpo.get("_anim") == "run",
		"tras el giro progresivo sigue corriendo")
	_check(_alineado(mov.mira, atan2(1.0, 0.0)),
		"el giro progresivo deja la raíz apuntando a la entrada")
	_check(not mov.giro_bloqueado, "el giro progresivo no bloquea la raíz")

	# Con objetivo fijado mandan los strafes: una inversión de entrada tampoco
	# lanza el giro de carrera.
	heroe.call("_fijar", enemigo)
	_mover(Vector2.RIGHT)
	await create_timer(0.50).timeout
	_mover(Vector2.LEFT)
	await physics_frame
	await physics_frame
	_check(not _es_giro(cuerpo.get("_anim")),
		"con objetivo fijado la inversión no lanza giro")
	_check(not mov.giro_bloqueado,
		"con objetivo fijado la raíz no se bloquea para girar")
	heroe.get("objetivo").soltar()

	Input.action_release("correr")
	_mover(Vector2.ZERO)
	print("giro_carrera: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## ¿La animación es alguno de los clips de giro de carrera?
func _es_giro(anim: String) -> bool:
	return anim == "change_direction" or anim == "run_turn_180"


## ¿Dos ángulos coinciden salvo una tolerancia pequeña?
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
