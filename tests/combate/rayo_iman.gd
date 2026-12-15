extends SceneTree
## Prueba del imán del rayo: un enemigo fuera del eje y algo más lejos que el
## cono frontal debe entrar por el radio del imán, curvar el último 15 % del
## haz hacia él y recibir daño.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var artzai: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	var estado: Node = root.get_node("Estado")
	artzai.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(720, 500)
	enemigo.set_physics_process(false)   # quieto para que la prueba sea estable
	# El quiosco tapa justo esta zona; lo ocultamos sólo para revisar el rayo.
	escena.get_node("Mundo/Quiosco").visible = false
	var cam := Camera2D.new()
	escena.add_child(cam)
	cam.position = Vector2(660, 460)
	cam.zoom = Vector2(2.0, 2.0)
	cam.make_current()
	await process_frame
	artzai.call("mirar", 2) # mirando al este
	await process_frame

	Input.action_press("rayo")
	artzai.call("_empezar_lanzamiento")
	var tiempos := [0.40, 0.95, 1.25, 1.60, 2.10]
	var anterior := 0.0
	for t in tiempos:
		await create_timer(t - anterior).timeout
		anterior = t
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/opencode/iman_%03d.png" % int(t * 100))
		var rayo: Node = artzai.get("_rayo_principal")
		var desvio := "—"
		var objetivo := "—"
		var inicio := "—"
		var fin := "—"
		if is_instance_valid(rayo):
			var mat: ShaderMaterial = rayo.get("_mat")
			desvio = str(snappedf(float(mat.get_shader_parameter("desvio")), 0.01))
			objetivo = str(snappedf(float(mat.get_shader_parameter("objetivo")), 0.01))
			inicio = str(snappedf(float(mat.get_shader_parameter("curva_inicio")), 0.01))
			fin = str(snappedf(float(mat.get_shader_parameter("fin_rayo")), 0.01))
		print("t ", t, " ps ", enemigo.get("_ps") if is_instance_valid(enemigo) else "muerto",
			" desvio ", desvio, " objetivo ", objetivo, " inicio ", inicio, " fin ", fin,
			" magia ", round(estado.magia))
	Input.action_release("rayo")
	quit()
