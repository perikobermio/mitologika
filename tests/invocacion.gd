extends SceneTree
## Prueba visual del nuevo move de invocacion.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var abade: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(1200, 700)
	abade.global_position = Vector2(600, 420)
	var cam := Camera2D.new()
	escena.add_child(cam)
	cam.position = abade.global_position
	cam.zoom = Vector2(2.4, 2.4)
	cam.make_current()
	await process_frame
	abade.call("mirar", 0)
	await process_frame
	abade.call("_empezar_lanzamiento")
	var tiempos := [0.30, 0.65, 0.95, 1.40, 2.10]
	var anterior := 0.0
	for t in tiempos:
		await create_timer(t - anterior).timeout
		anterior = t
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/opencode/inv_game_%03d.png" % int(t * 100))
		print("t ", t, " accion ", abade.get("_accion"), " lanzando ", abade.get("_lanzando"))
	quit()
