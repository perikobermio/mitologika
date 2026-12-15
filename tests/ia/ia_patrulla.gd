extends SceneTree
## Fase IA 8.2: patrulla con puntos, pausas e ida/vuelta.
## Comprueba que un enemigo en PATRULLA recorre la ruta relativa al hogar,
## cambia de destino al llegar, invierte el sentido en el extremo y que el
## circuito generado (sin puntos) es determinista con la misma semilla.

var fallos := 0
var mundo: Node2D


func _initialize() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoPatrulla"
	root.add_child(mundo)

	var e := _crear_enemigo(Vector2(300, 300), true, 21)
	await process_frame
	var inicio := e.global_position
	var max_dist := 0.0
	var cambios := 0
	var ultimo: Vector2 = e.get("_patrulla_destino")
	var reversa := false
	for i in 360:
		await physics_frame
		max_dist = maxf(max_dist, e.global_position.distance_to(inicio))
		var destino: Vector2 = e.get("_patrulla_destino")
		if destino != ultimo:
			cambios += 1
			ultimo = destino
		if int(e.get("_patrulla_sentido")) == -1:
			reversa = true

	_check(max_dist > 60.0,
		"recorre la ruta de patrulla (%.1f px desde el hogar)" % max_dist)
	_check(cambios >= 2,
		"cambia de punto al llegar (cambios=%d)" % cambios)
	_check(reversa, "en el extremo invierte el sentido (ida y vuelta)")
	var puntos: Array = e.get("_patrulla_puntos")
	_check(puntos.size() == 2, "usa los puntos autorados de la ficha")

	# Circuito generado: misma semilla → misma ruta. Dos enemigos distintos.
	var a := _crear_enemigo(Vector2(100, 100), false, 33)
	var b := _crear_enemigo(Vector2(600, 400), false, 33)
	await process_frame
	# Se comparan las rutas ya generadas en `_ready`: volver a llamar a
	# `_puntos_patrulla()` consumiría el RNG de un enemigo y no del otro.
	var pa: Array = a.get("_patrulla_puntos")
	var pb: Array = b.get("_patrulla_puntos")
	_check(pa.size() == 4 and pb.size() == 4,
		"sin puntos genera un circuito de 4 nodos")
	_check(_mismos_offsets(pa, a.get("cerebro").hogar, pb, b.get("cerebro").hogar),
		"el circuito generado es determinista con la misma semilla")

	a.queue_free()
	b.queue_free()
	e.queue_free()
	_finalizar()


func _mismos_offsets(a: Array, origen_a: Vector2, b: Array, origen_b: Vector2) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if (a[i] - origen_a).distance_to(b[i] - origen_b) > 0.01:
			return false
	return true


func _crear_enemigo(pos: Vector2, con_puntos: bool, semilla: int) -> Node2D:
	var e: Node2D = load("res://scenes/artzai.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	var ficha: DefinicionPersonaje = load("res://definiciones/warrok.tres").duplicate(true)
	var ia := DefinicionIA.new()
	ia.id = "prueba_patrulla"
	ia.semilla = semilla
	ia.percepcion = DefinicionPercepcion.new()
	var mov := DefinicionMovimientoIA.new()
	mov.leash_radio = 10000.0
	mov.leash_tiempo = 0.0
	mov.patrulla_pausa_min = 0.05
	mov.patrulla_pausa_max = 0.08
	mov.patrulla_ida_y_vuelta = true
	if con_puntos:
		mov.patrulla_puntos.append(Vector2(100, 0))
		mov.patrulla_puntos.append(Vector2(0, 100))
	else:
		mov.patrulla_radio = 120.0
		mov.patrulla_puntos_generados = 4
	ia.movimiento = mov
	var comb := DefinicionCombateIA.new()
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
	return e


func _finalizar() -> void:
	print("ia_patrulla: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
