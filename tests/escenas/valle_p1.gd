extends SceneTree
## Escena 3D del valle de P1 (assets/scenes/valle_p1/valle_p1.glb):
## comprueba que el GLB de Blender se instancia, que las mallas proxy COL_*
## se convierten en colisiones estáticas ocultas, que los RUTA_* están sobre
## suelo pisable y libres, que los caminos no quedan bloqueados por obstáculos
## y que el héroe se posa, camina y es seguido por la cámara ortográfica.

var _fallos := 0


func _comprobar(nombre: String, ok: bool, detalle := "") -> void:
	var linea := ("OK: " if ok else "FALLO: ") + nombre
	if detalle != "":
		linea += " -> " + detalle
	print(linea)
	if not ok:
		_fallos += 1


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/valle_p1.tscn") as PackedScene
	_comprobar("scenes/valle_p1.tscn carga", packed != null)
	if packed == null:
		quit(1)
		return
	var escena: Node3D = packed.instantiate() as Node3D
	root.add_child(escena)
	await process_frame
	await physics_frame
	await physics_frame

	var mundo: Node3D = escena.get_node_or_null("Mundo") as Node3D
	var heroe: CharacterBody3D = escena.get_node_or_null("Heroe") as CharacterBody3D
	var camara: Camera3D = escena.get_node_or_null("Camara") as Camera3D
	_comprobar("Mundo (GLB de Blender) presente", mundo != null)
	_comprobar("Heroe y Camara presentes", heroe != null and camara != null)
	if mundo == null or heroe == null or camara == null:
		quit(1)
		return
	_comprobar("cámara ortográfica isométrica",
		camara.projection == Camera3D.PROJECTION_ORTHOGONAL
		and is_equal_approx(camara.size, 26.0) and camara.current,
		"size=%.1f" % camara.size)
	_comprobar("héroe en capa 2 y máscara Mundo 1",
		heroe.collision_layer == 2 and heroe.collision_mask == 1)
	var modelo: Node3D = heroe.get_node_or_null("Modelo") as Node3D
	var anim: AnimationPlayer = _buscar_animation_player(modelo)
	_comprobar("heroe usa el Brute con animaciones idle/walk/run",
		modelo != null and anim != null
		and anim.has_animation("idle") and anim.has_animation("walk") and anim.has_animation("run"))
	if anim != null:
		for nombre in ["idle", "walk", "run"]:
			_comprobar("animación %s en bucle" % nombre,
				anim.has_animation(nombre)
				and anim.get_animation(nombre).loop_mode == Animation.LOOP_LINEAR)

	# El HUD global conserva los recursos compartidos y permanece visible.
	var estado := root.get_node_or_null("Estado") as CanvasLayer
	_comprobar("HUD global visible durante el valle",
		estado != null and estado.visible)
	var objetivo: Node3D = escena.get_node_or_null("Objetivo3D") as Node3D
	_comprobar("blanco Warrok 3D seleccionable presente",
		objetivo != null and objetivo.is_in_group("enemigos_3d")
		and objetivo.has_method("recibir_dano_3d"))

	# --- Colisiones: las mallas COL_* se vuelven StaticBody3D trimesh ocultos.
	var colisiones: Array = escena.get("colisiones") as Array
	var origenes := {}
	for c in colisiones:
		var cuerpo := c as StaticBody3D
		if cuerpo == null:
			continue
		var origen := String(cuerpo.get_meta("origen"))
		origenes[origen] = true
		var padre := cuerpo.get_parent() as MeshInstance3D
		var forma := cuerpo.get_child(0) as CollisionShape3D
		_comprobar("COL %s es StaticBody oculto con forma Trimesh" % origen,
			padre != null and not padre.visible
			and cuerpo.collision_layer == 1
			and forma != null and forma.shape is ConcavePolygonShape3D)
	var esperados := [
		"COL_Terreno", "COL_Rio", "COL_Arboles", "COL_Rocas", "COL_Rocas_Laderas",
		"COL_Limites", "COL_Cercado_Valla", "COL_Baserri_Principal",
		"COL_Baserri_Este", "COL_Baserri_Sur",
		"COL_Puente_Principal_Deck", "COL_Puente_Principal_Barandal",
		"COL_Puente_Secundario_Deck", "COL_Puente_Secundario_Barandal",
		"COL_Muretes_Patio", "COL_Bosque_Terreno", "COL_Bosque_Arboles",
		"COL_Limites_Bosque",
	]
	_comprobar("19 colisiones COL_* generadas", colisiones.size() == 19,
		"encontradas=%d" % colisiones.size())
	var faltan := []
	for nombre in esperados:
		if not origenes.has(nombre):
			faltan.append(nombre)
	_comprobar("están todas las colisiones clave", faltan.is_empty(), str(faltan))

	# --- Puntos de ruta de Blender.
	var rutas: Dictionary = escena.get("puntos_ruta") as Dictionary
	_comprobar("15 marcadores RUTA_* recogidos", rutas.size() == 15,
		"encontrados=%d" % rutas.size())
	for nombre in ["RUTA_Bosque_Entrada", "RUTA_Bosque_Bifurcacion",
			"RUTA_Sendero_Norte", "RUTA_Claro_Bosque"]:
		_comprobar("%s llega al bosque este" % nombre, rutas.has(nombre))
	var claro: Vector3 = escena.call("punto_ruta", "RUTA_Claro_Bosque") as Vector3
	_comprobar("la ampliación llega al este del mapa (x > 100)", claro.x > 100.0,
		"x=%.2f" % claro.x)
	var inicio: Vector3 = escena.call("punto_ruta", "RUTA_Inicio") as Vector3
	_comprobar("RUTA_Inicio existe", inicio != Vector3.INF, str(inicio))
	_comprobar("héroe arranca en RUTA_Inicio",
		Vector2(heroe.global_position.x - inicio.x, heroe.global_position.z - inicio.z).length() < 0.25)
	heroe.set("control_habilitado", false)
	heroe.global_position = inicio + Vector3(0.0, 0.45, 0.0)
	heroe.velocity = Vector3.ZERO
	for i in 80:
		await physics_frame
	_comprobar("héroe se posa sobre el terreno (on_floor)", heroe.is_on_floor(),
		"pos=%s" % str(heroe.global_position))
	_comprobar("en reposo reproduce idle",
		anim == null or anim.current_animation == "idle",
		anim.current_animation if anim != null else "")

	var espacio: PhysicsDirectSpaceState3D = escena.get_world_3d().direct_space_state
	var rid_heroe := heroe.get_rid()

	# --- Rocas y afloramientos del bosque: cada pieza visible tiene COL_Rocas.
	var rocas: Array[MeshInstance3D] = []
	_buscar_mallas(mundo, "Roca_", rocas)
	_buscar_mallas(mundo, "Afloramiento_", rocas)
	_comprobar("58 rocas y afloramientos en el GLB", rocas.size() == 58,
		"encontradas=%d" % rocas.size())
	var rocas_sin_colision: Array[String] = []
	for malla_inst in rocas:
		var centro := _centro_vertices(malla_inst)
		var impacto := _rayo_suelo(espacio, centro.x, centro.z, rid_heroe)
		var origen := _origen(impacto.collider as Object) if not impacto.is_empty() else "sin impacto"
		if origen != "COL_Rocas" and origen != "COL_Rocas_Laderas":
			rocas_sin_colision.append("%s->%s" % [malla_inst.name, origen])
	_comprobar("todas las rocas tienen colisión", rocas_sin_colision.is_empty(),
		str(rocas_sin_colision))

	# --- Muretes del patio: cada tramo tiene colisión (el del lateral ya la comparte con la valla).
	var muretes: Array[MeshInstance3D] = []
	_buscar_mallas(mundo, "Murete_Patio", muretes)
	_comprobar("4 muretes del patio en el GLB", muretes.size() == 4,
		"encontrados=%d" % muretes.size())
	var muretes_sin_colision: Array[String] = []
	for malla_inst in muretes:
		var centro := _centro_vertices(malla_inst)
		var impacto := _rayo_suelo(espacio, centro.x, centro.z, rid_heroe)
		var origen := _origen(impacto.collider as Object) if not impacto.is_empty() else "sin impacto"
		if origen != "COL_Muretes_Patio" and origen != "COL_Cercado_Valla":
			muretes_sin_colision.append("%s->%s" % [malla_inst.name, origen])
	_comprobar("todos los muretes tienen colisión", muretes_sin_colision.is_empty(),
		str(muretes_sin_colision))

	# --- Tableros de los puentes: la superficie de colisión coincide con la
	# visible (antes estaban 0,22 m por debajo y los pies se hundían).
	for par in [["Puente_Principal_Tablero", "COL_Puente_Principal_Deck"],
			["Puente_Secundario_Tablero", "COL_Puente_Secundario_Deck"]]:
		var tablero := _buscar_malla(mundo, par[0])
		if tablero == null:
			_comprobar("tablero %s presente" % par[0], false)
			continue
		var cima := -INF
		var xc := 0.0
		var zc := 0.0
		var xf := tablero.global_transform
		var caras := tablero.mesh.get_faces()
		for i in range(0, caras.size(), 3):
			var v: Vector3 = xf * caras[i]
			if v.y > cima:
				cima = v.y
				xc = v.x
				zc = v.z
		var impacto := _rayo_suelo(espacio, xc, zc, rid_heroe)
		var origen := _origen(impacto.collider as Object) if not impacto.is_empty() else "sin impacto"
		var altura := (impacto.position as Vector3).y if not impacto.is_empty() else -INF
		_comprobar("%s alineado con el tablero visible" % par[1],
			origen == par[1] and absf(altura - cima) <= 0.03,
			"%s y=%.3f visible=%.3f" % [origen, altura, cima])

	for nombre_ruta in rutas:
		var nodo: Node3D = rutas[nombre_ruta] as Node3D
		var p := nodo.global_position
		var hit := _rayo_suelo(espacio, p.x, p.z, rid_heroe)
		if hit.is_empty():
			_comprobar("RUTA %s tiene suelo" % nombre_ruta, false, "sin impacto")
			continue
		var suelo: Vector3 = hit.position as Vector3
		var origen_suelo := _origen(hit.collider as Object)
		var suelo_valido := origen_suelo == "COL_Terreno" or origen_suelo == "COL_Bosque_Terreno" or origen_suelo.begins_with("COL_Puente_") and origen_suelo.ends_with("_Deck")
		_comprobar("RUTA %s sobre terreno o puente" % nombre_ruta, suelo_valido,
			"%s y=%.2f" % [origen_suelo, suelo.y])
		var obs := _obstaculos_esfera(espacio, suelo + Vector3(0.0, 0.9, 0.0), 0.30, rid_heroe)
		_comprobar("RUTA %s libre de obstáculos" % nombre_ruta, obs.is_empty(), str(obs))
		_comprobar("RUTA %s a ras de suelo" % nombre_ruta,
			absf(p.y - suelo.y) <= 0.45, "ruta=%.2f suelo=%.2f" % [p.y, suelo.y])

	# La única apertura nueva de COL_Limites conecta la salida existente con el
	# primer tramo del Bosque Este; el terreno sigue pisable en la costura.
	var costura := _rayo_suelo(espacio, 40.05, 2.2, rid_heroe)
	if not costura.is_empty():
		var piso_costura: Vector3 = costura.position as Vector3
		var bloqueos_costura := _obstaculos_esfera(
			espacio, piso_costura + Vector3(0.0, 0.75, 0.0), 0.35, rid_heroe)
		_comprobar("paso entre la salida este y el bosque transitable",
			bloqueos_costura.is_empty(), "%s" % str(bloqueos_costura))
	else:
		_comprobar("paso entre la salida este y el bosque transitable", false,
			"sin suelo en la costura")

	# --- Caminos: cada malla Camino_* tiene suelo debajo y la mayoría de sus
	# muestras están libres de obstáculos (los bordes pueden rozar barandales,
	# rocas o tapias, pero el trazado no está bloqueado).
	var caminos: Array[MeshInstance3D] = []
	_buscar_mallas(mundo, "Camino_", caminos)
	_comprobar("18 mallas de camino en el GLB", caminos.size() == 18,
		"encontradas=%d" % caminos.size())
	var total_muestras := 0
	var libres := 0
	var sin_suelo := 0
	var caminos_con_paso := 0
	for malla_inst in caminos:
		var malla := malla_inst.mesh
		if malla == null:
			continue
		var xf := malla_inst.global_transform
		var caras := malla.get_faces()
		var libres_camino := 0
		var idx := 0
		for i in range(0, caras.size(), 3):
			idx += 1
			if idx % 4 != 0:
				continue
			var centro: Vector3 = (xf * caras[i] + xf * caras[i + 1] + xf * caras[i + 2]) / 3.0
			var hit := _rayo_suelo(espacio, centro.x, centro.z, rid_heroe)
			if hit.is_empty():
				sin_suelo += 1
				continue
			var suelo: Vector3 = hit.position as Vector3
			var obs := _obstaculos_esfera(espacio, Vector3(centro.x, suelo.y + 0.75, centro.z), 0.35, rid_heroe)
			total_muestras += 1
			if obs.is_empty():
				libres += 1
				libres_camino += 1
		if libres_camino > 0:
			caminos_con_paso += 1
	_comprobar("todos los caminos tienen suelo debajo", sin_suelo == 0,
		"muestras sin suelo=%d" % sin_suelo)
	_comprobar("cada camino tiene al menos un tramo libre",
		caminos_con_paso == caminos.size(),
		"%d/%d" % [caminos_con_paso, caminos.size()])
	var proporcion := float(libres) / float(maxi(total_muestras, 1))
	_comprobar("muestras de camino libres >= 90%", proporcion >= 0.90,
		"%d/%d (%.1f%%)" % [libres, total_muestras, proporcion * 100.0])

	# --- Movimiento dentro del cercado vacío (interior despejado).
	var centro_cercado: Vector3 = escena.call("punto_ruta", "RUTA_Cercado_Centro") as Vector3
	heroe.global_position = centro_cercado + Vector3(0.0, 0.45, 0.0)
	heroe.velocity = Vector3.ZERO
	for i in 40:
		await physics_frame
	var pos_antes := heroe.global_position
	Input.action_release("ui_right")
	heroe.set("control_habilitado", true)
	Input.action_press("ui_right")
	await process_frame
	var anim_mov := ""
	for i in 30:
		await physics_frame
		if i == 15 and anim != null:
			anim_mov = anim.current_animation
	Input.action_release("ui_right")
	heroe.set("control_habilitado", false)
	for i in 24:
		await physics_frame
	var desplazado := Vector2(heroe.global_position.x - pos_antes.x, heroe.global_position.z - pos_antes.z).length()
	_comprobar("el héroe camina con la entrada y sigue en el suelo",
		desplazado > 0.3 and heroe.is_on_floor(), "desplazamiento=%.2f m" % desplazado)
	_comprobar("al moverse reproduce walk/run", anim_mov == "walk" or anim_mov == "run",
		anim_mov if anim_mov != "" else "ninguna")
	_comprobar("al parar vuelve a idle",
		anim == null or anim.current_animation == "idle",
		anim.current_animation if anim != null else "")

	# La cámara sigue al héroe tras moverlo.
	await process_frame
	var cam_offset := camara.global_position - heroe.global_position
	_comprobar("la cámara ortográfica sigue al héroe",
		absf(cam_offset.x - 22.0) < 4.0 and absf(cam_offset.z - 22.0) < 4.0,
		"offset=%s" % str(cam_offset))

	# Al salir se restaura la visibilidad previa del HUD global.
	escena.queue_free()
	await process_frame
	_comprobar("HUD global restaurado al salir del valle",
		estado == null or estado.visible)

	print("valle_p1: fallos=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _rayo_suelo(espacio: PhysicsDirectSpaceState3D, x: float, z: float, excluir: RID) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30.0, z), Vector3(x, -8.0, z))
	q.exclude = [excluir]
	q.collision_mask = 1
	return espacio.intersect_ray(q)


func _origen(col: Object) -> String:
	if col != null and col.has_meta("origen"):
		return String(col.get_meta("origen"))
	return str(col)


func _obstaculos_esfera(espacio: PhysicsDirectSpaceState3D, pos: Vector3, radio: float, excluir: RID) -> Array[String]:
	var esfera := SphereShape3D.new()
	esfera.radius = radio
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = esfera
	consulta.transform = Transform3D(Basis.IDENTITY, pos)
	consulta.collision_mask = 1
	consulta.exclude = [excluir]
	var resultados: Array[Dictionary] = espacio.intersect_shape(consulta, 64)
	var obstaculos: Array[String] = []
	for r in resultados:
		var origen := _origen(r.collider as Object)
		if origen == "COL_Terreno" or origen == "COL_Bosque_Terreno":
			continue
		if origen.begins_with("COL_Puente_") and origen.ends_with("_Deck"):
			continue
		obstaculos.append(origen)
	return obstaculos


func _buscar_animation_player(nodo: Node) -> AnimationPlayer:
	if nodo == null:
		return null
	if nodo is AnimationPlayer:
		return nodo as AnimationPlayer
	for hijo in nodo.get_children():
		var encontrado := _buscar_animation_player(hijo)
		if encontrado != null:
			return encontrado
	return null


func _buscar_mallas(nodo: Node, prefijo: String, salida: Array[MeshInstance3D]) -> void:
	if nodo is MeshInstance3D and String(nodo.name).begins_with(prefijo):
		salida.append(nodo as MeshInstance3D)
	for hijo in nodo.get_children():
		_buscar_mallas(hijo, prefijo, salida)


func _buscar_malla(nodo: Node, nombre: String) -> MeshInstance3D:
	if nodo is MeshInstance3D and String(nodo.name) == nombre:
		return nodo as MeshInstance3D
	for hijo in nodo.get_children():
		var encontrada := _buscar_malla(hijo, nombre)
		if encontrada != null:
			return encontrada
	return null


## Media de los vértices en mundo: queda dentro del casco convexo de la malla.
func _centro_vertices(malla_inst: MeshInstance3D) -> Vector3:
	if malla_inst.mesh == null:
		return malla_inst.global_position
	var caras := malla_inst.mesh.get_faces()
	if caras.is_empty():
		return malla_inst.global_position
	var suma := Vector3.ZERO
	var xf := malla_inst.global_transform
	for i in range(0, caras.size(), 3):
		suma += xf * caras[i]
	return suma / float(caras.size() / 3)
