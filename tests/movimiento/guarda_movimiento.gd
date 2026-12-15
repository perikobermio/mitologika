extends SceneTree
## Guardia y salida:
##  - soltar el bloqueo andando NO reproduce `levantarse` (no bloquea el control);
##  - soltar el bloqueo parado sí pasa por `levantarse`;
##  - correr cancela la guardia (el héroe queda expuesto) y aplica la carrera
##    fijada: `run_fijado`, `run_back_fijado` y los strafes frontales;
##  - agachado durante la guardia se conserva y al soltar L1 vuelve a cuclillas,
##    sin `levantarse`.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	enemigo.set("sparring", false)
	enemigo.global_position = Vector2(700, 420)
	heroe.global_position = Vector2(600, 420)
	heroe.call("_fijar", enemigo)
	await process_frame

	var est = heroe.get("estados")
	var mov = heroe.get("movimiento")
	var cuerpo = heroe.get("_cuerpo")

	# 1) Soltar la guardia andando: no se espera a levantarse.
	Input.action_press("bloquear")
	await create_timer(0.25).timeout
	_mover(Vector2.DOWN)
	await create_timer(0.4).timeout
	_check(est.accion == "block", "entra en guardia andando")
	Input.action_release("bloquear")
	await create_timer(0.15).timeout
	_check(est.accion != "levantarse", "soltar andando no reproduce levantarse")
	_check(cuerpo.get("_anim") in ["walk", "walk_back", "walk_left", "walk_right"],
		"soltar andando pasa directamente a la locomoción")
	_mover(Vector2.ZERO)
	await create_timer(0.8).timeout
	_check(mov.velocidad.length() < 1.0, "el héroe queda parado")

	# 2) Soltar la guardia parado: sí se reproduce la incorporación.
	Input.action_press("bloquear")
	await create_timer(0.25).timeout
	_check(est.accion == "block", "entra en guardia parado")
	Input.action_release("bloquear")
	await create_timer(0.1).timeout
	_check(est.accion == "levantarse", "soltar parado reproduce levantarse")
	await create_timer(0.9).timeout
	_check(est.accion == "", "levantarse termina y devuelve el control")

	# 3) Correr cancela la guardia y usa la carrera con objetivo fijado.
	Input.action_press("bloquear")
	await create_timer(0.25).timeout
	_mover(Vector2.DOWN)
	await create_timer(0.35).timeout
	_check(est.accion == "block", "vuelve a la guardia")
	Input.action_press("correr")
	await create_timer(0.45).timeout
	_check(est.accion != "block", "correr cancela la guardia")
	_check(est.locomocion == "run", "correr entra en locomoción de carrera")
	_check(cuerpo.get("_anim") in ["walk_left", "walk_right", "run_fijado", "run_back_fijado"],
		"correr aplica un clip de carrera fijada")
	_check(_mira_al_enemigo(heroe, enemigo), "correr de lado mantiene la mirada")

	# Hacia delante y hacia atrás con foco: run_fijado / run_back_fijado. Se
	# recolocan los cuerpos para que la entrada RIGHT/LEFT coincida con
	# acercarse/alejarse.
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(700, 420)
	mov.encarar(mov.angulo_hacia(enemigo.global_position))
	await process_frame
	_mover(Vector2.RIGHT)
	await create_timer(0.45).timeout
	_check(cuerpo.get("_anim") == "run_fijado", "correr hacia el objetivo usa run_fijado")
	_check(_mira_al_enemigo(heroe, enemigo), "run_fijado mantiene la mirada")

	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(700, 420)
	mov.encarar(mov.angulo_hacia(enemigo.global_position))
	await process_frame
	_mover(Vector2.LEFT)
	await create_timer(0.45).timeout
	_check(cuerpo.get("_anim") == "run_back_fijado", "correr alejándose usa run_back_fijado")
	_check(_mira_al_enemigo(heroe, enemigo), "run_back_fijado mantiene la mirada")

	Input.action_release("correr")
	Input.action_release("bloquear")
	_mover(Vector2.ZERO)
	await create_timer(0.5).timeout

	# 4) Agachado durante la guardia: se conserva y, al soltar L1, vuelve a
	# crouch (crouch_walk andando, crouch_idle parado), nunca a `levantarse`.
	await _alternar_agachado()
	_check(heroe.get("agachado") == true, "el toggle de agacharse activa crouch")
	Input.action_press("bloquear")
	await create_timer(0.25).timeout
	_check(est.accion == "block", "se puede entrar en guardia agachado")
	_mover(Vector2.DOWN)
	await create_timer(0.35).timeout
	_check(est.accion == "block", "la guardia manda sobre crouch")
	Input.action_release("bloquear")
	await create_timer(0.15).timeout
	_check(est.accion != "levantarse", "agachado no pasa por levantarse")
	_check(cuerpo.get("_anim") in ["crouch_walk", "crouch_walk_left", "crouch_walk_right"],
		"al soltar la guardia andando se vuelve a crouch_walk")
	_mover(Vector2.ZERO)
	await create_timer(0.6).timeout
	_check(cuerpo.get("_anim") == "crouch_idle", "parado agachado vuelve a crouch_idle")
	await _alternar_agachado()
	_check(heroe.get("agachado") == false, "el toggle devuelve a de pie")

	print("guarda_movimiento: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Pulsa y suelta `agacharse` dejando pasar un frame de física para que el
## toggle se procese igual que con el mando.
func _alternar_agachado() -> void:
	Input.action_press("agacharse")
	await create_timer(0.06).timeout
	Input.action_release("agacharse")
	await create_timer(0.06).timeout


func _mira_al_enemigo(heroe: Node, enemigo: Node) -> bool:
	var mov = heroe.get("movimiento")
	var hacia: float = mov.angulo_hacia(enemigo.global_position)
	return absf(wrapf(heroe.get("_mira") - hacia, -PI, PI)) < 0.05


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)


func _mover(direccion: Vector2) -> void:
	var x := InputEventJoypadMotion.new()
	x.device = 0
	x.axis = JOY_AXIS_LEFT_X
	x.axis_value = direccion.x
	Input.parse_input_event(x)
	var y := InputEventJoypadMotion.new()
	y.device = 0
	y.axis = JOY_AXIS_LEFT_Y
	y.axis_value = direccion.y
	Input.parse_input_event(y)
