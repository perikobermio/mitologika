extends SceneTree
## Fase IA 8.4: reacción al daño (`DefinicionCombateIA.reaccion_*`).
##
## Por defecto ninguna reacción nueva (solo la esquiva de Warrok, que ya
## existía). Con probabilidad 1, tras un golpe el enemigo contraataca aunque
## estuviera en cooldown, se cubre o retrocede sin dejar de mirar al objetivo.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
var cerebro: CerebroIA
var d: DefinicionCombateIA


func _initialize() -> void:
	WarrokNeutro.ficha()
	var mundo := Node2D.new()
	mundo.name = "MundoReaccion"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(380, 420)
	mundo.add_child(heroe)
	enemigo = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(380, 520)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame
	heroe.set_physics_process(false)
	cerebro = enemigo.cerebro
	d = cerebro.def_combate

	var nueva := DefinicionCombateIA.new()
	_check(is_zero_approx(nueva.reaccion_contraatacar + nueva.reaccion_bloquear
		+ nueva.reaccion_retroceder), "por defecto no hay reacciones nuevas")
	d.esquivar_tras_golpe = 0.0
	d.probabilidad_esquiva = 0.0
	# Aísla las reacciones al daño: el bloqueo ocasional de Warrok se prueba en
	# su propio test y aquí podría adelantarse a la reacción pendiente.
	d.puede_bloquear = false

	await _probar("contraatacar")
	await _probar("bloquear")
	await _probar("retroceder")
	_finalizar()


func _probar(reaccion: String) -> void:
	d.reaccion_contraatacar = 1.0 if reaccion == "contraatacar" else 0.0
	d.reaccion_bloquear = 1.0 if reaccion == "bloquear" else 0.0
	d.reaccion_retroceder = 1.0 if reaccion == "retroceder" else 0.0
	_preparar()
	var dist0: float = enemigo.global_position.distance_to(heroe.global_position)
	enemigo.call("recibir_golpe", 5.0, heroe)
	_check(enemigo.call("reaccion_pendiente") == reaccion,
		"%s: queda pendiente tras el golpe (%s)" % [reaccion, enemigo.call("reaccion_pendiente")])
	# Cooldown alto: sin la reacción no atacaría.
	enemigo.set("_cooldown", 10.0)
	var vio := {}
	var t := 0.0
	while t < 0.9:
		await physics_frame
		t += 1.0 / 60.0
		vio[enemigo.estados.accion] = true
		_cocer()
	match reaccion:
		"contraatacar":
			_check(vio.has("attack"), "contraatacar: ataca aunque estaba en cooldown (%s)" % [vio.keys()])
		"bloquear":
			_check(vio.has("block"), "bloquear: se cubre (%s)" % [vio.keys()])
		"retroceder":
			var dist1: float = enemigo.global_position.distance_to(heroe.global_position)
			_check(dist1 > dist0 + 15.0, "retroceder: se aleja (%.0f -> %.0f)" % [dist0, dist1])
			_check(not vio.has("attack"), "retroceder: no ataca")
	_check(enemigo.call("reaccion_pendiente") == "", "%s: la reacción se consume" % reaccion)


func _preparar() -> void:
	enemigo.estados.forzar("")
	enemigo.estados.aturdido = 0.0
	enemigo.combate.reiniciar()
	enemigo.vida = enemigo.vida_max
	enemigo.global_position = Vector2(380, 520)
	enemigo.set("_t_invulnerable", 0.0)
	enemigo.set("_bloqueando", false)
	enemigo.set("_cooldown_bloqueo", 0.0)
	enemigo.call("_limpiar_reacciones")
	cerebro.configurar(enemigo)
	_cocer()


func _cocer() -> void:
	cerebro.modos.cambiar(MaquinaModosIA.COMBATE)
	cerebro.percepcion.visto = true
	cerebro.percepcion.objetivo = heroe
	cerebro.percepcion.consciencia = 1.0
	cerebro.memoria.objetivo = heroe
	cerebro.memoria.recordar(heroe.global_position)


func _finalizar() -> void:
	print("ia_reaccion_dano: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
