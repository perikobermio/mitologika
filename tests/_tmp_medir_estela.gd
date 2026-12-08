extends SceneTree

## Mide en píxeles del viewport el alcance de la estela aislada (sin cuerpo).

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 8:
		await process_frame
	var abade: Node = escena.get_node("Mundo/Abade")
	abade.global_position = Vector2(620, 430)
	var cuerpo: Node = abade.get_node("Visual/Cuerpo3D")
	var ap: AnimationPlayer = cuerpo.get("_ap")
	var cam: Camera3D = cuerpo.get("_cam")
	var raiz: Node3D = cuerpo.get("_raiz")
	var vp: SubViewport = cuerpo.get("_vp")
	var mat: ShaderMaterial = cuerpo.get("_estela_mat")
	var pies: Vector2 = cam.unproject_position(Vector3.ZERO)
	var mallas := raiz.find_children("*", "MeshInstance3D", true, false)
	for dir in [2, 4]:
		abade.call("mirar", dir)
		for i in 20:
			await process_frame
		print("=== dir ", dir)
		for nombre in ["attack", "attack2", "attack3"]:
			var n: String = cuerpo.animaciones[nombre]
			var an := ap.get_animation(n)
			ap.play(n, 0.0, 1.0)
			ap.pause()
			cuerpo.call("_usar_estela", nombre)
			var nodo: MeshInstance3D = cuerpo.get("_estela_actual")
			for mi in mallas:
				mi.visible = (mi == nodo)
			mat.set_shader_parameter("progreso", 1.0)
			mat.set_shader_parameter("intensidad", 1.0)
			var mejor := 0.0
			var mejor_f := 0.0
			var caja := Rect2()
			var primero := true
			var desde := 0.0
			var hasta := 1.0
			if nombre == "attack":
				desde = 0.40
				hasta = 0.78
			for i in 13:
				var f := lerpf(desde, hasta, i / 12.0)
				ap.seek(an.length * f, true)
				await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image()
				for y in range(0, img.get_height(), 2):
					for x in range(0, img.get_width(), 2):
						var c := img.get_pixel(x, y)
						if maxf(c.r, maxf(c.g, c.b)) < 0.03 and c.a < 0.03:
							continue
						var p := Vector2(x, y) - pies
						var d := p.length()
						if d > mejor:
							mejor = d
							mejor_f = f
						var q := Vector2(x, y) - pies
						if primero:
							caja = Rect2(q, Vector2.ZERO)
							primero = false
						else:
							caja = caja.expand(q)
			print("%-8s max=%.1fpx en f=%.2f caja=%s" % [nombre, mejor, mejor_f, caja])
			# guardar un fotograma del pico
			ap.seek(an.length * mejor_f, true)
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("C:/Users/Erik/AppData/Local/Temp/opencode/estela_%d_%s.png" % [dir, nombre])
			ap.stop()
			cuerpo.call("_usar_estela", nombre)
			for mi in mallas:
				mi.visible = true
			if nodo:
				nodo.visible = false
			mat.set_shader_parameter("intensidad", 0.0)
	quit()
