extends SceneTree
## El stick derecho ya no cambia de objetivo: se reserva para rotar la cámara.
## El fijado se cambia con `fijar_siguiente` (R/R3). Con varios enemigos
## visibles, mover el stick derecho no debe alterar el objetivo actual.

var fallos := 0
var heroe: Node
var e1: Node
var e2: Node


func _initialize() -> void:
	var escena: Node = EscenaPrueba.escena_abierta()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	e1 = EscenaPrueba.warrok_movil(escena)
	e1.set("sparring", false)
	e1.set("estatico", true)
	e1.set("atacar", false)
	e1.set_physics_process(false)
	e1.global_position = Vector2(800, 420)

	e2 = load("res://scenes/artzai.tscn").instantiate()
	e2.set_script(load("res://scripts/enemigo.gd"))
	e2.set("sparring", true)
	e2.set("atacar", false)
	e2.set("estatico", true)
	e2.set_physics_process(false)
	e2.global_position = Vector2(400, 420)
	escena.get_node("Mundo").add_child(e2)

	# La escena puede traer otros enemigos (p. ej. Warrok): fuera de pantalla y
	# sin IA para que el test controle el número de candidatos.
	for n in get_nodes_in_group("enemigos"):
		if n != e1 and n != e2:
			n.global_position = Vector2(9000, 420)
			n.set("atacar", false)
			n.set("estatico", true)
			n.set_physics_process(false)

	heroe.global_position = Vector2(600, 420)
	await process_frame
	heroe.call("_fijar", e1)
	await process_frame
	_check(heroe.get("_objetivo") == e1, "empieza fijado a e1")

	# El stick derecho ya no cambia el fijado en ninguna dirección.
	for direccion in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		_flick(direccion.x, direccion.y)
		await create_timer(0.15).timeout
		_check(heroe.get("_objetivo") == e1,
			"el stick derecho (%s) no cambia el objetivo" % str(direccion))
	_flick(0.0, 0.0)
	await create_timer(0.05).timeout

	# R/R3 (`fijar_siguiente`) sigue pasando al siguiente objetivo.
	Input.action_press("fijar_siguiente")
	await process_frame
	Input.action_release("fijar_siguiente")
	await process_frame
	_check(heroe.get("_objetivo") != e1 and heroe.get("_objetivo") == e2,
		"fijar_siguiente cambia al siguiente objetivo")

	print("fijado_stick: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _flick(x: float, y: float) -> void:
	var ex := InputEventJoypadMotion.new()
	ex.device = 0
	ex.axis = JOY_AXIS_RIGHT_X
	ex.axis_value = x
	Input.parse_input_event(ex)
	var ey := InputEventJoypadMotion.new()
	ey.device = 0
	ey.axis = JOY_AXIS_RIGHT_Y
	ey.axis_value = y
	Input.parse_input_event(ey)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
