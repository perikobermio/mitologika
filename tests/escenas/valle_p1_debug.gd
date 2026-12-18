extends SceneTree
## Modo debug F2 en la escena principal del valle 3D:
##  - el panel global sigue disponible (autoload ModoDebug);
##  - selecciona el héroe y el objetivo 3D por rayo de cámara;
##  - edita en vivo los parámetros de ataque de Artzai y el radio de hurt 3D;
##  - las guías 3D muestran hurtbox y zona de ataque, y se ocultan al salir.

var fallos := 0


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/valle_p1.tscn") as PackedScene
	_check(packed != null, "carga scenes/valle_p1.tscn")
	_check(ProjectSettings.get_setting("application/run/main_scene")
		== "res://scenes/valle_p1.tscn", "el valle es la escena principal")
	if packed == null:
		_finalizar()
		return
	var escena: Node3D = packed.instantiate() as Node3D
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: CharacterBody3D = escena.get_node("Heroe") as CharacterBody3D
	var objetivo: Node3D = escena.get_node("Objetivo3D") as Node3D
	var modo: Node = root.get_node_or_null("ModoDebug")
	_check(modo != null, "el autoload ModoDebug está cargado")
	if modo == null or heroe == null or objetivo == null:
		_finalizar()
		if escena != null:
			escena.queue_free()
		return
	modo.call("activar", false)
	_check(heroe.get("definicion") is DefinicionPersonaje,
		"el héroe 3D expone su DefinicionPersonaje al debug")
	_check(objetivo.get("definicion") is DefinicionPersonaje,
		"el objetivo 3D expone su DefinicionPersonaje al debug")

	var guia_h: Node = escena.get_node_or_null("GuiaDebug3D_Heroe")
	var guia_o: Node = escena.get_node_or_null("GuiaDebug3D_Objetivo3D")
	_check(guia_h != null and guia_o != null,
		"el valle monta las guías debug 3D de héroe y objetivo")
	if guia_h != null:
		_check(not guia_h.visible, "la guía 3D arranca oculta con el modo apagado")

	# --- F2 activa; las guías se ven y generan geometría de hurtbox.
	modo.call("activar", true)
	await process_frame
	await process_frame
	if guia_h != null:
		_check(guia_h.visible, "la guía 3D se muestra con el modo debug activo")
		var malla_hurt: MeshInstance3D = guia_h.get_node_or_null("HurtRelleno")
		var hurt_borde: MeshInstance3D = guia_h.get_node_or_null("HurtBorde")
		_check(malla_hurt != null and hurt_borde != null
			and (malla_hurt.mesh as ImmediateMesh).get_surface_count() > 0
			and (hurt_borde.mesh as ImmediateMesh).get_surface_count() > 0,
			"la guía dibuja el relleno y el borde de la hurtbox")

	# --- Selección del héroe y del objetivo por rayo de cámara.
	var cam := escena.get_node("Camara") as Camera3D
	var pantalla_h := cam.unproject_position(heroe.global_position + Vector3.UP)
	var elegido_h: Node = modo.call("personaje_3d_en", pantalla_h)
	_check(elegido_h == heroe, "el rayo de cámara selecciona al héroe 3D")
	var pantalla_o := cam.unproject_position(objetivo.global_position + Vector3.UP)
	var elegido_o: Node = modo.call("personaje_3d_en", pantalla_o)
	_check(elegido_o == objetivo, "el rayo de cámara selecciona al objetivo 3D")

	# --- Editor de ataques del héroe en el panel F2.
	modo.call("seleccionar", heroe)
	var ataques: Array = modo.call("ataques_personaje")
	var idx_ligero := -1
	for i in ataques.size():
		if String(ataques[i].id) == "ataque_ligero":
			idx_ligero = i
			break
	_check(idx_ligero >= 0, "el editor lista los ataques de Artzai (%d)" % ataques.size())
	var ui: Node = modo.get_node_or_null("DebugUI")
	var etiqueta: Label = ui.get("_label") if ui != null else null
	_check(etiqueta != null and etiqueta.text.contains("Artzai")
		and etiqueta.text.contains("Radio de hurt"),
		"el panel muestra el héroe 3D y su radio de hurt")
	if idx_ligero >= 0:
		modo.call("seleccionar_ataque_indice", idx_ligero)
		var ataque: DefinicionAtaque = ataques[idx_ligero]
		var filas: Array = modo.call("filas_parametros")
		var i_radio := _indice_clave(filas, "zona.radio")
		_check(i_radio >= 0, "el ataque 3D muestra zona.radio")
		if i_radio >= 0:
			var original: float = ataque.zona.radio
			modo.call("seleccionar_fila", i_radio)
			modo.call("cambiar_valor_actual", 1.0, 1.0)
			_check(ataque.zona.radio > original,
				"el panel edita el radio de ataque en vivo (%.0f -> %.0f)"
					% [original, ataque.zona.radio])
			modo.call("restaurar_fila_actual")
			_check(is_equal_approx(ataque.zona.radio, original),
				"Enter restaura el radio de ataque")
		await process_frame
		await process_frame
		if guia_h != null:
			var malla_atk: MeshInstance3D = guia_h.get_node_or_null("AtaqueRelleno")
			_check(modo.get("ataque_fijado")
				and malla_atk != null
				and (malla_atk.mesh as ImmediateMesh).get_surface_count() > 0,
				"el ataque elegido se dibuja como vista previa en el valle")

	# --- Radio de hurt 3D editable sin tocar la definición compartida.
	var filas_h: Array = modo.call("filas_parametros")
	var i_hurt := _indice_clave(filas_h, "hurt.radio")
	_check(i_hurt >= 0, "el editor 3D incluye hurt.radio")
	if i_hurt >= 0:
		var radio_antes: float = float(heroe.get("radio_hurtbox"))
		modo.call("seleccionar_fila", i_hurt)
		modo.call("cambiar_valor_actual", 1.0, 1.0)
		_check(float(heroe.get("radio_hurtbox")) > radio_antes,
			"hurt.radio edita el radio 3D del héroe (%.2f -> %.2f)"
				% [radio_antes, float(heroe.get("radio_hurtbox"))])
		modo.call("restaurar_fila_actual")

	# --- Al salir del modo se ocultan las guías.
	modo.call("activar", false)
	await process_frame
	if guia_h != null:
		_check(not guia_h.visible, "la guía 3D se oculta al salir del modo debug")

	escena.queue_free()
	await process_frame
	_finalizar()


func _indice_clave(filas: Array, clave: String) -> int:
	for i in filas.size():
		if String(filas[i].get("clave", "")) == clave:
			return i
	return -1


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)


func _finalizar() -> void:
	print("valle_p1_debug: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)
