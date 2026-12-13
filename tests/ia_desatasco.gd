extends SceneTree
## Desatasco de un enemigo grande contra un obstáculo de `Capas.MUNDO`.
##
## Reproduce el bug del Warrok 3× (cápsula de 54 px, radio 27) clavado contra
## una caja. Sin navmesh se apoya en el steering + evasión local; con navmesh,
## además se comprueba que la capa se construye con el radio real y que se
## reconstruye si después se pide uno mayor.

var fallos := 0


func _initialize() -> void:
	await _probar_sin_navmesh()
	await _probar_con_navmesh_y_radio()
	_finalizar()


func _probar_sin_navmesh() -> void:
	var mundo := _crear_mundo(false)
	var objetivo := _crear_objetivo(mundo, Vector2(700, 300))
	_crear_caja(mundo, Vector2(450, 300), Vector2(140, 200))
	var enemigo := _crear_enemigo(mundo, Vector2(300, 300))
	await process_frame
	var cerebro: CerebroIA = enemigo.get("cerebro")
	_preparar_brain(cerebro, objetivo)
	_check(not cerebro.navegacion.usar_navegacion(),
		"sin Fondo se usa steering + evasión local")
	_check(is_equal_approx(cerebro.navegacion.radio_cuerpo(), 27.0),
		"el radio real de Warrok es 27 px (radio_pies 9 × escala 3)")
	var r := await _perseguir(enemigo, objetivo, cerebro, 1400)
	_check(not bool(r["volvio"]), "sin navmesh no abandona por el leash")
	_check(float(r["minimo"]) < 50.0,
		"sin navmesh rodea la caja y llega (mínimo %.0f px)" % float(r["minimo"]))
	mundo.queue_free()
	await process_frame


func _probar_con_navmesh_y_radio() -> void:
	var mundo := _crear_mundo(true)
	var objetivo := _crear_objetivo(mundo, Vector2(700, 300))
	_crear_caja(mundo, Vector2(450, 300), Vector2(140, 200))
	var enemigo := _crear_enemigo(mundo, Vector2(300, 300))
	await process_frame
	var cerebro: CerebroIA = enemigo.get("cerebro")
	_preparar_brain(cerebro, objetivo)
	_check(cerebro.navegacion.usar_navegacion(),
		"con Fondo se construye la capa de navegación")
	var region := cerebro.navegacion.region
	_check(region != null, "hay NavigationRegion2D")
	if region:
		var radio_nav := float(region.get_meta("navegacion_ia_radio", 0.0))
		_check(radio_nav >= 26.5,
			"el navmesh usa el radio real del enemigo (%.1f px)" % radio_nav)
	var r := await _perseguir(enemigo, objetivo, cerebro, 1400)
	_check(not bool(r["volvio"]), "con navmesh no abandona por el leash")
	_check(float(r["minimo"]) < 50.0,
		"con navmesh rodea la caja y llega (mínimo %.0f px)" % float(r["minimo"]))
	# Reconstrucción si otro enemigo pide más radio.
	if region:
		var def_mayor := DefinicionMovimientoIA.new()
		def_mayor.radio_agente = 12.0
		var region_mayor := CapaNavegacion.asegurar(mundo, def_mayor, 40.0)
		_check(region_mayor == region, "se reutiliza la región existente")
		_check(float(region.get_meta("navegacion_ia_radio", 0.0)) >= 39.5,
			"la región se reconstruye con un radio mayor (%.1f)"
			% float(region.get_meta("navegacion_ia_radio", 0.0)))
	mundo.queue_free()
	await process_frame


func _crear_mundo(con_fondo: bool) -> Node2D:
	var mundo := Node2D.new()
	mundo.name = "MundoDesatasco"
	root.add_child(mundo)
	if con_fondo:
		var fondo := Sprite2D.new()
		fondo.name = "Fondo"
		fondo.centered = false
		var img := Image.create(800, 600, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.18, 0.18, 0.22))
		fondo.texture = ImageTexture.create_from_image(img)
		mundo.add_child(fondo)
	return mundo


func _crear_objetivo(mundo: Node2D, pos: Vector2) -> Node2D:
	var objetivo := Node2D.new()
	objetivo.name = "ObjetivoDesatasco"
	objetivo.global_position = pos
	mundo.add_child(objetivo)
	return objetivo


func _crear_caja(mundo: Node2D, pos: Vector2, tam: Vector2) -> void:
	var caja := StaticBody2D.new()
	caja.name = "CajaDesatasco"
	caja.collision_layer = Capas.MUNDO
	caja.global_position = pos
	var forma := RectangleShape2D.new()
	forma.size = tam
	var col := CollisionShape2D.new()
	col.shape = forma
	caja.add_child(col)
	mundo.add_child(caja)


func _crear_enemigo(mundo: Node2D, pos: Vector2) -> Node2D:
	var e: Node2D = load("res://scenes/warrok_enemigo.tscn").instantiate()
	e.global_position = pos
	mundo.add_child(e)
	e.set("atacar", false)
	# Velocidad de prueba: el bug es de geometría/evasión, no de balance.
	e.set("walk_speed", 100.0)
	return e


func _preparar_brain(cerebro: CerebroIA, objetivo: Node2D) -> void:
	cerebro.percepcion.definicion.vision_intervalo = 999.0
	cerebro.percepcion.definicion.oido_intervalo = 999.0
	cerebro.memoria.objetivo = objetivo
	cerebro.memoria.recordar(objetivo.global_position)
	cerebro.modos.cambiar(MaquinaModosIA.COMBATE)


func _perseguir(enemigo: Node2D, objetivo: Node2D, cerebro: CerebroIA,
		max_frames: int) -> Dictionary:
	var minimo := enemigo.global_position.distance_to(objetivo.global_position)
	var volvio := false
	var frames := 0
	while frames < max_frames:
		await physics_frame
		frames += 1
		var d := enemigo.global_position.distance_to(objetivo.global_position)
		minimo = minf(minimo, d)
		if cerebro.modos.modo == MaquinaModosIA.VOLVER:
			volvio = true
		if d < 45.0:
			break
	return {"minimo": minimo, "volvio": volvio, "frames": frames}


func _finalizar() -> void:
	print("ia_desatasco: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
