extends SceneTree
## Asset de Arissa preparado para usarse más adelante.
##
## Comprueba que el pipeline Blender → GLB ha dejado un modelo importable por
## Godot: las cuatro mallas del personaje, el esqueleto Mixamo de 73 huesos,
## las texturas incrustadas y una altura coherente. Todavía no hay animaciones
## ni ficha de personaje: se prepararán cuando se vaya a usar.

const GLB := "res://assets/characters/arissa/arissa.glb"
const GENERADOR := "res://assets/characters/arissa/generar_arissa.py"
const FUENTE := "res://assets/source/Arissa.fbx"

var fallos := 0


func _initialize() -> void:
	_check(FileAccess.file_exists(GENERADOR),
		"existe el generador del modelo")
	_check(FileAccess.file_exists(FUENTE),
		"existe el FBX fuente (assets/source/Arissa.fbx)")
	_check(ResourceLoader.exists(GLB), "Godot importa arissa.glb")

	var escena := load(GLB) as PackedScene
	_check(escena != null, "el GLB carga como PackedScene")
	if escena == null:
		_finalizar()
		return

	var modelo: Node = escena.instantiate()
	root.add_child(modelo)
	await process_frame

	_check(modelo is Node3D, "la raíz del modelo es 3D")

	var esqueletos := modelo.find_children("*", "Skeleton3D", true, false)
	_check(esqueletos.size() == 1, "hay un único Skeleton3D")
	if esqueletos.size() == 1:
		var esqueleto := esqueletos[0] as Skeleton3D
		_check(esqueleto.get_bone_count() == 73,
			"el esqueleto Mixamo tiene 73 huesos (%d)"
			% esqueleto.get_bone_count())
		# Godot sanea los dos puntos del nombre Mixamo (`mixamorig:Hips` →
		# `mixamorig_Hips`), igual que en Brute y Warrok.
		_check(esqueleto.find_bone("mixamorig_Hips") >= 0,
			"el rig conserva los nombres mixamorig_*")
		_check(esqueleto.find_bone("mixamorig_Head") >= 0,
			"el rig tiene cabeza")

	var mallas := modelo.find_children("*", "MeshInstance3D", true, false)
	_check(mallas.size() == 4, "hay cuatro mallas (%d)" % mallas.size())
	var nombres := []
	var altura_min := INF
	var altura_max := -INF
	for nodo in mallas:
		var malla := nodo as MeshInstance3D
		if malla == null or malla.mesh == null:
			continue
		nombres.append(malla.name)
		var caja := malla.get_aabb()
		altura_min = minf(altura_min, caja.position.y)
		altura_max = maxf(altura_max, caja.end.y)
		_check(malla.mesh.get_surface_count() > 0,
			"%s tiene superficies" % malla.name)
		var material := malla.get_active_material(0)
		if material == null:
			material = malla.mesh.surface_get_material(0)
		_check(material is StandardMaterial3D,
			"%s tiene material importado" % malla.name)
		if material is StandardMaterial3D:
			_check(material.albedo_texture != null,
				"%s conserva su textura de color" % malla.name)

	for esperado in ["Body", "Cloak", "Skirt", "Weapons"]:
		var encontrada := false
		for nombre in nombres:
			if String(nombre).contains(esperado):
				encontrada = true
		_check(encontrada, "está la malla %s" % esperado)

	var altura := altura_max - altura_min
	_check(altura > 1.6 and altura < 2.0,
		"el personaje mide entre 1,6 y 2,0 m (%.2f)" % altura)

	var animadores := modelo.find_children("*", "AnimationPlayer", true, false)
	_check(animadores.is_empty(),
		"no hay AnimationPlayer: las animaciones se añadirán después")

	modelo.queue_free()
	await process_frame
	_finalizar()


func _finalizar() -> void:
	print("arissa_asset: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
