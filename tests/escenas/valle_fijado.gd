extends SceneTree
## Fijado de objetivo del valle 3D:
##  - L3 (click del stick izquierdo) o Tab activa/desactiva el fijado;
##  - no hay atajo de «siguiente objetivo» en el valle por ahora;
##  - con un enemigo fijado, el stick derecho sigue orbitando la cámara sin
##    soltar ni cambiar el objetivo, y el héroe no se mueve por ello.

var fallos := 0


func _initialize() -> void:
	var packed := load("res://scenes/valle_p1.tscn") as PackedScene
	if packed == null:
		_fallo("carga la escena del valle")
		_finalizar()
		return
	var escena := packed.instantiate() as Node3D
	root.add_child(escena)
	for i in 5:
		await physics_frame

	var heroe := escena.get_node("Heroe") as CharacterBody3D
	var objetivo := escena.get_node("Objetivo3D") as Node3D
	var camara := escena.get_node("Camara") as Camera3D

	# --- Enlaces de entrada del fijado.
	var tiene_l3 := false
	var tiene_tab := false
	for ev in InputMap.action_get_events("valle_fijar"):
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_LEFT_STICK:
			tiene_l3 = true
		if ev is InputEventKey and (ev.physical_keycode == KEY_TAB or ev.keycode == KEY_TAB):
			tiene_tab = true
	_check(tiene_l3, "valle_fijar está enlazada al click del stick izquierdo (L3)")
	_check(tiene_tab, "valle_fijar conserva Tab para teclado")
	_check(not InputMap.has_action("valle_siguiente"),
		"el valle no registra valle_siguiente (cambio de objetivo pendiente)")

	# --- L3/Tab activa y desactiva el fijado (toggle).
	await _pulsar_accion("valle_fijar")
	await physics_frame
	var fijado: Node3D = heroe.get("_objetivo") as Node3D
	_check(fijado != null and fijado.is_in_group("enemigos_3d"),
		"pulsar valle_fijar fija un enemigo 3D")
	_check(bool(heroe.get_node("MarcadorObjetivo3D").visible),
		"el marcador de objetivo aparece al fijar")
	await _pulsar_accion("valle_fijar")
	await physics_frame
	_check(heroe.get("_objetivo") == null,
		"volver a pulsar valle_fijar suelta el objetivo")
	_check(not bool(heroe.get_node("MarcadorObjetivo3D").visible),
		"el marcador se oculta al soltar")

	# --- Con objetivo fijado, el stick derecho sigue orbitando la cámara y el
	# click de R3 no cambia el objetivo.
	heroe.call("fijar_objetivo", objetivo)
	heroe.set_physics_process(false)
	await physics_frame
	_check(heroe.get("_objetivo") == objetivo,
		"fijar_objetivo deja al objetivo fijado")

	var camara_antes := camara.global_position
	var heroe_antes := heroe.global_position
	Input.action_press("camara_derecha", 1.0)
	for i in 25:
		await process_frame
	Input.action_release("camara_derecha")
	await process_frame
	var giro := camara.global_position.distance_to(camara_antes)
	_check(giro > 0.5,
		"el stick derecho orbita la cámara con el objetivo fijado (%.2f m)" % giro)
	_check(heroe.global_position.distance_to(heroe_antes) < 0.01,
		"girar la cámara no mueve al héroe (%.4f m)" % heroe.global_position.distance_to(heroe_antes))
	_check(heroe.get("_objetivo") == objetivo,
		"girar la cámara no suelta el objetivo")

	var r3 := InputEventJoypadButton.new()
	r3.button_index = JOY_BUTTON_RIGHT_STICK
	r3.pressed = true
	Input.parse_input_event(r3)
	await physics_frame
	var r3_suelto := InputEventJoypadButton.new()
	r3_suelto.button_index = JOY_BUTTON_RIGHT_STICK
	r3_suelto.pressed = false
	Input.parse_input_event(r3_suelto)
	await physics_frame
	_check(heroe.get("_objetivo") == objetivo,
		"el click del stick derecho (R3) no cambia el objetivo fijado")

	escena.queue_free()
	await process_frame
	_finalizar()


func _pulsar_accion(accion: String) -> void:
	Input.action_press(accion)
	await physics_frame
	Input.action_release(accion)
	await physics_frame


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)


func _fallo(mensaje: String) -> void:
	fallos += 1
	print("  FALLO: ", mensaje)


func _finalizar() -> void:
	print("valle_fijado: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)
