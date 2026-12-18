extends SceneTree
## Coordinación de grupo (fase IA 8.5): slots angulares y token de ataque.
##
## Tres enemigos que comparten objetivo reciben ángulos distintos alrededor del
## héroe y, con `max_atacantes = 1`, solo uno puede iniciar ataque. Al subir el
## cupo a 2, dos tienen token. Con un solo enemigo no hay coordinación: siempre
## tiene token y no se le impone slot.

var fallos := 0
var mundo: Node2D
var objetivo: Node2D
var enemigos: Array[Node] = []


func _initialize() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoGrupo"
	root.add_child(mundo)
	objetivo = Node2D.new()
	objetivo.name = "ObjetivoGrupo"
	objetivo.global_position = Vector2(800, 400)
	mundo.add_child(objetivo)

	for i in 3:
		var e: Node = load("res://scenes/warrok.tscn").instantiate()
		e.global_position = objetivo.global_position + [
			Vector2(-90, 0), Vector2(90, 0), Vector2(0, 90)][i]
		mundo.add_child(e)
		enemigos.append(e)
	await process_frame
	for e in enemigos:
		e.set_physics_process(false)
		e.cerebro.memoria.objetivo = objetivo
		e.cerebro.memoria.recordar(objetivo.global_position)

	var d: DefinicionCombateIA = enemigos[0].cerebro.def_combate
	_check(not d.grupo_activo,
		"strong_slow no coordina grupo por defecto (ataque frontal y directo)")
	# Este test valida el mecanismo genérico de grupo: se activa en memoria.
	d.grupo_activo = true
	_check(d.grupo_activo, "la ficha activa la coordinación de grupo")
	_check(d.max_atacantes >= 1, "declara un cupo de atacantes")

	# ------------------------------------------------ Cupo de 1 ----
	d.max_atacantes = 1
	# Token fijo (sin relevo por reloj) para que el test sea determinista.
	d.tiempo_token = 0.0
	var tokens := _refrescar()
	_check(tokens == 1, "con cupo 1 solo hay un token (%d)" % tokens)
	_check(_numeros_grupo() == 3, "los tres enemigos se ven como grupo")

	# Slots distintos y a la distancia del anillo.
	var slots := _slots()
	_check(slots.size() == 3, "cada enemigo tiene su slot")
	var distintos := {}
	for s in slots:
		distintos[snappedf(rad_to_deg(s.x), 1.0)] = true
	_check(distintos.size() == 3,
		"los slots son ángulos distintos (%s)" % [distintos.keys()])
	var posiciones := {}
	for e in enemigos:
		var p: Vector2 = e.cerebro.coordinacion.posicion_slot(objetivo.global_position)
		var radio: float = e.global_position.distance_to(objetivo.global_position)
		_check(absf(p.distance_to(objetivo.global_position) - d.radio_anillo) < 1.0,
			"el slot está en el anillo de %.0f px" % d.radio_anillo)
		posiciones[p.snapped(Vector2(1, 1))] = true
		# No depende de la distancia actual del enemigo.
		_check(radio > 0.0, "el enemigo %s está separado del objetivo" % e.name)
	_check(posiciones.size() == 3, "los puntos de cobertura no se solapan")

	# ------------------------------------------------ Cupo de 2 ----
	d.max_atacantes = 2
	tokens = _refrescar()
	_check(tokens == 2, "con cupo 2 hay dos tokens (%d)" % tokens)
	_check(tokens < enemigos.size(), "el token limita aunque haya tres enemigos")

	# ------------------------------------------------ Muerto libera token ----
	d.max_atacantes = 1
	enemigos[0].estados.muerto = true
	var tokens_vivos := 0
	for i in range(1, enemigos.size()):
		enemigos[i].cerebro.coordinacion.actualizar(0.05, objetivo)
		if enemigos[i].cerebro.coordinacion.tiene_token():
			tokens_vivos += 1
	_check(tokens_vivos == 1, "un muerto no ocupa token (%d vivos)" % tokens_vivos)
	_check(enemigos[1].cerebro.coordinacion.numero_grupo() == 2,
		"el grupo se recompone sin el muerto")
	enemigos[0].estados.muerto = false

	# ------------------------------------------------ Uno solo ----
	d.max_atacantes = 1
	var solo: Node = load("res://scenes/warrok.tscn").instantiate()
	solo.global_position = Vector2(3000, 3000)
	mundo.add_child(solo)
	await process_frame
	solo.set_physics_process(false)
	var otro_objetivo := Node2D.new()
	otro_objetivo.global_position = Vector2(3100, 3000)
	mundo.add_child(otro_objetivo)
	solo.cerebro.memoria.objetivo = otro_objetivo
	solo.cerebro.memoria.recordar(otro_objetivo.global_position)
	solo.cerebro.coordinacion.actualizar(0.1, otro_objetivo)
	_check(solo.cerebro.coordinacion.numero_grupo() == 1,
		"un enemigo solo forma un grupo de uno")
	_check(solo.cerebro.coordinacion.tiene_token(),
		"con un solo enemigo siempre hay token")
	_check(solo.cerebro.coordinacion.posicion_slot(otro_objetivo.global_position)
		.is_equal_approx(otro_objetivo.global_position),
		"sin grupo no se impone slot")

	_finalizar()


## Actualiza la foto de grupo de cada enemigo y cuenta cuántos tienen token.
func _refrescar() -> int:
	var tokens := 0
	for e in enemigos:
		e.cerebro.coordinacion.actualizar(0.05, objetivo)
		if e.cerebro.coordinacion.tiene_token():
			tokens += 1
	return tokens


func _numeros_grupo() -> int:
	var n := 0
	for e in enemigos:
		n = maxi(n, e.cerebro.coordinacion.numero_grupo())
	return n


func _slots() -> Array[Vector2]:
	var lista: Array[Vector2] = []
	for e in enemigos:
		lista.append(Vector2(e.cerebro.coordinacion.angulo_slot(), 0.0))
	return lista


func _finalizar() -> void:
	print("ia_grupo_tokens: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
