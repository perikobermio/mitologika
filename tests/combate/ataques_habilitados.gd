extends SceneTree
## Casilla `DefinicionAtaque.habilitado`: un ataque desactivado no sale nunca y
## su botón pasa a la siguiente opción:
##  - sin ataque en carrera, X corriendo lanza el ligero;
##  - sin ataque tras esquiva, X tras el paso lanza el ligero;
##  - sin cargado, círculo lanza el pesado al pulsar (sin esperar);
##  - sin ligero, X parado no hace nada;
##  - `ControladorCombate.empezar_ataque_id` rechaza un ataque desactivado.

var fallos := 0
var heroe: Node
var enemigo: Node
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	estado = root.get_node_or_null("Estado")
	enemigo = EscenaPrueba.warrok_movil(escena)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	enemigo.global_position = Vector2(9000, 900)
	heroe.global_position = Vector2(300, 420)
	var mov: ControladorMovimiento = heroe.get("movimiento")
	mov.encarar(PI * 0.5)
	await create_timer(0.3).timeout

	var d: DefinicionPersonaje = heroe.definicion
	var combate: ControladorCombate = heroe.get("combate")
	var estados = heroe.get("estados")
	for id in ["ataque_ligero", "ataque_pesado", "ataque_cargado", "ataque_carrera", "ataque_tras_paso"]:
		_check(d.ataque_por_id(id) != null and d.ataque_por_id(id).habilitado,
			"%s está activado por defecto" % id)

	# --- empezar_ataque_id rechaza un ataque desactivado.
	d.ataque_por_id("ataque_ligero").habilitado = false
	_check(not combate.empezar_ataque_id("ataque_ligero") and estados.accion == "",
		"un ataque desactivado no arranca")
	# --- Sin ligero, X parado no hace nada.
	await _pulsar("atacar")
	_check(estados.accion == "", "sin ligero, X parado no hace nada")
	d.ataque_por_id("ataque_ligero").habilitado = true

	# --- Sin ataque en carrera, X corriendo es el ligero.
	d.ataque_por_id("ataque_carrera").habilitado = false
	Input.action_press("correr")
	_mover(Vector2.RIGHT)
	await create_timer(0.8).timeout
	_check(mov.locomocion() == "run", "corre")
	await _pulsar("atacar")
	_mover(Vector2.ZERO)
	Input.action_release("correr")
	_check(_id() == "ataque_ligero", "sin ataque en carrera, X corriendo lanza el ligero (%s)" % _id())
	d.ataque_por_id("ataque_carrera").habilitado = true
	await _esperar_libre()

	# --- Sin cargado, círculo lanza el pesado al pulsar.
	d.ataque_por_id("ataque_cargado").habilitado = false
	Input.action_press("ataque_pesado")
	await physics_frame
	await physics_frame
	await physics_frame
	_check(_id() == "ataque_pesado", "sin cargado, círculo lanza el pesado al pulsar (%s)" % _id())
	await create_timer(0.4).timeout
	Input.action_release("ataque_pesado")
	_check(_id() == "ataque_pesado", "mantener círculo no lanza el cargado desactivado")
	d.ataque_por_id("ataque_cargado").habilitado = true
	await _esperar_libre()

	# --- Sin ataque tras esquiva, X tras el paso es el ligero.
	heroe.global_position = Vector2(500, 420)
	enemigo.global_position = Vector2(700, 420)
	heroe.call("_fijar", enemigo)
	await create_timer(0.3).timeout
	d.ataque_por_id("ataque_tras_paso").habilitado = false
	if estado:
		estado.set("stamina", float(estado.get("stamina_max")))
	await _toque_stick(Vector2.UP)
	_check(estados.accion == "paso", "arranca el paso")
	await _pulsar("atacar")
	for i in 60:
		if estados.accion != "paso":
			break
		await physics_frame
	await physics_frame
	await _pulsar("atacar")
	_check(_id() == "ataque_ligero", "sin ataque tras esquiva, X tras el paso lanza el ligero (%s)" % _id())
	d.ataque_por_id("ataque_tras_paso").habilitado = true
	quit(1 if fallos > 0 else 0)


func _id() -> String:
	var c: ControladorCombate = heroe.get("combate")
	return c.ataque_def.id if c.ataque_def else ""


func _pulsar(accion: String) -> void:
	Input.action_press(accion)
	await physics_frame
	await physics_frame
	Input.action_release(accion)
	await physics_frame


func _esperar_libre() -> void:
	for i in 300:
		if heroe.get("estados").accion == "":
			break
		await physics_frame
	await create_timer(0.3).timeout


func _toque_stick(dir: Vector2) -> void:
	_mover(dir)
	for i in 3:
		await physics_frame
	_mover(Vector2.ZERO)
	await physics_frame
	await physics_frame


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
