extends SceneTree
## Comprueba que, con objetivo fijado, andar/correr hacia atrás usan los clips
## `*_back`, avanzar usa la carrera fijada y los lados usan strafes que
## mantienen la mirada en el enemigo. La carrera tiene dos sets: sin objetivo
## los clips Unarmed (`run`, `run_back`, `run_left/right`); con foco los
## Standing (`run_fijado`, `run_back_fijado`) y `walk_left/walk_right` de lado.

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
	heroe.call("_fijar", enemigo)
	var cuerpo = heroe.get("_cuerpo")
	var mov = heroe.get("movimiento")

	# Alejarse del objetivo (izquierda) andando: walk_back.
	_mover(Vector2.LEFT)
	await create_timer(0.5).timeout
	_check(heroe.get("estados").locomocion == "walk", "alejarse andando es walk")
	_check(cuerpo.get("_anim") == "walk_back", "alejarse andando usa walk_back")

	# Alejarse corriendo: run_back_fijado (set Standing).
	Input.action_press("correr")
	await create_timer(0.4).timeout
	_check(heroe.get("estados").locomocion == "run", "alejarse corriendo es run")
	_check(cuerpo.get("_anim") == "run_back_fijado", "alejarse corriendo usa run_back_fijado")
	Input.action_release("correr")

	# Acercarse al objetivo (derecha) corriendo: run_fijado (set Standing).
	_mover(Vector2.RIGHT)
	Input.action_press("correr")
	await create_timer(0.5).timeout
	_check(heroe.get("estados").locomocion == "run", "acercarse corriendo es run")
	_check(cuerpo.get("_anim") == "run_fijado", "acercarse corriendo usa run_fijado")
	Input.action_release("correr")

	# Con objetivo fijado, desplazarse de lado usa el strafe real y el
	# personaje sigue mirando al objetivo (no gira con el clip).
	_mover(Vector2.DOWN)
	await create_timer(0.5).timeout
	_check(cuerpo.get("_anim") == "walk_right", "lado derecho andando usa walk_right")
	_check(_mira_al_enemigo(heroe, enemigo), "andando de lado sigue mirando al enemigo")
	_mover(Vector2.UP)
	await create_timer(0.5).timeout
	_check(cuerpo.get("_anim") == "walk_left", "lado izquierdo andando usa walk_left")
	_check(_mira_al_enemigo(heroe, enemigo), "el otro lado también mira al enemigo")

	# Los mismos lados, pero corriendo: con foco se usan los strafes frontales
	# (Great Sword Strafe), nunca run_left/run_right que giran el cuerpo.
	_mover(Vector2.DOWN)
	Input.action_press("correr")
	await create_timer(0.5).timeout
	_check(cuerpo.get("_anim") == "walk_right", "lado derecho corriendo usa walk_right")
	_check(not cuerpo.get("_anim") in ["run_left", "run_right"],
		"correr de lado con foco no usa los strafes que giran el cuerpo")
	_check(_mira_al_enemigo(heroe, enemigo), "corriendo de lado sigue mirando al enemigo")
	_mover(Vector2.UP)
	await create_timer(0.5).timeout
	_check(cuerpo.get("_anim") == "walk_left", "lado izquierdo corriendo usa walk_left")
	_check(_mira_al_enemigo(heroe, enemigo), "corriendo al otro lado también mira al enemigo")
	Input.action_release("correr")

	# Sin objetivo, los clips Unarmed sí quedan disponibles. Se comprueba la
	# elección directa (sin dejar que Movimiento gire la mirada hacia la
	# entrada), que es lo que ocurriría con una referencia distinta del foco.
	var fisica := heroe.is_physics_processing()
	heroe.set_physics_process(false)
	heroe.objetivo.soltar()
	mov.encarar(PI / 2.0)   # mira al este
	_mover(Vector2.UP)
	await process_frame
	var variante: String = heroe.get("animacion")._variante_locomocion("run")
	_check(variante == "run_left", "sin objetivo correr a la izquierda usa run_left")
	_mover(Vector2.DOWN)
	await process_frame
	_check(heroe.get("animacion")._variante_locomocion("run") == "run_right",
		"sin objetivo correr a la derecha usa run_right")
	_mover(Vector2.RIGHT)
	await process_frame
	_check(heroe.get("animacion")._variante_locomocion("run") == "run",
		"sin objetivo correr hacia delante usa run")
	_mover(Vector2.LEFT)
	await process_frame
	_check(heroe.get("animacion")._variante_locomocion("run") == "run_back",
		"sin objetivo correr hacia atrás usa run_back")
	_check(heroe.defensa.clip_bloqueo(Vector2.UP) == "defense_walk_left",
		"sin objetivo la guardia lateral usa defense_walk_left")
	_mover(Vector2.ZERO)
	heroe.set_physics_process(fisica)

	print("locomocion_direccional: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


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
