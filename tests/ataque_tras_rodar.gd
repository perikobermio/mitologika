extends SceneTree
## Comprueba que, si se pulsa ataque durante la voltereta, al terminar de rodar
## el héroe ataca en la misma dirección, con estela y con fase de reposo.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(800, 420)
	heroe.call("_fijar", enemigo)
	await process_frame

	_mover_stick_izquierdo(Vector2.LEFT)
	await process_frame
	heroe.call("_empezar_rodar")
	await create_timer(0.10).timeout
	Input.action_press("atacar")
	await process_frame
	Input.action_release("atacar")

	await create_timer(0.40).timeout
	var cuerpo = heroe.get("_cuerpo")
	var datos: Dictionary = cuerpo._ataque_datos
	print("ataque tras rodar: accion=", heroe.get("_accion"),
		" indice=", heroe.get("_ataque_actual"),
		" mira=", snappedf(heroe.get("_mira"), 0.01),
		" (esperado attack, 1, ~-1.57)")
	print("reposo=", snappedf(datos.get("reposo", 0.0), 0.001),
		" total=", snappedf(datos.get("total", 0.0), 0.001))
	await create_timer(0.15).timeout
	print("estela visible=", cuerpo._estela_actual != null and cuerpo._estela_actual.visible)
	await create_timer(0.50).timeout
	print("tras el ataque: accion=", heroe.get("_accion"),
		" mira=", snappedf(heroe.get("_mira"), 0.01), " (esperado libre, ~1.57)")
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
