extends SceneTree
## Panel F3 como debug de ataques: muestra y edita en vivo todos los
## parámetros de cada DefinicionAtaque y de su DefinicionClip con los cursores
## del teclado (↑↓ fila, ←→ valor, Mayús x10, Enter reinicia).
## - Las propiedades escalares, bool y enum se editan y se restauran.
## - Los textos y recursos se muestran solo lectura.
## - Un campo nuevo en la definición aparece sin tocar el panel.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	await create_timer(0.2).timeout
	var filas: Array = heroe.get("_debug_filas")
	var ataques: Array = heroe.call("_ataques_heroe")
	_check(not ataques.is_empty(), "el héroe tiene ataques en el repertorio")

	# --- Todos los parámetros exportados de cada DefinicionAtaque están.
	var props_ataque: Array[String] = []
	var a0: DefinicionAtaque = ataques[0]
	for p in a0.get_property_list():
		if int(p.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			props_ataque.append(String(p.get("name", "")))
	_check(props_ataque.size() > 35, "la definición declara todos sus parámetros (%d)" % props_ataque.size())
	for a in ataques:
		var faltan: Array[String] = []
		for prop in props_ataque:
			if _buscar_fila(filas, prop, a.resource_path).is_empty():
				faltan.append(prop)
		_check(faltan.is_empty(),
			"%s: F3 muestra los %d parámetros de DefinicionAtaque%s"
				% [a.id, props_ataque.size(), "" if faltan.is_empty() else " (faltan %s)" % [faltan]])
		_check(not _buscar_fila(filas, "clip.barrido_inicio", a.clip.resource_path).is_empty() \
				and not _buscar_fila(filas, "clip.contacto", a.clip.resource_path).is_empty() \
				and not _buscar_fila(filas, "clip.estela_fin", a.clip.resource_path).is_empty(),
			"%s: F3 muestra las marcas de su DefinicionClip" % a.id)
		_check(not _buscar_fila(filas, "zona.radio", a.resource_path).is_empty() \
				and not _buscar_fila(filas, "zona.angulo", a.resource_path).is_empty() \
				and not _buscar_fila(filas, "zona.forma", a.resource_path).is_empty(),
			"%s: F3 muestra la zona de golpe (radio, ángulo, forma)" % a.id)

	# --- Abrir F3 y navegar con las flechas.
	_pulsar(heroe, KEY_F3)
	_check(bool(heroe.get("_debug_visible")), "F3 abre el panel")
	heroe.set("_debug_fila", 0)
	_pulsar(heroe, KEY_DOWN)
	_check(int(heroe.get("_debug_fila")) == 1, "↓ pasa a la fila siguiente")
	_pulsar(heroe, KEY_UP)
	_check(int(heroe.get("_debug_fila")) == 0, "↑ vuelve a la fila anterior")

	# --- Un ataque concreto: booleano, enum, entero, número y clip.
	var ataque: DefinicionAtaque = null
	for a in ataques:
		if a.id == "ataque_cargado":
			ataque = a
			break
	_check(ataque != null, "existe ataque_cargado")
	if ataque != null:
		var archivo := ataque.resource_path
		# Booleano `habilitado` (alternar el ataque).
		var idx_hab := _indice_fila(filas, "habilitado", archivo)
		var hab_orig: bool = ataque.habilitado
		heroe.set("_debug_fila", idx_hab)
		_pulsar(heroe, KEY_LEFT)
		_check(ataque.habilitado != hab_orig, "← alterna habilitado en vivo")
		_pulsar(heroe, KEY_RIGHT)
		_check(ataque.habilitado == hab_orig, "→ vuelve a alternar habilitado")
		_pulsar(heroe, KEY_LEFT)
		_pulsar(heroe, KEY_ENTER)
		_check(ataque.habilitado == hab_orig, "Enter restaura habilitado")

		# Booleano `bloqueable`.
		var idx_bloq := _indice_fila(filas, "bloqueable", archivo)
		var bloq_orig: bool = ataque.bloqueable
		heroe.set("_debug_fila", idx_bloq)
		_pulsar(heroe, KEY_LEFT)
		_check(ataque.bloqueable != bloq_orig, "← cambia bloqueable")
		_pulsar(heroe, KEY_ENTER)
		_check(ataque.bloqueable == bloq_orig, "Enter restaura bloqueable")

		# Número flotante `camara_lenta_duracion`.
		var idx_cam := _indice_fila(filas, "camara_lenta_duracion", archivo)
		var cam_orig: float = ataque.camara_lenta_duracion
		heroe.set("_debug_fila", idx_cam)
		_pulsar(heroe, KEY_LEFT)
		_check(absf(ataque.camara_lenta_duracion - (cam_orig - 0.01)) < 0.0001,
			"← ajusta un número con su paso de 0,01")
		_pulsar(heroe, KEY_ENTER)
		_check(is_equal_approx(ataque.camara_lenta_duracion, cam_orig),
			"Enter restaura el número")

		# Entero `prioridad`.
		var idx_prio := _indice_fila(filas, "prioridad", archivo)
		var prio_orig: int = ataque.prioridad
		heroe.set("_debug_fila", idx_prio)
		_pulsar(heroe, KEY_RIGHT)
		_check(ataque.prioridad == prio_orig + 1 and typeof(ataque.prioridad) == TYPE_INT,
			"→ ajusta un entero y lo guarda como int")
		_pulsar(heroe, KEY_ENTER)
		_check(ataque.prioridad == prio_orig, "Enter restaura el entero")

		# Enum `tipo` (se recorre con ←→ y se muestra por su nombre).
		var idx_tipo := _indice_fila(filas, "tipo", archivo)
		var tipo_orig: String = ataque.tipo
		heroe.set("_debug_fila", idx_tipo)
		_pulsar(heroe, KEY_RIGHT)
		_check(ataque.tipo != tipo_orig and ataque.tipo == "fuerte",
			"→ recorre el enum de tipo (%s)" % ataque.tipo)
		_pulsar(heroe, KEY_ENTER)
		_check(ataque.tipo == tipo_orig, "Enter restaura el enum de tipo")

		# Clip: `clip.contacto` se edita en vivo.
		var idx_contacto := _indice_fila(filas, "clip.contacto", ataque.clip.resource_path)
		var cont_orig: float = ataque.clip.contacto
		heroe.set("_debug_fila", idx_contacto)
		_pulsar(heroe, KEY_LEFT)
		_check(absf(ataque.clip.contacto - (cont_orig - 0.01)) < 0.0001,
			"← ajusta el contacto del clip")
		_pulsar(heroe, KEY_ENTER)
		_check(is_equal_approx(ataque.clip.contacto, cont_orig),
			"Enter restaura el contacto del clip")

		# Zona: `zona.radio` se edita en vivo y cambia el alcance del ataque.
		var idx_radio := _indice_fila(filas, "zona.radio", archivo)
		var radio_orig: float = ataque.zona.radio
		heroe.set("_debug_fila", idx_radio)
		_pulsar(heroe, KEY_LEFT)
		_check(absf(ataque.zona.radio - (radio_orig - 5.0)) < 0.0001,
			"← ajusta el radio de la zona en vivo (%.0f px)" % ataque.zona.radio)
		_pulsar(heroe, KEY_ENTER)
		_check(is_equal_approx(ataque.zona.radio, radio_orig),
			"Enter restaura el radio de la zona")

		# Texto y recurso: solo lectura.
		var idx_id := _indice_fila(filas, "id", archivo)
		var id_orig: String = ataque.id
		heroe.set("_debug_fila", idx_id)
		_pulsar(heroe, KEY_RIGHT)
		_check(ataque.id == id_orig, "un texto (id) no se edita con ←→")
		var idx_clip := _indice_fila(filas, "clip", archivo)
		var clip_orig: DefinicionClip = ataque.clip
		heroe.set("_debug_fila", idx_clip)
		_pulsar(heroe, KEY_LEFT)
		_check(ataque.clip == clip_orig, "una referencia (clip) no se edita con ←→")

	# --- Etiqueta: cabecera y filas visibles con desplazamiento.
	heroe.set("_debug_fila", 0)
	heroe.call("_actualizar_debug")
	var etiqueta: String = String(heroe.get("_debug_label").text)
	_check(etiqueta.begins_with("F3 · DEBUG DE ATAQUES"),
		"la cabecera identifica el panel de ataques")
	_check(etiqueta.contains("Filas 1-"), "la cabecera indica el tramo visible")
	_pulsar(heroe, KEY_F3)
	_check(not bool(heroe.get("_debug_visible")), "F3 cierra el panel")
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


func _pulsar(heroe: Node, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	heroe.call("_input", ev)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
