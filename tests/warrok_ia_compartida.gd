extends SceneTree
## Los dos Warrok de la plaza (sparring y enemigo móvil) comparten la misma IA.
##
## Comprueba que ambas escenas tienen los mismos valores efectivos (tras
## heredar de la escena base y de las fichas), que el sparring ya no es
## estático, que los dos usan la misma ficha de IA sin guardia y que la defensa
## de Warrok es la esquiva direccional. La única diferencia es `sparring`, que
## hace revivir al primero.

var fallos := 0

const CAMPOS_NUMERICOS := [
	"walk_speed", "multiplicador_correr", "velocidad_anim_caminar",
	"velocidad_anim_correr", "velocidad_anim_ataque",
	"velocidad_anim_esquivar", "multiplicador_velocidad_ataque",
	"pose_bloqueo", "reduccion_bloqueo", "distancia_voltereta",
	"radio_pies", "escala_heroe", "distancia_ataque", "cooldown_ataque",
]


func _initialize() -> void:
	var sparring: Node = load("res://scenes/warrok.tscn").instantiate()
	var enemigo: Node = load("res://scenes/warrok_enemigo.tscn").instantiate()
	sparring.global_position = Vector2(300, 400)
	enemigo.global_position = Vector2(900, 400)
	root.add_child(sparring)
	root.add_child(enemigo)
	for i in 5:
		await process_frame

	_comprobar_par(sparring, enemigo)
	await _comprobar_solo_camina()
	await _comprobar_plaza()

	sparring.queue_free()
	enemigo.queue_free()
	await process_frame
	print("warrok_ia_compartida: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _comprobar_par(a: Node, b: Node) -> void:
	_check(a.get("definicion") == b.get("definicion"),
		"ambas escenas usan definiciones/warrok.tres")
	var ca: CerebroIA = a.get("cerebro")
	var cb: CerebroIA = b.get("cerebro")
	_check(ca != null and cb != null and ca.definicion == cb.definicion,
		"ambas escenas leen la misma DefinicionIA")
	_check(ca != null and cb != null and ca.def_combate == cb.def_combate,
		"ambas comparten el mismo DefinicionCombateIA")
	_check(not ca.usando_legado() and not cb.usando_legado(),
		"ambas ejecutan la IA con DefinicionIA")
	_check(bool(a.get("sparring")) and not bool(b.get("sparring")),
		"solo el sparring revive al morir")
	for campo in ["estatico", "atacar"]:
		_check(bool(a.get(campo)) == bool(b.get(campo)),
			"mismo %s en las dos escenas (%s)" % [campo, str(a.get(campo))])
	_check(not bool(a.get("estatico")) and not bool(b.get("estatico")),
		"el sparring ya no es estático: se mueve como el enemigo móvil")
	for campo in CAMPOS_NUMERICOS:
		var va: float = float(a.get(campo))
		var vb: float = float(b.get(campo))
		_check(is_equal_approx(va, vb),
			"mismo %s efectivo (%.2f == %.2f)" % [campo, va, vb])
	_check(is_equal_approx(float(a.get("multiplicador_correr")), 1.0)
		and is_equal_approx(float(b.get("multiplicador_correr")), 1.0),
		"Warrok no puede correr: multiplicador_correr = 1.0")
	var combate: DefinicionCombateIA = ca.def_combate
	_check(not ca.def_combate.correr_persecucion
		and not ca.def_movimiento.correr_patrulla,
		"la IA no pide carrera al perseguir ni al patrullar")
	_check(combate != null and not combate.puede_bloquear
		and is_zero_approx(combate.bloqueo_probabilidad),
		"Warrok no tiene guardia")
	_check(combate != null and combate.probabilidad_esquiva > 0.99,
		"Warrok usa esquiva reactiva para intentar esquivar los golpes")
	for clip in ["dodge_back", "dodge_forward", "dodge_left", "dodge_right"]:
		_check(a.animacion.puede(clip) and b.animacion.puede(clip),
			"las dos escenas montan %s" % clip)


## En movimiento real, Warrok persigue caminando: nunca entra en locomoción
## `run` ni reproduce un clip `run_*`, aunque la IA pida correr.
func _comprobar_solo_camina() -> void:
	var mundo := Node2D.new()
	root.add_child(mundo)
	var heroe: Node = load("res://scenes/abade.tscn").instantiate()
	heroe.global_position = Vector2(900, 450)
	heroe.set_physics_process(false)
	mundo.add_child(heroe)
	var enemigo: Node = load("res://scenes/warrok_enemigo.tscn").instantiate()
	enemigo.global_position = Vector2(480, 630)
	mundo.add_child(enemigo)
	for i in 5:
		await process_frame
	var cerebro: CerebroIA = enemigo.get("cerebro")
	cerebro.configurar(enemigo)
	cerebro.recibir_dano(1.0, heroe)
	var locomociones := {}
	var animaciones := {}
	var velocidad_max := 0.0
	for i in 120:
		await physics_frame
		locomociones[str(enemigo.estados.locomocion)] = true
		var cuerpo = enemigo.get("animacion").get("cuerpo")
		if cuerpo:
			animaciones[str(cuerpo.call("animacion_actual"))] = true
		velocidad_max = maxf(velocidad_max, enemigo.get_real_velocity().length())
	_check(locomociones.has("walk"), "persiguiendo camina (locomoción walk)")
	_check(not locomociones.has("run"),
		"la locomoción nunca es run (%s)" % [locomociones.keys()])
	var solo_caminar := true
	for anim in animaciones:
		if String(anim).begins_with("run"):
			solo_caminar = false
	_check(solo_caminar, "las animaciones son solo de caminar (%s)" % [animaciones.keys()])
	_check(velocidad_max <= float(enemigo.get("walk_speed")) + 0.5,
		"la velocidad no supera la de caminar (%.1f <= %.1f)" % [
			velocidad_max, float(enemigo.get("walk_speed"))])
	mundo.queue_free()
	await process_frame


## En la plaza real, los Warrok presentes usan la misma ficha e IA y no son
## estáticos. La colocación la decide el pipeline de la escena.
func _comprobar_plaza() -> void:
	var plaza: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(plaza)
	for i in 5:
		await process_frame
	var warroks: Array = []
	for nombre in ["Mundo/Warrok", "Mundo/Warrok2"]:
		var n: Node = plaza.get_node_or_null(nombre)
		if n != null:
			warroks.append(n)
	_check(not warroks.is_empty(), "la plaza coloca al menos un Warrok")
	for n in warroks:
		var c: CerebroIA = n.get("cerebro")
		_check(not bool(n.get("estatico")),
			"%s no es estático" % n.name)
		_check(c != null and not c.def_combate.puede_bloquear
			and is_equal_approx(float(n.get("multiplicador_correr")), 1.0),
			"%s no bloquea y solo camina" % n.name)
	if warroks.size() >= 2:
		_check(warroks[0].get("definicion") == warroks[1].get("definicion"),
			"los dos Warrok de la plaza comparten ficha")
		var ca: CerebroIA = warroks[0].get("cerebro")
		var cb: CerebroIA = warroks[1].get("cerebro")
		_check(ca != null and cb != null and ca.def_combate == cb.def_combate,
			"los dos Warrok de la plaza comparten IA")
	plaza.queue_free()
	await process_frame


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
