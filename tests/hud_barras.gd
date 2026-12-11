extends SceneTree
## HUD de barras (fases 1 y 2): separación estado/HUD, rastro retardado,
## píxeles enteros, avisos de recurso y ocultación de stamina llena.

var fallos := 0
var estado: Node
var esquina


func _initialize() -> void:
	estado = root.get_node("Estado")
	await process_frame

	var hud := estado.get_node_or_null("HUD")
	_check(hud != null, "el HUD es un nodo aparte dentro de la capa del Estado")
	if hud:
		_check(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"el HUD no bloquea la entrada")
		esquina = hud.esquina
	_check(esquina != null, "la esquina del jugador existe")
	if esquina == null:
		_finalizar()
		return
	_check(esquina.barra_vida != null and esquina.barra_magia != null
		and esquina.barra_stamina != null, "las tres barras están montadas")
	_probar_numeros()

	await _probar_vida_y_rastro()
	await _probar_magia()
	await _probar_stamina()
	await _probar_api()
	_finalizar()


func _probar_numeros() -> void:
	var barra = esquina.barra_vida
	_check(barra.numeros_visibles(), "la vida muestra números por defecto")
	_check(barra.texto_numeros() == "%d/%d" % [roundi(barra.valor), roundi(barra.maximo)],
		"el formato es actual/máximo (%s)" % barra.texto_numeros())
	_check(barra.tamano_texto_efectivo() <= int(barra.estilo.tamano_texto),
		"el texto no crece por encima del estilo")
	_check(_cabe_texto(barra), "el texto cabe en el ancho de la barra")
	_check(esquina.barra_magia.numeros_visibles(),
		"la magia también muestra números")
	_check(esquina.barra_stamina.numeros_visibles(),
		"la stamina también muestra números")

	# Los dos flags deben poder apagarlos: barra o estilo.
	barra.mostrar_numeros = false
	_check(not barra.numeros_visibles(), "el flag de la barra apaga los números")
	barra.mostrar_numeros = true
	barra.estilo.mostrar_numeros = false
	_check(not barra.numeros_visibles(), "el flag del estilo apaga los números")
	barra.estilo.mostrar_numeros = true
	_check(barra.numeros_visibles(), "al reactivar los flags vuelven los números")


func _probar_vida_y_rastro() -> void:
	var barra = esquina.barra_vida
	_check(barra.valor > 0.0, "la vida arranca con valor")
	_check(is_equal_approx(barra.size.x, roundf(barra.size.x)),
		"el largo de la barra está en píxeles enteros (%.1f)" % barra.size.x)

	estado.ps = estado.ps_max
	estado.cambio.emit()
	await process_frame
	var inicial = barra.valor
	_check(is_equal_approx(barra.rastro, inicial), "sin daño no hay rastro")

	estado.danar(25.0)
	await process_frame
	_check(is_equal_approx(barra.valor, inicial - 25.0),
		"el relleno baja al instante (%.0f)" % barra.valor)
	_check(barra.texto_numeros() == "%d/%d" % [roundi(barra.valor), roundi(barra.maximo)],
		"el número acompaña al valor tras el daño (%s)" % barra.texto_numeros())
	_check(barra.rastro > barra.valor,
		"el rastro conserva el tramo perdido (rastro %.0f, relleno %.0f)" % [
			barra.rastro, barra.valor])

	await create_timer(0.20).timeout
	_check(barra.rastro > barra.valor, "el rastro espera antes de bajar")
	await create_timer(1.00).timeout
	_check(barra.rastro <= barra.valor + 0.1,
		"el rastro termina alcanzando el relleno (%.1f)" % barra.rastro)


func _probar_magia() -> void:
	var barra = esquina.barra_magia
	var avisada := [false]
	estado.recurso_insuficiente.connect(func(tipo: String):
		if tipo == "magia":
			avisada[0] = true)
	estado.magia = 0.0
	estado.cambio.emit()
	_check(not estado.tiene_magia(10.0), "sin magia no se puede lanzar")
	_check(avisada[0], "el Estado avisa de magia insuficiente")
	_check(barra.aviso_restante > 0.0, "la barra de magia muestra el aviso")
	_check(is_equal_approx(barra.valor, 0.0), "la barra refleja la magia agotada")


func _probar_stamina() -> void:
	var barra = esquina.barra_stamina
	estado.stamina = estado.stamina_max
	estado.cambio.emit()
	await create_timer(0.45).timeout
	_check(barra.modulate.a < 0.15, "la stamina llena se oculta (alfa %.2f)" % barra.modulate.a)

	_check(estado.gastar_stamina(30.0), "se puede gastar stamina")
	await create_timer(0.25).timeout
	_check(barra.modulate.a > 0.7, "al gastarla vuelve a mostrarse (alfa %.2f)" % barra.modulate.a)
	_check(is_equal_approx(barra.valor, estado.stamina_max - 30.0),
		"la barra sigue el valor real")

	estado.stamina = 0.0
	estado.cambio.emit()
	_check(barra.agotada, "sin stamina la barra marca agotamiento")
	_check(not estado.gastar_stamina(999.0), "gastar de más falla")
	_check(barra.aviso_restante > 0.0, "la barra de stamina muestra el aviso")
	_check(estado.stamina >= 0.0, "la stamina nunca es negativa")


func _cabe_texto(barra) -> bool:
	var fuente = barra.fuente_numeros()
	var tamano: int = barra.tamano_texto_efectivo()
	var ancho: float = fuente.get_string_size(barra.texto_numeros(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, tamano).x
	return ancho <= barra.size.x - 3.0


func _probar_api() -> void:
	var def = load("res://definiciones/abade.tres")
	estado.configurar(def)
	_check(estado.ps_max > 0.0 and estado.stamina_max > 0.0,
		"configurar() conserva la API y recalcula los máximos")
	estado.curar(5.0)
	estado.subir_nivel()
	_check(estado.nivel >= 2, "subir_nivel() sigue funcionando")
	_check(estado.ps <= estado.ps_max, "la vida no pasa del máximo")


func _finalizar() -> void:
	print("hud_barras: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
