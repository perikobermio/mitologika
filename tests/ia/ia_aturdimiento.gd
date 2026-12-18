extends SceneTree
## Fase IA 8.4: aturdimiento (parry recibido o postura rota).
##
## Mientras está aturdido el enemigo no ataca ni conserva el turno de ataque
## del grupo: con dos Warrok y cupo 1, aturdir al que tiene el turno se lo pasa
## al otro, y al acabar el aturdimiento vuelve a poder optar.

var fallos := 0
var heroe: Node2D
var enemigos: Array[Node2D] = []


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoAturdir"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(380, 420)
	mundo.add_child(heroe)
	for i in 2:
		var e: Node2D = load("res://scenes/warrok.tscn").instantiate()
		e.global_position = heroe.global_position + [Vector2(-100, 60), Vector2(100, 60)][i]
		mundo.add_child(e)
		enemigos.append(e)
	for i in 6:
		await process_frame
	heroe.set_physics_process(false)
	var d: DefinicionCombateIA = enemigos[0].cerebro.def_combate
	d.grupo_activo = true
	d.max_atacantes = 1
	d.tiempo_token = 0.0
	d.probabilidad_esquiva = 0.0
	d.esquivar_tras_golpe = 0.0
	for e in enemigos:
		e.set_physics_process(false)
		_cocer(e)
	_refrescar()
	var con := _con_token()
	_check(con.size() == 1, "con cupo 1 un solo enemigo tiene el turno")
	if con.size() != 1:
		_finalizar()
		return
	var aturdido: Node2D = con[0]
	var otro: Node2D = enemigos[1] if aturdido == enemigos[0] else enemigos[0]

	aturdido.aturdir(1.0)
	_refrescar()
	_check(not aturdido.cerebro.coordinacion.tiene_token(), "el aturdido suelta el turno")
	_check(otro.cerebro.coordinacion.tiene_token(), "el turno pasa al otro enemigo")

	# Con la IA en marcha, no ataca durante el aturdimiento.
	aturdido.set_physics_process(true)
	aturdido.set("_cooldown", 0.0)
	var acciones := {}
	var t := 0.0
	while t < 0.8:
		await physics_frame
		t += 1.0 / 60.0
		_cocer(aturdido)
		acciones[aturdido.estados.accion] = true
	_check(not acciones.has("attack"), "aturdido no ataca (%s)" % [acciones.keys()])
	_check(acciones.has("aturdido"), "sigue en el estado aturdido")
	aturdido.set_physics_process(false)

	aturdido.estados.aturdido = 0.0
	aturdido.estados.forzar("")
	_refrescar()
	_check(_con_token().size() == 1, "al acabar el aturdimiento el cupo sigue siendo 1")
	_finalizar()


func _cocer(e: Node2D) -> void:
	var c: CerebroIA = e.cerebro
	c.modos.cambiar(MaquinaModosIA.COMBATE)
	c.percepcion.visto = true
	c.percepcion.objetivo = heroe
	c.percepcion.consciencia = 1.0
	c.memoria.objetivo = heroe
	c.memoria.recordar(heroe.global_position)


func _refrescar() -> void:
	for i in 2:
		for e in enemigos:
			e.cerebro.coordinacion.actualizar(0.3, heroe)


func _con_token() -> Array[Node2D]:
	var r: Array[Node2D] = []
	for e in enemigos:
		if e.cerebro.coordinacion.tiene_token():
			r.append(e)
	return r


func _finalizar() -> void:
	print("ia_aturdimiento: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
