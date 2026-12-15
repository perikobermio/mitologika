extends SceneTree
## Fase IA 8.2: spacing, strafe y separación de aliados.
## Simula el plan táctico sin física: comprueba la banda muerta (no vibra entre
## acercarse y retroceder), que los aliados se repelen y que ocho enemigos
## amontonados en el mismo punto acaban separados.

var fallos := 0
var mundo: Node2D
var objetivo: Node2D
var enemigos: Array[Node2D] = []


func _initialize() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoSpacing"
	root.add_child(mundo)
	objetivo = Node2D.new()
	objetivo.global_position = Vector2(500, 300)
	mundo.add_child(objetivo)

	for i in 8:
		enemigos.append(_crear_enemigo(Vector2(380, 300)))
	await process_frame
	for n in enemigos:
		n.process_mode = Node.PROCESS_MODE_DISABLED

	# ------------------------------------------------- Banda muerta ----
	var e := enemigos[0]
	var c: CerebroIA = e.get("cerebro")
	e.global_position = objetivo.global_position + Vector2(100, 0)
	c.tactica.planear(0.1, objetivo, true, objetivo.global_position)
	_check(c.tactica.modo == "orbitar",
		"en distancia_preferida orbita (modo=%s)" % c.tactica.modo)
	c.tactica.planear(0.1, objetivo, true, objetivo.global_position)
	_check(c.tactica.modo == "orbitar",
		"dentro de la banda no cambia de modo en el frame siguiente")

	# ------------------------------------------------- Separación ----
	for n in enemigos:
		n.global_position = Vector2(380, 300)
	c = enemigos[0].get("cerebro")
	c.tactica.planear(0.1, objetivo, true, objetivo.global_position)
	_check(c.tactica.separacion.length() > 0.0,
		"un aliado pegado genera empuje de separación")

	var dt := 0.1
	for paso in 120:
		for n in enemigos:
			var cereb: CerebroIA = n.get("cerebro")
			cereb.tactica.planear(dt, objetivo, true, objetivo.global_position)
			var dir: Vector2 = cereb.tactica.direccion_final()
			n.global_position += ControladorMovimiento.suelo_a_pantalla(dir) * 70.0 * dt

	var distancia_min := INF
	for i in enemigos.size():
		for j in range(i + 1, enemigos.size()):
			distancia_min = minf(distancia_min,
				enemigos[i].global_position.distance_to(enemigos[j].global_position))
	_check(distancia_min > 20.0,
		"los aliados no se apilan en el mismo píxel (mínima %.1f px)" % distancia_min)

	# ------------------------------------------------- Retroceso ----
	var solo := enemigos[7]
	for i in enemigos.size() - 1:
		enemigos[i].global_position = Vector2(2000, 2000)
	solo.global_position = objetivo.global_position + Vector2(30, 0)
	var cs: CerebroIA = solo.get("cerebro")
	cs.tactica.planear(0.1, objetivo, true, objetivo.global_position)
	_check(cs.tactica.modo == "retroceder",
		"si el objetivo se pega, retrocede (modo=%s)" % cs.tactica.modo)
	var fuera := (solo.global_position - objetivo.global_position).normalized()
	_check(cs.tactica.direccion_final().dot(fuera) > 0.0,
		"el retroceso apunta en sentido contrario al objetivo")
	solo.movimiento.encarar(ControladorMovimiento.angulo_de(
		objetivo.global_position - solo.global_position))
	solo._entrada_animacion = cs.tactica.direccion_final()
	var animacion = solo.get("animacion")
	_check(str(animacion.call("_variante_locomocion", "walk")) == "walk_back",
		"la dirección táctica de retroceso elige walk_back en la IA")
	_check(str(animacion.call("_variante_locomocion", "run")) == "run_back",
		"el selector de carrera elige run_back al alejarse")

	_finalizar()


func _crear_enemigo(pos: Vector2) -> Node2D:
	var e: Node2D = load("res://scenes/artzai.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	var ficha: DefinicionPersonaje = load("res://definiciones/warrok.tres").duplicate(true)
	var ia := DefinicionIA.new()
	ia.id = "prueba_spacing"
	ia.semilla = 17
	ia.percepcion = DefinicionPercepcion.new()
	var mov := DefinicionMovimientoIA.new()
	mov.leash_radio = 10000.0
	mov.leash_tiempo = 0.0
	ia.movimiento = mov
	var comb := DefinicionCombateIA.new()
	comb.distancia_preferida = 100.0
	comb.banda_muerta = 18.0
	comb.distancia_retroceso = 55.0
	comb.retroceder_si_cerca = true
	comb.strafe = true
	comb.strafe_cambio = 1.2
	comb.separacion_aliados = 70.0
	comb.separacion_peso = 1.0
	ia.combate = comb
	ficha.ia = ia
	e.set("definicion", ficha)
	e.set("sparring", false)
	e.set("estatico", false)
	e.set("atacar", false)
	e.global_position = pos
	mundo.add_child(e)
	e.set_physics_process(false)
	return e


func _finalizar() -> void:
	print("ia_spacing: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
