extends SceneTree
## Arena: no hay muerte definitiva ni cartel «HAS MUERTO». Héroe y Warrok
## caen, permanecen caídos 2 segundos y reviven con la vida llena; el HUD sigue
## visible durante la caída y al salir de la arena vuelve la pantalla de muerte.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/arena.tscn").instantiate()
	root.add_child(escena)
	await escena.ready
	for i in 3:
		await physics_frame
	var estado: Node = root.get_node("Estado")
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var warrok: Node = escena.get_node("Mundo/Warrok")
	warrok.set_physics_process(false)

	_check(bool(heroe.get("sparring")) and bool(warrok.get("sparring")),
		"los personajes de la arena están en modo sparring")
	_check(is_equal_approx(float(heroe.get("tiempo_revivir")), 2.0)
		and is_equal_approx(float(warrok.get("tiempo_revivir")), 2.0),
		"la arena revive a los 2 segundos")
	_check(estado.get("mostrar_pantalla_muerte") == false,
		"la arena desactiva la pantalla de muerte")
	var hud: Node = estado.get_node_or_null("HUD")
	_check(hud != null, "el HUD existe")
	if hud == null:
		_finalizar()
		return
	var aviso = hud.aviso_muerte
	var esquina = hud.esquina

	# --- Muerte simultánea de héroe y enemigo.
	estado.ps = estado.ps_max
	estado.cambio.emit()
	heroe.call("recibir_golpe", 9999.0, warrok)
	warrok.call("recibir_golpe", 9999.0, heroe)
	await process_frame
	_check(bool(heroe.get("_muerto")) and bool(warrok.get("_muerto")),
		"héroe y Warrok caen a 0 PS")
	_check(not aviso.esta_visible(), "no aparece el cartel de HAS MUERTO")
	_check(esquina.visible, "el HUD de combate sigue visible durante la caída")
	_check(float(estado.ps) <= 0.0, "los PS globales están a 0")

	# --- A los 0,4 s siguen caídos; a los 1,6 s todavía no han revivido.
	await create_timer(0.4).timeout
	_check(bool(heroe.get("_muerto")) and bool(warrok.get("_muerto")),
		"a los 0,4 s siguen caídos")
	# El Warrok se congeló para la prueba: reactivarlo no hace falta para el
	# temporizador de revivir, pero se comprueba igual que sigue en el árbol.
	await create_timer(1.2).timeout
	_check(bool(heroe.get("_muerto")) and bool(warrok.get("_muerto")),
		"a los 1,6 s todavía no reviven")
	_check(not aviso.esta_visible() and esquina.visible,
		"durante la caída no hay cartel y el HUD sigue visible")

	# --- Pasados los 2 s desde la muerte, ambos reviven con la vida llena.
	await create_timer(0.8).timeout
	_check(not bool(heroe.get("_muerto")) and not bool(warrok.get("_muerto")),
		"a los 2,4 s héroe y Warrok han revivido")
	_check(float(estado.ps) > 0.0 and is_equal_approx(float(estado.ps), float(estado.ps_max)),
		"el héroe revive con los PS llenos (%.0f/%.0f)" % [estado.ps, estado.ps_max])
	_check(float(warrok.get("vida")) > 0.0,
		"Warrok revive con vida (%.0f)" % float(warrok.get("vida")))
	await process_frame
	_check(not aviso.esta_visible() and esquina.visible,
		"al revivir sigue sin cartel de muerte y con el HUD visible")

	# --- Fuera de la arena vuelve la pantalla de muerte normal.
	escena.queue_free()
	await process_frame
	await process_frame
	_check(estado.get("mostrar_pantalla_muerte") == true,
		"al salir de la arena se restaura la pantalla de muerte")
	estado.ps = 0.0
	estado.cambio.emit()
	await process_frame
	_check(aviso.esta_visible(), "fuera de la arena morir sí muestra la pantalla")
	estado.ps = estado.ps_max
	estado.cambio.emit()

	_finalizar()


func _finalizar() -> void:
	print("arena_muerte: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
