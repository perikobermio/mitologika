extends SceneTree
## Cámara del valle 3D: el stick derecho (acciones `camara_*`) rota la cámara
## en órbita alrededor del héroe, manteniéndolo como centro y sin moverlo.

var fallos := 0


func _initialize() -> void:
	var escena: Node3D = load("res://scenes/valle_p1.tscn").instantiate() as Node3D
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var cam := escena.get_node("Camara") as Camera3D
	var heroe := escena.get_node("Heroe") as CharacterBody3D
	heroe.set_physics_process(false)
	cam.call("seguir", heroe)
	await process_frame
	await process_frame

	_check(InputMap.has_action("camara_derecha")
		and InputMap.has_action("camara_izquierda")
		and InputMap.has_action("camara_arriba")
		and InputMap.has_action("camara_abajo"),
		"las acciones camara_* del stick derecho existen")
	var eventos := InputMap.action_get_events("camara_derecha")
	var eje_derecho := false
	for ev in eventos:
		if ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_RIGHT_X \
				and is_equal_approx(ev.axis_value, 1.0):
			eje_derecho = true
	_check(eje_derecho, "camara_derecha está enlazada a JOY_AXIS_RIGHT_X")

	var inicio := cam.global_position
	var heroe_pos := heroe.global_position
	var horiz_ini := Vector2(inicio.x - heroe_pos.x, inicio.z - heroe_pos.z).length()
	_check(horiz_ini > 1.0, "la cámara arranca orbitando al héroe")

	Input.action_press("camara_derecha", 1.0)
	for i in 25:
		await process_frame
	Input.action_release("camara_derecha")
	await process_frame
	var tras := cam.global_position
	var horiz := Vector2(tras.x - heroe.global_position.x, tras.z - heroe.global_position.z).length()
	_check(tras.distance_to(inicio) > 0.5,
		"el stick derecho gira la cámara alrededor del héroe (%.2f m)" % tras.distance_to(inicio))
	_check(absf(horiz - horiz_ini) < 0.05,
		"orbitar conserva la distancia horizontal al héroe (%.2f -> %.2f)" % [horiz_ini, horiz])
	var hacia := (heroe.global_position + Vector3(0.0, 0.9, 0.0) - tras).normalized()
	_check((-cam.global_transform.basis.z).dot(hacia) > 0.999,
		"la cámara sigue apuntando al héroe tras girar")
	_check(heroe.global_position.distance_to(heroe_pos) < 0.01,
		"el héroe no se mueve al rotar la cámara")

	var elev_antes := float(cam.get("elevacion"))
	Input.action_press("camara_arriba", 1.0)
	for i in 30:
		await process_frame
	Input.action_release("camara_arriba")
	await process_frame
	var elev_despues := float(cam.get("elevacion"))
	_check(elev_despues > elev_antes + 0.02,
		"el eje Y del stick derecho cambia la elevación de la cámara")
	_check(elev_despues <= float(cam.get("elevacion_max")) + 0.001,
		"la elevación respeta su límite (%.1f°)" % rad_to_deg(elev_despues))

	escena.queue_free()
	await process_frame
	print("valle_camara: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
