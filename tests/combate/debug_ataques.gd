extends SceneTree
## Modo debug (F2) como editor de ataques, en sustitución del antiguo panel F3:
## - Al seleccionar un personaje se listan sus ataques (héroe o enemigo) y se
##   puede elegir cada uno con Q/E o con clic en el panel.
## - El ataque elegido expone todos los parámetros exportados de su
##   DefinicionAtaque, su DefinicionClip y su DefinicionZona; al elegirlo el foco
##   cae en `zona.radio` para ajustar su radio de hit con la rueda o ±.
## - Se editan en vivo números, enteros, booleanos y enums (←→, Mayús ×10,
##   Enter restaura); textos y recursos son solo lectura.
## - Un campo nuevo en la definición aparece sin tocar el editor.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var modo: Node = root.get_node_or_null("ModoDebug")
	_check(modo != null, "el autoload ModoDebug está cargado")
	if modo == null:
		quit(1)
		return
	modo.call("activar", false)
	modo.call("activar", true)
	_check(bool(modo.get("activo")), "el modo debug se activa con F2/activar")
	modo.call("seleccionar", heroe)
	var ataques: Array = modo.call("ataques_personaje")
	_check(ataques.size() >= 5, "el héroe lista sus ataques (%d)" % ataques.size())
	_check(modo.call("ataque_actual") == ataques[0],
		"al seleccionar el personaje se elige su primer ataque")
	var ui: Node = modo.get_node_or_null("DebugUI")
	var etiqueta: Label = ui.get("_label")
	_check(etiqueta.text.contains("Ataques") and etiqueta.text.contains(String(ataques[0].id)),
		"el panel lista los ataques y marca el elegido")

	# --- Todos los parámetros exportados de cada DefinicionAtaque, clip y zona.
	var props_ataque: Array[String] = []
	var a0: DefinicionAtaque = ataques[0]
	for p in a0.get_script().get_script_property_list():
		if int(p.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			props_ataque.append(String(p.get("name", "")))
	_check(props_ataque.size() > 35,
		"la definición declara todos sus parámetros (%d)" % props_ataque.size())
	for i in ataques.size():
		var a: DefinicionAtaque = ataques[i]
		modo.call("seleccionar_ataque_indice", i)
		var filas: Array = modo.call("filas_parametros")
		var faltan: Array[String] = []
		for prop in props_ataque:
			if _buscar_fila(filas, prop, a.resource_path).is_empty():
				faltan.append(prop)
		_check(faltan.is_empty(),
			"%s: el debug muestra los %d parámetros de DefinicionAtaque%s"
				% [a.id, props_ataque.size(), "" if faltan.is_empty() else " (faltan %s)" % [faltan]])
		# Los valores del debug deben coincidir con la definición en disco.
		var fila_dano := _buscar_fila(filas, "dano", a.resource_path)
		var fila_radio := _buscar_fila(filas, "zona.radio", a.resource_path)
		_check(not fila_dano.is_empty() and is_equal_approx(
				float(String(modo.call("texto_fila", fila_dano)).replace(",", ".")),
				a.dano),
			"%s: el daño del debug coincide con la definición (%.1f)" % [a.id, a.dano])
		_check(not fila_radio.is_empty() and is_equal_approx(
				float(String(modo.call("texto_fila", fila_radio)).replace(",", ".")),
				a.zona.radio),
			"%s: el radio del debug coincide con la definición (%.1f)" % [a.id, a.zona.radio])
		if a.clip != null:
			_check(not _buscar_fila(filas, "clip.barrido_inicio", a.clip.resource_path).is_empty() \
					and not _buscar_fila(filas, "clip.contacto", a.clip.resource_path).is_empty() \
					and not _buscar_fila(filas, "clip.estela_fin", a.clip.resource_path).is_empty(),
				"%s: el debug muestra las marcas de su DefinicionClip" % a.id)
		if a.zona != null:
			_check(not _buscar_fila(filas, "zona.radio", a.resource_path).is_empty() \
					and not _buscar_fila(filas, "zona.angulo", a.resource_path).is_empty() \
					and not _buscar_fila(filas, "zona.forma", a.resource_path).is_empty(),
				"%s: el debug muestra la zona de golpe (radio, ángulo, forma)" % a.id)
	_check(not _buscar_fila(modo.call("filas_parametros"), "hurt.radio", "").is_empty(),
		"la lista del personaje incluye el radio de hurt")

	# --- Selector de ataque con Q/E y foco automático en zona.radio.
	var indice_cargado := -1
	for i in ataques.size():
		if String(ataques[i].id) == "ataque_cargado":
			indice_cargado = i
			break
	_check(indice_cargado >= 0, "existe ataque_cargado")
	if indice_cargado < 0:
		quit(1)
		return
	modo.call("seleccionar_ataque_indice", indice_cargado)
	var ataque: DefinicionAtaque = ataques[indice_cargado]
	_check(modo.call("ataque_actual") == ataque,
		"seleccionar_ataque_indice elige ataque_cargado")
	var filas: Array = modo.call("filas_parametros")
	_check(int(modo.get("fila_actual")) == _indice_fila(filas, "zona.radio", ataque.resource_path),
		"al elegir un ataque el foco cae en zona.radio")
	_pulsar(modo, KEY_E)
	_check(modo.call("ataque_actual") == ataques[(indice_cargado + 1) % ataques.size()],
		"E pasa al ataque siguiente")
	_pulsar(modo, KEY_Q)
	_check(modo.call("ataque_actual") == ataque, "Q vuelve al ataque anterior")

	# --- Clic en la lista del panel selecciona el ataque y enfoca zona.radio.
	_clic_ataque_panel(modo, indice_cargado)
	_check(modo.call("ataque_actual") == ataque, "clic en el panel selecciona el ataque")
	_check(int(modo.get("fila_actual")) == _indice_fila(filas, "zona.radio", ataque.resource_path),
		"clic en el ataque enfoca su zona.radio")
	# Clic en una fila visible del panel la enfoca.
	var zonas_filas: Array = ui.get("_zonas_filas")
	_check(not zonas_filas.is_empty(), "el panel registra zonas clicables de filas")
	if not zonas_filas.is_empty():
		var zona_visible: Dictionary = zonas_filas[zonas_filas.size() / 2]
		var idx_visible := int(zona_visible["indice"])
		_clic_en(modo, (zona_visible["rect"] as Rect2).get_center())
		_check(int(modo.get("fila_actual")) == idx_visible,
			"clic en una fila visible del panel la enfoca")
	var idx_hab := _indice_fila(filas, "habilitado", ataque.resource_path)

	# --- Radio de hit: rueda, ←→ y Enter.
	var idx_radio := _indice_fila(filas, "zona.radio", ataque.resource_path)
	modo.call("seleccionar_fila", idx_radio)
	var radio_orig: float = ataque.zona.radio
	_rueda(modo, MOUSE_BUTTON_WHEEL_UP)
	_check(absf(ataque.zona.radio - (radio_orig + 5.0)) < 0.0001,
		"la rueda sube el radio de hit 5 px (%.0f px)" % ataque.zona.radio)
	_pulsar(modo, KEY_LEFT)
	_check(absf(ataque.zona.radio - radio_orig) < 0.0001,
		"← baja el radio de hit 5 px")
	_pulsar(modo, KEY_ENTER)
	_check(is_equal_approx(ataque.zona.radio, radio_orig),
		"Enter restaura el radio de hit")

	# --- Navegación con ↑↓.
	var fila_inicial := int(modo.get("fila_actual"))
	_pulsar(modo, KEY_DOWN)
	_check(int(modo.get("fila_actual")) == fila_inicial + 1, "↓ pasa a la fila siguiente")
	_pulsar(modo, KEY_UP)
	_check(int(modo.get("fila_actual")) == fila_inicial, "↑ vuelve a la fila anterior")

	# --- Booleano.
	modo.call("seleccionar_fila", idx_hab)
	var hab_orig: bool = ataque.habilitado
	_pulsar(modo, KEY_LEFT)
	_check(ataque.habilitado != hab_orig, "← alterna habilitado en vivo")
	_pulsar(modo, KEY_RIGHT)
	_check(ataque.habilitado == hab_orig, "→ vuelve a alternar habilitado")
	_pulsar(modo, KEY_LEFT)
	_pulsar(modo, KEY_ENTER)
	_check(ataque.habilitado == hab_orig, "Enter restaura habilitado")

	# --- Número flotante.
	var idx_cam := _indice_fila(filas, "camara_lenta_duracion", ataque.resource_path)
	modo.call("seleccionar_fila", idx_cam)
	var cam_orig: float = ataque.camara_lenta_duracion
	_pulsar(modo, KEY_LEFT)
	_check(absf(ataque.camara_lenta_duracion - (cam_orig - 0.01)) < 0.0001,
		"← ajusta un número con su paso de 0,01")
	_pulsar(modo, KEY_ENTER)
	_check(is_equal_approx(ataque.camara_lenta_duracion, cam_orig),
		"Enter restaura el número")

	# --- Entero.
	var idx_prio := _indice_fila(filas, "prioridad", ataque.resource_path)
	modo.call("seleccionar_fila", idx_prio)
	var prio_orig: int = ataque.prioridad
	_pulsar(modo, KEY_RIGHT)
	_check(ataque.prioridad == prio_orig + 1 and typeof(ataque.prioridad) == TYPE_INT,
		"→ ajusta un entero y lo guarda como int")
	_pulsar(modo, KEY_ENTER)
	_check(ataque.prioridad == prio_orig, "Enter restaura el entero")

	# --- Enum.
	var idx_tipo := _indice_fila(filas, "tipo", ataque.resource_path)
	modo.call("seleccionar_fila", idx_tipo)
	var tipo_orig: String = ataque.tipo
	_pulsar(modo, KEY_RIGHT)
	_check(ataque.tipo != tipo_orig and ataque.tipo == "fuerte",
		"→ recorre el enum de tipo (%s)" % ataque.tipo)
	_pulsar(modo, KEY_ENTER)
	_check(ataque.tipo == tipo_orig, "Enter restaura el enum de tipo")

	# --- Clip y zona (recursos anidados).
	var idx_contacto := _indice_fila(filas, "clip.contacto", ataque.clip.resource_path)
	modo.call("seleccionar_fila", idx_contacto)
	var cont_orig: float = ataque.clip.contacto
	_pulsar(modo, KEY_LEFT)
	_check(absf(ataque.clip.contacto - (cont_orig - 0.01)) < 0.0001,
		"← ajusta el contacto del clip")
	_pulsar(modo, KEY_ENTER)
	_check(is_equal_approx(ataque.clip.contacto, cont_orig),
		"Enter restaura el contacto del clip")

	# --- Texto y recurso: solo lectura.
	var idx_id := _indice_fila(filas, "id", ataque.resource_path)
	modo.call("seleccionar_fila", idx_id)
	var id_orig: String = ataque.id
	_pulsar(modo, KEY_RIGHT)
	_check(ataque.id == id_orig, "un texto (id) no se edita con ←→")
	var idx_clip := _indice_fila(filas, "clip", ataque.resource_path)
	modo.call("seleccionar_fila", idx_clip)
	var clip_orig: DefinicionClip = ataque.clip
	_pulsar(modo, KEY_LEFT)
	_check(ataque.clip == clip_orig, "una referencia (clip) no se edita con ←→")

	# --- El panel muestra filas visibles, cabecera y resumen de tiempos.
	modo.call("seleccionar_fila", 0)
	await process_frame
	_check(etiqueta.text.begins_with("MODO DEBUG (F2)"),
		"la cabecera identifica el modo debug")
	_check(etiqueta.text.contains("Parámetros: filas 1-"),
		"la cabecera indica el tramo visible de filas")
	_check(etiqueta.text.contains("Ataque: ataque_cargado"),
		"el panel resume el ataque elegido")

	# --- Cada personaje tiene sus propios ataques: Warrok (3 del combo).
	var warrok: Node = escena.get_node("Mundo/Warrok")
	await physics_frame
	_clic_mundo(modo, warrok.global_position + Vector2(0, -Personaje.ESTATURA * 0.5))
	_check(modo.get("seleccionado") == warrok, "clic en Warrok lo selecciona")
	var ataques_warrok: Array = modo.call("ataques_personaje")
	_check(ataques_warrok.size() == 3, "Warrok lista sus 3 ataques del combo")
	if ataques_warrok.size() == 3:
		modo.call("seleccionar_ataque_indice", 1)
		var atk_w: DefinicionAtaque = ataques_warrok[1]
		var filas_w: Array = modo.call("filas_parametros")
		_check(not _buscar_fila(filas_w, "zona.radio", atk_w.resource_path).is_empty()
				and not _buscar_fila(filas_w, "clip.contacto", atk_w.clip.resource_path).is_empty(),
			"el debug muestra zona y clip de %s" % atk_w.id)
		var idx_rw := _indice_fila(filas_w, "zona.radio", atk_w.resource_path)
		modo.call("seleccionar_fila", idx_rw)
		var rw_orig: float = atk_w.zona.radio
		_rueda(modo, MOUSE_BUTTON_WHEEL_UP)
		_check(absf(atk_w.zona.radio - (rw_orig + 5.0)) < 0.0001,
			"el radio de hit de %s cambia en vivo" % atk_w.id)
		_pulsar(modo, KEY_ENTER)
		_check(is_equal_approx(atk_w.zona.radio, rw_orig),
			"Enter restaura el radio de %s" % atk_w.id)
		var idx_dano := _indice_fila(filas_w, "dano", atk_w.resource_path)
		modo.call("seleccionar_fila", idx_dano)
		var dano_orig: float = atk_w.dano
		_pulsar(modo, KEY_RIGHT)
		_check(is_equal_approx(atk_w.dano, dano_orig + 1.0),
			"el daño de %s cambia en vivo" % atk_w.id)
		_pulsar(modo, KEY_ENTER)
		_check(is_equal_approx(atk_w.dano, dano_orig), "Enter restaura el daño")

	# --- F3 ya no abre nada: el modo debug se controla solo con F2.
	_pulsar_input(modo, KEY_F2)
	_check(not bool(modo.get("activo")), "F2 sigue apagando el modo debug")

	print("debug_ataques: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _buscar_fila(filas: Array, clave: String, archivo: String) -> Dictionary:
	for f in filas:
		if String(f.get("clave", "")) == clave \
				and String(f.get("archivo", "")).ends_with(archivo.get_file()):
			return f
	return {}


func _indice_fila(filas: Array, clave: String, archivo: String) -> int:
	for i in filas.size():
		if String(filas[i].get("clave", "")) == clave \
				and String(filas[i].get("archivo", "")).ends_with(archivo.get_file()):
			return i
	return -1


func _pulsar(nodo: Node, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	nodo.call("_unhandled_input", ev)


func _pulsar_input(nodo: Node, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	nodo.call("_input", ev)


func _rueda(nodo: Node, boton: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = boton
	ev.pressed = true
	ev.position = Vector2(100, 100)
	nodo.call("_unhandled_input", ev)


func _clic_ataque_panel(modo: Node, indice: int) -> void:
	var ui: Node = modo.get("_ui")
	for z in ui.get("_zonas_ataques"):
		if int(z["indice"]) == indice:
			_clic_en(modo, (z["rect"] as Rect2).get_center())
			return


func _clic_fila_panel(modo: Node, indice: int) -> void:
	var ui: Node = modo.get("_ui")
	for z in ui.get("_zonas_filas"):
		if int(z["indice"]) == indice:
			_clic_en(modo, (z["rect"] as Rect2).get_center())
			return


func _clic_en(modo: Node, punto_pantalla: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = punto_pantalla
	modo.call("_unhandled_input", ev)


func _clic_mundo(modo: Node, mundo: Vector2) -> void:
	var pantalla: Vector2 = modo.get_viewport().get_canvas_transform() * mundo
	_clic_en(modo, pantalla)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
