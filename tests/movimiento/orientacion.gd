extends SceneTree
## Fase 1.2 (orientación del personaje): comprueba que
##  - la mirada lógica gira a `giro` grados/s y el modelo 3D la copia;
##  - con objetivo fijado mira al enemigo.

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

	# Con objetivo fijado mira al enemigo.
	_mover_stick_izquierdo(Vector2.ZERO)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(600, 200)   # al norte
	heroe.call("_fijar", enemigo)
	await create_timer(0.3).timeout
	print("fijado: mira=", snappedf(mov.mira, 0.01), " (esperado 0)")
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
