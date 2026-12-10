extends SceneTree
## Comprueba que las distancias de movimiento y de voltereta se mantienen en
## distintas profundidades del isométrico (la escala por perspectiva cambia con
## la Y). Mide en píxeles de pantalla, en píxeles de suelo y relativo al tamaño
## del personaje.

const YS := [180.0, 401.0, 620.0, 760.0]
const X := 500.0

var heroe: Node2D
var enemigo: Node2D


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(3000, 3000)
	# Medición limpia: sin muros de por medio.
	heroe.set("collision_layer", 0)
	heroe.set("collision_mask", 0)
	heroe.set("usar_perspectiva", true)
	var distancia: float = heroe.get("distancia_voltereta")
	print("distancia_voltereta=", distancia)

	var andar_este: Array[float] = []
	var andar_norte: Array[float] = []
	var rodar_este: Array[float] = []
	var rodar_norte: Array[float] = []
	var rodar_total: Array[float] = []
	for y in YS:
		heroe.global_position = Vector2(X, y)
		await create_timer(0.5).timeout
		var f: float = heroe.get("factor_perspectiva")
		print("\n=== y=", y, " factor=", snappedf(f, 0.001))

		var de := await _medir_andar(Vector2.RIGHT, y)
		var dn := await _medir_andar(Vector2.UP, y)
		var re := await _medir_rodar(Vector2.RIGHT, y)
		var rn := await _medir_rodar(Vector2.UP, y)
		andar_este.append(de.length())
		andar_norte.append(dn.length())
		rodar_este.append(re["accion"].length())
		rodar_norte.append(rn["accion"].length())
		rodar_total.append(re["total"].length())
		rodar_total.append(rn["total"].length())
		print("andar este:  pantalla=", snappedf(de.length(), 0.1),
			" suelo=", snappedf(_suelo(de).length(), 0.1),
			" relativo=", snappedf(_suelo(de).length() / f, 0.1))
		print("andar norte: pantalla=", snappedf(dn.length(), 0.1),
			" suelo=", snappedf(_suelo(dn).length(), 0.1),
			" relativo=", snappedf(_suelo(dn).length() / f, 0.1))
		print("rodar este:  accion=", snappedf(re["accion"].length(), 0.1),
			" total=", snappedf(re["total"].length(), 0.1),
			" relativo=", snappedf(_suelo(re["accion"]).length() / f, 0.1))
		print("rodar norte: accion=", snappedf(rn["accion"].length(), 0.1),
			" total=", snappedf(rn["total"].length(), 0.1),
			" relativo=", snappedf(_suelo(rn["accion"]).length() / f, 0.1))

	var margen := 0.03
	print("\n--- resumen")
	print("andar pantalla constante=", _rango(andar_este + andar_norte) <= margen,
		" (rango ", snappedf(_rango(andar_este + andar_norte), 0.001), ", esperado <= ", margen, ")")
	print("rodar accion = distancia=", _cerca(rodar_este + rodar_norte, distancia, 0.08),
		" (", snappedf(_media(rodar_este + rodar_norte), 0.1), " px, esperado ", distancia, " +/-8%, un frame de margen)")
	print("rodar accion constante=", _rango(rodar_este + rodar_norte) <= margen,
		" (rango ", snappedf(_rango(rodar_este + rodar_norte), 0.001), ", esperado <= ", margen, ")")
	print("rodar total (con salida)=", snappedf(_media(rodar_total), 0.1),
		" px (la inercia de salida añade ~", snappedf(_media(rodar_total) - _media(rodar_este + rodar_norte), 0.1), " px)")
	print("aviso: en relativo al personaje el movimiento varía con la profundidad",
		" porque la escala de perspectiva no se aplica a la velocidad.")
	quit()


func _medir_andar(direccion: Vector2, y: float) -> Vector2:
	heroe.global_position = Vector2(X, y)
	await create_timer(0.15).timeout
	_mover(direccion)
	await create_timer(0.6).timeout
	_mover(Vector2.ZERO)
	await create_timer(0.2).timeout
	return heroe.global_position - Vector2(X, y)


func _medir_rodar(direccion: Vector2, y: float) -> Dictionary:
	heroe.global_position = Vector2(X, y)
	await create_timer(0.15).timeout
	_mover(direccion)
	await physics_frame
	heroe.call("_empezar_rodar")
	_mover(Vector2.ZERO)
	var inicio := heroe.global_position
	await _esperar_accion()
	var fin_accion := heroe.global_position
	await create_timer(0.1).timeout
	return {"accion": fin_accion - inicio, "total": heroe.global_position - inicio}


func _esperar_accion() -> void:
	var t := 0.0
	while heroe.get("_accion") != "" and t < 3.0:
		await create_timer(0.02).timeout
		t += 0.02


func _suelo(v: Vector2) -> Vector2:
	return ControladorMovimiento.pantalla_a_suelo(v)


func _media(valores: Array[float]) -> float:
	var s := 0.0
	for v in valores:
		s += v
	return s / valores.size()


func _rango(valores: Array[float]) -> float:
	var minimo := valores[0]
	var maximo := valores[0]
	for v in valores:
		minimo = minf(minimo, v)
		maximo = maxf(maximo, v)
	return (maximo - minimo) / maxf(_media(valores), 0.001)


func _cerca(valores: Array[float], objetivo: float, margen: float) -> bool:
	for v in valores:
		if absf(v - objetivo) > objetivo * margen:
			return false
	return true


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
