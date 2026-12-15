extends SceneTree
## Barra de enemigo en espacio de mundo: aparece al dañar o fijar y no vive
## anclada a una posición fija de pantalla.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 6:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set("sparring", false)
	enemigo.set("estatico", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	await process_frame

	var barra = enemigo.get("_barra_mundo")
	_check(barra != null and is_instance_valid(barra),
		"el enemigo crea su barra de mundo")
	if barra == null:
		_finalizar()
		return
	_check(barra.get_parent() != enemigo,
		"la barra cuelga del mundo, no del transform del enemigo")
	_check(barra.is_in_group("hud_mundo"),
		"la barra está en el grupo que se oculta al morir")
	_check(barra.self_modulate.r > 1.0,
		"la barra compensa la modulación nocturna del mundo")
	_check(absf(barra.global_position.x - enemigo.global_position.x) < 2.0,
		"la barra se centra sobre el enemigo")
	_check(barra.global_position.y < enemigo.global_position.y,
		"la barra queda sobre su cabeza")
	_check(barra.modulate.a < 0.05, "con la vida llena la barra está apagada")

	enemigo.recibir_golpe(5.0, heroe)
	await create_timer(0.25).timeout
	_check(barra.barra.valor < barra.barra.maximo,
		"la barra refleja el daño recibido")
	_check(not barra.barra.numeros_visibles(),
		"la barra de enemigo no muestra números")
	_check(barra.alto >= 2.0 and barra.alto <= 3.0,
		"la altura de diseño es muy fina (%.1f px)" % barra.alto)
	_check(barra.ancho >= 48.0 and barra.ancho <= 56.0,
		"el ancho es moderado (%.1f px)" % barra.ancho)
	_check(barra.barra.size.y >= 2.0 and barra.barra.size.y <= 3.0,
		"la barra dibujada es muy fina (%.1f px)" % barra.barra.size.y)
	_check(not barra.barra.estilo.usar_marco_metalico
		and not barra.barra.estilo.usar_gema,
		"la barra no lleva marco de panel ni gema")
	_check(not barra.barra.estilo.usar_rastro,
		"sin rastro a este grosor para no ensuciar la línea")
	_check(barra.barra.estilo.borde == 0,
		"sin borde que coma el relleno")
	_check(barra.barra.estilo.mostrar_fondo,
		"la barra de enemigo conserva su fondo oscuro")
	_check(not barra.barra.estilo.usar_adornos_finos
		and not barra.barra.estilo.numeros_fuera,
		"el rediseño del jugador no toca el estilo de la barra de enemigo")
	_check(barra.modulate.a > 0.5, "al dañarlo la barra aparece")

	heroe.objetivo.fijar(enemigo)
	await process_frame
	_check(barra._fijado, "el fijado mantiene la barra visible")
	heroe.objetivo.soltar()
	await process_frame
	_check(not barra._fijado, "al soltar el fijado la barra puede desvanecerse")

	# La barra se apaga sola al cabo de `tiempo_visible`.
	barra._tiempo = 0.0
	await create_timer(0.40).timeout
	_check(barra.modulate.a < 0.2, "la barra se desvanece sin fijado")

	barra.ocultar_por_muerte(true)
	_check(not barra.visible, "al morir el HUD puede ocultar la barra de mundo")
	barra.ocultar_por_muerte(false)
	_check(barra.visible, "al revivir la barra vuelve a estar disponible")

	_finalizar()


func _finalizar() -> void:
	print("hud_enemigo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
