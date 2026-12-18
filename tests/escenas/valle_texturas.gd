extends SceneTree
## El valle aplica texturas genéricas a los materiales del GLB (sin UVs) con
## proyección triplanar en espacio de mundo, conservando el resto de materiales.

var fallos := 0
var vistos := {}
var normales_vistas := {}


func _initialize() -> void:
	var escena: Node3D = load("res://scenes/valle_p1.tscn").instantiate() as Node3D
	root.add_child(escena)
	await process_frame
	await process_frame

	var mundo := escena.get_node_or_null("Mundo") as Node3D
	_check(mundo != null, "Mundo presente")
	if mundo == null:
		quit(1)
		return

	var total := _revisar(mundo)
	_check(total >= 400, "superficies texturizadas en el mundo (%d)" % total)

	var esperados := [
		"Prado musgo", "Prado seco", "Camino de tierra apisonada", "Tierra ocre",
		"Era empedrada", "Piedra caliza gris", "Piedra oscura", "Ladera pizarra",
		"Roca gris musgo", "Roca clara", "Teja rojiza envejecida",
		"Madera castaña", "Madera gastada", "Tronco", "Puerta oscura", "Prado bosque",
	]
	for nombre in esperados:
		_check(vistos.has(nombre), "material texturizado: %s" % nombre)

	# Cada capa de textura debe existir y usar triplanar en mundo.
	var catalogo: Dictionary = load("res://scripts/valle3d/texturas_valle.gd").MATERIALES
	for nombre in catalogo:
		var ruta := "res://assets/scenes/valle_p1/texturas/" + String(catalogo[nombre]["archivo"])
		_check(ResourceLoader.exists(ruta), "archivo de textura presente: %s" % ruta)
		var ruta_normal := "res://assets/scenes/valle_p1/texturas/" + String(catalogo[nombre]["normal"])
		_check(ResourceLoader.exists(ruta_normal), "mapa normal presente: %s" % ruta_normal)
		var normal := load(ruta_normal) as Texture2D
		_check(normal != null and normal.get_width() == 512 and normal.get_height() == 512,
			"mapa normal optimizado a 512: %s" % nombre)

	# El agua y el follaje conservan su aspecto plano original.
	_check(not vistos.has("Agua azul pizarra"), "el agua no recibe textura")
	_check(not vistos.has("Follaje oliva"), "el follaje no recibe textura")
	_check(_hay_shader_viento(mundo), "el follaje del Bosque Este tiene shader de viento")
	_check(_material_emite(mundo, "Prado bosque"), "el suelo del bosque conserva lectura en sombra")

	escena.queue_free()
	await process_frame
	print("valle_texturas: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _revisar(nodo: Node) -> int:
	var total := 0
	if nodo is MeshInstance3D and nodo.mesh != null and nodo.visible:
		var malla := nodo as MeshInstance3D
		for i in malla.mesh.get_surface_count():
			var mat := malla.get_active_material(i)
			if mat is StandardMaterial3D:
				var std := mat as StandardMaterial3D
				if std.albedo_texture != null and std.uv1_world_triplanar:
					vistos[String(std.resource_name)] = true
					if not normales_vistas.has(std.resource_name):
						normales_vistas[std.resource_name] = true
						_check(std.normal_enabled and std.normal_texture != null,
							"relieve normal aplicado: %s" % std.resource_name)
						_check(std.normal_scale > 0.0 and std.normal_scale <= 0.30,
							"intensidad de relieve moderada: %s" % std.resource_name)
						_check(std.roughness >= 0.85,
							"acabado mate conservado: %s" % std.resource_name)
					total += 1
	for hijo in nodo.get_children():
		total += _revisar(hijo)
	return total


func _hay_shader_viento(nodo: Node) -> bool:
	if nodo is MeshInstance3D and nodo.mesh != null:
		var malla := nodo as MeshInstance3D
		for i in malla.mesh.get_surface_count():
			var material := malla.get_active_material(i)
			if material is ShaderMaterial and material.resource_name == "Follaje bosque":
				return material.shader == load("res://scripts/valle3d/bosque_viento.gdshader")
	for hijo in nodo.get_children():
		if _hay_shader_viento(hijo):
			return true
	return false


func _material_emite(nodo: Node, nombre: String) -> bool:
	if nodo is MeshInstance3D and nodo.mesh != null:
		var malla := nodo as MeshInstance3D
		for i in malla.mesh.get_surface_count():
			var material := malla.get_active_material(i)
			if material is StandardMaterial3D and material.resource_name == nombre:
				return material.emission_enabled
	for hijo in nodo.get_children():
		if _material_emite(hijo, nombre):
			return true
	return false


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
