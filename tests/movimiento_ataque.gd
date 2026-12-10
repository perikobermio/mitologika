extends SceneTree
## Un ataque compromete al personaje: no se puede caminar mientras dura y, con
## los combos desactivados, tampoco se encadena un segundo golpe.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.set("permitir_combos", false)
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)

	# Atacar manteniendo una dirección no desplaza al héroe.
	Input.action_press("mando_derecha")
	heroe.call("_empezar_ataque", 1)
	var x0: float = heroe.global_position.x
	await create_timer(0.35).timeout
	var avance: float = absf(heroe.global_position.x - x0)
	_check(avance < 1.0, "el ataque no camina (avance %.2f px)" % avance)

	# Pulsar atacar durante el golpe no encola el siguiente.
	Input.action_press("atacar")
	await process_frame
	heroe.combate.encolar_si_se_pide()
	_check(not heroe.combate.cola_ataque, "el ataque no encadena con combos desactivados")
	_check(heroe.combate.total_combo() == 1, "total_combo() es 1 con los combos apagados")
	Input.action_release("atacar")
	Input.action_release("mando_derecha")

	# Al acabar el golpe vuelve a estar libre.
	var libre := await _esperar_libre(heroe, 3.0)
	_check(libre, "el personaje recupera el control al acabar el ataque")
	_check(heroe.combate.ataque_actual == 0, "el golpe se cierra sin dejar índice")

	print("movimiento_ataque: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)


func _esperar_libre(nodo: Node, limite: float) -> bool:
	var t := 0.0
	while nodo.get("_accion") != "" and t < limite:
		await create_timer(0.05).timeout
		t += 0.05
	return nodo.get("_accion") == ""
