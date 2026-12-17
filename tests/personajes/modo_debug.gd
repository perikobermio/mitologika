extends SceneTree
## Modo debug (F2): interruptor global y marcas rojas de hurtbox en todos los
## personajes con hurtbox (héroe, enemigos y sparring), también los que se
## crean después de activar el modo. La marca sigue al personaje y se apaga
## entera al salir del modo. Con el modo activo, el clic izquierdo selecciona
## un personaje, muestra el panel de selección y la rueda o las teclas
## [ ] / - + ajustan el radio de su hurt en vivo sin tocar la definición
## compartida ni a los demás personajes.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/arena.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame

	var modo: Node = root.get_node_or_null("ModoDebug")
	_check(modo != null, "el autoload ModoDebug está cargado")
	if modo == null:
		quit(1)
		return
	modo.call("activar", false)
	_check(not bool(modo.get("activo")), "el modo debug empieza desactivado")

	var heroe: Node = escena.get_node("Mundo/Artzai")
	var warrok: Node = escena.get_node("Mundo/Warrok")
	for p in [heroe, warrok]:
		var marca: Node = p.hurtbox.get_node_or_null("MarcaDebugHurtbox")
		_check(marca != null, "%s tiene marca de hurtbox" % p.name)
		if marca != null:
			_check(not (marca as CanvasItem).visible, "%s: la marca está oculta al empezar" % p.name)

	# --- F2 activa el modo y muestra todas las marcas.
	_pulsar(modo, KEY_F2)
	_check(bool(modo.get("activo")), "F2 activa el modo debug")
	for p in [heroe, warrok]:
		var marca: Node2D = p.hurtbox.get_node_or_null("MarcaDebugHurtbox")
		_check(marca != null and marca.visible, "%s: la marca se ve con F2" % p.name)
		if marca != null:
			_check(marca.top_level and marca.z_index > 0,
				"%s: la marca se dibuja por encima del personaje" % p.name)
			_check(marca.get_parent() == p.hurtbox, "%s: la marca cuelga de su hurtbox" % p.name)

	# --- Color rojo de relleno y contorno.
	var relleno: Color = MarcaHurtbox.COLOR_RELLENO
	var contorno: Color = MarcaHurtbox.COLOR_CONTORNO
	_check(relleno.r > 0.9 and relleno.g < 0.2 and relleno.b < 0.2 and relleno.a > 0.0,
		"el relleno de la marca es rojo y translúcido")
	_check(contorno.r > 0.9 and contorno.g < 0.2 and contorno.b < 0.2 and contorno.a > 0.8,
		"el contorno de la marca es rojo intenso")

	# --- La marca roja proyecta el círculo del suelo en isométrico 2:1, igual
	# que `Hitbox.alcanza` mide la hurtbox en el plano del suelo.
	var marca_heroe: Node2D = heroe.hurtbox.get_node("MarcaDebugHurtbox")
	var radio_marca: float = float(heroe.hurtbox.zona.radio) \
		* float(heroe.factor_perspectiva) * Personaje.factor_escala_nodo(heroe)
	var puntos: PackedVector2Array = marca_heroe.call("_puntos_elipse",
		Vector2.ZERO, radio_marca, radio_marca * ControladorMovimiento.ISO)
	var max_x := 0.0
	var max_y := 0.0
	for punto in puntos:
		max_x = maxf(max_x, absf(punto.x))
		max_y = maxf(max_y, absf(punto.y))
	_check(puntos.size() >= 16
		and absf(max_x - radio_marca) < 0.01
		and absf(max_y - radio_marca * ControladorMovimiento.ISO) < 0.01
		and absf((max_y / max_x) - ControladorMovimiento.ISO) < 0.01,
		"la marca de hurtbox respeta la proyección isométrica 2:1 (%.1f × %.1f)"
			% [max_x, max_y])

	# --- La marca sigue al personaje (posición global de mundo).
	heroe.global_position += Vector2(37.0, 19.0)
	await process_frame
	await process_frame
	_check(marca_heroe.global_position.distance_to(heroe.global_position) < 0.01,
		"la marca sigue los pies del personaje (marca=%s, pies=%s)"
			% [marca_heroe.global_position, heroe.global_position])

	# --- Un personaje creado con el modo activo también recibe su marca.
	var nuevo: Node = load("res://scenes/warrok.tscn").instantiate()
	nuevo.global_position = Vector2(420, 500)
	escena.get_node("Mundo").add_child(nuevo)
	await process_frame
	var marca_nueva: Node = nuevo.hurtbox.get_node_or_null("MarcaDebugHurtbox")
	_check(marca_nueva != null and (marca_nueva as CanvasItem).visible,
		"un personaje creado después con el modo activo nace con la marca visible")

	# --- Panel del modo debug visible mientras está activo.
	var ui: Node = modo.get_node_or_null("DebugUI")
	_check(ui != null, "el modo debug tiene panel de selección")
	var fondo_ui: ColorRect = ui.get("_fondo")
	var etiqueta_ui: Label = ui.get("_label")
	_check(fondo_ui.visible and etiqueta_ui.visible, "el panel se ve con el modo activo")
	_check(etiqueta_ui.text.contains("Clic en un personaje"),
		"sin selección el panel explica cómo seleccionar")

	# --- Clic izquierdo sobre el cuerpo de un personaje lo selecciona.
	await physics_frame
	_clic_personaje(modo, heroe)
	_check(modo.get("seleccionado") == heroe, "clic en Artzai lo selecciona")
	await process_frame
	_check(etiqueta_ui.text.contains("Artzai") and etiqueta_ui.text.contains("Radio de hurt"),
		"el panel muestra el personaje seleccionado y su radio de hurt")

	# --- Rueda del ratón y teclas ajustan el radio en vivo.
	var radio_heroe: float = heroe.hurtbox.zona.radio
	var radio_def_heroe: float = heroe.definicion.zona_cuerpo.radio
	_rueda(modo, MOUSE_BUTTON_WHEEL_UP)
	_check(is_equal_approx(heroe.hurtbox.zona.radio, radio_heroe + 1.0),
		"la rueda sube el radio de hurt 1 px (%.1f)" % heroe.hurtbox.zona.radio)
	_check(heroe.hurtbox.zona != heroe.definicion.zona_cuerpo,
		"al editar se duplica la zona del personaje")
	_check(is_equal_approx(heroe.definicion.zona_cuerpo.radio, radio_def_heroe),
		"el radio de la definición compartida no cambia")
	_rueda(modo, MOUSE_BUTTON_WHEEL_UP, true)
	_check(is_equal_approx(heroe.hurtbox.zona.radio, radio_heroe + 6.0),
		"Mayús + rueda sube 5 px más (%.1f)" % heroe.hurtbox.zona.radio)
	_pulsar_suelto(modo, KEY_BRACKETLEFT)
	_check(is_equal_approx(heroe.hurtbox.zona.radio, radio_heroe + 5.0),
		"[ baja el radio 1 px")
	_pulsar_suelto(modo, KEY_EQUAL, true)
	_check(is_equal_approx(heroe.hurtbox.zona.radio, radio_heroe + 10.0),
		"Mayús + = sube el radio 5 px")
	await process_frame
	_check(etiqueta_ui.text.contains(str(roundf(heroe.hurtbox.zona.radio))),
		"el panel refleja el radio nuevo en tiempo real")

	# --- El cambio es solo del personaje elegido: otro Warrok no se entera.
	var radio_warrok: float = warrok.hurtbox.zona.radio
	var radio_def_warrok: float = warrok.definicion.zona_cuerpo.radio
	_clic_personaje(modo, warrok)
	_check(modo.get("seleccionado") == warrok, "clic en un Warrok cambia la selección")
	_clic_personaje(modo, nuevo)
	_check(modo.get("seleccionado") == nuevo, "clic en otro Warrok selecciona ese")
	_rueda(modo, MOUSE_BUTTON_WHEEL_UP)
	_check(is_equal_approx(nuevo.hurtbox.zona.radio, radio_warrok + 1.0),
		"el Warrok seleccionado cambia su radio")
	_check(is_equal_approx(warrok.hurtbox.zona.radio, radio_warrok),
		"el otro Warrok conserva su radio")
	_check(is_equal_approx(warrok.definicion.zona_cuerpo.radio, radio_def_warrok),
		"la ficha de Warrok conserva su radio")

	# --- Clic en vacío deselecciona.
	_clic_mundo(modo, Vector2(30, 30))
	_check(modo.get("seleccionado") == null, "clic en vacío deselecciona")

	# --- Otra tecla no altera el modo; F2 lo apaga, oculta marcas y panel.
	_pulsar(modo, KEY_F3)
	_check(bool(modo.get("activo")), "otra tecla (F3) no cambia el modo debug")
	_clic_personaje(modo, heroe)
	_pulsar(modo, KEY_F2)
	_check(not bool(modo.get("activo")), "F2 desactiva el modo debug")
	_check(modo.get("seleccionado") == null, "salir del modo debug quita la selección")
	_check(not fondo_ui.visible and not etiqueta_ui.visible,
		"el panel se oculta al salir del modo")
	for p in [heroe, warrok, nuevo]:
		var marca: Node = p.hurtbox.get_node_or_null("MarcaDebugHurtbox")
		_check(marca != null and not (marca as CanvasItem).visible,
			"%s: la marca se oculta al salir del modo" % p.name)

	print("modo_debug: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _pulsar(nodo: Node, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	nodo.call("_input", ev)


func _pulsar_suelto(nodo: Node, keycode: Key, mayus := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.shift_pressed = mayus
	nodo.call("_unhandled_input", ev)


func _rueda(nodo: Node, boton: MouseButton, mayus := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = boton
	ev.pressed = true
	ev.shift_pressed = mayus
	ev.position = Vector2(100, 100)
	nodo.call("_unhandled_input", ev)


func _clic_personaje(modo: Node, p: Node) -> void:
	var f := float(p.factor_perspectiva)
	var mundo: Vector2 = p.global_position + Vector2(0, -Personaje.ESTATURA * 0.5 * f)
	_clic_mundo(modo, mundo)


func _clic_mundo(modo: Node, mundo: Vector2) -> void:
	var pantalla: Vector2 = modo.get_viewport().get_canvas_transform() * mundo
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pantalla
	modo.call("_unhandled_input", ev)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
