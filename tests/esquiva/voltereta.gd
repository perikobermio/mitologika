extends SceneTree
## Voltereta (`definiciones/esquivas/artzai/voltereta.tres`), la acción de rodar:
##  - se lanza con el cuadrado del mando (`JOY_BUTTON_X`) o X del teclado, en
##    la dirección del movimiento (o la mirada si no hay dirección);
##  - gira hacia allí, reproduce `roll` ajustado a su duración, recorre su
##    distancia, cuesta 25 de stamina y no deja fantasmas;
##  - con y sin enemigo fijado rueda en cualquier dirección;
##  - el toque corto del stick no rueda (solo da paso rápido con fijado);
##  - invulnerable solo dentro de su ventana;
##  - X (cruz) tras la voltereta lanza la estocada tras esquiva;
##  - desactivada (`habilitado`), el botón no hace nada.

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
	_check(_tiene_boton("rodar", JOY_BUTTON_X), "rodar está asignado al cuadrado (JOY_BUTTON_X)")
	_check(_tiene_tecla("rodar", KEY_X), "rodar está asignado a X del teclado")
	var defensa = heroe.get("defensa")
	var estados = heroe.get("estados")
	var cuerpo = heroe.get("_cuerpo")

	# --- Botón de rodar + stick a la derecha → voltereta hacia la derecha.
	_rellenar_stamina()
	var stamina := _stamina()
	var inicio: Vector2 = heroe.global_position
	await _rodar(Vector2.RIGHT)
	_check(estados.accion == "paso" and defensa.paso_def == v,
		"el cuadrado lanza la voltereta")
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

	# --- Sin dirección: rueda hacia la mirada actual.
	_rellenar_stamina()
	heroe.global_position = Vector2(500, 420)
	mov.encarar(0.0)
	await create_timer(0.2).timeout
	inicio = heroe.global_position
	await _rodar()
	_check(estados.accion == "paso" and defensa.paso_def == v,
		"sin dirección el cuadrado rueda hacia la mirada")
	await create_timer(v.duracion_total() + 0.05).timeout
	recorrido = ControladorMovimiento.pantalla_a_suelo(heroe.global_position - inicio)
	_check(recorrido.y < 0.0 and absf(recorrido.length() - esperado) < esperado * 0.15,
		"recorre ~%.0f px hacia delante (%.0f)" % [esperado, recorrido.length()])
	await create_timer(0.3).timeout

	# --- Invulnerable solo en su ventana.
	_rellenar_stamina()
	var vida := _vida()
	await _rodar(Vector2.LEFT)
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
	await _rodar(Vector2.UP)
	await _pulsar_ataque()
	for i in 90:
		if estados.accion != "paso":
			break
		await physics_frame
	var c: ControladorCombate = heroe.get("combate")
	_check(c.ataque_def != null and c.ataque_def.id == "ataque_tras_paso",
		"X durante la voltereta lanza la estocada tras esquiva")
	await _esperar_libre()

	# --- Con fijado: el cuadrado rueda en cualquier dirección; el toque del
	# stick da el paso rápido.
	heroe.global_position = Vector2(500, 420)
	enemigo.global_position = Vector2(700, 420)
	heroe.call("_fijar", enemigo)
	await create_timer(0.4).timeout
	_rellenar_stamina()
	var inicio_lateral: Vector2 = heroe.global_position
	await _rodar(Vector2.UP)
	_check(defensa.paso_def == v, "con fijado, el cuadrado de lado también lanza la voltereta")
	_check(absf(wrapf(mov.mira, -PI, PI)) < 0.2,
		"con fijado, rueda mirando hacia la dirección elegida (%.2f)" % mov.mira)
	await create_timer(v.duracion_total() + 0.05).timeout
	var rec_lateral := ControladorMovimiento.pantalla_a_suelo(heroe.global_position - inicio_lateral)
	_check(rec_lateral.y < 0.0 and absf(rec_lateral.length() - esperado) < esperado * 0.15,
		"con fijado, se desplaza hacia la dirección elegida (%.0f)" % rec_lateral.length())
	await create_timer(0.3).timeout
	var hacia_enemigo := mov.angulo_hacia(enemigo.global_position)
	_check(absf(wrapf(mov.mira - hacia_enemigo, -PI, PI)) < 0.2,
		"al acabar la voltereta vuelve a mirar al enemigo")
	heroe.global_position = Vector2(500, 420)
	_rellenar_stamina()
	await _rodar(Vector2.RIGHT)
	_check(defensa.paso_def == v, "con fijado, el cuadrado hacia el enemigo lanza la voltereta")
	await create_timer(v.duracion_total() + 0.3).timeout
	heroe.global_position = Vector2(500, 420)
	_rellenar_stamina()
	await _toque_stick(Vector2.UP)
	_check(defensa.paso_def != null and defensa.paso_def.id == "paso_rapido",
		"con fijado, el toque lateral lanza el paso rápido")
	await create_timer(0.6).timeout

	# --- Sin fijado el toque del stick no rueda.
	heroe.get("objetivo").soltar()
	await create_timer(0.3).timeout
	heroe.global_position = Vector2(500, 420)
	_rellenar_stamina()
	await _toque_stick(Vector2.RIGHT)
	_check(estados.accion != "paso", "sin fijado, el toque del stick no rueda")
	await create_timer(0.3).timeout

	# --- Desactivada: el botón no hace nada.
	v.habilitado = false
	_rellenar_stamina()
	await _rodar(Vector2.RIGHT)
	_check(estados.accion != "paso", "desactivada, el botón de rodar no hace nada")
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


## Pulsa el cuadrado (`JOY_BUTTON_X`) mientras el stick apunta a `dir` (o
## centrado si es cero).
func _rodar(dir := Vector2.ZERO) -> void:
	_stick(dir)
	await physics_frame
	var b := InputEventJoypadButton.new()
	b.device = 0
	b.button_index = JOY_BUTTON_X
	b.pressed = true
	Input.parse_input_event(b)
	await physics_frame
	await physics_frame
	var r := InputEventJoypadButton.new()
	r.device = 0
	r.button_index = JOY_BUTTON_X
	r.pressed = false
	Input.parse_input_event(r)
	_stick(Vector2.ZERO)
	await physics_frame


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
