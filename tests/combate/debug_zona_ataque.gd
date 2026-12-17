extends SceneTree
## Modo debug (F2): al atacar, cada personaje muestra la zona de golpe del
## ataque en curso (círculo, cono o rectángulo) orientada hacia su mirada y
## escalada como la comprueba `Hitbox.alcanza`, resaltada en la ventana de
## golpe. Sirve para afinar el radio de hit en vivo. Se oculta al terminar el
## ataque y al salir del modo debug.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/arena.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var warrok: Node = escena.get_node("Mundo/Warrok")
	warrok.set("atacar", false)
	warrok.set_physics_process(false)
	var modo: Node = root.get_node_or_null("ModoDebug")
	_check(modo != null, "el autoload ModoDebug está cargado")
	if modo == null:
		quit(1)
		return
	modo.call("activar", false)
	var marca: Node2D = heroe.hitbox.get_node_or_null("MarcaDebugAtaque")
	_check(marca != null, "el personaje tiene marca debug de ataque")
	if marca == null:
		quit(1)
		return
	_check(marca.top_level and marca.z_index > 0,
		"la marca de ataque se dibuja por encima del personaje")
	_check(not marca.visible, "la marca de ataque está oculta con el modo apagado")

	# --- Con el modo activo y sin atacar sigue oculta.
	modo.call("activar", true)
	await physics_frame
	_check(not marca.visible, "la marca de ataque sigue oculta si no se ataca")

	# --- Al atacar aparece, centrada en los pies y con el radio de la zona.
	var ataque: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_ligero")
	_check(ataque != null and ataque.zona != null, "ataque_ligero tiene zona de golpe")
	if ataque == null or ataque.zona == null:
		quit(1)
		return
	heroe.global_position = Vector2(900, 380)
	heroe.get("movimiento").encarar(PI * 0.5)   # mirando al este
	await physics_frame
	_check(heroe.combate.empezar_ataque_id("ataque_ligero"),
		"el héroe arranca ataque_ligero")
	await physics_frame
	await physics_frame
	_check(marca.visible, "la marca de ataque se ve al atacar")
	_check(marca.global_position.distance_to(heroe.global_position) < 0.01,
		"la marca de ataque sigue los pies del atacante")
	var datos: Dictionary = marca.call("zona_actual")
	_check(not datos.is_empty() and int(datos.forma) == ataque.zona.forma,
		"la marca usa la forma de la zona del ataque")
	var factor: float = float(heroe.factor_profundidad) \
		* Personaje.factor_escala_nodo(heroe)
	var radio_esperado: float = ataque.zona.radio * factor
	var puntos: PackedVector2Array = datos.puntos
	var centro: Vector2 = datos.centro
	var lejano := 0.0
	for punto in puntos:
		lejano = maxf(lejano, punto.distance_to(centro))
	_check(puntos.size() >= 8 and absf(lejano - radio_esperado) < 0.1,
		"el contorno llega al radio de hit escalado (%.1f px, esperado %.1f)"
			% [lejano, radio_esperado])
	var max_y := 0.0
	for punto in puntos:
		max_y = maxf(max_y, absf(punto.y - centro.y))
	var esperado_y: float = radio_esperado * ControladorMovimiento.ISO \
		* sin(ataque.zona.angulo)
	_check(absf(max_y - esperado_y) < 0.5,
		"el cono se achata en vertical con ISO (%.1f px, esperado %.1f)"
			% [max_y, esperado_y])
	_check((datos.dir as Vector2).x > 0.9,
		"el cono apunta hacia la mirada en pantalla (%s)" % datos.dir)
	var dir_suelo: Vector2 = ControladorMovimiento.pantalla_a_suelo(
		datos.dir as Vector2).normalized()
	var apertura := 0.0
	for i in range(1, puntos.size()):
		var v: Vector2 = puntos[i] - centro
		var v_suelo: Vector2 = ControladorMovimiento.pantalla_a_suelo(v)
		if v_suelo.length() > 0.001:
			apertura = maxf(apertura, absf(dir_suelo.angle_to(v_suelo.normalized())))
	_check(absf(apertura - float(datos.angulo)) < 0.02 and is_equal_approx(
			float(datos.grados), rad_to_deg(ataque.zona.angulo * 2.0)),
		"el cono abre el semiángulo en el plano del suelo (±%.1f°) y muestra %.0f°"
			% [rad_to_deg(apertura), float(datos.grados)])

	# --- El radio de hit editado en el debug cambia la marca en vivo.
	modo.call("seleccionar", heroe)
	var ataques: Array = modo.call("ataques_personaje")
	var idx_ataque := -1
	for i in ataques.size():
		if String(ataques[i].id) == "ataque_ligero":
			idx_ataque = i
			break
	modo.call("seleccionar_ataque_indice", idx_ataque)
	var radio_orig: float = ataque.zona.radio
	_rueda(modo, MOUSE_BUTTON_WHEEL_UP)
	await physics_frame
	var datos_nuevo: Dictionary = marca.call("zona_actual")
	var lejano_nuevo := 0.0
	for punto in datos_nuevo.puntos:
		lejano_nuevo = maxf(lejano_nuevo, (punto as Vector2).distance_to(datos_nuevo.centro))
	_check(is_equal_approx(ataque.zona.radio, radio_orig + 5.0)
		and lejano_nuevo > lejano + 1.0,
		"al subir el radio de hit la marca crece en vivo (%.1f px)" % lejano_nuevo)
	ataque.zona.radio = radio_orig

	# --- Durante la ventana de golpe se resalta.
	var en_ventana := await _esperar_ventana(heroe, 0.6)
	if en_ventana:
		var datos_activo: Dictionary = marca.call("zona_actual")
		_check(bool(datos_activo.get("activo", false)),
			"la marca se marca como activa durante la ventana de golpe")
		_check(marca.visible, "la marca sigue visible en la ventana de golpe")
	else:
		_check(false, "el ataque llega a abrir la ventana de golpe")

	# --- Al terminar el ataque sigue visible como vista previa del ataque
	# elegido en el debug (el héroe sigue seleccionado con su ataque fijado).
	var terminado := await _esperar_sin_ataque(heroe, 2.0)
	await physics_frame
	_check(terminado and marca.visible, "la marca sigue visible como vista previa al terminar")
	var datos_previos: Dictionary = marca.call("zona_actual")
	_check(not datos_previos.is_empty() and bool(datos_previos.get("vista_previa", false))
		and not bool(datos_previos.get("activo", true)),
		"la vista previa no se resalta como golpe activo")
	modo.call("seleccionar", null)
	await physics_frame
	await physics_frame
	_check(not marca.visible, "sin personaje seleccionado la vista previa se oculta")

	# --- Salir del modo debug la oculta aunque se esté atacando.
	_check(heroe.combate.empezar_ataque_id("ataque_ligero"),
		"el héroe arranca otro ataque")
	await physics_frame
	await physics_frame
	_check(marca.visible, "el ataque nuevo vuelve a mostrar la marca")
	_pulsar_input(modo, KEY_F2)
	_check(not bool(modo.get("activo")), "F2 apaga el modo debug")
	_check(not marca.visible, "la marca de ataque se oculta al salir del modo debug")

	# --- Un enemigo que ataca también enseña su zona (no solo el héroe).
	modo.call("activar", true)
	var marca_w: Node2D = warrok.hitbox.get_node_or_null("MarcaDebugAtaque")
	_check(marca_w != null, "el enemigo también tiene marca debug de ataque")
	if marca_w != null and warrok.combate.empezar_ataque(1):
		await physics_frame
		await physics_frame
		_check(marca_w.visible, "la marca del enemigo se ve cuando ataca")
		warrok.combate.reiniciar()
		warrok.get("estados").accion = ""
		await physics_frame
		_check(not marca_w.visible, "la marca del enemigo se oculta al cortar el ataque")
	else:
		_check(false, "el enemigo puede arrancar su ataque")

	modo.call("activar", false)
	print("debug_zona_ataque: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _esperar_ventana(p: Node, limite: float) -> bool:
	var t := 0.0
	while t < limite:
		var c = p.get("combate")
		if c != null:
			var activo: bool = bool(c.get("ventana_activa")) \
				or (bool(c.get("golpe_dado")) and not bool(c.call("en_recuperacion")))
			if activo:
				return true
		await physics_frame
		t += 1.0 / 60.0
	return false


func _esperar_sin_ataque(p: Node, limite: float) -> bool:
	var t := 0.0
	while t < limite:
		var e = p.get("estados")
		if e == null or String(e.accion) != "attack":
			return true
		await physics_frame
		t += 1.0 / 60.0
	return false


func _rueda(nodo: Node, boton: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = boton
	ev.pressed = true
	ev.position = Vector2(100, 100)
	nodo.call("_unhandled_input", ev)


func _pulsar_input(nodo: Node, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	nodo.call("_input", ev)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
