extends SceneTree
## Pausa real del juego: Start/Esc abre y cierra, el árbol se detiene, el foco
## navega en ciclo, el ratón elige filas y al reanudar el héroe sigue vivo y
## sin pulsaciones acumuladas. Con la pantalla de muerte visible no se abre.

var fallos := 0
var estado: Node
var pausa: Node
var heroe: Node2D
var _salidas := [0]
var _reanudares := [0]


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

	# En este proyecto la cruz/X es JOY_BUTTON_A; el cuadrado es JOY_BUTTON_X.
	_check(_tiene_boton("panel_aceptar", JOY_BUTTON_A),
		"panel_aceptar usa la cruz/X (JOY_BUTTON_A)")
	_check(not _tiene_boton("panel_aceptar", JOY_BUTTON_X),
		"panel_aceptar no usa el cuadrado (JOY_BUTTON_X)")
	_check(_tiene_tecla("panel_aceptar", KEY_ENTER)
		and _tiene_tecla("panel_aceptar", KEY_SPACE),
		"panel_aceptar también acepta Enter y Espacio")
	_check(_tiene_boton("panel_cancelar", JOY_BUTTON_B),
		"panel_cancelar usa el círculo (JOY_BUTTON_B)")
	_check(_tiene_tecla("panel_cancelar", KEY_ESCAPE),
		"panel_cancelar también acepta Esc")

	var modal := _modal()
	_check(modal != null and not modal.esta_abierto(),
		"la modal de salida existe y arranca cerrada")
	if modal:
		_check(not modal.usar_velo,
			"la modal no apila un segundo velo a pantalla completa")
		_check(modal.refuerzo_fondo > 0.0,
			"la modal refuerza su propio fondo para tapar el panel de debajo")
		_check(modal.titulo == "SALIR DEL JUEGO",
			"la modal titula SALIR DEL JUEGO")
		_check(modal.mensaje.find("¿Seguro?") >= 0,
			"la modal avisa de que se cerrará la partida")
		_check(modal.texto_opcion(0) == "Salir"
			and modal.texto_opcion(1) == "Cancelar",
			"la modal ofrece Salir y Cancelar")

	var logo := pausa.get_node_or_null("Logo")
	_check(logo != null and pausa.cabecera == logo,
		"la pausa monta el logo como cabecera")
	if logo:
		_check(logo.texto == "MITOLOGIKA", "el logo escribe MITOLOGIKA")
		_check(logo.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"el logo no captura el ratón")
		_check(not logo.is_visible_in_tree(),
			"el logo arranca oculto con la pausa cerrada")

	# Esta prueba verifica la señal de salida sin cerrar el proceso de test.
	pausa.salir_cierra_aplicacion = false
	pausa.salir.connect(func(): _salidas[0] += 1)
	pausa.reanudar.connect(func(): _reanudares[0] += 1)

	await _probar_apertura_y_navegacion()
	await _probar_modal_por_raton()
	await _probar_x_y_circulo()
	await _probar_muerte()
	await _probar_start()
	await _probar_heroe()
	await _probar_reanudar_sin_ataque()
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

	var logo := pausa.get_node("Logo")
	_check(logo.is_visible_in_tree(), "el logo se ve al abrir la pausa")
	var caja_logo: Rect2 = logo.get_rect()
	var caja_panel: Rect2 = pausa.rect_panel()
	_check(caja_panel.encloses(caja_logo), "el logo queda dentro del panel")
	_check(caja_logo.size.y > 0.0
		and caja_logo.end.y <= pausa.rect_fila(0).position.y,
		"el logo no tapa la primera fila")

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
	_check(not logo.is_visible_in_tree(), "el logo se oculta al cerrar la pausa")


func _probar_modal_por_raton() -> void:
	var salidas_antes: int = _salidas[0]
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = pausa.rect_fila(1).get_center()
	pausa._gui_input(clic)
	await _esperar_transicion()
	_check(_modal().esta_abierto(), "el ratón abre la modal desde Salir del juego")
	_check(pausa.esta_abierto() and paused,
		"el ratón no cierra la pausa al abrir la modal")
	_check(_salidas[0] == salidas_antes,
		"abrir la modal no emite salir")
	var logo := pausa.get_node("Logo")
	_check(not logo.is_visible_in_tree(),
		"la modal oculta el logo de la pausa")
	# Círculo vuelve a la pausa para dejar el estado limpio.
	await _pulsar_boton(JOY_BUTTON_B)
	await _esperar_transicion()
	_check(not _modal().esta_abierto() and pausa.esta_abierto(),
		"círculo cancela la modal y conserva la pausa")
	_check(logo.is_visible_in_tree(),
		"al cancelar la modal vuelve el logo de la pausa")
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()


