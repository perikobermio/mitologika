extends SceneTree
## Recarga en vivo del panel: el recurso que ya usa un personaje se actualiza
## sin recrear la escena. Se prueba con copias temporales en `user://` para no
## pisar nunca los `.tres` reales de `definiciones/` mientras el usuario edita.

const RUTA_DEF_WARROK := "res://definiciones/warrok.tres"
const RUTA_IA_WARROK := "res://definiciones/ia/enemy/strong_slow_lv2.tres"
const RUTA_ATAQUE_WARROK := "res://definiciones/ataques/warrok/ataque_manotazo.tres"
const RUTA_COMBO_WARROK := "res://definiciones/combos/warrok/golpes_de_warrok.tres"
const RUTA_DEF_ARTZAI := "res://definiciones/artzai.tres"
const RUTA_ATAQUE_ARTZAI := "res://definiciones/ataques/artzai/ataque_ligero.tres"

var fallos := 0
var _tmp_dir := ""
var _tmp_files: Array[String] = []


func _initialize() -> void:
	_tmp_dir = "user://panel_vivo_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_tmp_dir))
	var ruta_ia := _copiar_tres(RUTA_IA_WARROK, "ia.tres")
	var ruta_ataque_w := _copiar_tres(RUTA_ATAQUE_WARROK, "ataque_manotazo.tres")
	var ruta_combo_w := _copiar_tres(RUTA_COMBO_WARROK, "combo_warrok.tres", {
		RUTA_ATAQUE_WARROK: ruta_ataque_w,
	})
	var ruta_def_w := _copiar_tres(RUTA_DEF_WARROK, "warrok.tres", {
		RUTA_IA_WARROK: ruta_ia,
		RUTA_COMBO_WARROK: ruta_combo_w,
	})
	var ruta_ataque_l := _copiar_tres(RUTA_ATAQUE_ARTZAI, "ataque_ligero.tres")
	var ruta_def_h := _copiar_tres(RUTA_DEF_ARTZAI, "artzai.tres", {
		RUTA_ATAQUE_ARTZAI: ruta_ataque_l,
	})

	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var enemigo: Node = load("res://scenes/artzai.tscn").instantiate()
	enemigo.set_script(load("res://scripts/enemigo.gd"))
	enemigo.set("definicion", load(ruta_def_w))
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

	# --- Personaje: walk_speed y su ritmo de animación en vivo.
	var texto_personaje := FileAccess.get_file_as_string(ruta_def_w)
	var caminar_nuevo := caminar_original + 10.0
	var modificado := _cambiar_numero(texto_personaje, "walk_speed", caminar_nuevo)
	var vel_walk_antes := 0.0
	if enemigo.animacion.cuerpo != null:
		vel_walk_antes = float(enemigo.animacion.cuerpo.velocidades.get("walk", 0.0))
	_escribir(ruta_def_w, modificado)
	_check(RecargaEnVivo.aplicar(self, ruta_def_w), "recarga el personaje Warrok")
	_check(is_equal_approx(enemigo.walk_speed, caminar_nuevo),
		"la velocidad de Warrok cambia en vivo (%.1f)" % enemigo.walk_speed)
	_check(enemigo.animacion.cuerpo != null and enemigo.animacion.puede("walk"),
		"el cuerpo sigue montado y reconoce walk")
	if enemigo.animacion.cuerpo != null and vel_walk_antes > 0.0:
		var vel_walk_despues := float(enemigo.animacion.cuerpo.velocidades.get("walk", 0.0))
		_check(is_equal_approx(vel_walk_despues,
				vel_walk_antes * caminar_nuevo / caminar_original),
			"el ritmo de animación también se recalcula en vivo (%.3f -> %.3f)"
				% [vel_walk_antes, vel_walk_despues])
	_escribir(ruta_def_w, texto_personaje)
	RecargaEnVivo.aplicar(self, ruta_def_w)
	_check(is_equal_approx(enemigo.walk_speed, caminar_original),
		"al restaurar vuelve la velocidad original")

	# --- Ficha de IA: distancia de ataque en vivo.
	var texto_ia := FileAccess.get_file_as_string(ruta_ia)
	var modificado_ia := _cambiar_numero(texto_ia, "distancia_ataque",
		distancia_original + 10.0)
	_escribir(ruta_ia, modificado_ia)
	_check(RecargaEnVivo.aplicar(self, ruta_ia), "recarga la ficha de IA Warrok")
	_check(is_equal_approx(enemigo.distancia_ataque, distancia_original + 10.0),
		"la distancia de ataque cambia en vivo (%.0f)" % enemigo.distancia_ataque)
	_escribir(ruta_ia, texto_ia)
	RecargaEnVivo.aplicar(self, ruta_ia)
	_check(is_equal_approx(enemigo.distancia_ataque, distancia_original),
		"al restaurar vuelve la distancia original")

	# --- Ataque externo: editar su DefinicionZona en el .tres se aplica en vivo.
	var ataque_w: DefinicionAtaque = enemigo.definicion.ataque_por_id("ataque_manotazo")
	_check(ataque_w != null and ataque_w.zona != null,
		"Warrok tiene ataque externo con zona de golpe")
	if ataque_w != null and ataque_w.zona != null:
		var texto_ataque := FileAccess.get_file_as_string(ruta_ataque_w)
		var radio_original: float = ataque_w.zona.radio
		var viejo_radios := _cambiar_numero(texto_ataque, "radio", radio_original + 3.0)
		_escribir(ruta_ataque_w, viejo_radios)
		_check(RecargaEnVivo.aplicar(self, ruta_ataque_w),
			"recarga en vivo el ataque externo de Warrok")
		_check(is_equal_approx(enemigo.definicion.ataque_por_id(
				"ataque_manotazo").zona.radio, radio_original + 3.0)
			and is_equal_approx(enemigo.combate.ataque_por_indice(1).zona.radio,
				radio_original + 3.0),
			"la zona del ataque del enemigo cambia en vivo (%.1f)" % enemigo.definicion.ataque_por_id(
				"ataque_manotazo").zona.radio)
		_escribir(ruta_ataque_w, texto_ataque)
		RecargaEnVivo.aplicar(self, ruta_ataque_w)
		_check(is_equal_approx(enemigo.definicion.ataque_por_id(
				"ataque_manotazo").zona.radio, radio_original),
			"al restaurar vuelve la zona original del ataque")
		var servidor := ServidorPanel.new()
		var archivos: Array = servidor.call("_listar_tres")
		_check(archivos.has(RUTA_ATAQUE_WARROK),
			"el panel lista los ataques externos de las subcarpetas")

	# --- Edición externa con el juego en marcha: la vigilancia detecta el
	# cambio en disco (aquí en la carpeta temporal) y refresca el modo debug.
	var heroe: Node = load("res://scenes/artzai.tscn").instantiate()
	heroe.set("definicion", load(ruta_def_h))
	heroe.set_physics_process(false)
	escena.get_node("Mundo").add_child(heroe)
	for i in 3:
		await physics_frame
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
			var texto_atk := FileAccess.get_file_as_string(ruta_ataque_l)
			var dano_original: float = atk.dano
			var radio_original_atk: float = atk.zona.radio
			var texto_mod := _cambiar_numero(texto_atk, "dano", dano_original + 7.0)
			texto_mod = _cambiar_numero(texto_mod, "radio", radio_original_atk + 4.0)
			_check(texto_mod != texto_atk,
				"se puede editar el .tres del ataque en la prueba")
			if texto_mod != texto_atk:
				var huellas := RecargaEnVivo.huella_definiciones(_tmp_dir)
				_escribir(ruta_ataque_l, texto_mod)
				var cambiados := RecargaEnVivo.recargar_cambios(self, huellas, _tmp_dir)
				_check(cambiados.has(ruta_ataque_l),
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
				_escribir(ruta_ataque_l, texto_atk)
				RecargaEnVivo.recargar_cambios(self, huellas, _tmp_dir)
				_check(is_equal_approx(atk.dano, dano_original)
					and is_equal_approx(atk.zona.radio, radio_original_atk),
					"al restaurar vuelven los valores originales del ataque")
		modo.call("activar", false)

	escena.queue_free()
	await process_frame
	_limpiar_temporales()
	print("panel_vivo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _ruta_tmp(nombre: String) -> String:
	return _tmp_dir.path_join(nombre)


func _copiar_tres(origen: String, nombre: String, reemplazos: Dictionary = {}) -> String:
	var destino := _ruta_tmp(nombre)
	var lineas := FileAccess.get_file_as_string(origen).split("\n")
	for i in lineas.size():
		var linea := lineas[i]
		if linea.begins_with("[ext_resource"):
			for vieja in reemplazos:
				var clave := 'path="%s"' % vieja
				if linea.contains(clave):
					linea = linea.replace(clave, 'path="%s"' % reemplazos[vieja])
					# Quita el uid para que no resuelva al recurso real por UID.
					var pos := linea.find(' uid="')
					if pos >= 0:
						var fin := linea.find('"', pos + 6)
						if fin >= 0:
							linea = linea.substr(0, pos) + linea.substr(fin + 1)
					break
		lineas[i] = linea
	_escribir(destino, "\n".join(lineas))
	_tmp_files.append(destino)
	return destino


func _cambiar_numero(texto: String, campo: String, valor: float) -> String:
	var re := RegEx.new()
	re.compile("(?m)^%s = [-0-9.]+" % campo)
	var linea := "%s = %.1f" % [campo, valor]
	if re.search(texto) != null:
		return re.sub(texto, linea)
	# Si la ficha omitía el campo (estaba en su default), se inserta tras el
	# `script` de su subrecurso de movimiento/ajustes.
	if campo == "walk_speed":
		var marca := "script = ExtResource(\"5_movimiento\")\n"
		var idx := texto.find(marca)
		if idx >= 0:
			var pos := idx + marca.length()
			return texto.substr(0, pos) + linea + "\n" + texto.substr(pos)
	if campo == "distancia_ataque":
		var marca := "script = ExtResource(\"5_ajus\")\n"
		var idx := texto.find(marca)
		if idx >= 0:
			var pos := idx + marca.length()
			return texto.substr(0, pos) + linea + "\n" + texto.substr(pos)
	# Ataque: los campos van en el bloque [resource].
	var pos_recurso := texto.find("[resource]\n")
	if pos_recurso >= 0:
		var pos := texto.find("\n", pos_recurso + 11)
		if pos >= 0:
			return texto.substr(0, pos + 1) + linea + "\n" + texto.substr(pos + 1)
	return texto


func _escribir(ruta: String, texto: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


func _limpiar_temporales() -> void:
	for ruta in _tmp_files:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	_tmp_files.clear()
	if _tmp_dir != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_tmp_dir))


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
