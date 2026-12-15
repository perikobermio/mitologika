extends SceneTree
## La Warrok de la arena (escena inicial) actúa con la fase IA 8.4 en la
## escena real, con muros y columnas: el poise absorbe golpes y se rompe, la
## patada aguanta con hiperarmadura, con poca vida huye dentro del recinto, se
## cura y vuelve al combate sin quedarse atascada.

var fallos := 0
var escena: Node2D
var abade: Node2D
var warrok: Node2D
var c: CerebroIA


func _initialize() -> void:
	escena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(escena)
	await escena.ready
	for i in 4:
		await process_frame
	abade = escena.get_node("Mundo/Abade")
	warrok = escena.get_node("Mundo/Warrok")
	abade.set_physics_process(false)
	c = warrok.cerebro
	_check(c.definicion.id == "warrok_arena", "Warrok usa la IA de la arena")
	_probar_poise()
	_probar_hiperarmadura()
	await _probar_huida()
	print("arena_ia: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_poise() -> void:
	_reset()
	warrok.call("recibir_golpe", 18.0, abade)
	_check(warrok.estados.accion != "hurt" and warrok.estados.aturdido <= 0.0,
		"poise: el primer golpe (18) no interrumpe")
	warrok.set("_t_invulnerable", 0.0)
	warrok.call("recibir_golpe", 30.0, abade)
	_check(warrok.estados.aturdido > 0.0, "poise: al pasar de 45 la postura se rompe")


func _probar_hiperarmadura() -> void:
	_reset()
	var patada: DefinicionAtaque = warrok.combate.ataque_por_indice(3)
	warrok.combate.empezar_ataque_def(patada, 3)
	warrok.call("recibir_golpe", 60.0, abade)
	_check(warrok.estados.accion == "attack", "la patada no se interrumpe (hiperarmadura)")


func _probar_huida() -> void:
	_reset()
	# Pegada al héroe: tiene que alejarse antes de poder curarse.
	warrok.global_position = abade.global_position + Vector2(110, 0)
	c.configurar(warrok)
	_cocer()
	warrok.vida = warrok.vida_max * 0.2
	var vida0: float = warrok.vida
	var dist_max := 0.0
	var huyo := false
	var t := 0.0
	while t < 12.0:
		await physics_frame
		t += 1.0 / 60.0
		if c.modos.modo == MaquinaModosIA.HUIR:
			huyo = true
			dist_max = maxf(dist_max, warrok.global_position.distance_to(abade.global_position))
		elif huyo:
			break
		elif t < 0.3:
			_cocer()
	_check(huyo, "con poca vida huye dentro de la arena")
	_check(dist_max >= 240.0, "se aleja hasta poder curarse (%.0f px)" % dist_max)
	_check(warrok.vida > vida0, "se cura (%.0f -> %.0f)" % [vida0, warrok.vida])
	_check(c.modos.modo != MaquinaModosIA.HUIR,
		"la huida termina (%s, %.1f s)" % [c.modos.modo, t])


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
	c.percepcion.objetivo = abade
	c.percepcion.consciencia = 1.0
	c.memoria.objetivo = abade
	c.memoria.recordar(abade.global_position)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
