extends SceneTree
## Carrera del héroe con objetivo fijado:
##  - mientras corre encara la dirección de avance y usa la carrera normal
##    (`run`, `run_back`, `run_left`, `run_right`), nunca el set Standing
##    (`run_fijado`, `run_back_fijado`) ni `walk_left`/`walk_right` acelerados;
##  - al dejar de correr vuelve a mirar al enemigo; andando con foco mantiene
##    la mirada al enemigo y los strafes de andar (`walk_back` de espaldas).

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	enemigo.set("sparring", false)
	enemigo.global_position = Vector2(900, 420)
	heroe.global_position = Vector2(600, 420)
	await process_frame

	var cuerpo = heroe.get("_cuerpo")
	var mov: ControladorMovimiento = heroe.get("movimiento")
	var anims: Dictionary = heroe.get("animaciones_3d")
	for clave in ["run", "run_back", "run_left", "run_right", "run_fijado", "run_back_fijado"]:
		_check(anims.get(clave, "") == clave, "%s está mapeado" % clave)
		_check(cuerpo.call("tiene", clave), "existe el clip %s" % clave)

	heroe.call("_fijar", enemigo)
	await process_frame
	var direcciones := [
		[Vector2.RIGHT, PI / 2.0, "al este (hacia el enemigo)"],
		[Vector2.LEFT, -PI / 2.0, "al oeste (de espaldas al enemigo)"],
		[Vector2.DOWN, PI, "al sur (de lado)"],
		[Vector2.UP, 0.0, "al norte (de lado)"],
	]
	for d in direcciones:
		Input.action_press("correr")
		await _correr_y_comprobar(heroe, cuerpo, mov, d[0], d[1], d[2])
		# Parar y soltar: vuelve a mirar al enemigo.
		_mover(Vector2.ZERO)
		Input.action_release("correr")
		await create_timer(0.45).timeout
		_check(heroe.get("estados").locomocion == "idle",
			"%s: al soltar queda idle" % d[2])
		_check(_alineado(mov.mira, mov.angulo_hacia(enemigo.global_position)),
			"%s: al dejar de correr mira al enemigo" % d[2])
		_recentrar(heroe, enemigo, mov)
		await process_frame

	# Soltar R2 manteniendo la dirección: pasa a andar con foco mirando al
	# enemigo y con el strafe de andar, sin carrera Standing.
	Input.action_press("correr")
	_mover(Vector2.LEFT)
	await create_timer(0.45).timeout
	Input.action_release("correr")
	await create_timer(0.35).timeout
	_check(heroe.get("estados").locomocion == "walk",
		"soltar R2 manteniendo la dirección pasa a walk")
	_check(_alineado(mov.mira, mov.angulo_hacia(enemigo.global_position)),
		"andando con foco mira al enemigo")
	_check(cuerpo.get("_anim") == "walk_back",
		"andando de espaldas con foco usa walk_back")

	_mover(Vector2.ZERO)
	Input.action_release("correr")
	await create_timer(0.2).timeout
	print("carrera_dos_sets: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _correr_y_comprobar(heroe: Node, cuerpo: Node, mov: Node,
		direccion: Vector2, angulo: float, etiqueta: String) -> void:
	_mover(direccion)
	var fuera_set := false
	var visto_run := false
	var prohibidos := false
	for i in 36:
		await physics_frame
		if heroe.get("estados").locomocion != "run":
			continue
		visto_run = true
		var anim := str(cuerpo.get("_anim"))
		if not anim in ["run", "run_back", "run_left", "run_right"]:
			fuera_set = true
		if anim in ["run_fijado", "run_back_fijado", "walk_left", "walk_right"]:
			prohibidos = true
	_check(visto_run, "%s: llega a run" % etiqueta)
	_check(not prohibidos, "%s: no usa fijado ni strafe andando" % etiqueta)
	_check(not fuera_set, "%s: solo usa clips normales de carrera" % etiqueta)
	_check(heroe.get("estados").locomocion == "run", "%s: la locomoción es run" % etiqueta)
	_check(cuerpo.get("_anim") == "run", "%s: alineado usa run" % etiqueta)
	_check(_alineado(mov.mira, angulo), "%s: la mirada sigue la carrera" % etiqueta)


func _recentrar(heroe: Node, enemigo: Node, mov: Node) -> void:
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(900, 420)
	mov.encarar(mov.angulo_hacia(enemigo.global_position))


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
