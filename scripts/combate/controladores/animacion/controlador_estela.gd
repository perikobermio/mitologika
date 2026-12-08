class_name ControladorEstela3D
extends Node
## Estelas de los ataques. Genera abanicos procedurales para los tres golpes
## (horizontal, ascendente y descendente) y los revela con la ventana activa.
## No depende de que el modelo traiga una malla de estela.

const ESTELA_SHADER := preload("res://shaders/combate/estela.gdshader")
const ESTELA_LINGER := 0.22
const ESTELA_PIVOTE := Vector3(-0.24, 1.41, 0.02)
const ESTELA_RADIO_INT := 1.30
const ESTELA_RADIO_EXT := 2.10
const ESTELA_ARCOS := {
	"attack1": [20.0, 160.0],
	"attack2": [160.0, 20.0],
	"attack3": [200.0, 340.0],
}
const SEGMENTOS := 28

var _visual: Node3D
var _nodo: MeshInstance3D
var _mallas := {}
var _mat: ShaderMaterial
var _tw: Tween


func configurar(modelo: Node3D, visual: Node3D) -> void:
	_visual = visual
	# Si el modelo trae su propia estela, se oculta: usamos las procedurales.
	var nativa := modelo.find_child("Estela", true, false)
	if nativa:
		nativa.visible = false
	_mat = ShaderMaterial.new()
	_mat.shader = ESTELA_SHADER
	_mat.set_shader_parameter("progreso", 0.0)
	_mat.set_shader_parameter("cola", 0.72)
	_mat.set_shader_parameter("intensidad", 0.0)
	for nombre in ESTELA_ARCOS:
		_mallas[nombre] = _crear_malla_arco(nombre)
	_nodo = MeshInstance3D.new()
	_nodo.name = "EstelaAtaque"
	_nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nodo.material_override = _mat
	_nodo.visible = false
	_visual.add_child(_nodo)


func empezar(nombre: String) -> void:
	if _mat == null or _nodo == null:
		return
	_mat.set_shader_parameter("progreso", 0.0)
	_mat.set_shader_parameter("intensidad", 0.0)
	_nodo.mesh = _mallas.get(nombre, _mallas.get("attack1"))
	_nodo.visible = false


func actualizar(progreso: float, intensidad: float) -> void:
	if _mat == null or _nodo == null:
		return
	_mat.set_shader_parameter("progreso", clampf(progreso, 0.0, 1.0))
	_mat.set_shader_parameter("intensidad", clampf(intensidad, 0.0, 1.0))
	_nodo.visible = intensidad > 0.01


func soltar() -> void:
	if _mat == null or _nodo == null:
		return
	if _tw and _tw.is_valid():
		_tw.kill()
	var actual := float(_mat.get_shader_parameter("intensidad"))
	_tw = create_tween()
	_tw.tween_method(_poner_intensidad, actual, 0.0, ESTELA_LINGER)
	_tw.finished.connect(func():
		if _nodo:
			_nodo.visible = false)


func ocultar() -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	if _mat:
		_mat.set_shader_parameter("intensidad", 0.0)
	if _nodo:
		_nodo.visible = false


func _poner_intensidad(v: float) -> void:
	if _mat:
		_mat.set_shader_parameter("intensidad", v)


func _process(_delta: float) -> void:
	if _nodo == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		_nodo.global_rotation = Vector3(0.0, cam.global_rotation.y, 0.0)
	var yaw := (get_parent() as Node3D).rotation.y
	_nodo.scale.x = -1.0 if sin(yaw) < -0.03 else 1.0


func _crear_malla_arco(nombre: String) -> ArrayMesh:
	var arco: Array = ESTELA_ARCOS[nombre]
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colores := PackedColorArray()
	var indices := PackedInt32Array()
	var color := Color(0.62, 0.82, 1.0, 0.9)
	for i in SEGMENTOS + 1:
		var t := float(i) / float(SEGMENTOS)
		var ang := deg_to_rad(lerpf(float(arco[0]), float(arco[1]), t))
		var dir := Vector3(sin(ang), cos(ang), 0.0)
		for j in 2:
			var radio := ESTELA_RADIO_INT if j == 0 else ESTELA_RADIO_EXT
			vertices.append(ESTELA_PIVOTE + dir * radio)
			uvs.append(Vector2(t, 0.0 if j == 0 else 1.0))
			colores.append(color)
	for i in SEGMENTOS:
		var a := i * 2
		var b := a + 1
		var c := a + 2
		var d := a + 3
		indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colores
	arrays[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return malla
