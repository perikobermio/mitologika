extends SceneTree
## IA del Lobo Negro: `enemy/weak_fast_1` (definiciones/ia/enemy/weak_fast_1.tres).
## - Se acerca en modo acecho lento, ataca desde su distancia de ataque (no se
##   pega más de lo necesario) y muerde rápido con cadencia regular.
## - No se cubre ni esquiva; entre mordiscos hace strafe muy lento e
##   intermitente (ráfagas cortas y pausas en idle), no órbita sin parar.
## - Si el héroe se le acerca se queda en idle y solo de vez en cuando da un
##   paso atrás lento.
## - En manada comparte token (un atacante), respeta la separación de aliados y
##   los que esperan turno rodean lento en strafe hasta slots traseros.

var fallos := 0


func _initialize() -> void:
	var def_ia := load("res://definiciones/ia/enemy/weak_fast_1.tres") as DefinicionIA
	_check(def_ia != null, "carga definiciones/ia/enemy/weak_fast_1.tres")
	if def_ia == null:
		_finalizar()
		return
	_check(def_ia.id == "enemy/weak_fast_1" and def_ia.nombre == "Weak Fast 1",
		"se identifica como enemy/weak_fast_1")
	var d := def_ia.combate
	_check(d != null, "declara DefinicionCombateIA")
	if d != null:
		_check(d.correr_persecucion, "se acerca corriendo")
		_check(d.acecho_rapidez <= 0.3,
			"se desplaza en acecho lento (%.2f×)" % d.acecho_rapidez)
		_check(not d.puede_bloquear and is_zero_approx(d.bloqueo_probabilidad)
			and is_zero_approx(d.probabilidad_esquiva)
			and is_zero_approx(d.esquivar_tras_golpe),
			"no se cubre ni esquiva")
		_check(d.distancia_preferida >= 95.0 and d.banda_muerta <= 4.0
			and is_equal_approx(d.distancia_preferida, 100.0),
			"planea atacar desde el borde de su alcance (preferida %.0f, banda %.0f)" % [
				d.distancia_preferida, d.banda_muerta])
		_check(d.retroceder_si_cerca and d.distancia_retroceso >= 90.0
			and d.retroceso_duracion > 0.0 and d.retroceso_pausa > 0.0
			and d.retroceso_rapidez <= 0.3,
			"retroceso ocasional y lento si el héroe se acerca (%.2f×)" % d.retroceso_rapidez)
		_check(is_equal_approx(d.cooldown_min, d.cooldown_max)
			and d.cooldown_min >= 1.2 and is_zero_approx(d.ataque_retardo_max),
			"cadencia regular sin retardo aleatorio (%.2f s)" % d.cooldown_min)
		_check(d.strafe and d.strafe_rapidez <= 0.3
			and d.strafe_duracion > 0.0 and d.strafe_pausa > 0.0,
			"strafe muy lento (%.2f×) e intermitente (%.2f s / %.2f s)" % [
				d.strafe_rapidez, d.strafe_duracion, d.strafe_pausa])
		_check(d.grupo_activo and d.max_atacantes == 1 and d.flanquear_por_detras
			and d.separacion_aliados >= 60.0,
			"manada: un atacante, separación de %.0f px y flanqueo trasero" % d.separacion_aliados)
	var perfiles := def_ia.combate.perfiles
	_check(perfiles.size() == 1, "un único perfil de ataque: el mordisco")
	if perfiles.size() == 1:
		var p: PerfilAtaqueIA = perfiles[0]
		_check(p.max_consecutivos < 0 and is_zero_approx(p.cooldown_aleatorio),
			"mordisco repetible sin límite de consecutivos y sin azar de cooldown")

	await _probar_ciclo_strafe(def_ia)
	await _probar_retroceso_ocasional(def_ia)
	await _probar_manada(def_ia)
	await _probar_cadencia_real()
	_finalizar()


