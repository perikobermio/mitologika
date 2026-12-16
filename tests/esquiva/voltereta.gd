extends SceneTree
## Voltereta (`definiciones/esquivas/artzai/voltereta.tres`), mismo toque que
## el paso rápido según el contexto (opción Bloodborne):
##  - sin enemigo fijado, un toque en cualquier dirección rueda hacia ella:
##    gira hacia allí, reproduce `roll` ajustado a su duración, recorre su
##    distancia, cuesta 25 de stamina y no deja fantasmas;
##  - con enemigo fijado, el toque hacia él rueda; a los lados y atrás, paso
##    rápido;
##  - invulnerable solo dentro de su ventana;
##  - X tras la voltereta lanza la estocada tras esquiva;
##  - desactivada (`habilitado`), el toque sin fijado no hace nada.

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
	enemigo.global_position = Vector2(9000, 900)
	heroe.global_position = Vector2(500, 420)
	var mov: ControladorMovimiento = heroe.get("movimiento")
	mov.encarar(0.0)   # mirando al norte
	await create_timer(0.3).timeout

	var v: DefinicionEsquiva = heroe.definicion.esquiva_por_id("voltereta")
	_check(v != null and v.animacion == "roll", "el repertorio tiene la voltereta con el clip roll")
	if v == null:
		quit(1)
		return
	var defensa = heroe.get("defensa")
	var estados = heroe.get("estados")
	var cuerpo = heroe.get("_cuerpo")

	# --- Sin fijado: toque a la derecha → voltereta hacia la derecha.
	_rellenar_stamina()
	var stamina := _stamina()
	var inicio: Vector2 = heroe.global_position
	await _toque_stick(Vector2.RIGHT)
	_check(estados.accion == "paso" and defensa.paso_def == v,
		"sin fijado, el toque lanza la voltereta")
	_check(is_equal_approx(stamina - _stamina(), v.coste_stamina),
		"cuesta %.0f de stamina (%.1f)" % [v.coste_stamina, stamina - _stamina()])
	_check(absf(wrapf(mov.mira - PI * 0.5, -PI, PI)) < 0.1, "gira hacia donde rueda")
	_check(str(cuerpo.get("_anim")) == "roll", "reproduce el clip roll (%s)" % cuerpo.get("_anim"))
	_check(absf(float(heroe.get("animacion").duracion("roll")) - v.duracion_total()) < 0.02,
		"el clip dura lo que la voltereta (%.2f s)" % float(heroe.get("animacion").duracion("roll")))
	_check(get_nodes_in_group(ImagenFantasma.GRUPO).size() == 0, "no deja imágenes fantasma")
	await create_timer(v.duracion_total() + 0.05).timeout
	_check(estados.accion == "", "al acabar queda libre")
	var recorrido := ControladorMovimiento.pantalla_a_suelo(heroe.global_position - inicio)
	var esperado: float = v.distancia * float(heroe.get("animacion").factor_profundidad)
	_check(recorrido.x > 0.0 and absf(recorrido.length() - esperado) < esperado * 0.15,
		"recorre ~%.0f px hacia la derecha (%.0f)" % [esperado, recorrido.length()])
	await create_timer(0.3).timeout

	# --- Invulnerable solo en su ventana.
	_rellenar_stamina()
	var vida := _vida()
	await _toque_stick(Vector2.LEFT)
	await create_timer(0.15).timeout
	_check(v.invulnerable_en(defensa.t_paso), "en la ventana de invulnerabilidad (%.2f s)" % defensa.t_paso)
	heroe.recibir_golpe(10.0, enemigo)
	_check(is_equal_approx(_vida(), vida), "dentro de la ventana el golpe no hace daño")
	while estados.accion == "paso" and defensa.t_paso <= v.invulnerable_fin:
		await physics_frame
	if estados.accion == "paso":
		heroe.recibir_golpe(10.0, enemigo)
		_check(_vida() < vida, "pasada la ventana el golpe hace daño")
	else:
		_check(false, "pasada la ventana el golpe hace daño (la voltereta acabó antes)")
	await create_timer(1.5).timeout

	# --- X tras la voltereta: estocada tras esquiva.
	_rellenar_stamina()
	await _toque_stick(Vector2.UP)
	await _pulsar_ataque()
	for i in 90:
		if estados.accion != "paso":
			break
		await physics_frame
	var c: ControladorCombate = heroe.get("combate")
	_check(c.ataque_def != null and c.ataque_def.id == "ataque_tras_paso",
		"X durante la voltereta lanza la estocada tras esquiva")
	await _esperar_libre()

	# --- Con fijado: hacia el enemigo rueda; de lado, paso rápido.
	heroe.global_position = Vector2(500, 420)
	enemigo.global_position = Vector2(700, 420)
	heroe.call("_fijar", enemigo)
	await create_timer(0.4).timeout
	_rellenar_stamina()
	await _toque_stick(Vector2.RIGHT)
	_check(defensa.paso_def == v, "con fijado, el toque hacia el enemigo lanza la voltereta")
	await create_timer(v.duracion_total() + 0.3).timeout
	heroe.global_position = Vector2(500, 420)
	_rellenar_stamina()
	await _toque_stick(Vector2.UP)
	_check(defensa.paso_def != null and defensa.paso_def.id == "paso_rapido",
		"con fijado, el toque lateral lanza el paso rápido")
	await create_timer(0.6).timeout
	heroe.get("objetivo").soltar()
	await create_timer(0.3).timeout

	# --- Desactivada: el toque sin fijado no hace nada.
	v.habilitado = false
	_rellenar_stamina()
	await _toque_stick(Vector2.RIGHT)
	_check(estados.accion != "paso", "desactivada, el toque sin fijado no hace nada")
	v.habilitado = true
	quit(1 if fallos > 0 else 0)


func _stamina() -> float:
	return float(estado.get("stamina")) if estado else float(heroe.get("estadisticas").stamina)


func _vida() -> float:
	return float(estado.get("ps")) if estado else float(heroe.get("estadisticas").vida)


func _rellenar_stamina() -> void:
	if estado:
		estado.set("stamina", float(estado.get("stamina_max")))


func _pulsar_ataque() -> void:
	Input.action_press("atacar")
	await physics_frame
	await physics_frame
	Input.action_release("atacar")


func _esperar_libre() -> void:
	for i in 300:
		if heroe.get("estados").accion == "":
			break
		await physics_frame
	await create_timer(0.4).timeout


## Toque corto del stick: 3 frames desviado, vuelta al centro y dos frames
## (`physics_frame` llega antes del proceso de los nodos).
func _toque_stick(dir: Vector2) -> void:
	_stick(dir)
	for i in 3:
		await physics_frame
	_stick(Vector2.ZERO)
	await physics_frame
	await physics_frame


func _stick(direccion: Vector2) -> void:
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


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
