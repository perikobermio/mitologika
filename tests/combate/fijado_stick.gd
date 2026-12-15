extends SceneTree
## Con más de un enemigo visible y uno fijado, el stick derecho cambia de
## objetivo hacia la dirección del flick. Sin fijado o con un solo enemigo no
## hace nada.

var fallos := 0
var heroe: Node
var e1: Node
var e2: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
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

	# La plaza puede traer otros enemigos (p. ej. Warrok): fuera de pantalla y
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
	_check(heroe.get("_objetivo") == e1, "empieza fijado al enemigo de la derecha")

	# Flick a la izquierda: elige el enemigo que queda a la izquierda.
	_flick(-1.0, 0.0)
	await create_timer(0.10).timeout
	_check(heroe.get("_objetivo") == e2,
		"el stick izquierdo fija el enemigo de la izquierda")

	# Centrar y flick a la derecha: vuelve al de la derecha.
	_flick(0.0, 0.0)
	await create_timer(0.10).timeout
	_flick(1.0, 0.0)
	await create_timer(0.10).timeout
	_check(heroe.get("_objetivo") == e1,
		"el stick derecho fija el enemigo de la derecha")

	# Sin fijado, el stick no fija a nadie.
	heroe.objetivo.soltar()
	await create_timer(0.05).timeout
	_flick(-1.0, 0.0)
	await create_timer(0.10).timeout
	_check(not heroe.get("_fijado"), "sin fijado el stick no elige objetivo")

	# El objetivo actual puede estar fuera de pantalla: basta con que quede otro
	# enemigo visible para poder cambiar.
	_flick(0.0, 0.0)
	await create_timer(0.10).timeout
	e2.global_position = Vector2(5000, 420)
	await process_frame
	heroe.call("_fijar", e2)
	await process_frame
	_check(heroe.objetivo.hay_otro(),
		"hay otro enemigo visible aunque el fijado esté fuera de pantalla")
	_flick(1.0, 0.0)
	await create_timer(0.10).timeout
	_check(heroe.get("_objetivo") == e1,
		"con el fijado fuera de pantalla el stick pasa al visible")

	# Con un solo enemigo visible no hay a quién cambiar.
	_flick(0.0, 0.0)
	await create_timer(0.10).timeout
	heroe.call("_fijar", e1)
	await process_frame
	_check(not heroe.objetivo.hay_otro(), "queda un solo enemigo seleccionable")
	_flick(-1.0, 0.0)
	await create_timer(0.10).timeout
	_check(heroe.get("_objetivo") == e1,
		"con un solo enemigo el stick mantiene el fijado")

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