## Strafe intermitente: ráfagas lentas alternadas con pausas quietas.
func _probar_ciclo_strafe(def_ia: DefinicionIA) -> void:
	var mundo := Node2D.new()
	root.add_child(mundo)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(700, 400)
	mundo.add_child(objetivo)
	var lobo: Node2D = load("res://scenes/lobo.tscn").instantiate()
	lobo.global_position = objetivo.global_position + Vector2(97, 0)
	mundo.add_child(lobo)
	lobo.set_physics_process(false)
	await process_frame
	lobo.global_position = objetivo.global_position + Vector2(97, 0)
	var tactica: MovimientoTacticoIA = lobo.cerebro.tactica
	tactica.configurar(lobo, def_ia.combate, 11)
	tactica.fijar_alcance(lobo.call("_alcance_ataque_real"))
	var activos := 0
	var pausas := 0
	var rapidez_min := 1.0
	var rapidez_max := 0.0
	var hubo_rafaga := false
	var hubo_pausa := false
	for i in 80:
		tactica.planear(0.05, objetivo, true, objetivo.global_position)
		var activo := tactica.moverse and tactica.modo == "orbitar"
		if activo:
			activos += 1
			rapidez_min = minf(rapidez_min, tactica.rapidez_escala)
			rapidez_max = maxf(rapidez_max, tactica.rapidez_escala)
			hubo_rafaga = true
		elif tactica.modo == "quieto":
			pausas += 1
			hubo_pausa = true
	_check(hubo_rafaga and hubo_pausa and activos < pausas,
		"alterna ráfagas de strafe (%d) con pausas quietas (%d)" % [activos, pausas])
	_check(rapidez_min >= 0.2 and rapidez_max <= 0.3,
		"durante la ráfaga el strafe va muy lento (%.2f×)" % rapidez_max)
	mundo.queue_free()
	await process_frame


## Con el héroe encima: permanece en idle y solo de vez en cuando retrocede
## un poco a velocidad lenta; no se acerca ni orbita.
func _probar_retroceso_ocasional(def_ia: DefinicionIA) -> void:
	var mundo := Node2D.new()
	root.add_child(mundo)
	var objetivo := Node2D.new()
	objetivo.global_position = Vector2(700, 400)
	mundo.add_child(objetivo)
	var lobo: Node2D = load("res://scenes/lobo.tscn").instantiate()
	lobo.global_position = objetivo.global_position + Vector2(80, 0)
	mundo.add_child(lobo)
	lobo.set_physics_process(false)
	await process_frame
	lobo.global_position = objetivo.global_position + Vector2(80, 0)
	var tactica: MovimientoTacticoIA = lobo.cerebro.tactica
	tactica.configurar(lobo, def_ia.combate, 23)
	tactica.fijar_alcance(lobo.call("_alcance_ataque_real"))
	var quietos := 0
	var retrocesos := 0
	var otros := 0
	var rapidez_max := 0.0
	for i in 80:
		tactica.planear(0.05, objetivo, true, objetivo.global_position)
		match tactica.modo:
			"quieto":
				quietos += 1
			"retroceder":
				retrocesos += 1
				rapidez_max = maxf(rapidez_max, tactica.rapidez_escala)
			_:
				otros += 1
	_check(quietos > 0 and retrocesos > 0 and otros == 0,
		"con el héroe encima alterna idle (%d) y pasos atrás (%d), sin acercarse" % [
			quietos, retrocesos])
	_check(quietos > retrocesos and rapidez_max <= 0.3,
		"el retroceso es ocasional y lento (%.2f×, %d vs %d frames)" % [
			rapidez_max, retrocesos, quietos])
	mundo.queue_free()
	await process_frame


