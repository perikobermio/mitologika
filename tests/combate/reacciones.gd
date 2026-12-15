extends SceneTree
## Reacciones de combate del héroe:
##  - `block_react`, `hurt_left`, `hurt_right` e `idle_unarmed` están mapeados
##    en la definición y existen en el GLB;
##  - `_reaccion_hurt(direccion)` elige el lateral según de dónde venga el golpe
##    (izquierda, derecha o de frente) sin cambiar el estado "hurt";
##  - bloquear un golpe arranca `block_react` y, al acabar su duración, la
##    guardia vuelve a `block`;
##  - el idle ambiental entra en `idle_unarmed` en bucle a los 5 s de reposo y
##    cualquier entrada, golpe, objetivo o cambio de postura lo corta.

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
	enemigo.global_position = Vector2(2000, 420)
	heroe.global_position = Vector2(600, 420)
	await process_frame

	var cuerpo = heroe.get("_cuerpo")
	var anims: Dictionary = heroe.get("animaciones_3d")
	for clave in ["block_react", "hurt_left", "hurt_right", "idle_unarmed"]:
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

	# Idle ambiental: umbral de 5 s, entrada en `idle_unarmed` y corte.
	Input.action_release("bloquear")
	await create_timer(1.2).timeout
	var inicial: float = heroe.get("espera_idle_inicial")
	_check(is_equal_approx(inicial, 5.0), "la espera inicial del idle es de 5 s")

	# El clip existe, está mapeado y se hornea en bucle.
	var ap: AnimationPlayer = cuerpo.get("_ap")
	var clip: String = anims.get("idle_unarmed", "")
	var anim := ap.get_animation(clip) if ap and clip != "" else null
	_check(clip == "idle_unarmed", "idle_unarmed está mapeado")
	_check(anim != null and anim.loop_mode == Animation.LOOP_LINEAR,
		"idle_unarmed existe y está en bucle")

	# Reloj a mano: la física se apaga para que el controlador real no adelante
	# el contador mientras el test espera frames.
	heroe.set_physics_process(false)
	heroe.estados.forzar("")
	heroe.agachado = false
	heroe._reiniciar_reposo()
	heroe.animacion.detener_reposo()
	cuerpo.call("poner", "idle", 0)
	_check(cuerpo.call("animacion_actual") == "idle", "parte del reposo normal")

	# 4,9 s quieto todavía no dispara; al cruzar 5 s entra en idle_unarmed.
	heroe._seguir_idle_ambiental(4.9, true)
	_check(not heroe.animacion.reposo_ambiental(), "4,9 s quieto no dispara el idle")
	_check(cuerpo.call("animacion_actual") == "idle", "sin cumplir el umbral sigue en idle")
	heroe._seguir_idle_ambiental(0.2, true)
	_check(heroe.animacion.reposo_ambiental(), "a los 5 s arranca el idle ambiental")
	_check(cuerpo.call("animacion_actual") == "idle_unarmed", "reproduce idle_unarmed")

	# El reposo normal no pisa el clip ambiental aunque se pida cada frame.
	heroe.animacion.poner("idle")
	_check(cuerpo.call("animacion_actual") == "idle_unarmed",
		"poner(idle) no pisa el idle_unarmed")

	# Aunque pase de sobra la duración del clip, sigue en bucle y activo.
	heroe._seguir_idle_ambiental(999.0, true)
	_check(heroe.animacion.reposo_ambiental(), "sigue en el idle ambiental pasado el clip")
	_check(cuerpo.call("animacion_actual") == "idle_unarmed",
		"pasado el clip continúa en idle_unarmed")

	# Cualquier entrada corta el bucle y reinicia la espera de 5 s.
	heroe._seguir_idle_ambiental(0.1, false)
	_check(not heroe.animacion.reposo_ambiental(), "la entrada corta el idle ambiental")
	_check(cuerpo.call("animacion_actual") == "idle", "tras la entrada vuelve a idle")
	_check(is_equal_approx(heroe.get("_t_reposo"), 0.0), "la entrada reinicia el contador")
	heroe._seguir_idle_ambiental(4.9, true)
	_check(not heroe.animacion.reposo_ambiental(), "tras la entrada vuelven a hacer falta 5 s")
	heroe._seguir_idle_ambiental(0.2, true)
	_check(heroe.animacion.reposo_ambiental(), "tras la entrada el idle vuelve a los 5 s")

	# Un golpe también corta el bucle y reinicia la espera.
	heroe._al_recibir_dano(0.0)
	_check(not heroe.animacion.reposo_ambiental(), "el daño corta el idle ambiental")
	_check(is_equal_approx(heroe.get("_t_reposo"), 0.0), "el daño reinicia la espera")

	# Fijar objetivo y agacharse también cortan: lo decide el `quieto` real de
	# `_actualizar_control`, no solo el paso manual del reloj.
	heroe.estados.forzar("")
	heroe._reiniciar_reposo()
	heroe._seguir_idle_ambiental(inicial + 0.1, true)
	_check(heroe.animacion.reposo_ambiental(), "el idle vuelve a arrancar tras el daño")
	heroe.objetivo.fijar(enemigo)
	heroe._actualizar_control(0.1)
	_check(not heroe.animacion.reposo_ambiental(), "fijar objetivo corta el idle ambiental")
	_check(cuerpo.call("animacion_actual") == "idle", "el objetivo vuelve a idle")
	heroe.objetivo.soltar()

	heroe.animacion.empezar_reposo_ambiental()
	heroe.agachado = true
	heroe._actualizar_control(0.1)
	_check(not heroe.animacion.reposo_ambiental(), "agachado corta el idle ambiental")
	_check(cuerpo.call("animacion_actual") == "crouch_idle",
		"agachado no usa idle_unarmed: vuelve a crouch_idle")
	heroe.agachado = false
	heroe.animacion.poner("idle")

	# Fallback: sin el clip, se cumple el umbral pero se queda en idle normal.
	var guardado: String = cuerpo.get("animaciones").get("idle_unarmed", "")
	cuerpo.get("animaciones").erase("idle_unarmed")
	heroe._reiniciar_reposo()
	heroe._seguir_idle_ambiental(inicial + 0.1, true)
	_check(not heroe.animacion.reposo_ambiental(), "sin idle_unarmed no entra en bucle")
	_check(cuerpo.call("animacion_actual") == "idle", "sin idle_unarmed cae a idle")
	cuerpo.get("animaciones")["idle_unarmed"] = guardado

	# Reposición para no dejar estados raros al resto de comprobaciones.
	heroe.estados.forzar("")
	heroe.animacion.poner("idle")
	heroe.set_physics_process(true)

	print("reacciones: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
