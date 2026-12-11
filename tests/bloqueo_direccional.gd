extends SceneTree
## Bloqueo direccional: la elección de clip para los pasos laterales agachados
## se prueba de forma determinista sobre `clip_bloqueo()`, sin depender de
## eventos de joystick ni de temporizadores.
##
## Con objetivo fijado los clips `Crouched Sneaking` (block_walk_left/right)
## miran hacia el movimiento y dejan al héroe de espaldas (el derecho ~180°),
## así que la guardia usa el paso frontal `block_walk`. Los laterales quedan
## disponibles cuando no hay objetivo.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	enemigo.set("sparring", false)
	enemigo.global_position = Vector2(700, 420)
	heroe.global_position = Vector2(600, 420)
	heroe.call("_fijar", enemigo)
	await process_frame

	var cuerpo = heroe.get("_cuerpo")
	var anims: Dictionary = heroe.get("animaciones_3d")
	_check(anims.get("block_walk_left", "") == "block_walk_left",
		"block_walk_left está mapeado")
	_check(anims.get("block_walk_right", "") == "block_walk_right",
		"block_walk_right está mapeado")
	_check(cuerpo.call("tiene", "block_walk_left"), "existe el clip lateral izquierdo")
	_check(cuerpo.call("tiene", "block_walk_right"), "existe el clip lateral derecho")
	_check(cuerpo.call("tiene", "block_walk"), "existe block_walk")

	# El objetivo está al este: la mirada queda al este y las entradas de
	# pantalla abajo/arriba son los laterales derecho/izquierdo. Con foco,
	# ambos caen en el paso frontal para no dar la espalda.
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	_check(heroe.defensa.clip_bloqueo(Vector2.DOWN) == "block_walk",
		"con foco, abajo en guardia usa block_walk (no gira el cuerpo)")
	_check(heroe.defensa.clip_bloqueo(Vector2.UP) == "block_walk",
		"con foco, arriba en guardia usa block_walk")
	_check(heroe.defensa.clip_bloqueo(Vector2.RIGHT) == "block_walk",
		"acercarse al objetivo usa block_walk")
	_check(heroe.defensa.clip_bloqueo(Vector2.ZERO) == "block",
		"sin entrada la guardia usa block")

	# Sin objetivo, los clips laterales nuevos sí se usan.
	heroe.objetivo.soltar()
	heroe.movimiento.encarar(PI / 2.0)   # mira al este
	_check(heroe.defensa.clip_bloqueo(Vector2.DOWN) == "block_walk_right",
		"sin objetivo, abajo en guardia usa block_walk_right")
	_check(heroe.defensa.clip_bloqueo(Vector2.UP) == "block_walk_left",
		"sin objetivo, arriba en guardia usa block_walk_left")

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
