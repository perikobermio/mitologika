extends SceneTree
## Comprueba que las distancias de movimiento y de voltereta se mantienen en
## distintas profundidades del isométrico. La escala de perspectiva cambia con
## la Y: la velocidad y la voltereta se escalan con ella, así que lo constante
## es la distancia relativa al tamaño del personaje.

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
	enemigo = escena.get_node_or_null("Mundo/Warrok2")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(3000, 3000)
	# El otro Warrok (sparring estático) también se aparta.
	var otro: Node = escena.get_node_or_null("Mundo/Warrok")
	if otro and otro != enemigo:
		otro.set_physics_process(false)
		otro.global_position = Vector2(3500, 3000)
	# Medición limpia: sin muros de por medio.
	heroe.set("collision_layer", 0)
	heroe.set("collision_mask", 0)
	heroe.set("usar_perspectiva", true)
	var distancia: float = heroe.get("distancia_voltereta")
	print("distancia_voltereta=", distancia)

	var andar_pantalla: Array[float] = []
	var andar_relativo: Array[float] = []
	var rodar_pantalla: Array[float] = []
	var rodar_relativo: Array[float] = []
	for y in YS:
		heroe.global_position = Vector2(X, y)
		await create_timer(0.5).timeout
		var f: float = heroe.get("factor_profundidad")
		print("\n=== y=", y, " factor=", snappedf(f, 0.001))

		var de := await _medir_andar(Vector2.RIGHT, y)
		var dn := await _medir_andar(Vector2.UP, y)
		var re := await _medir_rodar(Vector2.RIGHT, y)
		var rn := await _medir_rodar(Vector2.UP, y)
		var rd := await _medir_rodar(Vector2(1, -1).normalized(), y)
		andar_pantalla.append(de.length())
		andar_pantalla.append(dn.length())
		andar_relativo.append(_suelo(de).length() / f)
		andar_relativo.append(_suelo(dn).length() / f)
		rodar_pantalla.append(re["total"].length())
		rodar_pantalla.append(rn["total"].length())
		rodar_pantalla.append(rd["total"].length())
		rodar_relativo.append(_suelo(re["total"]).length() / f)
		rodar_relativo.append(_suelo(rn["total"]).length() / f)
		rodar_relativo.append(_suelo(rd["total"]).length() / f)
		print("andar este:  pantalla=", snappedf(de.length(), 0.1),
			" relativo=", snappedf(_suelo(de).length() / f, 0.1))
		print("andar norte: pantalla=", snappedf(dn.length(), 0.1),
			" relativo=", snappedf(_suelo(dn).length() / f, 0.1))
		print("rodar este:  accion=", snappedf(re["accion"].length(), 0.1),
			" total=", snappedf(re["total"].length(), 0.1),
			" relativo=", snappedf(_suelo(re["total"]).length() / f, 0.1))
		print("rodar norte: accion=", snappedf(rn["accion"].length(), 0.1),
			" total=", snappedf(rn["total"].length(), 0.1),
			" relativo=", snappedf(_suelo(rn["total"]).length() / f, 0.1))
		print("rodar diag:  accion=", snappedf(rd["accion"].length(), 0.1),
			" total=", snappedf(rd["total"].length(), 0.1),
			" relativo=", snappedf(_suelo(rd["total"]).length() / f, 0.1))

	var margen := 0.05
	print("\n--- resumen")
	print("andar relativo constante=", _rango(andar_relativo) <= margen,
		" (rango ", snappedf(_rango(andar_relativo), 0.001), ", esperado <= ", margen, ")")
	print("rodar total relativo constante=", _rango(rodar_relativo) <= margen,
		" (rango ", snappedf(_rango(rodar_relativo), 0.001), ", esperado <= ", margen, ")")
	print("rodar total = distancia=", _cerca(rodar_relativo, distancia, 0.08),
		" (", snappedf(_media(rodar_relativo), 0.1), " px, esperado ", distancia, " +/-8%)")
	print("pantalla: andar=", snappedf(_media(andar_pantalla), 0.1),
		" px, rodar=", snappedf(_media(rodar_pantalla), 0.1),
		" px (la voltereta es uniforme en suelo: en pantalla varía con la dirección)")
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
	# La voltereta cuesta stamina (fase 6): cada medición parte con la barra
	# llena para poder repetir la prueba varias veces.
	var estado: Node = root.get_node_or_null("Estado")
	if estado:
		estado.stamina = estado.stamina_max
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
