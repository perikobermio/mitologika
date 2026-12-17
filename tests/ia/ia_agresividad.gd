extends SceneTree
## IA enemiga menos evasiva y más centrada en buscar ataques:
## - la ficha de Warrok no huye ni cura, bloquea muy poco, esquiva pocas
##   veces y prioriza contraatacar;
## - la táctica usa el alcance real de los ataques (no un distancia_ataque
##   genérico mayor que la zona) para acercarse hasta donde puede golpear;
## - con el héroe quieto, Warrok se acerca y ataca en vez de orbitar fuera de
##   rango.

var fallos := 0


func _initialize() -> void:
	var def_ia: DefinicionIA = load("res://definiciones/ia/enemy/strong_slow_lv2.tres")
	var d := def_ia.combate
	_check(d != null, "Warrok declara parámetros de combate")
	if d == null:
		_finalizar()
		return

	# ------------------------------------------------------- Ficha ----------
	_check(is_zero_approx(d.huir_salud) and d.huidas_max == 0 and d.curar_usos == 0,
		"Warrok no huye ni se cura (huida desactivada)")
	_check(d.probabilidad_esquiva > 0.0 and d.probabilidad_esquiva <= 0.5,
		"esquiva reactiva moderada, no siempre (%.2f)" % d.probabilidad_esquiva)
	_check(d.cooldown_esquiva >= 3.0 and d.esquivar_tras_golpe <= 0.2,
		"esquiva con cooldown largo y poco frecuente tras un golpe")
	_check(d.reaccion_contraatacar >= 0.3 and d.reaccion_retroceder <= 0.1,
		"prioriza contraatacar (%.2f) sobre retroceder (%.2f)" % [
			d.reaccion_contraatacar, d.reaccion_retroceder])
	_check(not d.retroceder_si_cerca, "no retrocede solo porque el héroe se acerque")
	_check(is_zero_approx(d.reaccion_retroceder),
		"nunca elige la reacción de retroceder")
	_check(d.strafe and d.strafe_velocidad <= 0.1 and d.strafe_cambio >= 4.0,
		"hace strafe muy muy poco (vel %.2f, cambio %.1f s)" % [
			d.strafe_velocidad, d.strafe_cambio])
	_check(d.distancia_preferida <= 60.0,
		"se acerca para atacar con todo su arsenal (preferida %.0f px)" % d.distancia_preferida)
	_check(d.puede_bloquear and d.bloqueo_probabilidad > 0.0
		and d.bloqueo_probabilidad <= 0.1 and d.bloqueo_cooldown >= 8.0,
		"bloquea muy poco (prob %.2f, cooldown %.1f s)" % [
			d.bloqueo_probabilidad, d.bloqueo_cooldown])
	_check(d.cooldown_min <= 1.2 and d.cooldown_max <= 2.2
		and d.ataque_retardo_max <= 0.2,
		"cadencia más corta y menos retardo para buscar ataques (%.1f-%.1f s)" % [
			d.cooldown_min, d.cooldown_max])
	_check(not d.correr_persecucion and not def_ia.movimiento.correr_patrulla,
		"solo camina; nunca pide carrera")
	_check(def_ia.movimiento.patrulla_radio <= 100.0
		and def_ia.movimiento.patrulla_pausa_min >= 1.0,
		"se mueve menos también patrullando (radio %.0f px)" % def_ia.movimiento.patrulla_radio)

	# ---------------------------------------------- Pesos de los perfiles ----
	var por_clave := {}
	for perfil in def_ia.combate.perfiles:
		por_clave[perfil.clave()] = perfil
	var p1: PerfilAtaqueIA = por_clave.get("1")
	var p2: PerfilAtaqueIA = por_clave.get("2")
	var p3: PerfilAtaqueIA = por_clave.get("3")
	var p12: PerfilAtaqueIA = por_clave.get("1>2")
	var p123: PerfilAtaqueIA = por_clave.get("1>2>3")
	var pemb: PerfilAtaqueIA = por_clave.get("2>3")
	_check(p1 != null and p2 != null and p3 != null and p12 != null
		and p123 != null and pemb != null,
		"declara todo su arsenal: tres ataques, dos combos y emboscada")
	if p1 != null and p2 != null and p3 != null and p12 != null \
			and p123 != null and pemb != null:
		_check(p1.peso_base > 0.0 and p2.peso_base > 0.0 and p3.peso_base > 0.0
			and p12.peso_base > 0.0 and p123.peso_base > 0.0,
			"todos los ataques y combos por defecto tienen peso")
		_check(pemb.es_emboscada and pemb.peso_base > 0.0 and pemb.peso_base <= 0.1,
			"los intentos de emboscada son muy muy raros (peso %.2f)" % pemb.peso_base)
		for perfil in def_ia.combate.perfiles:
			if perfil != pemb:
				_check(not perfil.es_emboscada,
					"solo el perfil raro es de emboscada (%s)" % perfil.clave())

	# --------------------------------------- Alcance real y táctica ----------
	var mundo := Node2D.new()
	mundo.name = "MundoAgresividad"
	root.add_child(mundo)
	var heroe: Node = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(600, 400)
	heroe.set_physics_process(false)
	mundo.add_child(heroe)
	var enemigo: Node = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(600, 520)
	mundo.add_child(enemigo)
	for i in 6:
		await physics_frame
	enemigo.set_physics_process(false)

	var max_zona := 0.0
	for i in range(1, enemigo.combate.total_combo() + 1):
		var a: DefinicionAtaque = enemigo.combate.ataque_por_indice(i)
		if a != null and a.zona != null:
			max_zona = maxf(max_zona, a.zona.radio)
	var alcance_real: float = enemigo.call("_alcance_ataque_real")
	_check(alcance_real > 0.0 and alcance_real <= max_zona + 0.01,
		"la táctica usa el alcance real de las zonas (%.0f px, zona máxima %.0f)"
			% [alcance_real, max_zona])

	# A 85 px (fuera de su alcance de 80) debe acercarse, no orbitar.
	var dist_fuera := alcance_real + 15.0
	enemigo.global_position = heroe.global_position + Vector2(0, dist_fuera)
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))
	enemigo.cerebro.tactica.fijar_alcance(alcance_real)
	enemigo.cerebro.tactica.planear(0.1, heroe, true, heroe.global_position)
	_check(enemigo.cerebro.tactica.modo == "acercarse"
		and enemigo.cerebro.tactica.moverse,
		"fuera de alcance se acerca para atacar (modo=%s)"
			% enemigo.cerebro.tactica.modo)

	# ------------------------- Nunca retroceder, ni con el héroe encima ----
	enemigo.global_position = heroe.global_position + Vector2(0, 25)
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))
	enemigo.cerebro.tactica.fijar_alcance(alcance_real)
	enemigo.cerebro.tactica.planear(0.1, heroe, true, heroe.global_position)
	_check(enemigo.cerebro.tactica.modo != "retroceder",
		"con el objetivo encima no retrocede (modo=%s)"
			% enemigo.cerebro.tactica.modo)
	var hacia_heroe: Vector2 = (heroe.global_position - enemigo.global_position).normalized()
	_check(enemigo.cerebro.tactica.direccion_final().dot(hacia_heroe) >= -0.001,
		"su dirección nunca se aleja del objetivo")

	# ------------------------------- Combate real: se acerca y ataca ----------
	enemigo.global_position = heroe.global_position + Vector2(0, dist_fuera + 20.0)
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.set("_cooldown", 0.0)
	enemigo.set("_retardo_ataque", -1.0)
	enemigo.call("_limpiar_reacciones")
	enemigo.cerebro.configurar(enemigo)
	_cocer(enemigo, heroe)
	enemigo.set_physics_process(true)
	var ataques := 0
	var en_ataque_previo := false
	var dist_min := INF
	var t := 0.0
	while t < 4.0:
		await physics_frame
		t += 1.0 / 60.0
		_cocer(enemigo, heroe)
		dist_min = minf(dist_min, enemigo.global_position.distance_to(heroe.global_position))
		var en_ataque: bool = enemigo.estados.accion == "attack"
		if en_ataque and not en_ataque_previo:
			ataques += 1
		en_ataque_previo = en_ataque
		if ataques >= 2:
			break
	_check(ataques >= 1,
		"con el héroe delante se acerca y lanza ataques (%d en %.2f s)" % [ataques, t])
	_check(dist_min <= alcance_real + 0.5,
		"entra en su alcance real para golpear (mínima %.0f px, alcance %.0f)"
			% [dist_min, alcance_real])
	enemigo.set_physics_process(false)

	mundo.queue_free()
	await process_frame
	_finalizar()


func _cocer(enemigo: Node, heroe: Node) -> void:
	var c: CerebroIA = enemigo.cerebro
	c.modos.cambiar(MaquinaModosIA.COMBATE)
	c.percepcion.visto = true
	c.percepcion.objetivo = heroe
	c.percepcion.consciencia = 1.0
	c.memoria.objetivo = heroe
	c.memoria.recordar(heroe.global_position)


func _finalizar() -> void:
	print("ia_agresividad: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
