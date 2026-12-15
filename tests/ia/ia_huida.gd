extends SceneTree
## Fase IA 8.4: huida y curación.
##
## Por defecto un enemigo no huye ni se cura. Con `huir_salud`, al bajar del
## umbral huye corriendo, se cura quieto cuando está lejos y vuelve al combate
## al quedar por encima. Las huidas por encuentro están limitadas y la huida
## sin curas termina sola al agotar `huir_duracion`.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
var c: CerebroIA
var d: DefinicionCombateIA


func _initialize() -> void:
	WarrokNeutro.ficha()
	var mundo := Node2D.new()
	mundo.name = "MundoHuida"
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
	c = enemigo.cerebro
	d = c.def_combate
	d.probabilidad_esquiva = 0.0
	d.esquivar_tras_golpe = 0.0

	var nueva := DefinicionCombateIA.new()
	_check(is_zero_approx(nueva.huir_salud) and nueva.curar_usos == 0,
		"por defecto ni huye ni se cura")
	await _probar_sin_huida()
	await _probar_huida_con_cura()
	await _probar_huidas_limitadas()
	await _probar_huida_por_tiempo()
	_finalizar()


func _probar_sin_huida() -> void:
	_preparar(0.1)
	var modos := await _correr(1.0)
	_check(not modos.has(MaquinaModosIA.HUIR), "sin huir_salud no huye (%s)" % [modos.keys()])


func _probar_huida_con_cura() -> void:
	d.huir_salud = 0.4
	d.huir_distancia = 220.0
	d.huir_duracion = 6.0
	d.huidas_max = 1
	d.curar_usos = 1
	d.curar_cantidad = 0.5
	d.curar_distancia = 200.0
	d.curar_tiempo = 0.4
	_preparar(0.2)
	var vida0: float = enemigo.vida
	var dist_max := 0.0
	var vio_huir := false
	var t := 0.0
	while t < 7.0:
		await physics_frame
		t += 1.0 / 60.0
		if c.modos.modo == MaquinaModosIA.HUIR:
			vio_huir = true
			dist_max = maxf(dist_max, enemigo.global_position.distance_to(heroe.global_position))
		elif vio_huir:
			break
	_check(vio_huir, "con poca vida huye")
	_check(dist_max >= 180.0, "se aleja del objetivo (%.0f px)" % dist_max)
	_check(enemigo.vida > vida0 + 1.0, "se cura (%.0f -> %.0f)" % [vida0, enemigo.vida])
	_check(c.curas_restantes == 0, "gasta su curación")
	_check(c.modos.modo != MaquinaModosIA.HUIR, "la huida termina (%s, %.1f s)" % [c.modos.modo, t])


func _probar_huidas_limitadas() -> void:
	# Sin reconfigurar: ya gastó su huida del encuentro.
	enemigo.vida = enemigo.vida_max * 0.2
	_cocer()
	var modos := await _correr(0.6, false)
	_check(not modos.has(MaquinaModosIA.HUIR), "agotadas las huidas no vuelve a huir")


func _probar_huida_por_tiempo() -> void:
	d.curar_usos = 0
	d.huir_duracion = 1.0
	_preparar(0.2)
	var t := 0.0
	var vio_huir := false
	while t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
		if c.modos.modo == MaquinaModosIA.HUIR:
			vio_huir = true
		elif vio_huir:
			break
	_check(vio_huir and c.modos.modo != MaquinaModosIA.HUIR and t < 2.0,
		"sin curas la huida acaba al agotar huir_duracion (%.2f s)" % t)
	d.huir_salud = 0.0


func _preparar(fraccion: float) -> void:
	enemigo.estados.forzar("")
	enemigo.estados.aturdido = 0.0
	enemigo.combate.reiniciar()
	enemigo.global_position = Vector2(380, 520)
	enemigo.vida = enemigo.vida_max * fraccion
	enemigo.set("_cooldown", 10.0)
	enemigo.call("_limpiar_reacciones")
	c.configurar(enemigo)
	_cocer()


func _cocer() -> void:
	c.modos.cambiar(MaquinaModosIA.COMBATE)
	c.percepcion.visto = true
	c.percepcion.objetivo = heroe
	c.percepcion.consciencia = 1.0
	c.memoria.objetivo = heroe
	c.memoria.recordar(heroe.global_position)


func _correr(segundos: float, cocer := true) -> Dictionary:
	var modos := {}
	var t := 0.0
	while t < segundos:
		await physics_frame
		t += 1.0 / 60.0
		modos[c.modos.modo] = true
		if cocer and c.modos.modo != MaquinaModosIA.HUIR:
			_cocer()
	return modos


func _finalizar() -> void:
	print("ia_huida: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
