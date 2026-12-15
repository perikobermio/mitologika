extends SceneTree
## Fase 1.3 (aceleración y frenado): comprueba que
##  - al arrancar llega a la velocidad máxima en ~tiempo_aceleracion;
##  - al soltar frena hasta pararse en ~tiempo_frenado y la locomoción pasa a
##    idle solo cuando de verdad se para;
##  - la voltereta sigue teniendo su velocidad al instante.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(2000, 420)
	heroe.global_position = Vector2(600, 420)
	await create_timer(0.3).timeout
	var mov: ControladorMovimiento = heroe.get("movimiento")
	var estados: MaquinaEstados = heroe.get("estados")
	# La velocidad real máxima se escala con la profundidad del isométrico.
	var factor: float = heroe.get("animacion").get("factor_profundidad")
	var maxima: float = float(heroe.get("walk_speed")) * factor
	print("tiempos: aceleracion=", heroe.get("tiempo_aceleracion"),
		" frenado=", heroe.get("tiempo_frenado"), " factor=", snappedf(factor, 0.001))

	# Arranque: el primer frame no va a tope; a los ~0.1 s sí.
	_mover_stick_izquierdo(Vector2.RIGHT)
	await physics_frame
	await physics_frame
	var v_inicio := mov.velocidad.length()
	print("arranque: primer_frame<max=", v_inicio > 0.0 and v_inicio < maxima * 0.6,
		" (esperado true)")
	var t := await _tiempo_hasta(func(): return mov.velocidad.length() >= maxima - 0.5)
	print("llega a max en ", snappedf(t, 0.02), " s (esperado ~0.1)")

	# Frenado: al soltar sigue deslizando un poco y luego idle.
	await create_timer(0.2).timeout
	_mover_stick_izquierdo(Vector2.ZERO)
	await physics_frame
	print("al soltar: sigue_moviendo=", mov.velocidad.length() > 0.0,
		" locomocion=", estados.locomocion, " (esperado true, walk)")
	t = await _tiempo_hasta(func(): return mov.velocidad == Vector2.ZERO)
	print("se para en ", snappedf(t, 0.02), " s (esperado ~0.07) locomocion=",
		estados.locomocion, " (esperado idle)")

	# Voltereta: velocidad completa desde el primer frame. La velocidad es de
	# suelo; en pantalla se proyecta con ISO (el eje vertical se ve a la mitad).
	_mover_stick_izquierdo(Vector2.LEFT)
	await physics_frame
	heroe.call("_empezar_rodar")
	await physics_frame
	await physics_frame
	var s := ControladorMovimiento.suelo_a_pantalla(
		ControladorMovimiento.vector_de(heroe.get("_mira"))).length()
	print("voltereta instantanea=", is_equal_approx(mov.velocidad.length(),
		float(heroe.get("velocidad_voltereta")) * s), " (esperado true)")
	_mover_stick_izquierdo(Vector2.ZERO)
	quit()


## Segundos (en frames de física) hasta que se cumple la condición.
func _tiempo_hasta(condicion: Callable) -> float:
	var t := 0.0
	while not condicion.call() and t < 2.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	return t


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
