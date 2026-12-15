extends SceneTree
## Fase 1.2 (orientación del personaje): comprueba que
##  - la mirada lógica gira a `giro` grados/s y el modelo 3D la copia;
##  - al empezar una acción completa el giro al instante;
##  - con objetivo fijado mira al enemigo y, durante la voltereta, no gira.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(1400, 420)
	var mov: ControladorMovimiento = heroe.get("movimiento")
	var cuerpo = heroe.get("_cuerpo")
	mov.encarar(PI)   # mirando al sur

	# Giro gradual: hacia el norte (180°) no llega en un frame.
	_mover_stick_izquierdo(Vector2.UP)
	await physics_frame
	await physics_frame
	print("girando: a_medias=", absf(mov.mira) > 0.2 and absf(mov.mira) < PI - 0.05,
		" (esperado true)")
	print("modelo=logica: ", is_equal_approx(float(cuerpo.get("_yaw")),
		atan2(sin(mov.mira), -cos(mov.mira))), " (esperado true)")
	await create_timer(0.3).timeout
	print("tras girar: mira=", snappedf(mov.mira, 0.01), " (esperado 0)")

	# Al empezar una acción el giro se completa al instante.
	_mover_stick_izquierdo(Vector2.ZERO)
	mov.encarar(PI)
	await physics_frame
	_mover_stick_izquierdo(Vector2.RIGHT)
	await physics_frame
	heroe.call("_empezar_rodar")
	print("rodar encara: mira=", snappedf(mov.mira, 0.01), " (esperado 1.57)")
	await _esperar_libre(heroe)
	_mover_stick_izquierdo(Vector2.ZERO)

	# Con objetivo fijado mira al enemigo; durante la voltereta conserva la
	# dirección de la rodada.
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(600, 200)   # al norte
	heroe.call("_fijar", enemigo)
	await physics_frame
	print("fijado: mira=", snappedf(mov.mira, 0.01), " (esperado 0)")
	_mover_stick_izquierdo(Vector2.DOWN)
	await physics_frame
	heroe.call("_empezar_rodar")
	await create_timer(0.15).timeout
	print("rodando fijado: mira=", snappedf(mov.mira, 0.01), " (esperado 3.14)")
	_mover_stick_izquierdo(Vector2.ZERO)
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


func _esperar_libre(heroe: Node) -> void:
	var t := 0.0
	while heroe.get("_accion") != "" and t < 3.0:
		await create_timer(0.05).timeout
		t += 0.05
