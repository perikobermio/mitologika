extends SceneTree
## Los enemigos ocultos en la escena (visible = false en el nodo o en un
## ancestro) deben ser como si no existieran: no montan cuerpo 3D ni barra de
## HUD, no entran en los grupos de personajes/objetivos, no colisionan, no
## ejecutan IA ni atacan, y el modo debug no los selecciona. Ocultar uno en
## caliente también lo vuelve inerte.

var fallos := 0


func _initialize() -> void:
	var escena: Node = EscenaPrueba.arena_con_warrok()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var mundo: Node2D = escena.get_node("Mundo")
	# Enemigos ocultos y visibles equivalentes a la antigua arena, construidos
	# en la escena sintética (sin depender de scenes/arena.tscn).
	var oculto_lobo: Node2D = EscenaPrueba.lobo_2d()
	oculto_lobo.name = "Lobo"
	oculto_lobo.visible = false
	oculto_lobo.global_position = Vector2(359, 401)
	mundo.add_child(oculto_lobo)
	for i in [0, 1]:
		var l: Node2D = EscenaPrueba.lobo_2d()
		l.name = "Lobo%d" % (i + 2)
		l.global_position = Vector2(1000 + i * 90, 500)
		mundo.add_child(l)
	for i in 4:
		await physics_frame

	# --- Enemigos ocultos en la escena: inertes de verdad. Se detectan por su
	# estado real para que el test no dependa de cuáles oculta la escena.
	var ocultos: Array = []
	var visibles: Array = []
	for nombre in ["Warrok", "Lobo", "Lobo2", "Lobo3"]:
		var e: Node = mundo.get_node_or_null(nombre)
		if e == null:
			continue
		if e.visible:
			visibles.append(e)
		else:
			ocultos.append(e)
	_check(ocultos.size() > 0, "la escena tiene enemigos ocultos (%d)" % ocultos.size())
	_check(visibles.size() > 0, "la escena tiene algún enemigo visible (%d)" % visibles.size())
	for e in ocultos:
		var nombre := String(e.name)
		_check(not e.visible and bool(e.call("esta_oculto_inactivo")),
			"%s oculto queda marcado como inactivo" % nombre)
		_check(e.process_mode == Node.PROCESS_MODE_DISABLED,
			"%s no procesa IA ni física" % nombre)
		_check(e.collision_layer == 0 and e.collision_mask == 0,
			"%s no tiene capas de colisión" % nombre)
		_check(not e.is_in_group("personajes") and not e.is_in_group("enemigos"),
			"%s no está en los grupos de personajes/objetivos" % nombre)
		_check(e.get("_barra_mundo") == null, "%s no crea barra de vida" % nombre)
		_check(e.animacion.cuerpo == null, "%s no monta cuerpo 3D" % nombre)
		var pies: CollisionShape2D = e.get_node_or_null("Pies")
		_check(pies != null and pies.disabled, "%s tiene los pies desactivados" % nombre)
		_check(e.get("cerebro") != null and e.combate != null and e.hurtbox != null,
			"%s conserva componentes para herramientas internas" % nombre)

	# --- El enemigo visible sí sigue activo.
	for v in visibles:
		_check(v.visible
			and not bool(v.call("esta_oculto_inactivo"))
			and v.is_in_group("personajes") and v.is_in_group("enemigos")
			and v.collision_layer != 0 and v.process_mode != Node.PROCESS_MODE_DISABLED
			and v.animacion.cuerpo != null,
			"%s visible sigue activo, colisiona, procesa y tiene cuerpo" % v.name)

	# --- Con el héroe pegado a un enemigo oculto, no recibe daño ni lo mueve.
	var heroe: Node2D = mundo.get_node("Artzai")
	var oculto: Node2D = ocultos[0] if not ocultos.is_empty() else null
	var vida0: float = heroe.vida
	var pos_oculto: Vector2 = oculto.global_position if oculto != null else Vector2.ZERO
	if oculto != null:
		heroe.global_position = oculto.global_position + Vector2(10, 0)
	heroe.set_physics_process(false)
	for i in 90:
		await physics_frame
	_check(is_equal_approx(heroe.vida, vida0),
		"un enemigo oculto no ataca ni hiere al héroe (%.1f -> %.1f)" % [vida0, heroe.vida])
	if oculto != null:
		_check(oculto.global_position.distance_to(pos_oculto) < 0.01,
			"un enemigo oculto no se desplaza ni patrulla")
	_check(not bool(heroe.get("_muerto")) and heroe.estados.accion != "hurt",
		"el héroe no entra en hurt ni muere por un enemigo oculto")

	# --- El modo debug ignora a los enemigos ocultos.
	var modo: Node = root.get_node_or_null("ModoDebug")
	if modo != null and oculto != null:
		modo.call("activar", true)
		var elegido = modo.call("personaje_en", oculto.global_position)
		_check(elegido == null or elegido != oculto,
			"el modo debug no selecciona a un enemigo oculto")
		modo.call("activar", false)
		modo.call("seleccionar", null)

	# --- Ocultar un enemigo visible en caliente también lo vuelve inerte.
	heroe.set_physics_process(true)
	var nuevo: Node = EscenaPrueba.warrok_2d()
	nuevo.global_position = Vector2(400, 520)
	mundo.add_child(nuevo)
	for i in 4:
		await physics_frame
	_check(not bool(nuevo.call("esta_oculto_inactivo"))
		and nuevo.is_in_group("enemigos") and nuevo.collision_layer != 0
		and nuevo.get("_barra_mundo") != null and nuevo.animacion.cuerpo != null,
		"un Warrok visible arranca activo (grupos, colisión, HUD y cuerpo)")
	nuevo.visible = false
	await physics_frame
	await physics_frame
	_check(bool(nuevo.call("esta_oculto_inactivo"))
		and not nuevo.is_in_group("personajes") and not nuevo.is_in_group("enemigos")
		and nuevo.collision_layer == 0 and nuevo.collision_mask == 0
		and nuevo.process_mode == Node.PROCESS_MODE_DISABLED,
		"ocultar en caliente lo saca de grupos y desactiva colisión/proceso")
	_check(nuevo.get("_barra_mundo") == null and nuevo.animacion.cuerpo == null,
		"ocultar en caliente retira barra de HUD y cuerpo 3D")

	escena.queue_free()
	await process_frame
	print("enemigos_ocultos: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
