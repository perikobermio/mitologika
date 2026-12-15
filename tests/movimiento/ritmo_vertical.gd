extends SceneTree
## El héroe usa velocidad uniforme sobre el suelo (`velocidad_uniforme_suelo`):
## recorre la misma distancia de suelo en todas las direcciones y el ciclo de
## andar/correr se mantiene a ~1×. En pantalla, el eje vertical se ve a la
## mitad que el horizontal por la proyección isométrica (ISO = 0,5). Este test
## comprueba que no se cuela ninguna compensación doble: ni las piernas giran
## más rápido al subir/bajar, ni la velocidad de pantalla es igual en vertical.

var fallos := 0
var heroe: Node
var cuerpo


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(3000, 3000)
	# Medición limpia: sin muros ni otros cuerpos.
	heroe.set("collision_layer", 0)
	heroe.set("collision_mask", 0)
	heroe.global_position = Vector2(500, 420)
	cuerpo = heroe.get("_cuerpo")

	var este := await _ritmo(Vector2.RIGHT)
	var norte := await _ritmo(Vector2.UP)
	var sur := await _ritmo(Vector2.DOWN)
	var diagonal := await _ritmo(Vector2(1, -1))

	print("ritmo horizontal=", snappedf(este, 0.01),
		" norte=", snappedf(norte, 0.01),
		" sur=", snappedf(sur, 0.01),
		" diagonal=", snappedf(diagonal, 0.01))
	_check(absf(este - 1.0) < 0.08, "el ritmo horizontal queda en ~1")
	_check(absf(norte - 1.0) < 0.08, "andar al norte cicla ~1 (sin doble compensación)")
	_check(absf(sur - 1.0) < 0.08, "andar al sur cicla ~1")
	_check(absf(diagonal - 1.0) < 0.08, "la diagonal cicla ~1")

	# Correr al norte: la velocidad de pantalla es la mitad que al este, así que
	# la locomoción debe medir el suelo (no la pantalla) para entrar en `run`.
	heroe.global_position = Vector2(500, 420)
	_mover(Vector2.UP)
	Input.action_press("correr")
	await create_timer(0.6).timeout
	var loco_norte: String = heroe.get("estados").locomocion
	var ritmo_norte: float = cuerpo.ritmo_actual()
	Input.action_release("correr")
	_mover(Vector2.ZERO)
	await create_timer(0.3).timeout
	_check(loco_norte == "run", "correr al norte entra en run (loco=%s)" % loco_norte)
	_check(absf(ritmo_norte - 1.0) < 0.08,
		"correr al norte cicla ~1 (%.2f)" % ritmo_norte)

	# Con velocidad uniforme sobre el suelo, en pantalla la vertical va a la
	# mitad que la horizontal.
	var avance := await _avance_pantalla(Vector2.RIGHT)
	var avance_norte := await _avance_pantalla(Vector2.UP)
	print("avance 0,5s: este=", snappedf(avance, 0.1), " norte=", snappedf(avance_norte, 0.1))
	_check(absf(avance_norte / maxf(avance, 0.001) - 0.5) < 0.08,
		"en pantalla el avance vertical es ~la mitad del horizontal")

	quit(1 if fallos > 0 else 0)


## Ritmo de locomoción estable al andar en una dirección durante 0,6 s.
func _ritmo(direccion: Vector2) -> float:
	heroe.global_position = Vector2(500, 420)
	_mover(direccion)
	# Se deja pasar la aceleración y varios ciclos antes de leer.
	await create_timer(0.6).timeout
	var r: float = cuerpo.ritmo_actual()
	_mover(Vector2.ZERO)
	await create_timer(0.25).timeout
	return r


## Desplazamiento en pantalla de 0,5 s andando en una dirección (sin contar la
## frenada: se mide justo antes de soltar).
func _avance_pantalla(direccion: Vector2) -> float:
	heroe.global_position = Vector2(500, 420)
	await create_timer(0.15).timeout
	var inicio: Vector2 = heroe.global_position
	_mover(direccion)
	await create_timer(0.5).timeout
	var avance: float = (heroe.global_position - inicio).length()
	_mover(Vector2.ZERO)
	await create_timer(0.25).timeout
	return avance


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
