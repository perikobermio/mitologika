extends SceneTree
## IA 8.2: persecución real de Warrok en una escena abierta con un pilar en
## medio. El test lo agravia a distancia y comprueba que la navegación en
## runtime y el path following lo llevan hasta el héroe sin clavarse en el
## obstáculo ni rendirse con el leash.

var fallos := 0


func _initialize() -> void:
	var escena: Node2D = EscenaPrueba.escena_abierta()
	root.add_child(escena)
	# Pilar de prueba entre el punto de inicio y el héroe.
	var pilar := _crear_pilar(escena, Vector2(690, 540), Vector2(40, 120))
	for i in 5:
		await physics_frame
	var heroe: Node2D = escena.get_node("Mundo/Artzai")
	# El Warrok móvil lo crea el test (`EscenaPrueba.warrok_movil`). El sparring
	# de la escena abierta se aparta para que no estorbe.
	var warrok: Node2D = EscenaPrueba.warrok_movil(escena)
	var sparring: Node2D = escena.get_node_or_null("Mundo/Warrok")
	_check(warrok != null, "hay un Warrok móvil en la escena")
	if warrok == null:
		_finalizar()
		return
	if sparring:
		sparring.set_physics_process(false)
		sparring.global_position = Vector2(3000, 3000)
	var cerebro: CerebroIA = warrok.get("cerebro")
	_check(cerebro != null, "Warrok tiene cerebro")
	if cerebro == null:
		_finalizar()
		return
	_check(not bool(warrok.get("estatico")), "Warrok se mueve en la escena")

	# Caso 1: cruza la escena y rodea el pilar.
	var r1: Dictionary = await _perseguir(warrok, heroe, cerebro,
		Vector2(480, 600), Vector2(900, 450), 540, pilar)
	_check(bool(r1["movio"]), "caso 1: se desplaza de verdad")
	_check(not bool(r1["volvio"]), "caso 1: no abandona por el leash")
	_check(float(r1["minimo"]) < 140.0,
		"caso 1: llega al alcance (mínimo %.0f px)" % float(r1["minimo"]))
	_check(not bool(r1["entro_pilar"]), "caso 1: no atraviesa el pilar")

	# Caso 2: el pilar queda justo entre el enemigo y el héroe.
	var r2: Dictionary = await _perseguir(warrok, heroe, cerebro,
		Vector2(620, 540), Vector2(760, 540), 360, pilar)
	_check(bool(r2["movio"]), "caso 2: rodea el pilar, no se queda quieto")
	_check(not bool(r2["volvio"]), "caso 2: no abandona por el leash")
	_check(float(r2["minimo"]) < 130.0,
		"caso 2: llega al otro lado del pilar (mínimo %.0f px)" % float(r2["minimo"]))
	_check(not bool(r2["entro_pilar"]), "caso 2: no atraviesa el pilar")

	# Caso 3: la navegación en runtime está activa.
	_check(cerebro.navegacion.usar_navegacion(),
		"caso 3: la escena genera capa de navegación en runtime")
	_check(cerebro.navegacion.region != null,
		"caso 3: hay NavigationRegion2D con el navmesh horneado")

	_finalizar()


func _crear_pilar(escena: Node2D, pos: Vector2, tam: Vector2) -> Rect2:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "PilarPrueba"
	cuerpo.collision_layer = Capas.MUNDO
	cuerpo.collision_mask = 0
	cuerpo.global_position = pos
	var forma := RectangleShape2D.new()
	forma.size = tam
	var col := CollisionShape2D.new()
	col.shape = forma
	cuerpo.add_child(col)
	escena.add_child(cuerpo)
	return Rect2(pos - tam * 0.5, tam)


func _perseguir(warrok: Node2D, heroe: Node2D, cerebro: CerebroIA,
		desde: Vector2, hasta: Vector2, max_frames: int, pilar: Rect2) -> Dictionary:
	warrok.global_position = desde
	heroe.global_position = hasta
	cerebro.configurar(warrok)
	await physics_frame
	cerebro.recibir_dano(1.0, heroe)
	var distancia_inicial := warrok.global_position.distance_to(heroe.global_position)
	var minimo := distancia_inicial
	var volvio := false
	var movio := false
	var entro_pilar := false
	var frames := 0
	while frames < max_frames:
		await physics_frame
		frames += 1
		var d := warrok.global_position.distance_to(heroe.global_position)
		minimo = minf(minimo, d)
		movio = movio or warrok.get_real_velocity().length() > 20.0
		entro_pilar = entro_pilar or pilar.has_point(warrok.global_position)
		if cerebro.modos.modo == MaquinaModosIA.VOLVER:
			volvio = true
		if d < 120.0:
			break
	return {"minimo": minimo, "volvio": volvio, "movio": movio,
		"entro_pilar": entro_pilar}


func _finalizar() -> void:
	print("ia_persecucion: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