func _probar_x_y_circulo() -> void:
	# X (cruz) activa la fila enfocada: al abrir, Reanudar.
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	var reanudares_antes: int = _reanudares[0]
	await _pulsar_boton(JOY_BUTTON_A)
	await _esperar_transicion()
	_check(_reanudares[0] == reanudares_antes + 1,
		"X activa Reanudar")
	_check(not paused and not pausa.esta_abierto(),
		"Reanudar sigue cerrando la pausa")

	# Círculo cierra la pausa sin elegir ninguna opción.
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	await _pulsar_boton(JOY_BUTTON_B)
	await _esperar_transicion()
	_check(not paused and not pausa.esta_abierto(),
		"círculo cancela y cierra la pausa")

	# X sobre Salir del juego abre la modal, no cierra la aplicación.
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	await _pulsar_tecla(KEY_DOWN)
	_check(pausa.id_seleccionado() == "salir",
		"el foco está en Salir del juego antes de abrir la modal")
	var salidas_antes: int = _salidas[0]
	await _pulsar_boton(JOY_BUTTON_A)
	await _esperar_transicion()
	_check(_modal().esta_abierto(), "X sobre Salir del juego abre la modal")
	_check(pausa.esta_abierto() and paused,
		"la pausa sigue abierta y detenida tras abrir la modal")
	_check(_salidas[0] == salidas_antes,
		"abrir la modal no emite salir")
	_check(_modal().id_seleccionado() == "salir",
		"la modal enfoca Salir (confirmación destructiva)")

	# Start no cierra la pausa mientras la modal está abierta.
	await _pulsar_boton(JOY_BUTTON_START)
	await process_frame
	_check(pausa.esta_abierto() and _modal().esta_abierto() and paused,
		"Start no responde con la modal abierta")

	# La navegación mueve la modal, no la pausa de detrás.
	var foco_pausa: String = pausa.id_seleccionado()
	await _pulsar_tecla(KEY_DOWN)
	_check(pausa.id_seleccionado() == foco_pausa,
		"la pausa no navega por detrás de la modal")
	_check(_modal().id_seleccionado() == "cancelar",
		"la modal navega a Cancelar")
	await _pulsar_tecla(KEY_UP)
	_check(_modal().id_seleccionado() == "salir",
		"la modal vuelve a Salir")

	# Círculo cancela: vuelve a la pausa con foco en Salir del juego.
	await _pulsar_boton(JOY_BUTTON_B)
	await _esperar_transicion()
	_check(not _modal().esta_abierto(), "círculo cierra la modal")
	_check(pausa.esta_abierto() and paused,
		"círculo mantiene la pausa abierta")
	_check(pausa.id_seleccionado() == "salir",
		"el foco vuelve a Salir del juego tras cancelar")
	_check(_salidas[0] == salidas_antes,
		"cancelar la modal no emite salir")

	# Esc también es panel_cancelar: cancela la modal sin cerrar la pausa.
	await _pulsar_boton(JOY_BUTTON_A)
	await _esperar_transicion()
	_check(_modal().esta_abierto(), "X reabre la modal antes de probar Esc")
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(not _modal().esta_abierto() and pausa.esta_abierto() and paused,
		"Esc también cancela la modal y conserva la pausa")
	_check(pausa.id_seleccionado() == "salir",
		"Esc devuelve el foco a Salir del juego")

	# X confirma en la modal: emite salir y cierra ambos paneles.
	await _pulsar_boton(JOY_BUTTON_A)
	await _esperar_transicion()
	_check(_modal().esta_abierto(), "X reabre la modal desde Salir")
	await _pulsar_boton(JOY_BUTTON_A)
	await _esperar_transicion()
	_check(_salidas[0] == salidas_antes + 1,
		"X en la modal confirma y emite salir una vez")
	_check(not paused, "confirmar la salida despausa el árbol")
	_check(not pausa.esta_abierto(), "confirmar cierra el panel de pausa")
	_check(not _modal().esta_abierto(), "confirmar cierra la modal")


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
	heroe = escena.get_node("Mundo/Artzai")
	var enemigo: Node2D = EscenaPrueba.warrok_movil(escena)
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


func _probar_reanudar_sin_ataque() -> void:
	var est = heroe.get("estados")
	var buffer = heroe.get("buffer")
	await _reanudar_sin_ataque(true, est, buffer)
	await _reanudar_sin_ataque(false, est, buffer)


## Regresión del bug: X y Espacio aceptan en el panel y también son `atacar`.
## Tras el despause diferido, el héroe no debe arrancar un ataque ni dejar la
## pulsación en el buffer.
func _reanudar_sin_ataque(con_x: bool, est, buffer) -> void:
	var nombre := "X" if con_x else "Espacio"
	await create_timer(0.2).timeout
	est.forzar("")
	if buffer:
		buffer.limpiar()
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(paused and pausa.esta_abierto(),
		"la pausa se abre antes de reanudar con %s" % nombre)
	_check(pausa.id_seleccionado() == "reanudar",
		"el foco sigue en Reanudar para %s" % nombre)

	if con_x:
		await _pulsar_boton(JOY_BUTTON_A)
	else:
		await _pulsar_tecla(KEY_SPACE)

	await _esperar_despause()
	_check(not paused, "el despause diferido llega tras aceptar con %s" % nombre)
	await physics_frame
	await physics_frame
	_check(est.accion != "attack",
		"%s en Reanudar no arranca el ataque" % nombre)
	_check(buffer == null or not buffer.hay(),
		"%s en Reanudar no deja pulsación en el buffer" % nombre)
	await _esperar_transicion()


func _esperar_despause() -> void:
	for i in 60:
		if not paused:
			return
		await process_frame


func _probar_sin_huerfanos() -> void:
	await _esperar_transicion()
	var antes := _contar_nodos(pausa)
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	await _pulsar_tecla(KEY_ESCAPE)
	await _esperar_transicion()
	_check(_contar_nodos(pausa) == antes,
		"abrir y cerrar no deja nodos nuevos colgados")
	_check(not pausa.esta_abierto(), "el panel queda cerrado")
	_check(not _modal().esta_abierto(), "la modal queda cerrada")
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


func _modal() -> Node:
	return pausa.get_node_or_null("ConfirmacionSalida")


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
