extends SceneTree
## Modo debug (F2): todos los enemigos visibles entran en modo sparring
## estático (aunque no tengan `estatico`/`sparring` en la escena): permanecen
## quietos, miran al héroe y alternan todos sus ataques cada `intervalo_estatico`
## (3 s por defecto). Sin el modo debug conservan su IA normal; al salir del
## modo dejan de rotar y vuelven a su comportamiento sin cambiar sus flags.

var fallos := 0


func _initialize() -> void:
	var base := Enemigo.new()
	_check(is_equal_approx(base.intervalo_estatico, 3.0),
		"el intervalo por defecto del sparring estático es 3 s")
	base.free()

	var mundo := Node2D.new()
	mundo.name = "MundoSparringDebug"
	root.add_child(mundo)
	var heroe: Node = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(5000, 5000)   # lejos: la IA normal no lo ve
	mundo.add_child(heroe)
	var enemigo: Node = load("res://scenes/warrok.tscn").instantiate()
	enemigo.set("estatico", true)
	enemigo.set("sparring", true)
	enemigo.set("atacar", true)
	enemigo.set("intervalo_estatico", 0.2)
	enemigo.global_position = Vector2(900, 500)
	mundo.add_child(enemigo)
	for i in 5:
		await physics_frame
	heroe.set_physics_process(false)
	var modo: Node = root.get_node_or_null("ModoDebug")
	_check(modo != null, "el autoload ModoDebug está cargado")
	if modo == null:
		quit(1)
		return
	modo.call("activar", false)
	var ataques: Array = enemigo.call("_ataques_sparring_debug")
	var ids_esperados: Array[String] = []
	for a in enemigo.definicion.todos_los_ataques():
		if a is DefinicionAtaque and a.habilitado:
			ids_esperados.append(String(a.id))
	_check(ids_esperados.size() == 3,
		"Warrok tiene 3 ataques que rotar (%s)" % [ids_esperados])

	# --- Sin modo debug no arranca el ciclo (la IA normal manda).
	var quieto_sin_debug := await _esperar_sin_ataque(enemigo, 0.5)
	_check(quieto_sin_debug, "sin modo debug el sparring estático no cicla")

	# --- Con modo debug: quieto y alternando todos los ataques en orden.
	var pos_inicial: Vector2 = enemigo.global_position
	modo.call("activar", true)
	var resultado := await _recoger_ataques(enemigo, 4, 20.0)
	var ids: Array = resultado.ids
	_check(ids.size() == 4, "en modo debug lanza sus ataques (%s)" % [ids])
	if ids.size() >= 4 and ids_esperados.size() == 3:
		_check(ids[0] == ids_esperados[0] and ids[1] == ids_esperados[1]
			and ids[2] == ids_esperados[2] and ids[3] == ids_esperados[0],
			"alterna todos sus ataques en orden y vuelve al primero (%s)" % [ids])
	_check(enemigo.global_position.distance_to(pos_inicial) < 0.5,
		"el sparring sigue quieto mientras rota sus ataques")
	_check(float(resultado.t_primero) >= 0.15 and float(resultado.t_primero) < 1.0,
		"el primer ataque sale tras el intervalo (%.2f s)" % float(resultado.t_primero))

	# --- Habiendo elegido el enemigo y un ataque concreto: la marca de hurt y
	# la zona del ataque están siempre visibles y el enemigo repite ese ataque.
	await _esperar_libre(enemigo, 3.0)
	modo.call("seleccionar", enemigo)
	_check(not bool(modo.get("ataque_fijado")),
		"seleccionar solo el enemigo aún no fija un ataque")
	modo.call("seleccionar_ataque_indice", 2)
	_check(bool(modo.get("ataque_fijado")), "elegir un ataque lo fija para el enemigo")
	var marca_hurt: Node2D = enemigo.hurtbox.get_node_or_null("MarcaDebugHurtbox")
	var marca_ataque: Node2D = enemigo.hitbox.get_node_or_null("MarcaDebugAtaque")
	_check(marca_hurt != null and marca_hurt.visible,
		"la marca de hurt del enemigo elegido está visible")
	_check(marca_ataque != null and marca_ataque.visible,
		"la zona del ataque elegido está visible aunque no esté atacando")
	if marca_ataque != null:
		var previa: Dictionary = marca_ataque.call("zona_actual")
		var ataque_elegido: DefinicionAtaque = enemigo.definicion.ataque_por_id(ids_esperados[2])
		var factor: float = float(enemigo.factor_profundidad)
		_check(not previa.is_empty() and bool(previa.get("vista_previa", false))
			and not bool(previa.get("activo", true))
			and is_equal_approx(float(previa.radio), ataque_elegido.zona.radio * factor),
			"la vista previa usa la zona del ataque concreto elegido")
	var fijos := await _recoger_ataques(enemigo, 2, 20.0)
	var ids_fijos: Array = fijos.ids
	_check(ids_fijos.size() == 2 and ids_fijos[0] == ids_esperados[2]
		and ids_fijos[1] == ids_esperados[2],
		"el enemigo ejecuta siempre el ataque elegido (%s)" % [ids_fijos])
	await _esperar_libre(enemigo, 3.0)
	modo.call("seleccionar_ataque_indice", 1)
	await physics_frame
	var marca_ataque2: Node2D = enemigo.hitbox.get_node_or_null("MarcaDebugAtaque")
	if marca_ataque2 != null:
		var previa2: Dictionary = marca_ataque2.call("zona_actual")
		var ataque2: DefinicionAtaque = enemigo.definicion.ataque_por_id(ids_esperados[1])
		_check(not previa2.is_empty() and is_equal_approx(
				float(previa2.radio), ataque2.zona.radio * float(enemigo.factor_profundidad)),
			"la vista previa cambia al elegir otro ataque")
	var siguiente := await _recoger_ataques(enemigo, 1, 20.0)
	_check(siguiente.ids.size() == 1 and siguiente.ids[0] == ids_esperados[1],
		"al elegir otro ataque el enemigo pasa a ejecutar ese (%s)" % [siguiente.ids])
	# Con el enemigo quieto (sin iniciar otro ataque) deseleccionar oculta la vista previa.
	enemigo.set("atacar", false)
	await _esperar_libre(enemigo, 3.0)
	modo.call("seleccionar", null)
	await physics_frame
	await physics_frame
	if marca_ataque != null:
		_check(not marca_ataque.visible,
			"al deseleccionar el enemigo se oculta la vista previa del ataque")
	enemigo.set("atacar", true)

	# --- Al salir del modo debug deja de rotar.
	await _esperar_libre(enemigo, 3.0)
	modo.call("activar", false)
	var tras_apagar := await _esperar_sin_ataque(enemigo, 0.6)
	_check(tras_apagar, "al salir del modo debug deja de alternar ataques")

	# --- Cualquier enemigo visible entra en sparring estático con el modo debug,
	# aunque no sea sparring/estático en su escena.
	var otro: Node = load("res://scenes/warrok.tscn").instantiate()
	otro.set("estatico", false)
	otro.set("sparring", false)
	otro.set("atacar", true)
	otro.set("intervalo_estatico", 0.1)
	otro.set("_t_pausa_patrulla", 999.0)
	otro.global_position = Vector2(1200, 500)
	mundo.add_child(otro)
	for i in 5:
		await physics_frame
	otro.set("_t_pausa_patrulla", 999.0)
	otro.movimiento.mover(Vector2.ZERO, false)
	otro.movimiento.velocidad = Vector2.ZERO
	otro.velocity = Vector2.ZERO
	otro.global_position = Vector2(1200, 500)
	var pos_otro: Vector2 = otro.global_position
	modo.call("activar", true)
	var ciclo_otro := await _recoger_ataques(otro, 1, 2.0)
	_check(ciclo_otro.ids.size() == 1,
		"un enemigo normal también entra en sparring estático en modo debug (%s)"
			% [ciclo_otro.ids])
	_check(otro.global_position.distance_to(pos_otro) < 0.5,
		"el enemigo normal queda quieto como sparring estático")
	_check(not bool(otro.get("estatico")) and not bool(otro.get("sparring")),
		"no se le cambian los flags estatico/sparring de la escena")
	await _esperar_libre(otro, 5.0)
	modo.call("activar", false)
	var tras_otro := await _esperar_sin_ataque(otro, 0.4)
	_check(tras_otro, "al salir del modo debug el enemigo normal deja el ciclo")

	mundo.queue_free()
	await process_frame
	print("debug_sparring_estatico: ",
		"OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Recoge los inicios de ataque hasta `cuantos` o hasta agotar `limite` s.
func _recoger_ataques(p: Node, cuantos: int, limite: float) -> Dictionary:
	var ids: Array = []
	var en_ataque_previo := false
	var t := 0.0
	var t_primero := -1.0
	while ids.size() < cuantos and t < limite:
		await physics_frame
		t += 1.0 / 60.0
		var c = p.get("combate")
		var a = c.ataque_def if c != null else null
		var en_ataque := String(p.get("estados").accion) == "attack" and a != null
		if en_ataque and not en_ataque_previo:
			if t_primero < 0.0:
				t_primero = t
			ids.append(String(a.id))
		en_ataque_previo = en_ataque
	return {"ids": ids, "t_primero": t_primero}


func _esperar_sin_ataque(p: Node, segundos: float) -> bool:
	var t := 0.0
	while t < segundos:
		await physics_frame
		t += 1.0 / 60.0
		if String(p.get("estados").accion) == "attack":
			return false
	return true


func _esperar_libre(p: Node, limite: float) -> bool:
	var t := 0.0
	while t < limite:
		if String(p.get("estados").accion) == "":
			return true
		await physics_frame
		t += 1.0 / 60.0
	return String(p.get("estados").accion) == ""


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
