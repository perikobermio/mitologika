extends SceneTree
## Atajos del HUD (fase 4 parcial): tira inferior izquierda con hacha, rayo y
## poción, iconos procedurales, ranura activa y comportamiento sin `Estado`.

var fallos := 0


func _initialize() -> void:
	var estado: Node = root.get_node("Estado")
	await process_frame
	var hud := estado.get_node_or_null("HUD")
	_check(hud != null, "el HUD existe")
	if hud == null:
		_finalizar()
		return
	var atajos = hud.atajos
	_check(atajos != null, "la tira de atajos está montada en el HUD")
	if atajos == null:
		_finalizar()
		return
	_check(atajos.get_parent() == hud, "la tira cuelga de la raíz del HUD")
	_check(atajos.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"la tira no bloquea la entrada")
	_check(atajos.ranuras.size() == 3, "hay tres ranuras")
	var etiquetas := []
	var tipos := []
	for ranura in atajos.ranuras:
		etiquetas.append(String(ranura.get("etiqueta", "")))
		tipos.append(String(ranura.get("tipo", "")))
	_check(etiquetas == ["HACHA", "RAYO", "POCIÓN"],
		"las etiquetas son HACHA, RAYO y POCIÓN (%s)" % [etiquetas])
	_check(tipos == ["hacha", "rayo", "pocion"],
		"cada ranura declara su icono (%s)" % [tipos])
	var activas := 0
	for ranura in atajos.ranuras:
		if bool(ranura.get("activa", false)):
			activas += 1
	_check(activas == 1, "solo una ranura está activa y resaltada")
	_check(atajos.indice_activo >= 0 and atajos.indice_activo < 3,
		"el índice activo está dentro de la tira")
	_check(atajos.coste_magia > 0.0,
		"lee el coste del rayo de Estado (%.0f)" % atajos.coste_magia)

	# Los tres iconos procedurales existen y reciben el tipo correcto.
	var arte = load("res://scripts/hud/arte_hud.gd")
	_check(arte.has_method("icono_hacha") and arte.has_method("icono_rayo")
		and arte.has_method("icono_pocion"),
		"ArteHUD expone los tres iconos procedurales")

	var vista: Rect2 = root.get_visible_rect()
	var caja: Rect2 = atajos.get_global_rect()
	_check(caja.position.x >= 0.0 and caja.position.y >= 0.0
		and caja.end.x <= vista.size.x and caja.end.y <= vista.size.y,
		"la tira está dentro de la pantalla (%s)" % [caja])
	_check(caja.position.y > vista.size.y * 0.5,
		"la tira vive en la mitad inferior")
	_check(is_equal_approx(atajos.size.x, roundf(atajos.size.x))
		and is_equal_approx(atajos.size.y, roundf(atajos.size.y)),
		"el tamaño de la tira está en píxeles enteros")
	var esquina = hud.esquina
	_check(esquina != null and not caja.intersects(esquina.get_global_rect()),
		"la tira no se solapa con el bloque de barras")

	# Si no hay Estado, la pieza sigue montando y dibujando sin errores.
	var libre = load("res://scripts/hud/atajos.gd").new()
	libre.name = "AtajosSinEstado"
	root.add_child(libre)
	await process_frame
	_check(libre.ranuras.size() == 3,
		"la tira funciona sin Estado y mantiene sus tres ranuras")
	_check(libre.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"la versión sin Estado tampoco bloquea la entrada")
	_check(libre.coste_magia <= 0.0,
		"sin Estado no inventa coste de magia")
	libre.queue_free()
	await process_frame

	_finalizar()


func _finalizar() -> void:
	print("hud_atajos: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
