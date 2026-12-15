extends SceneTree
## Fase IA 8.1: geometría del cono de visión.
## Delante, lateral, detrás, borde del ángulo, burbuja cercana, muro de por
## medio, ángulo isométrico y héroe muerto. Todo en píxeles de pantalla y con
## ángulos de suelo para que ISO = 0.5 no deforme el cono.

var fallos := 0
var mundo: Node2D
var heroe: Node2D
var enemigo: Node2D
var percepcion: PercepcionEnemigo
var muro: StaticBody2D


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	mundo = escena.get_node("Mundo")
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	heroe.set_physics_process(false)
	enemigo.set_physics_process(false)
	var cerebro: CerebroIA = enemigo.get("cerebro")
	cerebro.configurar(enemigo)
	percepcion = cerebro.percepcion

	# Zona despejada lejos de los muros de la plaza.
	enemigo.global_position = Vector2(3000, 3000)
	enemigo.movimiento.encarar(0.0)   # mira al norte
	await physics_frame

	# ------------------------------------------------------------- Cono ----
	heroe.global_position = _punto(0.0, 200.0)
	_check(percepcion.visible(heroe), "delante, a 200 px: se ve")

	heroe.global_position = _punto(90.0, 200.0)
	_check(not percepcion.visible(heroe), "lateral a 90°: fuera del cono de 100°")

	heroe.global_position = _punto(180.0, 200.0)
	_check(not percepcion.visible(heroe), "detrás a 200 px: no se ve")

	heroe.global_position = _punto(40.0, 200.0)
	_check(percepcion.visible(heroe), "borde interior (40°): se ve")

	heroe.global_position = _punto(60.0, 200.0)
	_check(not percepcion.visible(heroe), "borde exterior (60°): no se ve")

	# --------------------------------------------------- Burbuja cercana ----
	heroe.global_position = _punto(180.0, 60.0)
	_check(percepcion.visible(heroe),
		"detrás pero dentro de la burbuja de 90 px: se ve")

	# ------------------------------------------------------------ Muro ----
	heroe.global_position = _punto(0.0, 200.0)
	_muro(Vector2(3000, 2890))
	await physics_frame
	_check(not percepcion.visible(heroe), "un muro entre medias tapa la vista")
	_quitar_muro()
	await physics_frame
	_check(percepcion.visible(heroe), "sin muro, la misma posición se ve")

	# -------------------------------------------------- Ángulo isométrico ----
	# El punto está a 45° de suelo. Su ángulo de pantalla sería ~63°, fuera del
	# cono si se midiera sin deshacer ISO; con `pantalla_a_suelo` entra.
	heroe.global_position = _punto(45.0, 200.0)
	_check(percepcion.visible(heroe),
		"45° de suelo entra en el cono (no se mide el ángulo de pantalla)")

	# ----------------------------------------------------- Héroe muerto ----
	heroe.estados.muerto = true
	_check(not percepcion.visible(heroe), "con ignorar_muerto no ve al héroe muerto")
	heroe.estados.muerto = false

	_finalizar()


## Punto de pantalla a `dist` px y ángulo de suelo `ang_deg`.
func _punto(ang_deg: float, dist: float) -> Vector2:
	var dir_suelo := ControladorMovimiento.vector_de(deg_to_rad(ang_deg))
	var dir_pantalla := ControladorMovimiento.suelo_a_pantalla(dir_suelo).normalized()
	return enemigo.global_position + dir_pantalla * dist


func _muro(pos: Vector2) -> void:
	muro = StaticBody2D.new()
	muro.collision_layer = Capas.MUNDO
	var forma := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(80, 24)
	forma.shape = rect
	muro.add_child(forma)
	muro.global_position = pos
	mundo.add_child(muro)


func _quitar_muro() -> void:
	if muro:
		muro.queue_free()
		muro = null


func _finalizar() -> void:
	print("ia_vision_cono: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
