extends SceneTree
## Recarga en vivo del panel: el recurso que ya usa un personaje se actualiza
## sin recrear la escena. Se prueba con la ficha de Warrok (personaje) y su IA.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var enemigo: Node = load("res://scenes/artzai.tscn").instantiate()
	enemigo.set_script(load("res://scripts/enemigo.gd"))
	enemigo.set("definicion", load("res://definiciones/warrok.tres"))
	enemigo.set("sparring", false)
	enemigo.set("estatico", false)
	enemigo.set("atacar", false)
	enemigo.global_position = Vector2(360, 500)
	escena.get_node("Mundo").add_child(enemigo)
	for i in 5:
		await physics_frame
	_check(enemigo.is_in_group("personajes"), "el personaje está en el grupo personajes")
	var caminar_original: float = enemigo.walk_speed
	var distancia_original: float = enemigo.distancia_ataque

	var ruta_personaje := "res://definiciones/warrok.tres"
	var texto_personaje := FileAccess.get_file_as_string(ruta_personaje)
	var modificado := texto_personaje.replace("walk_speed = 140.0", "walk_speed = 150.0")
	FileAccess.open(ruta_personaje, FileAccess.WRITE).store_string(modificado)
	_check(RecargaEnVivo.aplicar(self, ruta_personaje), "recarga el personaje Warrok")
	_check(is_equal_approx(enemigo.walk_speed, 150.0),
		"la velocidad de Warrok cambia en vivo (%.1f)" % enemigo.walk_speed)
	_check(enemigo.animacion.cuerpo != null and enemigo.animacion.puede("walk"),
		"el cuerpo sigue montado y reconoce walk")
	# Restaura solo si nadie ha guardado otro contenido mientras tanto: la prueba
	# nunca debe pisar una edición real de la definición.
	if FileAccess.get_file_as_string(ruta_personaje) == modificado:
		FileAccess.open(ruta_personaje, FileAccess.WRITE).store_string(texto_personaje)
		RecargaEnVivo.aplicar(self, ruta_personaje)
	_check(is_equal_approx(enemigo.walk_speed, caminar_original),
		"al restaurar vuelve la velocidad original")

	var ruta_ia := "res://definiciones/ia/enemy/strong_slow_lv2.tres"
	var texto_ia := FileAccess.get_file_as_string(ruta_ia)
	var modificado_ia := texto_ia.replace("distancia_ataque = 120.0", "distancia_ataque = 130.0")
	FileAccess.open(ruta_ia, FileAccess.WRITE).store_string(modificado_ia)
	_check(RecargaEnVivo.aplicar(self, ruta_ia), "recarga la ficha de IA Warrok")
	_check(is_equal_approx(enemigo.distancia_ataque, 130.0),
		"la distancia de ataque cambia en vivo (%.0f)" % enemigo.distancia_ataque)
	if FileAccess.get_file_as_string(ruta_ia) == modificado_ia:
		FileAccess.open(ruta_ia, FileAccess.WRITE).store_string(texto_ia)
		RecargaEnVivo.aplicar(self, ruta_ia)
	_check(is_equal_approx(enemigo.distancia_ataque, distancia_original),
		"al restaurar vuelve la distancia original")

	# --- Ataque externo: editar su DefinicionZona en el .tres se aplica en vivo.
	var ataque_w: DefinicionAtaque = enemigo.definicion.ataque_por_id("ataque_manotazo")
	_check(ataque_w != null and ataque_w.zona != null,
		"Warrok tiene ataque externo con zona de golpe")
	if ataque_w != null and ataque_w.zona != null:
		var ruta_ataque := ataque_w.resource_path
		var texto_ataque := FileAccess.get_file_as_string(ruta_ataque)
		var radio_original: float = ataque_w.zona.radio
		var viejo_radios := texto_ataque.replace(
			"radio = %.1f" % radio_original, "radio = %.1f" % (radio_original + 3.0))
		FileAccess.open(ruta_ataque, FileAccess.WRITE).store_string(viejo_radios)
		_check(RecargaEnVivo.aplicar(self, ruta_ataque),
			"recarga en vivo el ataque externo de Warrok")
		_check(is_equal_approx(enemigo.definicion.ataque_por_id(
				"ataque_manotazo").zona.radio, radio_original + 3.0)
			and is_equal_approx(enemigo.combate.ataque_por_indice(1).zona.radio,
				radio_original + 3.0),
			"la zona del ataque del enemigo cambia en vivo (%.1f)" % enemigo.definicion.ataque_por_id(
				"ataque_manotazo").zona.radio)
		if FileAccess.get_file_as_string(ruta_ataque) == viejo_radios:
			FileAccess.open(ruta_ataque, FileAccess.WRITE).store_string(texto_ataque)
			RecargaEnVivo.aplicar(self, ruta_ataque)
		_check(is_equal_approx(enemigo.definicion.ataque_por_id(
				"ataque_manotazo").zona.radio, radio_original),
			"al restaurar vuelve la zona original del ataque")
		var servidor := ServidorPanel.new()
		var archivos: Array = servidor.call("_listar_tres")
		_check(archivos.has(ruta_ataque),
			"el panel lista los ataques externos de las subcarpetas")

	# --- Edición externa (Inspector/editor de texto) con el juego en marcha:
	# la vigilancia detecta el cambio en disco y refresca también el modo debug.
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var modo: Node = root.get_node_or_null("ModoDebug")
	_check(modo != null, "el autoload ModoDebug está cargado")
	if modo != null and heroe != null:
		modo.call("activar", true)
		modo.call("seleccionar", heroe)
		var ataques: Array = modo.call("ataques_personaje")
		var idx := -1
		for i in ataques.size():
			if String(ataques[i].id) == "ataque_ligero":
				idx = i
				break
		_check(idx >= 0, "el héroe tiene ataque_ligero en el modo debug")
		if idx >= 0:
			modo.call("seleccionar_ataque_indice", idx)
			var atk: DefinicionAtaque = ataques[idx]
			var ruta_atk := atk.resource_path
			var texto_atk := FileAccess.get_file_as_string(ruta_atk)
			var dano_original: float = atk.dano
			var radio_original_atk: float = atk.zona.radio
			var texto_mod := texto_atk.replace(
				"dano = %.1f" % dano_original, "dano = %.1f" % (dano_original + 7.0))
			texto_mod = texto_mod.replace(
				"radio = %.1f" % radio_original_atk,
				"radio = %.1f" % (radio_original_atk + 4.0))
			_check(texto_mod != texto_atk,
				"se puede editar el .tres del ataque en la prueba")
			if texto_mod != texto_atk:
				var huellas := RecargaEnVivo.huella_definiciones()
				FileAccess.open(ruta_atk, FileAccess.WRITE).store_string(texto_mod)
				var cambiados := RecargaEnVivo.recargar_cambios(self, huellas)
				_check(cambiados.has(ruta_atk),
					"la vigilancia detecta el ataque editado en disco")
				_check(is_equal_approx(atk.dano, dano_original + 7.0)
					and is_equal_approx(atk.zona.radio, radio_original_atk + 4.0),
					"el ataque en uso recibe los valores nuevos (daño %.0f, radio %.0f)"
						% [atk.dano, atk.zona.radio])
				var texto_dano := ""
				var texto_radio := ""
				for fila in modo.call("filas_parametros"):
					if String(fila.get("clave", "")) == "dano":
						texto_dano = String(modo.call("texto_fila", fila))
					elif String(fila.get("clave", "")) == "zona.radio":
						texto_radio = String(modo.call("texto_fila", fila))
				_check(texto_dano == String.num(dano_original + 7.0, 0)
					and texto_radio == String.num(radio_original_atk + 4.0, 0),
					"el modo debug muestra los valores nuevos (%s, %s)"
						% [texto_dano, texto_radio])
				if FileAccess.get_file_as_string(ruta_atk) == texto_mod:
					FileAccess.open(ruta_atk, FileAccess.WRITE).store_string(texto_atk)
					RecargaEnVivo.recargar_cambios(self, huellas)
				_check(is_equal_approx(atk.dano, dano_original)
					and is_equal_approx(atk.zona.radio, radio_original_atk),
					"al restaurar vuelven los valores originales del ataque")
		modo.call("activar", false)

	print("panel_vivo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
