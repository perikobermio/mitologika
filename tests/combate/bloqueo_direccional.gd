extends SceneTree
## Bloqueo direccional: la elección de clip para los pasos de guardia se prueba
## de forma determinista sobre `clip_bloqueo()`, sin depender de eventos de
## joystick ni de temporizadores.
##
## Los cuatro clips de guardia son compuestos: torso/hacha de `Standing Block
## Idle` y piernas del paso correspondiente. Miran ya en la dirección de la
## mirada, así que la guardia usa el lateral/atrás correcto también con
## objetivo fijado.
##
##   delante      -> defense_walk
##   atrás        -> defense_walk_back
##   derecha      -> defense_walk_right
##   izquierda    -> defense_walk_left
##   sin entrada  -> block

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
	await process_frame

	var cuerpo = heroe.get("_cuerpo")
	var anims: Dictionary = heroe.get("animaciones_3d")
	for clave in ["defense_walk", "defense_walk_back", "defense_walk_left", "defense_walk_right"]:
		_check(anims.get(clave, "") == clave, "%s está mapeado" % clave)
		_check(cuerpo.call("tiene", clave), "existe el clip %s" % clave)

	# El objetivo está al este: la mirada queda al este. Con foco, la entrada se
	# mide respecto a esa mirada y los cuatro clips ya encaran al enemigo.
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	_check(heroe.defensa.clip_bloqueo(Vector2.DOWN) == "defense_walk_right",
		"con foco, abajo en guardia usa defense_walk_right")
	_check(heroe.defensa.clip_bloqueo(Vector2.UP) == "defense_walk_left",
		"con foco, arriba en guardia usa defense_walk_left")
	_check(heroe.defensa.clip_bloqueo(Vector2.RIGHT) == "defense_walk",
		"acercarse al objetivo usa defense_walk")
	_check(heroe.defensa.clip_bloqueo(Vector2.LEFT) == "defense_walk_back",
		"alejarse del objetivo usa defense_walk_back")
	_check(heroe.defensa.clip_bloqueo(Vector2.ZERO) == "block",
		"sin entrada la guardia usa block")

	# Sin objetivo, la mirada la fija el personaje y los laterales siguen igual.
	heroe.objetivo.soltar()
	heroe.movimiento.encarar(PI / 2.0)   # mira al este
	_check(heroe.defensa.clip_bloqueo(Vector2.DOWN) == "defense_walk_right",
		"sin objetivo, abajo en guardia usa defense_walk_right")
	_check(heroe.defensa.clip_bloqueo(Vector2.UP) == "defense_walk_left",
		"sin objetivo, arriba en guardia usa defense_walk_left")
	_check(heroe.defensa.clip_bloqueo(Vector2.LEFT) == "defense_walk_back",
		"sin objetivo, alejarse de la mirada usa defense_walk_back")

	# La mirada no se modifica al elegir el clip lateral.
	heroe.call("_fijar", enemigo)
	var mira_antes: float = heroe.get("_mira")
	heroe.defensa.clip_bloqueo(Vector2.DOWN)
	_check(is_equal_approx(heroe.get("_mira"), mira_antes),
		"elegir el paso lateral no gira al personaje")

	print("bloqueo_direccional: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
