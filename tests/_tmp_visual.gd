extends SceneTree

## Alcance "visual": proyecta punta y estelas al plano del sprite (cámara).

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 8:
		await process_frame
	var abade: Node = escena.get_node("Mundo/Abade")
	abade.global_position = Vector2(620, 430)
	var cuerpo: Node = abade.get_node("Visual/Cuerpo3D")
	var ap: AnimationPlayer = cuerpo.get("_ap")
	var raiz: Node3D = cuerpo.get("_raiz")
	var staff: Node3D = cuerpo.get("_staff")
	var estela: MeshInstance3D = cuerpo.get("_estela")
	var fan: MeshInstance3D = cuerpo.get("_estela_vert")
	var cam: Camera3D = cuerpo.get("_cam")
	var pies: Vector2 = cam.unproject_position(Vector3.ZERO)
	for dir in [2, 4]:
		abade.call("mirar", dir)
		cuerpo.call("poner", "idle", dir, true)
		for i in 20:
			await process_frame
		print("=== dir ", dir, "  pies pantalla=", pies)
		for nombre in ["attack", "attack2", "attack3"]:
			var n: String = cuerpo.animaciones[nombre]
			var an := ap.get_animation(n)
			var imp: float = float(cuerpo.IMPACTO_ATAQUE[nombre])
			ap.play(n, 0.0, 1.0)
			ap.pause()
			var mejor_tip := 0.0
			var mejor_f := 0.0
			var mejor_est := 0.0
			var mejor_est_f := 0.0
			for i in 61:
				var f := i / 60.0 * an.length
				ap.seek(f, true)
				await process_frame
				var tp: Vector2 = cam.unproject_position(staff.global_transform * Vector3(0, 0, -0.7)) - pies
				if tp.length() > mejor_tip:
					mejor_tip = tp.length()
					mejor_f = f / an.length
				cuerpo.call("_usar_estela", nombre)
				var nodo: MeshInstance3D = cuerpo.get("_estela_actual")
				if nodo and nodo.mesh:
					var arr := nodo.mesh.surface_get_arrays(0)
					var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					for v in vs:
						var wp: Vector3 = nodo.global_transform * v
						var sp: Vector2 = cam.unproject_position(wp) - pies
						if sp.length() > mejor_est:
							mejor_est = sp.length()
							mejor_est_f = f / an.length
			# en el impacto
			ap.seek(an.length * imp, true)
			await process_frame
			cuerpo.call("_usar_estela", nombre)
			var tp2: Vector2 = cam.unproject_position(staff.global_transform * Vector3(0, 0, -0.7)) - pies
			var nodo2: MeshInstance3D = cuerpo.get("_estela_actual")
			var eb := Rect2()
			if nodo2 and nodo2.mesh:
				var vs2: PackedVector3Array = nodo2.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var primero := true
				for v in vs2:
					var sp2: Vector2 = cam.unproject_position(nodo2.global_transform * v) - pies
					if primero:
						eb = Rect2(sp2, Vector2.ZERO)
						primero = false
					else:
						eb = eb.expand(sp2)
			print("%-8s imp=%.2f punta=%s d=%.1f | MAX punta %.1f en f=%.2f | estela MAX %.1f en f=%.2f | estela caja=%s" % [
				nombre, imp, tp2, tp2.length(), mejor_tip, mejor_f, mejor_est, mejor_est_f, eb])
			ap.stop()
	quit()
