extends SceneTree
## Estelas de viento de los ataques del héroe Brute. El GLB no trae la malla
## `Estela` del pastor, así que `cuerpo_3d.gd` crea abanicos procedurales para
## attack, attack2, attack3 y attack3_simple. Comprueba que existe malla +
## material, que son anchos (no líneas finas) y que se encienden durante la
## fase de golpe.

var fallos := 0
var heroe: Node
var cuerpo
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node_or_null("Mundo/Warrok2")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(3000, 3000)
	estado = root.get_node("Estado")
	heroe.global_position = Vector2(600, 420)
	cuerpo = heroe.get("_cuerpo")

	_check(cuerpo.get("_estela") == null,
		"el Brute no trae la malla Estela del modelo antiguo")
	var material: ShaderMaterial = cuerpo.get("_estela_mat")
	_check(material != null, "hay material de estela procedural")
	if material:
		_check(material.shader != null and material.shader.resource_path.ends_with("viento.gdshader"),
			"el material procedural usa viento.gdshader")
		var interior: Color = material.get_shader_parameter("color_interior")
		_check(interior.a >= 0.7, "la cinta es visible (alfa centro %.2f)" % interior.a)

	var constantes: Dictionary = load("res://scripts/efectos/estela_viento.gd").get_script_constant_map()
	var ancho := float(constantes.get("ANCHO", 0.0))
	_check(ancho > 0.8, "la cinta de viento tiene anchura > 0,8 m (%.2f m)" % ancho)
	_check(float(constantes.get("COLA", 0.0)) >= 0.7,
		"la cola del viento es amplia (%.2f)" % float(constantes.get("COLA", 0.0)))

	await _probar_ataque(1, "attack")
	await _probar_ataque(2, "attack2")
	await _probar_ataque(3, "attack3")
	var combo: DefinicionCombo = heroe.definicion.combo_por_defecto()
	if combo and combo.ataque_corto:
		await _probar_ataque(3, "attack3_simple", combo.ataque_corto)

	print("estelas_brute: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_ataque(indice: int, nombre: String,
		def_forzada: DefinicionAtaque = null) -> void:
	var mallas: Dictionary = cuerpo.get("_estela_verts")
	_check(mallas.has(nombre), "%s tiene malla de viento" % nombre)
	if not mallas.has(nombre):
		return
	var malla: ArrayMesh = mallas[nombre]
	_check(malla != null and malla.get_surface_count() > 0,
		"%s: la malla tiene superficie" % nombre)
	if malla == null:
		return
	var aabb: AABB = malla.get_aabb()
	# La cinta cubre solo el tramo de golpe (del contacto al final del barrido):
	# en los golpes cortos es más pequeña, pero nunca una línea degenerada.
	_check(maxf(aabb.size.x, aabb.size.y) > 0.15,
		"%s: el arco es ancho (%.2f x %.2f m)" % [nombre, aabb.size.x, aabb.size.y])
	var arrays := malla.surface_get_arrays(0)
	var vertices: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	_check(vertices >= 24, "%s: la cinta tiene suficientes segmentos (%d vértices)" % [nombre, vertices])

	# Empezar el golpe desde neutral y con stamina llena.
	estado.stamina = estado.stamina_max
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.animacion.poner("idle")
	await create_timer(0.12).timeout
	var ok: bool
	if def_forzada:
		ok = heroe.combate.empezar_ataque_def(def_forzada, indice)
	else:
		ok = heroe.combate.empezar_ataque(indice)
	_check(ok, "%s arranca" % nombre)
	if not ok:
		return
	var def: DefinicionAtaque = heroe.combate.ataque_def
	var carga := def.anticipacion_efectiva()
	# Al principio de la carga (el backswing) no debe haber estela.
	await create_timer(maxf(carga * 0.2, 0.02)).timeout
	var material: ShaderMaterial = cuerpo.get("_estela_mat")
	if material:
		var en_carga := float(material.get_shader_parameter("intensidad"))
		_check(en_carga < 0.01, "%s: sin estela en el backswing (%.2f)" % [nombre, en_carga])
	# La estela se revela al entrar en el tramo de golpe (tras la anticipación).
	await create_timer(carga * 0.8 + 0.035).timeout
	var actual: MeshInstance3D = cuerpo.get("_estela_actual")
	_check(actual != null, "%s: _estela_actual no es null" % nombre)
	_check(actual != null and actual.visible, "%s: la estela se ve durante el golpe" % nombre)
	_check(actual != null and actual.mesh == malla,
		"%s: la estela usa su propia malla de arco" % nombre)
	if material:
		var intensidad: float = float(material.get_shader_parameter("intensidad"))
		_check(intensidad > 0.0, "%s: la intensidad está encendida (%.2f)" % [nombre, intensidad])

	# Cerrada la ventana de golpe, la estela no debe quedarse en el reposo. Se
	# espera a que el ataque termine del todo: durante la recuperación la cinta
	# aún puede estar apagándose.
	await create_timer(maxf(def.duracion_total() - (carga + def.activo_efectivo()), 0.1) + 0.06).timeout
	if material:
		var en_reposo: float = float(material.get_shader_parameter("intensidad"))
		_check(en_reposo < 0.01, "%s: sin estela en el reposo (%.2f)" % [nombre, en_reposo])

	# Dejar terminar el ataque antes de la siguiente prueba.
	await create_timer(maxf(def.duracion_total(), 0.2)).timeout
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.animacion.poner("idle")
	await create_timer(0.12).timeout


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
