extends SceneTree
## Paso rápido del héroe (`definiciones/esquivas/artzai/paso_rapido.tres`):
##  - con enemigo fijado, un toque corto del stick izquierdo o de un cursor
##    lanza un dash de `distancia` px en esa dirección sin dejar de mirarlo;
##  - sin enemigo fijado el toque no hace nada (rodar es el cuadrado);
##  - mantener el stick o hacer el gesto durante un ataque no lanza el paso;
##  - cuesta su stamina y sin ella no sale;
##  - es invulnerable solo dentro de su ventana;
##  - deja imágenes fantasma que se desvanecen.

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
	enemigo.global_position = Vector2(700, 420)
	var mov: ControladorMovimiento = heroe.get("movimiento")
	mov.encarar(PI * 0.5)
	await create_timer(0.3).timeout

	var def: DefinicionEsquiva = heroe.definicion.esquiva_por_id("paso_rapido")
	_check(def != null, "el repertorio del héroe tiene paso_rapido")
	if def == null:
		quit(1)
		return
	var defensa = heroe.get("defensa")
	var estados = heroe.get("estados")
	_check(def.ventana_toque >= 0.2,
		"la ventana de toque está ampliada (%.2f s)" % def.ventana_toque)

	# --- Sin enemigo fijado el toque del stick no hace nada (rodar es el cuadrado).
	await _toque_stick(Vector2.UP)
	await physics_frame
	_check(estados.accion == "" and defensa.paso_def == null,
		"sin enemigo fijado el toque del stick no lanza nada")
	await create_timer(1.0).timeout
	heroe.global_position = Vector2(500, 420)
	mov.encarar(PI * 0.5)

	heroe.call("_fijar", enemigo)
	await create_timer(0.3).timeout

	# --- Mantener el stick: movimiento normal, no esquiva.
	_stick(Vector2.UP)
	await create_timer(0.35).timeout
	_stick(Vector2.ZERO)
	await physics_frame
	await physics_frame
	_check(estados.accion != "paso", "mantener el stick no lanza el paso")
	await create_timer(0.4).timeout

	# --- Toque hacia arriba (lateral al enemigo, que está al este).
	_rellenar_stamina()
	heroe.global_position = Vector2(500, 420)
	await create_timer(0.2).timeout
	var stamina_antes := _stamina()
	var mira_antes: float = mov.mira
	await _toque_stick(Vector2.UP)
	var inicio: Vector2 = heroe.global_position
	await physics_frame
	_check(estados.accion == "paso", "un toque corto con enemigo fijado lanza el paso")
	_check(is_equal_approx(stamina_antes - _stamina(), def.coste_stamina),
		"cuesta %.0f de stamina (%.1f)" % [def.coste_stamina, stamina_antes - _stamina()])
	await physics_frame
	var cuerpo = heroe.get("_cuerpo")
	_check(str(cuerpo.get("_anim")) == "walk_left",
		"el cuerpo marcha de lado durante el paso (%s)" % cuerpo.get("_anim"))
	_check(get_nodes_in_group(ImagenFantasma.GRUPO).size() > 0, "deja imágenes fantasma")
	await create_timer(def.duracion_total() + 0.05).timeout
	_check(estados.accion == "", "al acabar queda libre")
	var recorrido := ControladorMovimiento.pantalla_a_suelo(heroe.global_position - inicio)
	var esperado: float = def.distancia * float(heroe.get("animacion").factor_profundidad)
	_check(recorrido.y < 0.0 and absf(recorrido.length() - esperado) < esperado * 0.15,
		"recorre ~%.0f px hacia arriba (%.0f)" % [esperado, recorrido.length()])
	_check(absf(wrapf(mov.mira - mira_antes, -PI, PI)) < 0.3,
		"sigue mirando al enemigo")
	await create_timer(def.fantasma_vida + 0.15).timeout
	_check(get_nodes_in_group(ImagenFantasma.GRUPO).size() == 0, "las imágenes fantasma desaparecen")

	# --- Cursores del teclado.
	await _toque_tecla(KEY_DOWN)
	await physics_frame
	_check(estados.accion == "paso", "un toque corto de cursor lanza el paso")
	await create_timer(def.duracion_total() + 0.1).timeout

	# --- La ventana ampliada admite un toque más pausado (10 frames ≈ 0,17 s).
	_rellenar_stamina()
	heroe.global_position = Vector2(500, 420)
	await _toque_stick(Vector2.UP, 10)
	await physics_frame
	_check(estados.accion == "paso",
		"un toque de 10 frames (%.2f s) sigue lanzando el paso" % (10.0 / 60.0))
	await create_timer(def.duracion_total() + 0.1).timeout

	# --- Omnidireccional: las ocho direcciones lanzan el paso hacia esa dirección.
	var direcciones := [
		Vector2.UP, Vector2(1, -1).normalized(), Vector2.RIGHT,
		Vector2(1, 1).normalized(), Vector2.DOWN, Vector2(-1, 1).normalized(),
		Vector2.LEFT, Vector2(-1, -1).normalized(),
	]
	for dir in direcciones:
		_rellenar_stamina()
		heroe.global_position = Vector2(500, 420)
		mov.encarar(PI * 0.5)
		await physics_frame
		var inicio_dir: Vector2 = heroe.global_position
		await _toque_stick(dir)
		await physics_frame
		_check(estados.accion == "paso" and defensa.paso_def == def,
			"el toque %s lanza el paso" % str(dir))
		await create_timer(def.duracion_total() + 0.05).timeout
		var rec_dir := ControladorMovimiento.pantalla_a_suelo(
			heroe.global_position - inicio_dir)
		var esperado_dir: Vector2 = dir.normalized()
		var esperado_rec: float = def.distancia \
			* float(heroe.get("animacion").factor_profundidad)
		_check(rec_dir.length() > 0.0
			and rec_dir.normalized().dot(esperado_dir) > 0.98,
			"paso omnidireccional %s -> %s" % [str(dir), str(rec_dir.normalized())])
		_check(absf(rec_dir.length() - esperado_rec) < esperado_rec * 0.15,
			"recorre ~%.0f px en %s (%.0f)" % [esperado_rec, str(dir),
				rec_dir.length()])
	heroe.global_position = Vector2(500, 420)
	mov.encarar(PI * 0.5)
	_rellenar_stamina()
	await create_timer(0.2).timeout

	# --- Con fijado, el toque hacia el enemigo también da el paso.
	_rellenar_stamina()
	heroe.global_position = Vector2(500, 420)
	await _toque_stick(Vector2.RIGHT)
	await physics_frame
	_check(estados.accion == "paso" and defensa.paso_def == def,
		"con fijado, el toque hacia el enemigo lanza el paso")
	await create_timer(def.duracion_total() + 0.15).timeout
	heroe.global_position = Vector2(500, 420)
	mov.encarar(PI * 0.5)
	await create_timer(0.2).timeout

	# --- Invulnerabilidad: dentro de la ventana no hay daño; después, sí.
	_rellenar_stamina()
	var vida := _vida()
	await _toque_stick(Vector2.LEFT)
	await physics_frame
	await create_timer(0.05).timeout
	_check(defensa.t_paso >= def.invulnerable_inicio and defensa.t_paso <= def.invulnerable_fin,
		"en la ventana de invulnerabilidad (%.2f s)" % defensa.t_paso)
	heroe.recibir_golpe(10.0, enemigo)
	_check(is_equal_approx(_vida(), vida), "dentro de la ventana el golpe no hace daño")
	while defensa.t_paso <= def.invulnerable_fin and estados.accion == "paso":
		await physics_frame
	if estados.accion == "paso":
		heroe.recibir_golpe(10.0, enemigo)
		_check(_vida() < vida, "pasada la ventana el golpe hace daño")
	else:
		_check(false, "pasada la ventana el golpe hace daño (el paso acabó antes)")
	await create_timer(1.5).timeout

	# --- Sin stamina no sale.
	_poner_stamina(def.coste_stamina - 1.0)
	await _toque_stick(Vector2.UP)
	await physics_frame
	_check(estados.accion != "paso", "sin stamina suficiente no sale")
	_rellenar_stamina()
	await create_timer(0.3).timeout

	# --- Durante un ataque no sale (ni después, por el gesto hecho a medias).
	Input.action_press("atacar")
	await physics_frame
	await physics_frame
	Input.action_release("atacar")
	_check(estados.accion == "attack", "ataca")
	await _toque_stick(Vector2.UP)
	await physics_frame
	_check(estados.accion != "paso", "durante un ataque no sale el paso")
	quit(1 if fallos > 0 else 0)


func _stamina() -> float:
	return float(heroe.get("estadisticas").stamina)


## Vida real: la del Estado global (la de estadísticas se refleja un frame después).
func _vida() -> float:
	if estado:
		return float(estado.get("ps"))
	return float(heroe.get("estadisticas").vida)


func _rellenar_stamina() -> void:
	_poner_stamina(float(estado.get("stamina_max")) if estado else float(heroe.get("stamina_max")))


func _poner_stamina(v: float) -> void:
	if estado:
		estado.set("stamina", v)
	else:
		heroe.get("estadisticas").stamina = v


## Toque corto del stick izquierdo: `frames` desviado y vuelta al centro.
func _toque_stick(dir: Vector2, frames := 3) -> void:
	_stick(dir)
	for i in frames:
		await physics_frame
	_stick(Vector2.ZERO)
	await physics_frame


func _toque_tecla(tecla: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = tecla
	e.keycode = tecla
	e.pressed = true
	Input.parse_input_event(e)
	for i in 3:
		await physics_frame
	var s := InputEventKey.new()
	s.physical_keycode = tecla
	s.keycode = tecla
	s.pressed = false
	Input.parse_input_event(s)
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
