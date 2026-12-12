extends SceneTree
## Reacciones de combate del héroe:
##  - `block_react`, `hurt_left`, `hurt_right` e `idle_look_1/2` están mapeados
##    en la definición y existen en el GLB;
##  - `_reaccion_hurt(direccion)` elige el lateral según de dónde venga el golpe
##    (izquierda, derecha o de frente) sin cambiar el estado "hurt";
##  - bloquear un golpe arranca `block_react` y, al acabar su duración, la
##    guardia vuelve a `block`.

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
	enemigo.global_position = Vector2(2000, 420)
	heroe.global_position = Vector2(600, 420)
	await process_frame

	var cuerpo = heroe.get("_cuerpo")
	var anims: Dictionary = heroe.get("animaciones_3d")
	for clave in ["block_react", "hurt_left", "hurt_right", "idle_look_1", "idle_look_2"]:
		_check(anims.get(clave, "") == clave, "%s está mapeado" % clave)
		_check(cuerpo.call("tiene", clave), "existe el clip %s" % clave)

	# Reacción direccional al daño: izquierda, derecha y de frente.
	var reacciones := [
		[-1.0, "hurt_left", "golpe desde la izquierda"],
		[1.0, "hurt_right", "golpe desde la derecha"],
		[0.0, "hurt", "golpe de frente"],
	]
	for caso in reacciones:
		heroe.estados.forzar("")
		heroe.call("_reaccion_hurt", caso[0])
		_check(heroe.estados.accion == "hurt",
			"%s mantiene el estado hurt" % caso[2])
		_check(cuerpo.call("animacion_actual") == caso[1],
			"%s reproduce %s" % [caso[2], caso[1]])

	# Reacción al golpe bloqueado: se reproduce block_react y la guardia espera.
	heroe.estados.forzar("")
	cuerpo.call("poner", "idle", 0)
	Input.action_press("bloquear")
	await create_timer(0.1).timeout
	heroe.call("_empezar_accion", "block")
	await create_timer(0.1).timeout
	_check(heroe.estados.accion == "block", "se entra en guardia")
	heroe.defensa.amortiguar(10.0, null)
	_check(heroe.defensa.t_reaccion > 0.0, "amortiguar arranca t_reaccion")
	_check(cuerpo.call("animacion_actual") == "block_react",
		"amortiguar reproduce block_react")

	var dur: float = heroe.animacion.duracion("block_react")
	await create_timer(maxf(dur, 0.0) + 0.6).timeout
	_check(heroe.defensa.t_reaccion == 0.0, "la reacción termina")
	_check(heroe.estados.accion == "block", "sigue en guardia tras la reacción")
	_check(cuerpo.call("animacion_actual") in ["block", "defense_walk"],
		"vuelve al clip de guardia tras la reacción")

	# Idle ambiental: mirar alrededor una vez y volver al reposo.
	Input.action_release("bloquear")
	await create_timer(1.2).timeout
	heroe.animacion.mirar_alrededor("idle_look_1")
	await process_frame
	_check(cuerpo.call("animacion_actual") == "idle_look_1",
		"mirar_alrededor reproduce idle_look_1")
	# Se fuerza el final del clip para no esperar sus ~11 s reales.
	heroe.animacion.seguir_reposo(999.0)
	await process_frame
	_check(cuerpo.call("animacion_actual") == "idle",
		"al acabar el idle ambiental vuelve a idle")

	print("reacciones: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
