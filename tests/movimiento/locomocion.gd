extends SceneTree
## Fase 2.1 (idle, caminar y correr): comprueba que
##  - quieto está en idle; el ritmo del ciclo de andar sigue a la velocidad
##    real (lento al arrancar, normal a velocidad máxima);
##  - correr depende de la velocidad: al soltar desde la carrera pasa por
##    walk antes de idle;
##  - si el modelo trae una acción "idle", se usa sola sin tocar la definición.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Artzai")
	var enemigo: Node2D = EscenaPrueba.warrok_movil(escena)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(2000, 420)
	heroe.global_position = Vector2(500, 420)
	var cuerpo = heroe.get("_cuerpo")
	var ap: AnimationPlayer = cuerpo.get("_ap")
	var estados: MaquinaEstados = heroe.get("estados")
	await create_timer(0.3).timeout
	print("quieto: anim=", cuerpo.animacion_actual(), " (esperado idle)")

	# Arranque: el ciclo de andar empieza lento y llega a ritmo normal.
	_mover_stick_izquierdo(Vector2.RIGHT)
	await physics_frame
	await physics_frame
	var ritmo_inicio: float = cuerpo.ritmo_actual()
	await create_timer(0.3).timeout
	print("andar: anim=", cuerpo.animacion_actual(), " ritmo_inicio<1=", ritmo_inicio < 0.9,
		" ritmo_tope=", snappedf(cuerpo.ritmo_actual(), 0.01), " (esperado walk, true, 1)")

	# Correr y soltar: run -> walk -> idle según la velocidad real.
	Input.action_press("correr")
	await create_timer(0.4).timeout
	print("correr: locomocion=", estados.locomocion, " (esperado run)")
	Input.action_release("correr")
	_mover_stick_izquierdo(Vector2.ZERO)
	var secuencia: Array[String] = [estados.locomocion]
	for i in 30:
		await physics_frame
		if estados.locomocion != secuencia[-1]:
			secuencia.append(estados.locomocion)
	print("al soltar: ", secuencia, " (esperado [run, walk, idle])")

	# Idle de Blender: si el modelo trae "idle", se detecta sin tocar la
	# definición. (Aquí se simula añadiendo una acción vacía con ese nombre.)
	var def_antes: String = str(heroe.get("animaciones_3d").get("idle", ""))
	cuerpo.animaciones = cuerpo.animaciones.duplicate()
	cuerpo.animaciones["idle"] = ""
	var falsa := Animation.new()
	falsa.length = 1.0
	ap.get_animation_library("").add_animation("idle", falsa)
	cuerpo._detectar_idle()
	print("idle detectado=", cuerpo.animaciones["idle"], " tiene=", cuerpo.tiene("idle"),
		" definicion_intacta=", str(heroe.get("animaciones_3d").get("idle", "")) == def_antes,
		" (esperado idle, true, true)")
	quit()


func _mover_stick_izquierdo(direccion: Vector2) -> void:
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
