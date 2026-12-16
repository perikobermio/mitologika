extends SceneTree
## Ataque en carrera (`definiciones/ataques/artzai/ataque_carrera.tres`):
##  - usa el clip `standing_melee_run_jump_attack` (salto con golpe);
##  - X parado lanza el ataque ligero; X corriendo (R2) lanza el de carrera;
##  - durante la preparación avanza `avance` px hacia la mirada y para en el
##    contacto: ni impacto ni recuperación desplazan;
##  - el golpe entra una vez con su daño y al acabar queda libre.

var fallos := 0
var heroe: Node
var enemigo: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	enemigo.global_position = Vector2(9000, 900)
	heroe.global_position = Vector2(300, 420)
	var mov: ControladorMovimiento = heroe.get("movimiento")
	mov.encarar(PI * 0.5)
	await create_timer(0.3).timeout

	var combate: ControladorCombate = heroe.get("combate")
	var def: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_carrera")
	_check(def != null, "el repertorio tiene ataque_carrera")
	if def == null:
		quit(1)
		return
	_check(def.animacion == "standing_melee_run_jump_attack",
		"usa el clip del salto con golpe")
	_check(heroe.get("animacion").puede(def.animacion), "el modelo tiene el clip")
	_check(def.avance > 0.0, "tiene avance (%.0f px)" % def.avance)

	# --- Parado: X es el ligero.
	await _pulsar_ataque()
	_check(combate.ataque_def != null and combate.ataque_def.id == "ataque_ligero",
		"X parado lanza el ataque ligero")
	await _esperar_libre()

	# --- Corriendo hacia el este: X es el ataque en carrera.
	heroe.global_position = Vector2(300, 420)
	mov.encarar(PI * 0.5)
	Input.action_press("correr")
	_mover(Vector2.RIGHT)
	await create_timer(0.8).timeout
	_check(mov.locomocion() == "run", "corre antes de atacar")
	await _pulsar_ataque()
	var inicio: Vector2 = heroe.global_position
	_check(combate.ataque_def == def, "X corriendo lanza el ataque en carrera")
	# Se suelta la carrera y la dirección: el avance es del ataque, no del stick.
	_mover(Vector2.ZERO)
	Input.action_release("correr")
	await create_timer(def.anticipacion_efectiva() + 0.05).timeout
	var tras_prep: Vector2 = heroe.global_position
	var recorrido := ControladorMovimiento.pantalla_a_suelo(tras_prep - inicio)
	var esperado: float = def.avance * float(heroe.get("animacion").factor_profundidad)
	_check(recorrido.x > 0.0 and absf(recorrido.length() - esperado) < esperado * 0.15,
		"avanza hacia delante durante la preparación (%.0f px, esperado ~%.0f)" % [
			recorrido.length(), esperado])
	await create_timer(def.activo_efectivo() + 0.2).timeout
	_check(heroe.global_position.distance_to(tras_prep) < 2.0,
		"tras el contacto ya no avanza")
	await _esperar_libre()

	# --- Daño: el enemigo en el punto de caída recibe el golpe una vez.
	heroe.global_position = Vector2(300, 420)
	mov.encarar(PI * 0.5)
	enemigo.global_position = Vector2(300 + esperado + 40.0, 420)
	await physics_frame
	var vida := _vida_enemigo()
	Input.action_press("correr")
	_mover(Vector2.RIGHT)
	await create_timer(0.25).timeout
	heroe.global_position = Vector2(300, 420)
	await create_timer(0.35).timeout
	if mov.locomocion() == "run":
		await _pulsar_ataque()
	_mover(Vector2.ZERO)
	Input.action_release("correr")
	_check(combate.ataque_def == def, "vuelve a salir el ataque en carrera")
	await create_timer(def.anticipacion_efectiva() * 0.5).timeout
	_check(is_equal_approx(_vida_enemigo(), vida), "durante el salto no hay daño")
	await create_timer(def.anticipacion_efectiva() * 0.5 + def.activo_efectivo() + 0.05).timeout
	_check(is_equal_approx(vida - _vida_enemigo(), def.dano),
		"el golpe entra una vez (%.1f de %.1f)" % [vida - _vida_enemigo(), def.dano])
	await _esperar_libre()
	_check(heroe.get("estados").accion == "", "al acabar vuelve a estar libre")
	quit(1 if fallos > 0 else 0)


func _vida_enemigo() -> float:
	return float(enemigo.get("estadisticas").vida)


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
	await create_timer(0.2).timeout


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


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
