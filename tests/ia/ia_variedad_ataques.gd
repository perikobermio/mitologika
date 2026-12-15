extends SceneTree
## Variedad de la IA en ataque (Warrok): elige entre los golpes del combo con
## pesos, no repite siempre el primero y usa un cooldown aleatorio dentro del
## rango de la ficha. Las decisiones usan el RNG sembrado de la IA, así que el
## test es determinista.

var fallos := 0


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoVariedad"
	root.add_child(mundo)
	var enemigo: Node = load("res://scenes/warrok_enemigo.tscn").instantiate()
	enemigo.global_position = Vector2(600, 420)
	mundo.add_child(enemigo)
	for i in 5:
		await process_frame
	enemigo.set_physics_process(false)

	var total: int = enemigo.combate.total_combo()
	_check(total >= 3, "Warrok declara tres golpes (%d)" % total)
	var combate: DefinicionCombateIA = enemigo.cerebro.def_combate
	_check(combate != null, "la IA trae parámetros de combate")
	if combate == null:
		_finalizar()
		return

	# ------------------------------------------------ Pesos de ataque ----
	_comprobar_eleccion(enemigo, total, "con los pesos de la ficha")
	_comprobar_solo_un_peso(enemigo, total)

	# ------------------------------------------------ Cooldown variable ----
	_check(combate.cooldown_min > 0.0 and combate.cooldown_max >= combate.cooldown_min,
		"la ficha declara un rango de cooldown (%s)" % [
			Vector2(combate.cooldown_min, combate.cooldown_max)])
	var distintos := {}
	for i in 40:
		var c: float = enemigo.call("_cooldown_aleatorio")
		distintos[snappedf(c, 0.01)] = true
		_check(c >= combate.cooldown_min - 0.001 and c <= combate.cooldown_max + 0.001,
			"cooldown %.2f dentro del rango" % c, false)
	_check(distintos.size() >= 5,
		"el cooldown varía de verdad (%d valores distintos)" % distintos.size())

	# ------------------------------------ Golpes reales del combo ----
	var tipos := {}
	for i in 12:
		enemigo.estados.forzar("")
		enemigo.combate.reiniciar()
		enemigo.estadisticas.stamina = enemigo.stamina_max
		enemigo.set("_cooldown", 0.0)
		enemigo.call("_lanzar_ataque", 0.0)
		var indice: int = enemigo.combate.ataque_actual
		_check(indice >= 1 and indice <= total,
			"el golpe %d entra en el combo" % indice)
		var cd: float = float(enemigo.get("_cooldown"))
		_check(cd >= combate.cooldown_min - 0.001 and cd <= combate.cooldown_max + 0.001,
			"tras el golpe %d el cooldown queda en rango (%.2f)" % [indice, cd])
		tipos[indice] = true
	_check(tipos.size() >= 2,
		"en 12 golpes usa al menos dos tipos (%s)" % [tipos.keys()])

	enemigo.queue_free()
	await process_frame
	_finalizar()


## Con los pesos de la ficha, todos los golpes son alcanzables y nunca sale un
## índice fuera de `total_combo()`.
func _comprobar_eleccion(enemigo: Node, total: int, etiqueta: String) -> void:
	var vistos := {}
	for i in 120:
		var indice: int = enemigo.call("_elegir_ataque", 0.0)
		_check(indice >= 1 and indice <= total,
			"%s: el índice %d respeta total_combo" % [etiqueta, indice], false)
		vistos[indice] = true
	_check(vistos.size() == total,
		"%s usa los %d golpes (%s)" % [etiqueta, total, vistos.keys()])


## Un peso 0 excluye ese golpe; con los otros dos a 0 y el segundo a 1, la IA
## solo puede elegir el golpe 2.
func _comprobar_solo_un_peso(enemigo: Node, total: int) -> void:
	var d: DefinicionCombateIA = enemigo.cerebro.def_combate
	var original: Array[float] = d.ataques_pesos.duplicate()
	var forzados: Array[float] = []
	for i in original.size():
		forzados.append(0.0)
	if forzados.size() >= 2:
		forzados[1] = 1.0
	d.ataques_pesos = forzados
	var solo := true
	var vistos := {}
	for i in 40:
		var indice: int = enemigo.call("_elegir_ataque", 0.0)
		vistos[indice] = true
		if indice != 2:
			solo = false
	_check(solo and vistos.size() == 1,
		"con un solo peso, solo sale el golpe 2 (%s)" % [vistos.keys()])
	d.ataques_pesos = original


func _finalizar() -> void:
	print("ia_variedad_ataques: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String, contar := true) -> void:
	if condicion:
		if contar:
			print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
