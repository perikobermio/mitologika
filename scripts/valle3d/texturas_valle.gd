class_name TexturasValle
extends RefCounted
## Aplica texturas genéricas CC0 (Poly Haven) a los materiales del valle P1.
##
## Las mallas del GLB no traen UVs, así que cada material usa proyección
## triplanar en espacio de mundo: la textura se repite cada `1 / escala`
## metros sin depender del giro ni de la escala de cada objeto. Las imágenes
## están preajustadas a la paleta original de cada material (mismo color
## medio, contraste reducido para conservar el look low-poly), por lo que el
## tinte del material queda en blanco y la iluminación del valle no cambia.
##
## Solo se sustituyen las superficies cuyo material importado coincide con
## una clave de `MATERIALES`; el resto (agua, ventanas, follaje, colisiones)
## conserva su material original.

const RUTA := "res://assets/scenes/valle_p1/texturas/"
const SHADER_VIENTO := preload("res://scripts/valle3d/bosque_viento.gdshader")

## material del GLB -> difusa, normal, escala triplanar (1/metros) e intensidad
## moderada de relieve.
const MATERIALES := {
	"Prado musgo": {"archivo": "prado_musgo.jpg", "normal": "normal_grass_ground.png", "escala": 0.22, "relieve": 0.18},
	"Prado seco": {"archivo": "prado_seco.jpg", "normal": "normal_leafy_grass.png", "escala": 0.22, "relieve": 0.16},
	"Camino de tierra apisonada": {"archivo": "camino_tierra.jpg", "normal": "normal_dirt_floor.png", "escala": 0.38, "relieve": 0.20},
	"Tierra ocre": {"archivo": "tierra_ocre.jpg", "normal": "normal_dirt_floor.png", "escala": 0.40, "relieve": 0.16},
	"Era empedrada": {"archivo": "era_empedrada.jpg", "normal": "normal_cobblestone_floor_08.png", "escala": 0.50, "relieve": 0.28},
	"Piedra caliza gris": {"archivo": "piedra_caliza.jpg", "normal": "normal_rock_ground_02.png", "escala": 0.45, "relieve": 0.22},
	"Piedra oscura": {"archivo": "piedra_oscura.jpg", "normal": "normal_rock_ground_02.png", "escala": 0.50, "relieve": 0.20},
	"Ladera pizarra": {"archivo": "ladera_pizarra.jpg", "normal": "normal_rock_ground_02.png", "escala": 0.15, "relieve": 0.14},
	"Roca gris musgo": {"archivo": "roca_musgo.jpg", "normal": "normal_mossy_rock.png", "escala": 0.22, "relieve": 0.20},
	"Roca clara": {"archivo": "roca_clara.jpg", "normal": "normal_rock_face.png", "escala": 0.35, "relieve": 0.20},
	"Teja rojiza envejecida": {"archivo": "teja_rojiza.jpg", "normal": "normal_clay_roof_tiles_02.png", "escala": 0.55, "relieve": 0.26},
	"Madera castaña": {"archivo": "madera_castana.jpg", "normal": "normal_wood_planks.png", "escala": 0.80, "relieve": 0.16},
	"Madera gastada": {"archivo": "madera_gastada.jpg", "normal": "normal_rough_wood.png", "escala": 0.65, "relieve": 0.20},
	"Tronco": {"archivo": "tronco.jpg", "normal": "normal_pine_bark.png", "escala": 0.90, "relieve": 0.22},
	"Puerta oscura": {"archivo": "puerta_oscura.jpg", "normal": "normal_dark_wooden_planks.png", "escala": 0.80, "relieve": 0.14},
	"Prado bosque": {"archivo": "prado_musgo.jpg", "normal": "normal_grass_ground.png", "escala": 0.22, "relieve": 0.14, "tinte": Color(0.76, 0.82, 0.72), "emision": Color(0.12, 0.17, 0.10), "energia_emision": 1.0},
	"Follaje bosque": {"archivo": "prado_seco.jpg", "normal": "normal_leafy_grass.png", "escala": 0.58, "relieve": 0.12, "tinte": Color(0.48, 0.56, 0.46), "viento": true},
}


## Recorre `mundo` y aplica las texturas. Devuelve el número de superficies
## texturizadas (útil para tests).
static func aplicar(mundo: Node3D) -> int:
	var cache := {}
	return _aplicar_recursivo(mundo, cache)


static func _aplicar_recursivo(nodo: Node, cache: Dictionary) -> int:
	var aplicados := 0
	if nodo is MeshInstance3D:
		aplicados += _aplicar_malla(nodo as MeshInstance3D, cache)
	for hijo in nodo.get_children():
		aplicados += _aplicar_recursivo(hijo, cache)
	return aplicados


static func _aplicar_malla(malla_inst: MeshInstance3D, cache: Dictionary) -> int:
	if malla_inst.mesh == null or not malla_inst.visible:
		return 0
	var aplicados := 0
	for i in malla_inst.mesh.get_surface_count():
		var original := malla_inst.get_active_material(i)
		if original == null:
			continue
		var nombre := String(original.resource_name)
		if not MATERIALES.has(nombre):
			continue
		if not cache.has(nombre):
			cache[nombre] = _crear_material(nombre)
		var material: Material = cache[nombre]
		if material != null:
			malla_inst.set_surface_override_material(i, material)
			aplicados += 1
	return aplicados


static func _crear_material(nombre: String) -> Material:
	var datos: Dictionary = MATERIALES[nombre]
	var ruta := RUTA + String(datos["archivo"])
	var ruta_normal := RUTA + String(datos["normal"])
	if not ResourceLoader.exists(ruta) or not ResourceLoader.exists(ruta_normal):
		return null
	var textura := load(ruta) as Texture2D
	var normal := load(ruta_normal) as Texture2D
	if textura == null or normal == null:
		return null
	if bool(datos.get("viento", false)):
		return _crear_material_viento(nombre, datos, textura, normal)
	var material := StandardMaterial3D.new()
	material.resource_name = nombre
	material.albedo_texture = textura
	material.albedo_color = datos.get("tinte", Color.WHITE)
	material.normal_enabled = true
	material.normal_texture = normal
	material.normal_scale = float(datos["relieve"])
	if datos.has("emision"):
		material.emission_enabled = true
		material.emission = datos["emision"]
		material.emission_energy_multiplier = float(datos.get("energia_emision", 1.0))
	material.roughness = 0.88
	material.metallic = 0.0
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * float(datos["escala"])
	material.uv1_triplanar_sharpness = 4.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


static func _crear_material_viento(
	nombre: String, datos: Dictionary, textura: Texture2D, normal: Texture2D
) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = nombre
	material.shader = SHADER_VIENTO
	material.set_shader_parameter("albedo_texture", textura)
	material.set_shader_parameter("normal_texture", normal)
	material.set_shader_parameter("tint", datos.get("tinte", Color.WHITE))
	material.set_shader_parameter("texture_scale", float(datos["escala"]))
	material.set_shader_parameter("normal_strength", float(datos["relieve"]))
	return material
