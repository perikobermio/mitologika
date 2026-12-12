extends SceneTree
## Pausa real del juego: Start/Esc abre y cierra, el árbol se detiene, el foco
## navega en ciclo, el ratón elige filas y al reanudar el héroe sigue vivo y
## sin pulsaciones acumuladas. Con la pantalla de muerte visible no se abre.

var fallos := 0
var estado: Node
var pausa: Node
var heroe: Node2D


func _initialize() -> void:
	await process_frame
	estado = root.get_node("Estado")
	var capa := root.get_node_or_null("Estado/Paneles")
	pausa = root.get_node_or_null("Estado/Paneles/Pausa")
	_check(capa != null and pausa != null, "el autoload monta Paneles/Pausa")
	if pausa == null:
		_finalizar()
		return

	_check(capa.layer >= 20, "la capa de paneles va por encima del HUD (layer >= 20)")
	_check(capa.process_mode == Node.PROCESS_MODE_ALWAYS,
		"la capa sigue procesando con el árbol pausado")
	_check(pausa.process_mode == Node.PROCESS_MODE_ALWAYS,
		"el panel sigue procesando con el árbol pausado")
	_check(not pausa.esta_abierto(), "la pausa arranca cerrada")
	_check(_tiene_tecla("pausa", KEY_ESCAPE),
		"la acción pausa incluye Esc")
	_check(_tiene_boton("pausa", JOY_BUTTON_START),
		"la acción pausa incluye el botón Start")
	_check(pausa.texto_opcion(0) == "Reanudar"
		and pausa.texto_opcion(1) == "Salir del juego",
		"el menú tiene exactamente Reanudar y Salir del juego")

	# Esta prueba verifica la señal de salida sin cerrar el proceso de test.
	pausa.salir_cierra_aplicacion = false

	await _probar_apertura_y_navegacion()
	await _probar_salida_por_raton()
	await _probar_muerte()
	await _probar_start()
	await _probar_heroe()
	await _probar_sin_huerfanos()

	paused = false
	_finalizar()


func _probar_apertura_y_navegacion() -> void:
	estado.ps = estado.ps_max
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(paused, "Esc pausa el árbol")
	_check(pausa.esta_abierto(), "Esc abre la pausa")
	_check(pausa.indice_seleccionado() == 0, "al abrir el foco cae en Reanudar")
	_check(pausa.id_seleccionado() == "reanudar", "la fila enfocada es reanudar")

	await _pulsar_tecla(KEY_DOWN)
	_check(pausa.id_seleccionado() == "salir", "abajo lleva a Salir del juego")
	await _pulsar_tecla(KEY_DOWN)
	_check(pausa.id_seleccionado() == "reanudar", "la navegación es cíclica")
	await _pulsar_tecla(KEY_UP)
	_check(pausa.id_seleccionado() == "salir", "arriba vuelve a Salir del juego")
	await _pulsar_tecla(KEY_UP)
	_check(pausa.id_seleccionado() == "reanudar", "arriba cierra el ciclo")

	# Ratón: posarse sobre una fila mueve el foco.
	var raton := InputEventMouseMotion.new()
	raton.position = pausa.rect_fila(1).get_center()
	pausa._gui_input(raton)
	_check(pausa.id_seleccionado() == "salir", "el ratón mueve el foco a la fila")

	# Cerrar con Esc: la entrada se marca como manejada y no se reejecuta.
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(not paused, "Esc de nuevo reanuda el árbol")
	_check(not pausa.esta_abierto(), "Esc de nuevo cierra la pausa")


func _probar_salida_por_raton() -> void:
	var pidio_salir := [false]
	pausa.salir.connect(func(): pidio_salir[0] = true)
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = pausa.rect_fila(1).get_center()
	pausa._gui_input(clic)
	await _esperar_transicion()
	_check(pidio_salir[0], "Salir del juego emite su señal")
	_check(not paused, "Salir despausa antes de decidir")
	_check(not pausa.esta_abierto(), "Salir cierra el panel")


func _probar_muerte() -> void:
	estado.ps = 0.0
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(not pausa.esta_abierto(), "con el héroe muerto no se abre la pausa")
	_check(not paused, "la muerte no deja el árbol pausado")
	estado.ps = estado.ps_max
	estado.cambio.emit()
	await process_frame


