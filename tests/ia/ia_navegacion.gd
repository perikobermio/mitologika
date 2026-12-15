extends SceneTree
## Fase IA 8.2: navegación con navmesh.
## Monta una escena mínima (Fondo + Muros) con una pared que parte el mapa y
## comprueba que `CapaNavegacion` hornea un navmesh en runtime y que el enemigo
## rodea la pared con `NavigationAgent2D` en lugar de quedarse pegado a ella.

var fallos := 0
var mundo: Node2D
var heroe: Node2D
var enemigo: Node2D
var cerebro: CerebroIA


func _initialize() -> void:
	mundo = _crear_mundo()
	heroe = _crear_dummy(Vector2(150, 300))
	_crear_muro(Rect2(400, 80, 60, 440))   # deja huecos arriba (0..80) y abajo (520..600)
	var mov := _movimiento()
	var comb := _combate()
	enemigo = _crear_enemigo(Vector2(650, 300), mov, comb)
	await process_frame
	cerebro = enemigo.get("cerebro") as CerebroIA

	# El enemigo persigue la última posición conocida sin ver: no dependemos de
	# la percepción real ni de la posición actual del héroe.
	cerebro.percepcion.definicion.vision_intervalo = 999.0
	cerebro.percepcion.definicion.oido_intervalo = 999.0
	cerebro.memoria.objetivo = heroe
	cerebro.memoria.recordar(heroe.global_position)
	cerebro.modos.cambiar(MaquinaModosIA.COMBATE)

	var desvio_max := 0.0
	var paso_hueco := false
	for i in 600:
		await physics_frame
		desvio_max = maxf(desvio_max, absf(enemigo.global_position.y - 300.0))
		if absf(enemigo.global_position.y - 300.0) > 110.0:
			paso_hueco = true
		if enemigo.global_position.distance_to(heroe.global_position) < 35.0:
			break

	_check(cerebro.navegacion != null, "el cerebro crea NavegacionEnemigo")
	if cerebro.navegacion:
		_check(cerebro.navegacion.usar_navegacion(),
			"la escena genera una capa de navegación en runtime")
		_check(cerebro.navegacion.agente != null,
			"hay NavigationAgent2D para el path following")
		_check(cerebro.navegacion.region != null,
			"hay NavigationRegion2D con el navmesh horneado")
	_check(desvio_max > 50.0,
		"el enemigo se aparta de la línea recta para rodear la pared (%.1f px)" % desvio_max)
	_check(paso_hueco, "pasa por el hueco de la pared (no la atraviesa)")
	_check(enemigo.global_position.distance_to(heroe.global_position) < 45.0,
		"termina junto a la última posición conocida (%.1f px)" % \
			enemigo.global_position.distance_to(heroe.global_position))

	_finalizar()


func _crear_mundo() -> Node2D:
	var nodo := Node2D.new()
	nodo.name = "MundoPrueba"
	root.add_child(nodo)
	var fondo := Sprite2D.new()
	fondo.name = "Fondo"
	fondo.centered = false
	var img := Image.create(800, 600, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.18, 0.18, 0.22))
	fondo.texture = ImageTexture.create_from_image(img)
	nodo.add_child(fondo)
	var muros := StaticBody2D.new()
	muros.name = "Muros"
	muros.collision_layer = Capas.MUNDO
	nodo.add_child(muros)
	return nodo


func _crear_muro(rect: Rect2) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.collision_layer = Capas.MUNDO
	var forma := RectangleShape2D.new()
	forma.size = rect.size
	var col := CollisionShape2D.new()
	col.shape = forma
	col.position = rect.get_center()
	cuerpo.add_child(col)
	mundo.add_child(cuerpo)


func _crear_dummy(pos: Vector2) -> Node2D:
	# Nodo sin grupo "heroe` a propósito: la percepción no debe encontrarlo
	# (el test coloca el objetivo directamente en la memoria). Así no depende
	# del héroe real ni de su física.
	var nodo := Node2D.new()
	nodo.name = "ObjetivoDummy"
	nodo.global_position = pos
	mundo.add_child(nodo)
	return nodo


func _movimiento() -> DefinicionMovimientoIA:
	var d := DefinicionMovimientoIA.new()
	d.usar_navegacion = true
	d.repath_intervalo = 0.2
	d.radio_agente = 12.0
	d.celda_navegacion = 12.0
	d.radio_llegada = 10.0
	d.leash_radio = 10000.0
	d.leash_tiempo = 0.0
	return d


func _combate() -> DefinicionCombateIA:
	var d := DefinicionCombateIA.new()
	d.distancia_preferida = 30.0
	d.banda_muerta = 5.0
	d.retroceder_si_cerca = false
	d.distancia_retroceso = 0.0
	d.strafe = false
	d.separacion_aliados = 0.0
	return d


func _crear_enemigo(pos: Vector2, mov: DefinicionMovimientoIA,
		comb: DefinicionCombateIA) -> Node2D:
	var e: Node2D = load("res://scenes/artzai.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	var ficha: DefinicionPersonaje = load("res://definiciones/warrok.tres").duplicate(true)
	var ia := DefinicionIA.new()
	ia.id = "prueba_nav"
	ia.semilla = 7
	ia.percepcion = DefinicionPercepcion.new()
	ia.movimiento = mov
	ia.combate = comb
	ficha.ia = ia
	e.set("definicion", ficha)
	e.set("sparring", false)
	e.set("estatico", false)
	e.set("atacar", false)
	# La ficha de Warrok anda a 70 px/s; el test necesita recorrer el desvío
	# de la pared en un presupuesto acotado de frames.
	e.set("walk_speed", 120.0)
	e.global_position = pos
	mundo.add_child(e)
	return e


func _finalizar() -> void:
	print("ia_navegacion: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
