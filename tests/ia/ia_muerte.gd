extends SceneTree
## Fase IA 8.4: muerte del enemigo.
##
## Al morir suelta el turno de ataque (y su reserva de combo), vacía la pila de
## intenciones, emite `murio`, no vuelve a atacar y el nodo se libera. El otro
## enemigo del grupo recibe el turno.

var fallos := 0
var heroe: Node2D
var enemigos: Array[Node2D] = []
var murio := false


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoMuerte"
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
	CoordinacionGrupoIA.limpiar_reservas()
	var d: DefinicionCombateIA = enemigos[0].cerebro.def_combate
	d.grupo_activo = true
	d.max_atacantes = 1
	d.tiempo_token = 0.0
	for e in enemigos:
		e.set_physics_process(false)
		_cocer(e)
	_refrescar()
	var con: Array[Node2D] = []
	for e in enemigos:
		if e.cerebro.coordinacion.tiene_token():
			con.append(e)
	_check(con.size() == 1, "un solo enemigo con turno")
	if con.size() != 1:
		_finalizar()
		return
	var victima: Node2D = con[0]
	var otro: Node2D = enemigos[1] if victima == enemigos[0] else enemigos[0]
	_check(victima.cerebro.coordinacion.reservar_token(), "la víctima reserva el turno (combo)")
	victima.cerebro.pila.apilar(IntencionIA.new("prueba", {}))
	_check(CoordinacionGrupoIA.reservas_activas() == 1, "hay una reserva activa")
	victima.murio.connect(func(): murio = true)

	victima.call("recibir_golpe", 9999.0, heroe)
	_check(victima.estados.muerto, "la víctima muere")
	_check(murio, "emite murio")
	_check(victima.cerebro.pila.vacia(), "la pila de intenciones queda vacía")
	_check(not victima.cerebro.coordinacion.tiene_reserva()
		and CoordinacionGrupoIA.reservas_activas() == 0, "suelta la reserva del turno")
	_refrescar_uno(otro)
	_check(otro.cerebro.coordinacion.tiene_token(), "el otro enemigo recibe el turno")

	# No ataca muerta y el nodo se libera.
	victima.set_physics_process(true)
	var ataco := false
	var t := 0.0
	while t < 1.9 and is_instance_valid(victima):
		await physics_frame
		t += 1.0 / 60.0
		if is_instance_valid(victima) and victima.estados.accion == "attack":
			ataco = true
	_check(not ataco, "muerta no ataca")
	_check(not is_instance_valid(victima) or victima.is_queued_for_deletion(),
		"el cuerpo se libera tras la animación")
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
			_refrescar_uno(e)


func _refrescar_uno(e: Node2D) -> void:
	e.cerebro.coordinacion.actualizar(0.3, heroe)


func _finalizar() -> void:
	print("ia_muerte: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