func _probar_start() -> void:
	await _pulsar_boton(JOY_BUTTON_START)
	await _esperar_transicion()
	_check(paused and pausa.esta_abierto(),
		"Start abre la pausa")

	# Enter acepta la opción enfocada (Reanudar).
	var reanudo := [false]
	pausa.reanudar.connect(func(): reanudo[0] = true)
	await _pulsar_tecla(KEY_ENTER)
	await _esperar_transicion()
	_check(reanudo[0], "Reanudar emite su señal")
	_check(not paused, "Reanudar despausa el árbol")
	_check(not pausa.esta_abierto(), "Reanudar cierra el panel")

	await _pulsar_boton(JOY_BUTTON_START)
	await _esperar_transicion()
	_check(paused and pausa.esta_abierto(),
		"Start vuelve a abrir la pausa")
	await _pulsar_boton(JOY_BUTTON_START)
	await _esperar_transicion()
	_check(not paused and not pausa.esta_abierto(),
		"Start de nuevo la cierra")


func _probar_heroe() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	var enemigo: Node2D = escena.get_node("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(2000, 420)
	heroe.global_position = Vector2(500, 420)
	await create_timer(0.3).timeout

	# El héroe se mueve antes de pausar.
	var origen := heroe.global_position
	Input.action_press("mando_derecha", 1.0)
	await create_timer(0.3).timeout
	_check(heroe.global_position.distance_to(origen) > 4.0,
		"el héroe se mueve antes de pausar")
	Input.action_release("mando_derecha")
	await create_timer(0.1).timeout

	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	var congelado := heroe.global_position
	await create_timer(0.35).timeout
	_check(heroe.global_position.is_equal_approx(congelado),
		"con la pausa abierta el héroe no se mueve")
	_check(not heroe.get("estados").muerto, "el héroe sigue vivo al pausar")
	_check(pausa._heroe_muerto() == false, "la pausa no confunde vida con muerte")

	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(not paused, "al reanudar se levanta la pausa")
	_check(not heroe.get("estados").muerto, "el héroe sigue vivo al reanudar")

	# Sin pulsaciones acumuladas: tras reanudar no hay ataque ni voltereta.
	var buffer = heroe.get("buffer")
	_check(buffer == null or not buffer.hay(),
		"al reanudar no queda una pulsación en el buffer")

	var reanudado := heroe.global_position
	Input.action_press("mando_derecha", 1.0)
	await create_timer(0.3).timeout
	_check(heroe.global_position.distance_to(reanudado) > 4.0,
		"el héroe vuelve a moverse al reanudar")
	Input.action_release("mando_derecha")
	await create_timer(0.1).timeout


func _probar_sin_huerfanos() -> void:
	var antes := _contar_nodos(pausa)
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(_contar_nodos(pausa) == antes,
		"abrir y cerrar no deja nodos nuevos colgados")
	_check(not pausa.esta_abierto(), "el panel queda cerrado")
	_check(not paused, "el árbol queda despausado")


func _pulsar_tecla(tecla: int) -> void:
	_enviar_tecla(tecla, true)
	await process_frame
	_enviar_tecla(tecla, false)
	await process_frame


func _enviar_tecla(tecla: int, pulsada: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = tecla
	ev.physical_keycode = tecla
	ev.pressed = pulsada
	Input.parse_input_event(ev)


func _pulsar_boton(boton: int) -> void:
	_enviar_boton(boton, true)
	await process_frame
	_enviar_boton(boton, false)
	await process_frame


func _enviar_boton(boton: int, pulsado: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = boton
	ev.pressed = pulsado
	Input.parse_input_event(ev)


func _esperar_transicion() -> void:
	await create_timer(pausa.estilo.duracion_transicion + 0.06).timeout


func _tiene_tecla(accion: String, tecla: int) -> bool:
	for ev in InputMap.action_get_events(accion):
		if ev is InputEventKey and ev.physical_keycode == tecla:
			return true
	return false


func _tiene_boton(accion: String, boton: int) -> bool:
	for ev in InputMap.action_get_events(accion):
		if ev is InputEventJoypadButton and ev.button_index == boton:
			return true
	return false


func _contar_nodos(nodo: Node) -> int:
	var total := 0
	for hijo in nodo.get_children():
		total += 1 + _contar_nodos(hijo)
	return total


func _finalizar() -> void:
	paused = false
	print("paneles_pausa: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
