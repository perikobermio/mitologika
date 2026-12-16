extends SceneTree
## Ataque tras esquiva (`definiciones/ataques/artzai/ataque_tras_paso.tres`):
##  - X durante el dash se guarda y, al acabar el dash, corta la recuperación
##    del paso y lanza la estocada tras paso;
##  - X justo después del paso (dentro de `ventana_ataque`) también;
##  - X pasada la ventana lanza el ataque ligero normal;
##  - la estocada va hacia el enemigo fijado aunque el paso fuera lateral.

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
	heroe.call("_fijar", enemigo)
	await create_timer(0.3).timeout

	var esquiva: DefinicionEsquiva = heroe.definicion.esquiva_por_id("paso_rapido")
	var def: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_tras_paso")
	_check(def != null and def.animacion == "estocada",
		"el repertorio tiene ataque_tras_paso con la estocada")
	if def == null or esquiva == null:
		quit(1)
		return
	var combate: ControladorCombate = heroe.get("combate")
	var defensa = heroe.get("defensa")
	var estados = heroe.get("estados")

	# --- X durante el dash: sale al acabar el dash, cortando la recuperación.
	_rellenar_stamina()
	await _toque_stick(Vector2.UP)
	await physics_frame
	_check(estados.accion == "paso", "arranca el paso")
	await _pulsar_ataque()
	_check(estados.accion == "paso", "X durante el dash no corta el dash")
	var t0 := Time.get_ticks_msec()
	while estados.accion == "paso" and Time.get_ticks_msec() - t0 < 1000:
		await physics_frame
	var tras: float = (Time.get_ticks_msec() - t0) / 1000.0
	_check(combate.ataque_def == def, "X durante el dash lanza la estocada tras paso")
	_check(tras < esquiva.duracion_total() - 0.02 + 0.05,
		"corta la recuperación del paso")
	var hacia_enemigo := mov.angulo_hacia(enemigo.global_position)
	await create_timer(0.1).timeout
	_check(absf(wrapf(mov.mira - hacia_enemigo, -PI, PI)) < 0.35,
		"la estocada va hacia el enemigo aunque el paso fuera lateral")
	await _esperar_libre()

	# --- X justo después del paso: dentro de la ventana.
	heroe.global_position = Vector2(500, 420)
	_rellenar_stamina()
	await _toque_stick(Vector2.DOWN)
	while estados.accion == "paso":
		await physics_frame
	await create_timer(esquiva.ventana_ataque * 0.3).timeout
	await _pulsar_ataque()
	_check(combate.ataque_def == def, "X justo tras el paso lanza la estocada tras paso")
	await _esperar_libre()

	# --- X pasada la ventana: ataque ligero normal.
	heroe.global_position = Vector2(500, 420)
	_rellenar_stamina()
	await _toque_stick(Vector2.UP)
	while estados.accion == "paso":
		await physics_frame
	await create_timer(esquiva.ventana_ataque + 0.15).timeout
	await _pulsar_ataque()
	_check(combate.ataque_def != null and combate.ataque_def.id == "ataque_ligero",
		"X pasada la ventana lanza el ligero (%s)" % (combate.ataque_def.id if combate.ataque_def else "nada"))
	await _esperar_libre()

	# --- Sin esquiva previa: X es el ligero.
	await _pulsar_ataque()
	_check(combate.ataque_def != null and combate.ataque_def.id == "ataque_ligero",
		"sin esquiva, X es el ligero")
	await _esperar_libre()

	# --- El golpe hace su daño al enemigo.
	heroe.global_position = Vector2(620, 420)
	_rellenar_stamina()
	await create_timer(0.2).timeout
	var vida := float(enemigo.get("estadisticas").vida)
	await _toque_stick(Vector2.UP)
	await _pulsar_ataque()
	while estados.accion == "paso":
		await physics_frame
	await create_timer(def.anticipacion_efectiva() + def.activo_efectivo() + 0.1).timeout
	_check(is_equal_approx(vida - float(enemigo.get("estadisticas").vida), def.dano),
		"la estocada tras paso hace %.0f de daño (%.1f)" % [def.dano,
			vida - float(enemigo.get("estadisticas").vida)])
	quit(1 if fallos > 0 else 0)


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
	await create_timer(0.5).timeout


func _toque_stick(dir: Vector2) -> void:
	_stick(dir)
	for i in 3:
		await physics_frame
	_stick(Vector2.ZERO)
	# `physics_frame` llega antes del proceso de los nodos: un frame más para
	# que el héroe ya haya arrancado el paso.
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
