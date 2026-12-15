extends SceneTree
## Carrera con dos sets:
##  - sin objetivo: `run`, `run_back`, `run_left` y `run_right` (Unarmed/Strafe);
##  - con objetivo fijado: `run_fijado` y `run_back_fijado` de frente/atrás y
##    `walk_left`/`walk_right` (strafes frontales) de lado, nunca run_left/right.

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
	enemigo.global_position = Vector2(700, 420)
	heroe.global_position = Vector2(600, 420)
	await process_frame

	var cuerpo = heroe.get("_cuerpo")
	var mov = heroe.get("movimiento")
	var anims: Dictionary = heroe.get("animaciones_3d")
	for clave in ["run", "run_back", "run_left", "run_right", "run_fijado", "run_back_fijado"]:
		_check(anims.get(clave, "") == clave, "%s está mapeado" % clave)
		_check(cuerpo.call("tiene", clave), "existe el clip %s" % clave)

	# Sin objetivo. Como el personaje gira hacia la entrada cuando no hay foco,
	# para probar los clips de atrás/lados se fija la mirada y se desactiva la
	# física (igual que en locomocion_direccional). También se comprueba una
	# carrera real hacia delante con la física activa.
	heroe.objetivo.soltar()
	mov.encarar(PI / 2.0)
	Input.action_press("correr")
	await _comprobar(heroe, cuerpo, Vector2.RIGHT, "run", "sin foco, delante usa run")
	var fisica: bool = heroe.is_physics_processing()
	heroe.set_physics_process(false)
	await process_frame
	_check(await _variante_carrera(heroe, Vector2.RIGHT) == "run",
		"sin foco, delante elige run")
	_check(await _variante_carrera(heroe, Vector2.LEFT) == "run_back",
		"sin foco, atrás elige run_back")
	_check(await _variante_carrera(heroe, Vector2.DOWN) == "run_right",
		"sin foco, derecha elige run_right")
	_check(await _variante_carrera(heroe, Vector2.UP) == "run_left",
		"sin foco, izquierda elige run_left")
	heroe.set_physics_process(fisica)
	_mover(Vector2.ZERO)
	await process_frame

	# Con objetivo: el cuerpo mira al enemigo y se usan los clips fijados.
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(700, 420)
	heroe.call("_fijar", enemigo)
	await process_frame
	mov.encarar(mov.angulo_hacia(enemigo.global_position))
	await process_frame
	await _comprobar(heroe, cuerpo, Vector2.RIGHT, "run_fijado",
		"con foco, delante usa run_fijado")
	_recentrar(heroe, enemigo, mov)
	await _comprobar(heroe, cuerpo, Vector2.LEFT, "run_back_fijado",
		"con foco, atrás usa run_back_fijado")
	_recentrar(heroe, enemigo, mov)
	await _comprobar(heroe, cuerpo, Vector2.DOWN, "walk_right",
		"con foco, derecha usa walk_right")
	_recentrar(heroe, enemigo, mov)
	await _comprobar(heroe, cuerpo, Vector2.UP, "walk_left",
		"con foco, izquierda usa walk_left")
	_check(not cuerpo.get("_anim") in ["run_left", "run_right"],
		"con foco nunca se usan los strafes de carrera")
	_check(_mira_al_enemigo(heroe, enemigo), "la carrera fijada mantiene la mirada")

	Input.action_release("correr")
	_mover(Vector2.ZERO)
	print("carrera_dos_sets: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _comprobar(heroe: Node, cuerpo: Node, direccion: Vector2,
		esperado: String, mensaje: String) -> void:
	_mover(direccion)
	# Cada dirección necesita arrancar de nuevo la carrera; se espera a que la
	# velocidad supere el umbral y el cuerpo pase al clip esperado.
	await create_timer(0.42).timeout
	_check(cuerpo.get("_anim") == esperado, mensaje)
	if direccion != Vector2.ZERO:
		var est = heroe.get("estados")
		_check(est.locomocion == "run", "%s: la locomoción es run" % esperado)


## Elige la variante de carrera para una entrada sin que la física gire la
## mirada hacia el movimiento (sin objetivo).
func _variante_carrera(heroe: Node, direccion: Vector2) -> String:
	_mover(direccion)
	await process_frame
	return heroe.animacion._variante_locomocion("run")


func _recentrar(heroe: Node, enemigo: Node, mov: Node) -> void:
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(700, 420)
	mov.encarar(mov.angulo_hacia(enemigo.global_position))


func _mira_al_enemigo(heroe: Node, enemigo: Node) -> bool:
	var mov = heroe.get("movimiento")
	var hacia: float = mov.angulo_hacia(enemigo.global_position)
	return absf(wrapf(heroe.get("_mira") - hacia, -PI, PI)) < 0.05


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)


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
