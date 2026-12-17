extends SceneTree
## la ficha de IA no tiene guardia por defecto, pero Warrok declara un bloqueo
## muy ocasional. Comprueba decisión probabilística, estado `block`, clip y
## reducción de daño, reacción `block_react` y salida automática. También
## comprueba que un golpe por la espalda rompe la guardia y pasa entero.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
var combate: DefinicionCombateIA


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoBloqueoIA"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(500, 400)
	mundo.add_child(heroe)
	heroe.set_physics_process(false)
	enemigo = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(500, 500)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame
	enemigo.set("atacar", false)
	combate = enemigo.cerebro.def_combate
	_check(combate != null, "la IA trae parámetros de combate")
	if combate == null:
		_finalizar()
		return

	_comprobar_datos()
	await _probar_decision_y_reaccion()
	await _probar_golpe_fuera_de_arco()
	_finalizar()


func _comprobar_datos() -> void:
	var nueva := DefinicionCombateIA.new()
	_check(not nueva.puede_bloquear and is_zero_approx(nueva.bloqueo_probabilidad),
		"el bloqueo está desactivado por defecto (opt-in)")
	_check(enemigo.reduccion_bloqueo > 0.0
		and enemigo.coste_bloqueo > 0.0,
		"Warrok tiene reducción y coste de guardia si bloquea")
	_check(combate.puede_bloquear and combate.bloqueo_probabilidad > 0.0
		and combate.bloqueo_probabilidad <= 0.1 and combate.bloqueo_cooldown >= 8.0,
		"Warrok bloquea muy poco en su ficha")
	_check(combate.probabilidad_esquiva > 0.0 and combate.probabilidad_esquiva <= 0.5
		and combate.cooldown_esquiva >= 3.0,
		"Warrok usa esquiva reactiva ocasional además del bloqueo raro")
	_check(enemigo.animacion.puede("dodge_back")
		and enemigo.animacion.puede("dodge_left")
		and enemigo.animacion.puede("dodge_right")
		and enemigo.animacion.puede("dodge_forward"),
		"el GLB trae los cuatro clips de esquiva")


func _probar_decision_y_reaccion() -> void:
	reiniciar()
	var original := combate.bloqueo_probabilidad
	var original_reduccion: float = enemigo.reduccion_bloqueo
	# ------------------------------------------------ Probabilidad ----
	combate.bloqueo_probabilidad = 0.0
	enemigo.set("_cooldown", 2.0)
	enemigo.set("_cooldown_bloqueo", 0.0)
	_check(not enemigo.call("_intentar_bloquear", 100.0),
		"con probabilidad 0 no decide bloquear")
	_check(enemigo.estados.accion == "", "sigue neutral")

	# Opt-in: probabilidad 1 pero `puede_bloquear = false` no bloquea.
	combate.puede_bloquear = false
	combate.bloqueo_probabilidad = 1.0
	_check(not enemigo.call("_intentar_bloquear", 100.0),
		"sin permiso explícito no bloquea aunque la probabilidad sea 1")
	combate.puede_bloquear = true

	_check(enemigo.call("_intentar_bloquear", 100.0),
		"con probabilidad 1 decide bloquear")
	await process_frame
	_check(enemigo.estados.accion == "block", "entra en el estado block")
	_check(enemigo.animacion.cuerpo.animacion_actual() == "block",
		"reproduce el clip block")
	_check(enemigo.call("_mantiene_bloqueo"),
		"la IA mantiene la guardia sin simular teclas")

	# ------------------------------------------------ Reducción ----
	# Mecánica genérica de guardia: se activa solo para esta prueba porque
	# Warrok la desactiva en su ficha.
	enemigo.set("reduccion_bloqueo", 0.6)
	var vida0: float = enemigo.vida
	enemigo.call("recibir_golpe", 20.0, heroe)
	var dano: float = vida0 - float(enemigo.vida)
	_check(is_equal_approx(dano, 8.0),
		"bloqueando, 20 de daño dejan 8 (%.1f)" % dano)
	_check(enemigo.animacion.cuerpo.animacion_actual() == "block_react",
		"reacciona con block_react")
	_check(enemigo.defensa.t_reaccion > 0.0, "la reacción tiene duración")
	_check(enemigo.defensa.t_reaccion
		<= enemigo.animacion.duracion("block_react") + 0.001,
		"la reacción dura el clip block_react")

	# ------------------------------------------------ Salida automática ----
	enemigo.set("_t_bloqueo", 0.01)
	await _esperar(2.0)
	_check(not enemigo.call("_mantiene_bloqueo"), "la guardia se baja sola")
	_check(enemigo.estados.accion != "block",
		"al terminar la duración sale del estado block")

	combate.puede_bloquear = true
	combate.bloqueo_probabilidad = original
	enemigo.set("reduccion_bloqueo", original_reduccion)


func _probar_golpe_fuera_de_arco() -> void:
	reiniciar()
	enemigo.global_position = Vector2(500, 500)
	heroe.global_position = Vector2(500, 400)
	enemigo.movimiento.encarar(0.0)
	combate.bloqueo_probabilidad = 1.0
	enemigo.set("_cooldown", 2.0)
	enemigo.set("_cooldown_bloqueo", 0.0)
	_check(enemigo.call("_empezar_bloqueo"), "vuelve a cubrirse para la prueba")
	# Se gira al sur: el héroe queda a la espalda, fuera del arco.
	enemigo.movimiento.encarar(PI)
	var vida0: float = enemigo.vida
	enemigo.call("recibir_golpe", 20.0, heroe)
	await physics_frame
	var dano: float = vida0 - float(enemigo.vida)
	_check(is_equal_approx(dano, 20.0),
		"un golpe por la espalda pasa entero (%.1f)" % dano)
	_check(not enemigo.call("_mantiene_bloqueo"), "la guardia rota deja de mantenerse")
	_check(enemigo.estados.accion != "block",
		"la guardia rota sale del estado block")


func reiniciar() -> void:
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.set("_bloqueando", false)
	enemigo.set("_t_bloqueo", 0.0)
	enemigo.set("_cooldown_bloqueo", 0.0)
	enemigo.set("_cooldown", 0.0)
	enemigo.set("atacar", false)
	enemigo.estadisticas.stamina = enemigo.stamina_max
	enemigo.movimiento.encarar(0.0)


func _esperar(segundos: float) -> void:
	var t := 0.0
	while t < segundos:
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)


func _finalizar() -> void:
	print("ia_bloqueo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
