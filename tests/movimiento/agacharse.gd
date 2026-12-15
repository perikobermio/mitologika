extends SceneTree
## Agacharse (toggle cuadrado / Ctrl):
##  - la acción está en el mando (cuadrado) y el teclado (Ctrl);
##  - alterna `Personaje.agachado` y reproduce crouch_idle;
##  - con y sin objetivo fijado usa crouch_walk/crouch_walk_back/laterales;
##  - agachado NO reduce daño (solo la guardia reduce);
##  - la guardia manda mientras L1 está pulsado y, al soltar, vuelve a crouch;
##  - el rayo (L2/C) sigue funcionando estando agachado.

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
	enemigo.global_position = Vector2(900, 420)
	heroe.global_position = Vector2(600, 420)
	await process_frame

	var est = heroe.get("estados")
	var mov = heroe.get("movimiento")
	var cuerpo = heroe.get("_cuerpo")

	# Entradas: cuadrado/Ctrl para agacharse y L2/C para el rayo.
	_check(_tiene_boton("agacharse", JOY_BUTTON_X), "agacharse está en cuadrado")
	_check(_tiene_tecla("agacharse", KEY_CTRL), "agacharse está en Ctrl")
	_check(_tiene_eje("rayo", JOY_AXIS_TRIGGER_LEFT), "rayo está en L2")
	_check(_tiene_tecla("rayo", KEY_C), "rayo sigue en C")
	_check(not _tiene_boton("rayo", JOY_BUTTON_X), "rayo ya no ocupa cuadrado")
	_check(_tiene_boton("pocima", JOY_BUTTON_DPAD_UP), "poción está en la cruceta arriba")
	_check(not _tiene_boton("pocima", JOY_BUTTON_Y), "triángulo queda libre para poción")
	_check(not _tiene_boton("mando_arriba", JOY_BUTTON_DPAD_UP),
		"la cruceta ya no mueve (sin duplicar poción)")

	# Toggle y reposo agachado.
	await _alternar_agachado()
	_check(heroe.get("agachado") == true, "el toggle activa agachado")
	_check(cuerpo.get("_anim") == "crouch_idle", "parado agachado usa crouch_idle")

	# Sin objetivo: mirada al este. Como el personaje gira hacia la entrada
	# cuando no hay foco, para probar los clips de atrás/lados se fija la
	# mirada y se desactiva la física (igual que en locomocion_direccional).
	var fisica: bool = heroe.is_physics_processing()
	heroe.set_physics_process(false)
	heroe.objetivo.soltar()
	mov.encarar(PI / 2.0)
	await process_frame
	_check(await _variante_agachada(heroe, cuerpo, Vector2.RIGHT) == "crouch_walk",
		"sin foco, delante usa crouch_walk")
	_check(await _variante_agachada(heroe, cuerpo, Vector2.LEFT) == "crouch_walk_back",
		"sin foco, atrás usa crouch_walk_back")
	_check(await _variante_agachada(heroe, cuerpo, Vector2.DOWN) == "crouch_walk_right",
		"sin foco, derecha usa crouch_walk_right")
	_check(await _variante_agachada(heroe, cuerpo, Vector2.UP) == "crouch_walk_left",
		"sin foco, izquierda usa crouch_walk_left")
	heroe.set_physics_process(fisica)
	_mover(Vector2.ZERO)
	mov.encarar(PI / 2.0)
	await create_timer(0.4).timeout
	_check(cuerpo.get("_anim") == "crouch_idle", "sin foco, parado vuelve a crouch_idle")

	# Con objetivo fijado: la dirección se mide respecto a la mirada.
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(700, 420)
	heroe.call("_fijar", enemigo)
	await process_frame
	mov.encarar(mov.angulo_hacia(enemigo.global_position))
	await process_frame
	_mover(Vector2.RIGHT)
	await create_timer(0.35).timeout
	_check(cuerpo.get("_anim") == "crouch_walk", "con foco, delante usa crouch_walk")
	_mover(Vector2.LEFT)
	await create_timer(0.35).timeout
	_check(cuerpo.get("_anim") == "crouch_walk_back", "con foco, atrás usa crouch_walk_back")
	_mover(Vector2.DOWN)
	await create_timer(0.35).timeout
	_check(cuerpo.get("_anim") == "crouch_walk_right", "con foco, derecha usa crouch_walk_right")
	_mover(Vector2.UP)
	await create_timer(0.35).timeout
	_check(cuerpo.get("_anim") == "crouch_walk_left", "con foco, izquierda usa crouch_walk_left")
	_mover(Vector2.ZERO)
	await create_timer(0.6).timeout
	heroe.objetivo.soltar()

	# Agachado no amortigua: la reducción es exclusiva del estado block.
	est.forzar("")
	var sin_guardia: float = heroe.defensa.amortiguar(10.0, null)
	_check(is_equal_approx(sin_guardia, 10.0), "agachado no reduce el daño")
	est.forzar("block")
	var con_guardia: float = heroe.defensa.amortiguar(10.0, null)
	_check(is_equal_approx(con_guardia, 2.0), "la guardia sigue reduciendo al 20 %")
	est.forzar("")
	heroe.movimiento.parar_retroceso()
	heroe.animacion.poner("idle")
	await create_timer(0.2).timeout
	_check(cuerpo.get("_anim") == "crouch_idle", "tras la prueba de daño sigue en crouch")

	# Guardia sobre crouch: manda mientras L1; al soltar vuelve a crouch.
	Input.action_press("bloquear")
	await create_timer(0.25).timeout
	_check(est.accion == "block", "la guardia entra desde crouch")
	_check(heroe.get("agachado") == true, "la guardia conserva agachado")
	Input.action_release("bloquear")
	await create_timer(0.15).timeout
	_check(est.accion != "levantarse", "soltar la guardia agachado no usa levantarse")
	await create_timer(0.5).timeout
	_check(cuerpo.get("_anim") == "crouch_idle", "al soltar la guardia vuelve a crouch_idle")

	# El rayo sigue disponible agachado (L2/C): carga y cancela sin mantener.
	var magia_antes: bool = heroe.get("_magia_activa")
	Input.action_press("rayo")
	await create_timer(0.15).timeout
	_check(heroe.get("_magia_activa") == true, "el rayo se carga estando agachado")
	Input.action_release("rayo")
	await create_timer(0.25).timeout
	_check(heroe.get("_magia_activa") == false, "un toque corto de rayo se cancela")
	_check(magia_antes == false, "el rayo no estaba activo antes de la prueba")

	await _alternar_agachado()
	_check(heroe.get("agachado") == false, "el toggle devuelve a de pie")
	await create_timer(0.2).timeout
	_check(cuerpo.get("_anim") == "idle", "de pie vuelve a idle")

	_mover(Vector2.ZERO)
	print("agacharse: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _tiene_boton(accion: String, boton: int) -> bool:
	for ev in InputMap.action_get_events(accion):
		if ev is InputEventJoypadButton and ev.button_index == boton:
			return true
	return false


func _tiene_tecla(accion: String, tecla: int) -> bool:
	for ev in InputMap.action_get_events(accion):
		if ev is InputEventKey and ev.physical_keycode == tecla:
			return true
	return false


func _tiene_eje(accion: String, eje: int) -> bool:
	for ev in InputMap.action_get_events(accion):
		if ev is InputEventJoypadMotion and ev.axis == eje:
			return true
	return false


func _alternar_agachado() -> void:
	Input.action_press("agacharse")
	await create_timer(0.06).timeout
	Input.action_release("agacharse")
	await create_timer(0.06).timeout


## Elige la variante de marcha agachada para una entrada sin dejar que la
## física gire la mirada hacia el movimiento. Devuelve el clip real del cuerpo.
func _variante_agachada(heroe: Node, cuerpo: Node, direccion: Vector2) -> String:
	_mover(direccion)
	await process_frame
	heroe.animacion.poner("idle")
	heroe.animacion.poner("walk")
	return cuerpo.get("_anim")


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)


## Entrada de stick izquierdo por eventos, como el resto de tests: evita
## depender del estado de las acciones y de mandos conectados.
func _mover(direccion: Vector2) -> void:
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
