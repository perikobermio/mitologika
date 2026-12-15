extends SceneTree
## Comprueba que la voltereta se dirige con el stick izquierdo aunque haya un
## enemigo fijado: al rodar a la izquierda el héroe se desplaza a la izquierda
## y, al terminar, vuelve a mirar al objetivo.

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
	enemigo.global_position = Vector2(800, 420)
	heroe.call("_fijar", enemigo)
	await process_frame
	print("fijado: mira=", snappedf(heroe.get("_mira"), 0.01), " (esperado ~1.57)")

	_mover_stick_izquierdo(Vector2.LEFT)
	await process_frame
	heroe.call("_empezar_rodar")
	await create_timer(0.20).timeout
	print("rodar izquierda: dx=", snappedf(heroe.global_position.x - 600.0, 0.1),
		" mira_durante=", snappedf(heroe.get("_mira"), 0.01),
		" (esperado dx<0, mira ~-1.57)")
	await _esperar_libre(heroe)
	# Vuelve a mirar al objetivo girando a `giro` grados/s (180° a 900°/s
	# son 0.2 s), igual que el modelo: se espera a que complete el giro.
	await create_timer(0.3).timeout
	print("tras rodar: mira=", snappedf(heroe.get("_mira"), 0.01),
		" (esperado ~1.57)")

	heroe.global_position = Vector2(600, 420)
	_mover_stick_izquierdo(Vector2.DOWN)
	await process_frame
	heroe.call("_empezar_rodar")
	await create_timer(0.20).timeout
	print("rodar abajo: dy=", snappedf(heroe.global_position.y - 420.0, 0.1),
		" (esperado dy>0)")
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
