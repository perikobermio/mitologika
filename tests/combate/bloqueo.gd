extends SceneTree
## Comprueba que cubrirse reduce el daño y lanza al héroe hacia atrás.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	var estado: Node = root.get_node("Estado")
	enemigo.set("sparring", true)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	# La guardia cubre solo el arco frontal: el atacante debe quedar de cara.
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	estado.ps = estado.ps_max
	Input.action_press("bloquear")
	# Fuera de la ventana de bloqueo perfecto (0.37–0.50 del ataque): con 0.30 s
	# de guardia la pulsación cae antes de la ventana y el golpe es normal.
	await create_timer(0.30).timeout
	var x0: float = heroe.global_position.x
	enemigo.call("_empezar_ataque", 1)
	enemigo.call("_al_golpear")
	await create_timer(0.35).timeout
	Input.action_release("bloquear")
	print("bloqueo: ps=", snappedf(estado.ps, 0.1), " (esperado ~96.8: 16 de Warrok mitigado)",
		" retroceso=", snappedf(heroe.global_position.x - x0, 0.1), "px")

	# Cubierto también se puede andar, pero más lento.
	await create_timer(0.8).timeout
	heroe.global_position = Vector2(600, 420)
	estado.ps = estado.ps_max
	Input.action_press("bloquear")
	await create_timer(0.1).timeout
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	Input.action_press("mando_derecha", 1.0)
	var x1: float = heroe.global_position.x
	await create_timer(0.5).timeout
	var cuerpo = heroe.get("_cuerpo")
	print("andar cubierto: avance=", snappedf(heroe.global_position.x - x1, 0.1),
		"px en 0.5s (normal ~35, cubierto ~16) entrada=", cuerpo.get("_entrada"),
		" (esperado defense_walk)")
	Input.action_release("mando_derecha")
	Input.action_release("bloquear")

	# Al soltar cubrirse se pasa por `levantarse`; al acabar, atacar ya entra.
	enemigo.set("sparring", false)
	enemigo.set("vida", 100.0)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	Input.action_press("bloquear")
	await create_timer(0.12).timeout
	Input.action_release("bloquear")
	await create_timer(0.75).timeout
	Input.action_press("atacar")
	await create_timer(0.7).timeout
	Input.action_release("atacar")
	print("ataque tras soltar: enemigo_vida=", enemigo.get("vida"), " (esperado 82)")
	quit()