## Manada: slots detrás del héroe, un solo token, separación y flanqueo lento.
func _probar_manada(def_ia: DefinicionIA) -> void:
	var mundo := Node2D.new()
	root.add_child(mundo)
	var heroe: Node2D = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(800, 400)
	mundo.add_child(heroe)
	heroe.set_physics_process(false)
	heroe.movimiento.encarar(PI * 0.5)   # mira al este
	var lobos: Array[Node2D] = []
	for i in 3:
		var l: Node2D = load("res://scenes/lobo.tscn").instantiate()
		l.global_position = heroe.global_position + Vector2(-36 + i * 36, 100)
		mundo.add_child(l)
		lobos.append(l)
	for i in 6:
		await process_frame
	for l in lobos:
		l.set_physics_process(false)
		l.cerebro.modos.cambiar(MaquinaModosIA.COMBATE)
		l.cerebro.percepcion.visto = true
		l.cerebro.percepcion.objetivo = heroe
		l.cerebro.percepcion.consciencia = 1.0
		l.cerebro.memoria.objetivo = heroe
		l.cerebro.memoria.recordar(heroe.global_position)
	# Todos deben compartir ya el mismo objetivo antes de refrescar la foto.
	for l in lobos:
		l.cerebro.coordinacion.actualizar(0.1, heroe)
		l.cerebro.coordinacion.actualizar(0.1, heroe)
	var tokens := 0
	var angulos := {}
	var radio: float = float(def_ia.combate.radio_anillo)
	var arco: float = float(def_ia.combate.arco_flanqueo)
	var facing: float = heroe.movimiento.mira
	for l in lobos:
		var co: CoordinacionGrupoIA = l.cerebro.coordinacion
		_check(co.numero_grupo() == 3, "la manada se reconoce como grupo de 3")
		if co.tiene_token():
			tokens += 1
		var slot := co.posicion_slot(heroe.global_position)
		var v := ControladorMovimiento.pantalla_a_suelo(slot - heroe.global_position)
		var ang := ControladorMovimiento.angulo_de(v)
		var atras := wrapf(facing + PI, -PI, PI)
		var desvio := absf(wrapf(ang - atras, -PI, PI))
		angulos[snappedf(ang, 0.01)] = true
		_check(desvio <= arco * 0.5 + 0.03
			and cos(ang - facing) < -0.1,
			"slot %s en el arco trasero del héroe (desvío %.2f rad)" % [l.name, desvio])
		_check(absf(slot.distance_to(heroe.global_position) - radio) < 1.0,
			"slot a %.0f px del héroe" % radio)
	_check(tokens == 1, "con cupo 1 solo hay un lobo con token (%d)" % tokens)
	_check(angulos.size() == 3, "los tres lobos tienen slots distintos")

	# Separación: dos lobos juntos se repelen y el que se acerca corre.
	lobos[0].global_position = heroe.global_position + Vector2(0, 130)
	lobos[1].global_position = lobos[0].global_position + Vector2(30, 0)
	var t0: MovimientoTacticoIA = lobos[0].cerebro.tactica
	t0.configurar(lobos[0], def_ia.combate, 3)
	t0.fijar_alcance(lobos[0].call("_alcance_ataque_real"))
	t0.planear(0.1, heroe, true, heroe.global_position)
	_check(t0.modo == "acercarse" and t0.correr,
		"lejos se acerca en acecho lento (modo=%s, correr=%s)" % [t0.modo, t0.correr])
	_check(t0.separacion.length() > 0.0,
		"respeta el espacio del aliado (separación %.2f)" % t0.separacion.length())

	# El que espera turno rodea en strafe lento: desde delante del héroe (este)
	# hacia su slot trasero, la dirección es tangente y la velocidad muy baja.
	var actor: Node2D = lobos[2]
	actor.global_position = heroe.global_position + Vector2(radio, 0)
	var co_actor: CoordinacionGrupoIA = actor.cerebro.coordinacion
	co_actor.actualizar(0.1, heroe)
	var slot_actor := co_actor.posicion_slot(heroe.global_position)
	var t_actor: MovimientoTacticoIA = actor.cerebro.tactica
	t_actor.configurar(actor, def_ia.combate, 5)
	var dir_fl := t_actor.direccion_flanqueo(heroe.global_position, slot_actor)
	var radial := ControladorMovimiento.pantalla_a_suelo(
		actor.global_position - heroe.global_position).normalized()
	_check(dir_fl.length() > 0.9 and absf(dir_fl.dot(radial)) < 0.35,
		"el flanqueo rodea tangente en vez de cruzar hacia el slot (dot %.2f)" % dir_fl.dot(radial))
	actor.movimiento.velocidad = Vector2.ZERO
	actor.call("_flanquear", 0.1, heroe.global_position)
	var vel_fl: float = actor.movimiento.velocidad.length()
	_check(vel_fl > 1.0 and vel_fl <= 45.0,
		"el flanqueo avanza en strafe lento (%.1f px/s)" % vel_fl)
	mundo.queue_free()
	await process_frame


