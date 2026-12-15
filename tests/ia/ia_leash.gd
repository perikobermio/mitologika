extends SceneTree
## Fase IA 8.2: leash por radio y por tiempo, vuelta a casa y recuperación.
## Comprueba que al alejarse del hogar se entra en VOLVER, que al llegar se
## cura, se resetean cooldowns y se vuelve a PATRULLA, y que `leash_tiempo`
## corta una persecución aunque no se salga del radio.

var fallos := 0
var mundo: Node2D
var objetivo: Node2D


func _initialize() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoLeash"
	root.add_child(mundo)
	objetivo = Node2D.new()
	objetivo.global_position = Vector2(900, 300)
	mundo.add_child(objetivo)

	await _prueba_leash_radio()
	await _prueba_leash_tiempo()
	_finalizar()


func _prueba_leash_radio() -> void:
	var e := _crear_enemigo(Vector2(300, 300), 200.0, 0.0)
	await process_frame
	e.process_mode = Node.PROCESS_MODE_DISABLED
	var cerebro: CerebroIA = e.get("cerebro")
	cerebro.percepcion.definicion.vision_intervalo = 999.0
	cerebro.percepcion.definicion.oido_intervalo = 999.0
	cerebro.modos.cambiar(MaquinaModosIA.COMBATE)
	cerebro.memoria.objetivo = objetivo
	cerebro.memoria.recordar(objetivo.global_position)
	e.set("vida", 40.0)
	e.set("_cooldown", 5.0)

	# Alejarse del hogar dispara el leash.
	e.global_position = Vector2(620, 300)
	cerebro.actualizar(0.1)
	_check(cerebro.modos.modo == MaquinaModosIA.VOLVER,
		"a más de leash_radio del hogar entra en VOLVER")
	_check(cerebro.memoria.objetivo == null,
		"al volver suelta el objetivo")

	# Al llegar a casa se cura, se resetea el cooldown y se patrulla.
	e.global_position = cerebro.hogar
	cerebro.actualizar(0.1)
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"al llegar a casa vuelve a PATRULLA")
	_check(is_equal_approx(float(e.get("vida")), float(e.get("vida_max"))),
		"al llegar a casa recupera toda la vida (%.0f)" % float(e.get("vida")))
	e.call("_actualizar_control", 0.1)
	_check(is_zero_approx(float(e.get("_cooldown"))),
		"al llegar a casa reinicia el cooldown de ataque")
	e.queue_free()


func _prueba_leash_tiempo() -> void:
	var e := _crear_enemigo(Vector2(400, 300), 10000.0, 1.0)
	await process_frame
	e.process_mode = Node.PROCESS_MODE_DISABLED
	var cerebro: CerebroIA = e.get("cerebro")
	cerebro.percepcion.definicion.vision_intervalo = 999.0
	cerebro.percepcion.definicion.oido_intervalo = 999.0
	cerebro.modos.cambiar(MaquinaModosIA.COMBATE)
	cerebro.memoria.objetivo = objetivo
	cerebro.memoria.recordar(objetivo.global_position)

	var se_volvio := false
	for i in 8:
		cerebro.actualizar(0.2)
		if cerebro.modos.modo == MaquinaModosIA.VOLVER:
			se_volvio = true
	_check(se_volvio, "leash_tiempo corta la persecución aunque no se salga del radio")
	e.queue_free()


func _crear_enemigo(pos: Vector2, leash_radio: float, leash_tiempo: float) -> Node2D:
	var e: Node2D = load("res://scenes/artzai.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	var ficha: DefinicionPersonaje = load("res://definiciones/warrok.tres").duplicate(true)
	var ia := DefinicionIA.new()
	ia.id = "prueba_leash"
	ia.semilla = 13
	ia.percepcion = DefinicionPercepcion.new()
	var mov := DefinicionMovimientoIA.new()
	mov.leash_radio = leash_radio
	mov.leash_tiempo = leash_tiempo
	mov.radio_llegada = 12.0
	mov.curar_al_volver = true
	ia.movimiento = mov
	var comb := DefinicionCombateIA.new()
	comb.distancia_preferida = 60.0
	comb.banda_muerta = 8.0
	comb.strafe = false
	comb.separacion_aliados = 0.0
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
	print("ia_leash: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
