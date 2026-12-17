extends SceneTree
## Buffer de ataque del héroe: una pulsación de ataque hecha durante la
## recuperación de un ataque queda guardada y se lanza como ataque suelto en
## cuanto termina el anterior, aunque no sea un combo.
##  - recuperación + X → repite el ligero al terminar;
##  - recuperación + círculo (toque) → lanza el pesado al terminar;
##  - recuperación + círculo mantenido → decide el cargado con el tiempo ya
##    mantenido;
##  - preparación/impacto + X → se ignora, no se encola;
##  - si una interrupción corta el ataque, el buffer se descarta.

var fallos := 0
var heroe: Node
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	estado = root.get_node_or_null("Estado")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		n.global_position = Vector2(9000, 420)
		n.set_physics_process(false)
	heroe.global_position = Vector2(500, 420)
	heroe.movimiento.encarar(PI * 0.5)
	await create_timer(0.3).timeout

	var combate: ControladorCombate = heroe.get("combate")
	var estados = heroe.get("estados")

	# --- Recuperación + X: se encola otro ligero.
	_preparar()
	await _pulsar("atacar")
	_check(estados.accion == "attack" and _id(combate) == "ataque_ligero",
		"arranca el ataque ligero")
	await _esperar_recuperacion(combate)
	_check(combate.en_recuperacion(), "detecta la fase de recuperación")
	var t_antes: float = combate.t_ataque
	Input.action_press("atacar")
	await physics_frame
	await physics_frame
	Input.action_release("atacar")
	_check(_id(combate) == "ataque_ligero" and combate.t_ataque > t_antes,
		"la pulsación no corta la recuperación en curso")
	var reinicio := await _esperar_reinicio_ataque(combate)
	_check(reinicio and _id(combate) == "ataque_ligero",
		"al terminar el ligero arranca el ligero encolado")
	await _esperar_libre()

	# --- Recuperación + círculo (toque): sale el pesado después.
	_preparar()
	await _pulsar("atacar")
	await _esperar_recuperacion(combate)
	Input.action_press("ataque_pesado")
	await physics_frame
	await physics_frame
	Input.action_release("ataque_pesado")
	_check(_id(combate) == "ataque_ligero",
		"el clic de pesado durante la recuperación no corta el ligero")
	var pesado := await _esperar_ataque_id(combate, "ataque_pesado")
	_check(pesado, "al terminar el ligero arranca el pesado encolado")
	await _esperar_libre()

	# --- Recuperación + círculo mantenido: pasa a cargado.
	_preparar()
	await _pulsar("atacar")
	await _esperar_recuperacion(combate)
	Input.action_press("ataque_pesado")
	var cargado := await _esperar_ataque_id(combate, "ataque_cargado")
	Input.action_release("ataque_pesado")
	_check(cargado, "mantener círculo durante la recuperación lanza el cargado")
	await _esperar_libre()

	# --- Durante la preparación/impacto no se encola.
	_preparar()
	Input.action_press("atacar")
	await physics_frame
	await physics_frame
	Input.action_release("atacar")
	Input.action_press("atacar")
	await physics_frame
	Input.action_release("atacar")
	_check(not combate.en_recuperacion(), "el segundo clic cae antes de la recuperación")
	var reinicios := 0
	var t_prev := 0.0
	var libre := false
	for i in 240:
		await physics_frame
		if estados.accion == "attack":
			if t_prev > 0.0 and combate.t_ataque + 0.05 < t_prev:
				reinicios += 1
			t_prev = combate.t_ataque
		else:
			t_prev = 0.0
		if estados.accion == "":
			libre = true
			break
	await create_timer(0.25).timeout
	_check(libre and reinicios == 0 and estados.accion == "",
		"un clic en preparación/impacto no se encola (reinicios=%d, accion=%s)"
			% [reinicios, estados.accion])

	# --- Interrupción: el buffer se descarta.
	_preparar()
	await _pulsar("atacar")
	await _esperar_recuperacion(combate)
	await _pulsar("atacar")
	_check(String(heroe.get("_ataque_buffer_entrada")) == "atacar",
		"la pulsación queda en el buffer")
	heroe.recibir_golpe(1.0, null)
	await physics_frame
	await physics_frame
	_check(estados.accion == "hurt", "el golpe interrumpe el ataque (%s)" % estados.accion)
	_check(String(heroe.get("_ataque_buffer_entrada")) == "",
		"la interrupción descarta el buffer")
	await _esperar_libre()
	await create_timer(0.25).timeout
	_check(estados.accion == "", "tras la interrupción no sale el ataque encolado (%s)"
		% estados.accion)

	quit(1 if fallos > 0 else 0)


func _preparar() -> void:
	heroe.get("combate").reiniciar()
	heroe.get("estados").forzar("")
	heroe.get("animacion").poner("idle")
	heroe.call("_limpiar_ataque_buffer")
	heroe.global_position = Vector2(500, 420)
	heroe.movimiento.encarar(PI * 0.5)
	if estado:
		estado.set("stamina", float(estado.get("stamina_max")))
		estado.set("ps", float(estado.get("ps_max")))


func _id(combate: ControladorCombate) -> String:
	return combate.ataque_def.id if combate.ataque_def != null else ""


func _pulsar(accion: String) -> void:
	Input.action_press(accion)
	await physics_frame
	await physics_frame
	Input.action_release(accion)
	await physics_frame


func _esperar_recuperacion(combate: ControladorCombate) -> void:
	for i in 240:
		if heroe.get("estados").accion == "attack" and combate.en_recuperacion():
			return
		await physics_frame


## Espera a que el reloj de ataque vuelva a empezar estando en `attack`.
func _esperar_reinicio_ataque(combate: ControladorCombate) -> bool:
	var t_prev: float = combate.t_ataque
	for i in 240:
		await physics_frame
		if heroe.get("estados").accion != "attack":
			continue
		if combate.t_ataque + 0.05 < t_prev:
			return true
		t_prev = combate.t_ataque
	return false


func _esperar_ataque_id(combate: ControladorCombate, id: String) -> bool:
	for i in 300:
		await physics_frame
		if heroe.get("estados").accion == "attack" and _id(combate) == id:
			return true
	return false


func _esperar_libre() -> void:
	for i in 400:
		if heroe.get("estados").accion == "":
			break
		await physics_frame
	await create_timer(0.1).timeout


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
