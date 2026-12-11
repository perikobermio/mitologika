extends SceneTree
## El ritmo de la locomoción se mide en pantalla, pero las piernas avanzan
## sobre el suelo: la proyección isométrica aplasta la vertical (ISO = 0,5), así
## que subir/bajar cubre el doble de suelo que ir de lado a la misma velocidad
## de pantalla. `actualizar_ritmo()` compensa esa diferencia antes de comparar
## con la referencia. Este test compara el ritmo horizontal con el vertical y
## el diagonal para que no vuelva el patinaje al andar arriba/abajo.

var fallos := 0
var heroe: Node
var cuerpo


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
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
	_check(absf(norte / maxf(este, 0.001) - 2.0) < 0.12,
		"andar al norte cicla ~2x respecto al este (compensa ISO)")
	_check(absf(sur / maxf(este, 0.001) - 2.0) < 0.12,
		"andar al sur cicla ~2x respecto al este")
	var esperado_diag: float = ControladorMovimiento.pantalla_a_suelo(
		ControladorMovimiento.suelo_a_pantalla(Vector2(1, -1)).normalized()).length()
	_check(absf(diagonal / maxf(este, 0.001) - esperado_diag) < 0.12,
		"la diagonal compensa el suelo real (~%.2f)" % esperado_diag)

	# El ritmo no cambia la velocidad real: el avance horizontal de pantalla
	# sigue siendo el mismo que antes de la compensación.
	var avance := await _avance_pantalla(Vector2.RIGHT)
	var avance_norte := await _avance_pantalla(Vector2.UP)
	print("avance 0,5s: este=", snappedf(avance, 0.1), " norte=", snappedf(avance_norte, 0.1))
	_check(absf(avance - avance_norte) < 3.0,
		"la velocidad de pantalla no cambia con la dirección")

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


## Desplazamiento en pantalla de 0,6 s andando en una dirección (sin contar la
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
