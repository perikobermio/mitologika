extends SceneTree
## Acción de bloqueo del héroe: L1/LB (`JOY_BUTTON_LEFT_SHOULDER`) o Z.
##  - mantenerla entra en `block` y marca `Estado.bloqueando`;
##  - reduce el daño frontal, cuesta stamina y empuja hacia atrás;
##  - un golpe por la espalda o sin stamina rompe la guardia;
##  - deja andar despacio con los clips `defense_walk*`;
##  - desde la guardia se ataca o rueda sin soltar el botón y se vuelve a ella;
##  - al soltarla parado pasa por `levantarse` y queda libre.

var fallos := 0
var heroe: Node
var enemigo: Node
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	estado = root.get_node_or_null("Estado")
	enemigo = EscenaPrueba.warrok_movil(escena)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	heroe.global_position = Vector2(500, 420)
	enemigo.global_position = Vector2(560, 420)
	var mov: ControladorMovimiento = heroe.get("movimiento")
	mov.encarar(PI * 0.5)
	enemigo.movimiento.encarar(
		enemigo.movimiento.angulo_hacia(heroe.global_position))
	await create_timer(0.3).timeout

	_check(_tiene_boton("bloquear", JOY_BUTTON_LEFT_SHOULDER),
		"bloquear está asignado a L1/LB (JOY_BUTTON_LEFT_SHOULDER)")
	_check(_tiene_tecla("bloquear", KEY_Z), "bloquear está asignado a Z del teclado")
	var cuerpo = heroe.get("_cuerpo")
	var estados = heroe.get("estados")
	var defensa = heroe.get("defensa")

	# --- Mantener L1 entra en guardia.
	_rellenar_stamina()
	estado.ps = estado.ps_max
	Input.action_press("bloquear")
	await physics_frame
	await physics_frame
	_check(estados.accion == "block", "mantener L1 entra en block (%s)" % estados.accion)
	_check(str(cuerpo.get("_anim")) == "block",
		"reproduce el clip block (%s)" % cuerpo.get("_anim"))
	_check(estado.bloqueando, "Estado.bloqueando se activa")

	# --- Golpe frontal: reduce el daño, cobra stamina y empuja.
	var ps := float(estado.get("ps"))
	var st := float(estado.get("stamina"))
	var x0: float = heroe.global_position.x
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	heroe.recibir_golpe(20.0, enemigo)
	await create_timer(0.05).timeout
	_check(is_equal_approx(heroe.reduccion_bloqueo, 0.8), "reducción de bloqueo del 80 %")
	_check(is_equal_approx(ps - float(estado.get("ps")), 20.0 * (1.0 - heroe.reduccion_bloqueo)),
		"el golpe frontal queda en %.1f de daño (%.1f)" % [
			20.0 * (1.0 - heroe.reduccion_bloqueo), ps - float(estado.get("ps"))])
	_check(is_equal_approx(st - float(estado.get("stamina")), heroe.coste_bloqueo),
		"cuesta %.0f de stamina (%.1f)" % [heroe.coste_bloqueo, st - float(estado.get("stamina"))])
	_check(heroe.global_position.x < x0 - 1.0, "el golpe bloqueado empuja hacia atrás")
	_check(estados.accion == "block", "sigue en guardia tras el golpe")
	_check(estado.bloqueando, "mantiene bloqueando mientras dura la guardia")

	# --- Andar cubierto: más lento y con el clip defense_walk.
	for i in 180:
		if float(defensa.t_reaccion) <= 0.0:
			break
		await physics_frame
	heroe.global_position = Vector2(500, 420)
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	var x1: float = heroe.global_position.x
	Input.action_press("mando_derecha", 1.0)
	await create_timer(0.5).timeout
	_check(heroe.global_position.x > x1 + 1.0, "andando cubierto avanza despacio")
	_check(str(cuerpo.get("_anim")) == "defense_walk",
		"andando cubierto usa defense_walk (%s)" % cuerpo.get("_anim"))
	Input.action_release("mando_derecha")
	await create_timer(0.2).timeout

	# --- Golpe por la espalda: rompe la guardia y pasa el daño entero.
	heroe.global_position = Vector2(500, 420)
	heroe.movimiento.encarar(PI * 0.5)   # mira al este
	enemigo.global_position = Vector2(440, 420)   # atacante al oeste (espalda)
	await create_timer(0.1).timeout
	_rellenar_stamina()
	estado.ps = estado.ps_max
	var ps_espalda := float(estado.get("ps"))
	heroe.recibir_golpe(20.0, enemigo)
	await physics_frame
	_check(is_equal_approx(ps_espalda - float(estado.get("ps")), 20.0),
		"por la espalda no amortigua (%.1f)" % (ps_espalda - float(estado.get("ps"))))
	_check(estados.accion != "block", "por la espalda rompe la guardia (%s)" % estados.accion)
	Input.action_release("bloquear")
	await _esperar_libre()

	# --- Sin stamina: la guardia se rompe y el daño pasa entero.
	heroe.global_position = Vector2(500, 420)
	enemigo.global_position = Vector2(560, 420)
	var mov2: ControladorMovimiento = heroe.get("movimiento")
	mov2.encarar(PI * 0.5)
	estado.ps = estado.ps_max
	_poner_stamina(5.0)
	Input.action_press("bloquear")
	await physics_frame
	await physics_frame
	_check(estados.accion == "block", "con poca stamina aún se puede cubrir")
	heroe.recibir_golpe(20.0, enemigo)
	await physics_frame
	_check(is_equal_approx(float(estado.get("ps_max")) - float(estado.get("ps")), 20.0),
		"sin stamina para el coste el daño pasa entero (%.1f)" % (
			float(estado.get("ps_max")) - float(estado.get("ps"))))
	_check(estados.accion != "block", "sin stamina se rompe la guardia")
	Input.action_release("bloquear")
	await _esperar_libre()

	# --- Defensa persistente: atacar con L1 pulsado y volver a la guardia.
	heroe.global_position = Vector2(500, 420)
	enemigo.global_position = Vector2(2000, 420)
	mov2.encarar(PI * 0.5)
	await create_timer(0.2).timeout
	_rellenar_stamina()
	estado.ps = estado.ps_max
	Input.action_press("bloquear")
	await physics_frame
	await physics_frame
	_check(estados.accion == "block", "vuelve a entrar en guardia")
	Input.action_press("atacar")
	await physics_frame
	await physics_frame
	Input.action_release("atacar")
	_check(estados.accion == "attack", "atacar sin soltar L1 lanza el ataque (%s)" % estados.accion)
	for i in 180:
		if estados.accion == "block":
			break
		await physics_frame
	_check(estados.accion == "block", "al acabar el ataque vuelve a block con L1 pulsado (%s)" % estados.accion)

	# --- Rodar desde la guardia sin soltar L1.
	_rellenar_stamina()
	Input.action_press("rodar")
	await physics_frame
	await physics_frame
	Input.action_release("rodar")
	_check(estados.accion == "paso", "rodar sin soltar L1 lanza la voltereta (%s)" % estados.accion)
	for i in 120:
		if estados.accion == "block":
			break
		await physics_frame
	_check(estados.accion == "block", "al acabar la voltereta vuelve a block con L1 pulsado (%s)" % estados.accion)

	# --- Soltar L1 parado: pasa por levantarse y queda libre.
	Input.action_release("bloquear")
	await physics_frame
	await physics_frame
	_check(estados.accion == "levantarse",
		"al soltar la guardia parado pasa por levantarse (%s)" % estados.accion)
	await create_timer(0.8).timeout
	_check(estados.accion == "", "tras levantarse queda libre (%s)" % estados.accion)
	_check(not estado.bloqueando, "Estado.bloqueando se apaga al soltar")

	quit(1 if fallos > 0 else 0)


func _rellenar_stamina() -> void:
	if estado:
		estado.set("stamina", float(estado.get("stamina_max")))


func _poner_stamina(v: float) -> void:
	if estado:
		estado.set("stamina", v)


func _esperar_libre() -> void:
	for i in 300:
		if heroe.get("estados").accion == "":
			break
		await physics_frame
	await create_timer(0.2).timeout


func _tiene_boton(accion: String, boton: int) -> bool:
	for ev in InputMap.action_get_events(accion):
		if ev is InputEventJoypadButton and ev.button_index == boton:
			return true
	return false


func _tiene_tecla(accion: String, tecla: int) -> bool:
	for ev in InputMap.action_get_events(accion):
		if ev is InputEventKey and ev.physical_keycode == tecla:
			return true
	return false


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
