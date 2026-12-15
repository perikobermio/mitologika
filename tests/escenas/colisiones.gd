extends SceneTree
## Fase 1.4 (colisiones): comprueba que
##  - héroe y enemigo están en sus capas y los pies van a su escala;
##  - andando, el héroe no atraviesa al enemigo;
##  - rodando, tampoco lo atraviesa;
##  - contra un muro en diagonal se para en un eje y desliza por el otro;
##  - el rayo de visión no se corta con cuerpos de personajes, solo con muros.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Abade")
	var enemigo: Node2D = escena.get_node_or_null("Mundo/Warrok2")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.set("usar_perspectiva", false)

	print("capas: heroe=", heroe.collision_layer == Capas.HEROE,
		" enemigo=", enemigo.collision_layer == Capas.ENEMIGOS, " (esperado true true)")
	var pies_h: CapsuleShape2D = heroe.get_node("Pies").shape
	var pies_e: CapsuleShape2D = enemigo.get_node("Pies").shape
	print("pies: heroe ancho=", pies_h.height, " enemigo ancho=", pies_e.height,
		" (esperado 18 (héroe) y 54 (Warrok 3×))")

	# Andando hacia el enemigo: se queda pegado, sin atravesarlo.
	enemigo.global_position = Vector2(700, 420)
	heroe.global_position = Vector2(600, 420)
	_mover_stick_izquierdo(Vector2.RIGHT)
	await create_timer(1.2).timeout
	_mover_stick_izquierdo(Vector2.ZERO)
	print("andando: heroe_x=", snappedf(heroe.global_position.x, 0.1),
		" (esperado ~664 con los pies de Warrok ×3, < 700)")

	# Rodando hacia el enemigo: tampoco lo atraviesa.
	heroe.global_position = Vector2(640, 420)
	await physics_frame
	_mover_stick_izquierdo(Vector2.RIGHT)
	await physics_frame
	heroe.call("_empezar_rodar")
	await create_timer(0.7).timeout
	_mover_stick_izquierdo(Vector2.ZERO)
	print("rodando: heroe_x=", snappedf(heroe.global_position.x, 0.1),
		" (esperado < 700)")

	# Muro vertical: andando en diagonal se para en x y sigue bajando en y.
	# Con velocidad uniforme sobre el suelo, la componente vertical de pantalla
	# va a la mitad; se le da más tiempo para recorrer la misma altura.
	enemigo.global_position = Vector2(2000, 420)
	var muro := StaticBody2D.new()
	var forma := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 600)
	forma.shape = rect
	muro.add_child(forma)
	muro.position = Vector2(690, 420)
	escena.add_child(muro)
	heroe.global_position = Vector2(640, 360)
	await create_timer(0.3).timeout
	_mover_stick_izquierdo(Vector2(1, 1).normalized())
	await create_timer(1.6).timeout
	_mover_stick_izquierdo(Vector2.ZERO)
	print("muro: x=", snappedf(heroe.global_position.x, 0.1), " (esperado < 680)",
		" y_avanza=", heroe.global_position.y > 400.0, " (esperado true)")

	# Visión: el cuerpo de otro personaje no tapa; el muro sí.
	var detector: DetectorObjetivos = heroe.get("detector_objetivos")
	# (zona de la plaza sin muros entre x 560 y 720 a la altura y 420)
	muro.position = Vector2(2000, 420)
	heroe.global_position = Vector2(560, 420)
	enemigo.global_position = Vector2(720, 420)
	var otro: Node2D = load("res://scenes/abade.tscn").instantiate()
	otro.position = Vector2(640, 420)
	otro.set("definicion", enemigo.get("definicion"))
	escena.get_node("Mundo").add_child(otro)
	otro.set_physics_process(false)
	await physics_frame
	await physics_frame
	print("vision con personaje en medio=", detector.linea_vision(enemigo), " (esperado true)")
	muro.position = Vector2(690, 420)
	await physics_frame
	await physics_frame
	print("vision con muro en medio=", detector.linea_vision(enemigo), " (esperado false)")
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
