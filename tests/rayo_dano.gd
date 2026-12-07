extends SceneTree
## Prueba del rayo: alcance +10 % y daño al enemigo (a 280 px, fuera del
## alcance anterior y dentro del nuevo).

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var abade: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	var estado: Node = root.get_node("Estado")
	abade.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(880, 420)
	var cam := Camera2D.new()
	escena.add_child(cam)
	cam.position = Vector2(740, 420)
	cam.zoom = Vector2(2.0, 2.0)
	cam.make_current()
	await process_frame
	abade.call("mirar", 2) # mirando al este, hacia el enemigo
	await process_frame

	Input.action_press("rayo")
	abade.call("_empezar_lanzamiento")
	var tiempos := [0.40, 0.95, 1.25, 1.60, 2.10, 2.80]
	var anterior := 0.0
	for t in tiempos:
		await create_timer(t - anterior).timeout
		anterior = t
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/opencode/rayo_%03d.png" % int(t * 100))
		print("t ", t, " enemigo_ps ", enemigo.get("_ps") if is_instance_valid(enemigo) else "muerto",
			" magia ", round(estado.magia), " vivo ", is_instance_valid(enemigo))
	Input.action_release("rayo")
	quit()