## Combate real: corre al acercarse, muerde rápido, cadencia regular y entre
## mordiscos hay pausas en idle y strafe lento; nunca bloquea ni esquiva.
func _probar_cadencia_real() -> void:
	var mundo := Node2D.new()
	root.add_child(mundo)
	var heroe: Node2D = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(900, 400)
	mundo.add_child(heroe)
	heroe.set_physics_process(false)
	var lobo: Node2D = load("res://scenes/lobo.tscn").instantiate()
	lobo.global_position = heroe.global_position + Vector2(180, 0)
	mundo.add_child(lobo)
	for i in 6:
		await physics_frame
	lobo.set("_cooldown", 0.0)
	lobo.set("_retardo_ataque", -1.0)
	_cocer(lobo, heroe)
	var tiempos: Array[float] = []
	var distancias_ataque: Array[float] = []
	var anterior_en_ataque := false
	var vio_acecho := false
	var vel_acecho_max := 0.0
	var pausas_idle := 0
	var rafagas_lentas := 0
	var defensa := false
	var t := 0.0
	while t < 5.0 and tiempos.size() < 2:
		await physics_frame
		t += 1.0 / 60.0
		_cocer(lobo, heroe)
		var tac: MovimientoTacticoIA = lobo.cerebro.tactica
		if tac.modo == "acercarse" and tac.moverse:
			vel_acecho_max = maxf(vel_acecho_max, lobo.movimiento.velocidad.length())
			if lobo.movimiento.velocidad.length() > 5.0:
				vio_acecho = true
		if lobo.estados.accion in ["block", "roll"]:
			defensa = true
		var en_ataque: bool = lobo.estados.accion == "attack"
		if en_ataque and not anterior_en_ataque:
			tiempos.append(t)
			distancias_ataque.append(
				lobo.global_position.distance_to(heroe.global_position))
		anterior_en_ataque = en_ataque
		if lobo.estados.accion == "" and lobo.estados.locomocion == "idle":
			pausas_idle += 1
		if tac.modo == "orbitar" and tac.moverse and tac.rapidez_escala <= 0.3:
			rafagas_lentas += 1
	_check(vio_acecho and vel_acecho_max > 5.0 and vel_acecho_max <= 70.0,
		"se acerca en acecho lento (velocidad máx %.1f px/s)" % vel_acecho_max)
	_check(tiempos.size() >= 2,
		"repite el mordisco con cadencia (%d ataques en %.2f s)" % [tiempos.size(), t])
	if tiempos.size() >= 2:
		var intervalo := tiempos[1] - tiempos[0]
		_check(intervalo >= 1.9 and intervalo <= 2.7,
			"cadencia regular entre mordiscos (%.2f s)" % intervalo)
	if not distancias_ataque.is_empty():
		var minima := 9999.0
		for d in distancias_ataque:
			minima = minf(minima, d)
		_check(minima >= 90.0 and float(distancias_ataque[0]) <= 100.5,
			"ataca en cuanto llega a su distancia de ataque (primera %.1f px, mínima %.1f px)" % [
				float(distancias_ataque[0]), minima])
	_check(pausas_idle > 0, "entre mordiscos se para en idle (%d frames)" % pausas_idle)
	_check(rafagas_lentas > 0, "hace strafe lento entre mordiscos (%d frames)" % rafagas_lentas)
	_check(not defensa, "nunca bloquea ni esquiva")
	mundo.queue_free()
	await process_frame


func _cocer(lobo: Node, heroe: Node) -> void:
	var c: CerebroIA = lobo.cerebro
	c.modos.cambiar(MaquinaModosIA.COMBATE)
	c.percepcion.visto = true
	c.percepcion.objetivo = heroe
	c.percepcion.consciencia = 1.0
	c.memoria.objetivo = heroe
	c.memoria.recordar(heroe.global_position)


func _finalizar() -> void:
	print("ia_weak_fast_1: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
