extends SceneTree
## Estela de viento del ataque cargado del héroe: el revés con giro
## (`standing_melee_attack_backhand`) tiene trayectoria y rango propios, se
## revela durante el barrido real y se apaga al terminar.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(650, 420)
	heroe.get("movimiento").encarar(PI * 0.5)
	await create_timer(0.3).timeout
	var cuerpo = heroe.get("_cuerpo")
	var combate: ControladorCombate = heroe.get("combate")
	var clave := "standing_melee_attack_backhand"
	_check(EstelaViento.ARCOS.has(clave),
		"EstelaViento tiene arco/trayectoria para %s" % clave)
	_check(cuerpo.get("_estela_trayectorias").has(clave),
		"la trayectoria real del hacha se muestrea para el cargado")
	_check(cuerpo.get("_estela_rangos").get(clave, []) == [0.3, 0.44],
		"el tramo de estela del clip es [0.3, 0.44]")

	Input.action_press("ataque_pesado")
	var inicio := await _esperar_condicion(
		func(): return combate.ataque_def != null and combate.ataque_def.id == "ataque_cargado", 2.0)
	_check(inicio, "mantener el botón arranca ataque_cargado")
	var actual = cuerpo.get("_estela_actual")
	_check(actual != null and actual.name == "EstelaViento",
		"el cargado usa la estela de viento (EstelaViento)")
	_check(bool(cuerpo.get("_estela_trayectoria_actual")),
		"la estela activa se construye con la trayectoria real del hacha")
	var mat = cuerpo.get("_estela_mat")
	_check(mat != null, "el material de la estela está montado")

	var vio := false
	var max_prog := 0.0
	var max_int := 0.0
	var t := 0.0
	while t < 5.0 and not (vio and max_prog >= 0.99 and max_int >= 0.99):
		await process_frame
		t += 0.016
		if mat == null:
			continue
		var p: float = mat.get_shader_parameter("progreso")
		var it: float = mat.get_shader_parameter("intensidad")
		max_prog = maxf(max_prog, p)
		max_int = maxf(max_int, it)
		if actual.visible and it > 0.05:
			vio = true
	_check(vio and max_int > 0.9,
		"la estela se ve durante el barrido (intensidad máx. %.2f)" % max_int)
	_check(max_prog > 0.9,
		"el revelado avanza con el hacha hasta el final (progreso máx. %.2f)" % max_prog)
	Input.action_release("ataque_pesado")
	await _esperar_condicion(func(): return heroe.get("estados").accion == "", 5.0)
	await create_timer(0.4).timeout
	_check(not actual.visible and float(mat.get_shader_parameter("intensidad")) <= 0.01,
		"al terminar el ataque la estela queda apagada")
	quit(1 if fallos > 0 else 0)


func _esperar_condicion(cond: Callable, limite: float) -> bool:
	var t := 0.0
	while not bool(cond.call()) and t < limite:
		await create_timer(0.01).timeout
		t += 0.01
	return bool(cond.call())


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
