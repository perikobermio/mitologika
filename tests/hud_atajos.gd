extends SceneTree
## Atajos del HUD (fase 4 parcial): columna vertical compacta integrada bajo el
## medallón del avatar, con hacha, rayo y poción, iconos procedurales, ranura
## activa y comportamiento sin `Estado`.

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
	var esquina = hud.esquina
	_check(esquina != null, "la esquina del jugador existe")
	_check(atajos.get_parent() == esquina,
		"la tira está integrada en la esquina del jugador")
	_check(hud.atajos == esquina.atajos,
		"el HUD expone la tira integrada como hud.atajos")
	_check(not atajos.has_method("_dibujar_marco")
		and not atajos.usa_placa_contenedora(),
		"la columna no dibuja placa ni marco contenedor")
	_check(atajos.rellena_ranuras()
		and atajos.color_relleno.a >= 0.85
		and atajos.color_relleno.r < 0.1
		and atajos.color_relleno.g < 0.1
		and atajos.color_relleno.b < 0.1,
		"las ranuras tienen relleno negro casi opaco (%s)"
		% [atajos.color_relleno])
	_check(atajos.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"la columna no bloquea la entrada")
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
	var rellenas := 0
	for i in atajos.ranuras.size():
		if atajos.rellena_ranura(i):
			rellenas += 1
	_check(rellenas == 3, "las tres ranuras tienen relleno propio")
	var con_selector := 0
	for i in atajos.ranuras.size():
		if atajos.tiene_indicador(i):
			con_selector += 1
	_check(con_selector == 1, "solo la ranura activa muestra el selector")
	_check(atajos.tiene_indicador(atajos.indice_activo),
		"el selector apunta a la ranura activa")
	var selector_solo_activa := true
	for i in atajos.ranuras.size():
		if i != atajos.indice_activo and atajos.tiene_indicador(i):
			selector_solo_activa = false
	_check(selector_solo_activa,
		"las ranuras inactivas no muestran el selector")
	_check(atajos.coste_magia > 0.0,
		"lee el coste del rayo de Estado (%.0f)" % atajos.coste_magia)

	# Los tres iconos procedurales existen y reciben el tipo correcto.
	var arte = load("res://scripts/hud/arte_hud.gd")
	_check(arte.has_method("icono_hacha") and arte.has_method("icono_rayo")
		and arte.has_method("icono_pocion"),
		"ArteHUD expone los tres iconos procedurales")

	var vista: Rect2 = root.get_visible_rect()
	var caja: Rect2 = atajos.get_global_rect()
	var caja_esquina: Rect2 = esquina.get_global_rect()
	_check(caja.position.x >= 0.0 and caja.position.y >= 0.0
		and caja.end.x <= vista.size.x and caja.end.y <= vista.size.y,
		"la tira está dentro de la pantalla (%s)" % [caja])
	_check(caja.position.y < vista.size.y * 0.5,
		"la tira vive en la mitad superior")
	_check(caja.position.y >= caja_esquina.position.y + esquina.tamano_avatar,
		"la tira cuelga por debajo del medallón del avatar")
	_check(absf(caja.position.x - caja_esquina.position.x) < 2.0,
		"la tira comparte el margen izquierdo con el avatar")
	_check(is_equal_approx(atajos.size.x, roundf(atajos.size.x))
		and is_equal_approx(atajos.size.y, roundf(atajos.size.y)),
		"el tamaño de la columna está en píxeles enteros")
	_check(atajos.tamano_ranura.x <= 48.0 and atajos.tamano_ranura.y <= 48.0
		and atajos.tamano_ranura.x < 64.0 and atajos.tamano_ranura.y < 70.0,
		"las ranuras son compactas (%s)" % [atajos.tamano_ranura])

	var r0: Rect2 = atajos.rect_ranura(0)
	var r1: Rect2 = atajos.rect_ranura(1)
	var r2: Rect2 = atajos.rect_ranura(2)
	_check(is_equal_approx(r1.position.x, r0.position.x)
		and is_equal_approx(r2.position.x, r0.position.x),
		"las tres ranuras comparten la misma x: columna vertical")
	_check(r1.position.y >= r0.end.y and r2.position.y >= r1.end.y,
		"cada ranura queda debajo de la anterior sin solaparse")
	_check(r0.position.x >= 0.0 and r2.end.y <= atajos.size.y,
		"las ranuras caben dentro del Control de la columna")
	var r_activa: Rect2 = atajos.rect_ranura(atajos.indice_activo)
	var selector: Rect2 = atajos.rect_indicador(atajos.indice_activo)
	_check(selector.position.x >= 0.0 and selector.end.x <= r_activa.position.x
		and selector.end.y <= atajos.size.y,
		"el selector cabe a la izquierda del cuadro activo")
	_check(esquina.size.y >= atajos.position.y + r2.end.y,
		"el panel de la esquina crece hasta el último cuadro")
	_check(atajos.ancho_etiqueta("POCIÓN") <= atajos.tamano_ranura.x - 6.0,
		"la etiqueta más larga cabe en la ranura (%.1f px)"
		% atajos.ancho_etiqueta("POCIÓN"))
	_check(not caja.intersects(esquina.barra_vida.get_global_rect())
		and not caja.intersects(esquina.barra_magia.get_global_rect())
		and not caja.intersects(esquina.barra_stamina.get_global_rect()),
		"la columna no se solapa con las barras PS/magia/stamina")

	# La tira se oculta junto al HUD de combate al morir y vuelve al revivir.
	estado.ps = 0.0
	estado.cambio.emit()
	await process_frame
	_check(not atajos.visible, "al morir se oculta la tira con el HUD")
	_check(not esquina.visible, "al morir se oculta la esquina del jugador")
	estado.ps = estado.ps_max
	estado.cambio.emit()
	await process_frame
	_check(atajos.visible and esquina.visible,
		"al revivir vuelven la esquina y la tira")

	# Si no hay Estado, la pieza sigue montando y dibujando sin errores.
	var libre = load("res://scripts/hud/atajos.gd").new()
	libre.name = "AtajosSinEstado"
	root.add_child(libre)
	await process_frame
	_check(libre.ranuras.size() == 3,
		"la columna funciona sin Estado y mantiene sus tres ranuras")
	_check(libre.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"la versión sin Estado tampoco bloquea la entrada")
	_check(libre.coste_magia <= 0.0,
		"sin Estado no inventa coste de magia")
	_check(libre.get_global_rect().position.y < vista.size.y * 0.5,
		"sin Estado la columna también se monta arriba")
	_check(libre.rect_ranura(1).position.y > libre.rect_ranura(0).position.y
		and is_equal_approx(libre.rect_ranura(1).position.x,
			libre.rect_ranura(0).position.x),
		"sin Estado las ranuras también se apilan en vertical")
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
