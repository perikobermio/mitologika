extends SceneTree
## Captura el ataque en posiciones concretas de la animacion. Detiene el
## cuerpo y salta el AnimationTree a cada segundo para no depender de lo
## rapido que vaya.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var artzai: Node = escena.get_node("Mundo/Artzai")
	EscenaPrueba.warrok_movil(escena).set_physics_process(false)
	artzai.global_position = Vector2(600, 420)
	var cam := Camera2D.new()
	escena.add_child(cam)
	cam.position = artzai.global_position
	cam.zoom = Vector2(2.4, 2.4)
	cam.make_current()
	await process_frame

	var cuerpo: Node = artzai.get_node("Visual/Cuerpo3D")
	var arbol: AnimationTree = cuerpo.get("_arbol")
	artzai.call("_empezar_accion", "attack")
	await process_frame
	cuerpo.set_process(false)

	for objetivo in [0.55, 0.65, 0.75, 0.85, 0.95, 1.05]:
		cuerpo._buscar(objetivo)
		arbol.advance(0.0)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("/tmp/opencode/pos_%03d.png" % int(objetivo * 100))
		var estela = cuerpo.get("_estela")
		print("captura pos ", objetivo, " estela ", estela.visible if estela else false)
	quit()
