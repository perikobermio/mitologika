extends SceneTree
## Prueba de combate: héroe 3D contra el enemigo 3D grande.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame

	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	var estado: Node = root.get_node("Estado")
	# Esta prueba comprueba la muerte definitiva, no el modo sparring.
	heroe.set("sparring", false)
	enemigo.set("sparring", false)
	# Prueba la IA que persigue y ataca, no el muñeco estático de la plaza.
	enemigo.set("estatico", false)
	heroe.global_position = Vector2(820, 520)
	enemigo.global_position = Vector2(870, 540)

	var cam := Camera2D.new()
	escena.add_child(cam)
	cam.position = Vector2(860, 560)
	cam.zoom = Vector2(1.8, 1.8)
	cam.make_current()
	await process_frame
	await process_frame

	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/opencode/combate_00.png")
	print("inicio: enemigo ps=", enemigo.get("_ps"), " heroe ps=", estado.ps)

	for i in 4:
		heroe.call("_empezar_accion", "attack")
		await create_timer(0.50).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/opencode/combate_hit_%d.png" % i)
		print("golpe ", i, ": enemigo ps=", enemigo.get("_ps") if is_instance_valid(enemigo) else "muerto",
			" heroe ps=", estado.ps)
		await create_timer(0.85).timeout

	await create_timer(1.6).timeout
	print("tras muerte: enemigo valido=", is_instance_valid(enemigo))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/opencode/combate_final.png")

	# Muerte del héroe para comprobar la animación.
	heroe.call("recibir_golpe", 100.0)
	await create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/opencode/combate_heroe_muerto.png")
	print("heroe muerto=", heroe.get("_muerto"), " ps=", estado.ps)
	quit()
