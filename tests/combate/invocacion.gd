extends SceneTree
## Prueba visual del nuevo move de invocacion.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var artzai: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(1200, 700)
	artzai.global_position = Vector2(600, 420)
	var cam := Camera2D.new()
	escena.add_child(cam)
	cam.position = artzai.global_position
	cam.zoom = Vector2(2.4, 2.4)
	cam.make_current()
	await process_frame
	artzai.call("mirar", 0)
	await process_frame
	artzai.call("_empezar_lanzamiento")
	var tiempos := [0.30, 0.65, 0.95, 1.40, 2.10]
	var anterior := 0.0
	for t in tiempos:
		await create_timer(t - anterior).timeout
		anterior = t
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/opencode/inv_game_%03d.png" % int(t * 100))
		print("t ", t, " accion ", artzai.get("_accion"), " lanzando ", artzai.get("_lanzando"))
	quit()
