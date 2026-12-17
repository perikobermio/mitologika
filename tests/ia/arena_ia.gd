extends SceneTree
## La Warrok de la arena (escena inicial) en la escena real, con muros y
## columnas: sin poise (cada golpe la interrumpe), la patada aguanta con
## hiperarmadura, reacciona a los golpes y con poca vida no huye ni se cura.

var fallos := 0
var escena: Node2D
var artzai: Node2D
var warrok: Node2D
var c: CerebroIA


func _initialize() -> void:
	escena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(escena)
	await escena.ready
	for i in 4:
		await process_frame
	artzai = escena.get_node("Mundo/Artzai")
	warrok = escena.get_node("Mundo/Warrok")
	artzai.set_physics_process(false)
	c = warrok.cerebro
	_check(c.definicion.id == "enemy/strong_slow_lv2", "Warrok usa su ficha de IA")
	_probar_sin_poise()
	_probar_hiperarmadura()
	_probar_reaccion()
	await _probar_sin_huida()
	await _probar_movimiento()
	print("arena_ia: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_sin_poise() -> void:
	_reset()
	warrok.combate.empezar_ataque_def(warrok.combate.ataque_por_indice(1), 1)
	warrok.call("recibir_golpe", 18.0, artzai)
	_check(warrok.estados.accion == "hurt", "sin poise: un golpe corta el zarpazo")


func _probar_hiperarmadura() -> void:
	_reset()
	warrok.combate.empezar_ataque_def(warrok.combate.ataque_por_indice(3), 3)
	warrok.call("recibir_golpe", 60.0, artzai)
	_check(warrok.estados.accion == "attack", "la patada no se interrumpe (hiperarmadura)")


func _probar_reaccion() -> void:
	# El sparring móvil elige reacción al daño según los pesos de la ficha.
	_check(not bool(warrok.get("estatico")), "el sparring de la arena no es estático")
	var vistas := {}
	for i in 30:
		_reset()
		warrok.call("recibir_golpe", 5.0, artzai)
		vistas[warrok.call("reaccion_pendiente")] = true
	_check(vistas.size() >= 3, "reacciona de varias formas a los golpes (%s)" % [vistas.keys()])


func _probar_sin_huida() -> void:
	_reset()
	warrok.vida = warrok.vida_max * 0.15
	var vida0: float = warrok.vida
	var huyo := false
	var t := 0.0
	while t < 2.0:
		await physics_frame
		t += 1.0 / 60.0
		if c.modos.modo == MaquinaModosIA.HUIR:
			huyo = true
		if t < 0.3:
			_cocer()
	_check(not huyo, "con poca vida no huye")
	_check(warrok.vida <= vida0, "no se cura")


func _probar_movimiento() -> void:
	_reset()
	var pos0: Vector2 = warrok.global_position
	await create_timer(0.6).timeout
	_check(warrok.global_position.distance_to(pos0) > 2.0,
		"el sparring móvil se desplaza (%.1f px)" % warrok.global_position.distance_to(pos0))


func _reset() -> void:
	warrok.estados.forzar("")
	warrok.estados.aturdido = 0.0
	warrok.combate.reiniciar()
	warrok.vida = warrok.vida_max
	warrok.set("_t_invulnerable", 0.0)
	warrok.call("_limpiar_reacciones")
	c.recargar_recursos()
	_cocer()


func _cocer() -> void:
	c.modos.cambiar(MaquinaModosIA.COMBATE)
	c.percepcion.visto = true
	c.percepcion.objetivo = artzai
	c.percepcion.consciencia = 1.0
	c.memoria.objetivo = artzai
	c.memoria.recordar(artzai.global_position)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
