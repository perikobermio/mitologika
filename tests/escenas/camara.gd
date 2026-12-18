extends SceneTree
## Fase 1.5 (cámara isométrica estable): comprueba que
##  - una escena de una pantalla monta una Camara quieta y centrada aunque el
##    héroe se mueva;
##  - el temblor va en píxeles enteros y vuelve exactamente a su sitio;
##  - en un escenario más grande sigue al objetivo sin salirse de los límites.

func _initialize() -> void:
	var escena_prueba := EscenaPrueba.escena_abierta()
	root.add_child(escena_prueba)
	for i in 10:
		await process_frame
	var heroe: Node2D = escena_prueba.get_node("Mundo/Artzai")
	var cam := root.get_viewport().get_camera_2d()
	print("escena: es Camara=", cam is Camara, " pos=", cam.position, " (esperado true, (672, 378))")

	var inicio := cam.position
	heroe.global_position = Vector2(300, 300)
	await create_timer(0.3).timeout
	heroe.global_position = Vector2(1100, 650)
	await create_timer(0.3).timeout
	print("escena: quieta=", cam.position == inicio, " (esperado true)")

	# Temblor: desvíos enteros y vuelta exacta.
	Camara.sacudir_en(heroe, 9.0, 0.32)
	var enteros := true
	var hubo_desvio := false
	for i in 10:
		await process_frame
		if cam.offset != cam.offset.round():
			enteros = false
		if cam.offset != Vector2.ZERO:
			hubo_desvio = true
	await create_timer(0.5).timeout
	print("temblor: desvio=", hubo_desvio, " enteros=", enteros,
		" vuelve=", cam.offset == Vector2.ZERO and cam.position == inicio,
		" (esperado true true true)")

	# Escenario grande (2x la pantalla): sigue sin salirse.
	var escena := Node2D.new()
	var fondo := Sprite2D.new()
	fondo.name = "Fondo"
	fondo.centered = false
	var img := Image.create(2688, 1512, false, Image.FORMAT_RGB8)
	fondo.texture = ImageTexture.create_from_image(img)
	escena.add_child(fondo)
	var seguido := Node2D.new()
	seguido.position = Vector2(100, 100)
	escena.add_child(seguido)
	root.add_child(escena)
	var grande := Camara.new()
	escena.add_child(grande)
	grande.seguir(seguido)
	grande.make_current()
	await process_frame
	print("grande esquina: pos=", grande.position, " (esperado (672, 378))")
	seguido.position = Vector2(1344, 756)
	await create_timer(1.5).timeout
	print("grande centro: pos=", grande.position, " (esperado (1243, 699): el objetivo queda al borde de la zona muerta)")
	seguido.position = Vector2(2680, 1500)
	await create_timer(1.5).timeout
	print("grande limite: pos=", grande.position, " (esperado (2016, 1134))",
		" enteros=", grande.position == grande.position.round())
	quit()
