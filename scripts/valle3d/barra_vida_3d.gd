extends Node3D
## Barra de vida billboard 3D sobre un enemigo del valle.
##
## Solo lee los valores que le pasa el enemigo (`fijar`); no decide combate.
## Se orienta sola hacia la cámara y se oculta cuando la vida está llena.

const ANCHO := 1.1
const ALTO := 0.1
const SEPARACION := 0.022
const COLOR_FONDO := Color(0.02, 0.02, 0.025, 0.78)
const COLOR_VIDA := Color("#C41F28")
const COLOR_PERDIDA := Color(0.35, 0.08, 0.08, 0.85)

var _fondo: MeshInstance3D
var _perdida: MeshInstance3D
var _relleno: MeshInstance3D
var _mat_fondo: StandardMaterial3D
var _mat_perdida: StandardMaterial3D
var _mat_vida: StandardMaterial3D
var _actual := 1.0
var _mostrar_perdida := 0.0
var _perdida_valor := 1.0
var _visible_t := 0.0


func _ready() -> void:
	_mat_fondo = _crear_material(COLOR_FONDO)
	_mat_perdida = _crear_material(COLOR_PERDIDA)
	_mat_vida = _crear_material(COLOR_VIDA)
	_fondo = _crear_quad("Fondo", _mat_fondo)
	_perdida = _crear_quad("Perdida", _mat_perdida)
	_relleno = _crear_quad("Vida", _mat_vida)
	visible = false


func _crear_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.no_depth_test = true
	return mat


func _crear_quad(nombre: String, material: Material) -> MeshInstance3D:
	var malla := MeshInstance3D.new()
	malla.name = nombre
	malla.mesh = ImmediateMesh.new()
	malla.material_override = material
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(malla)
	return malla


func _rect(malla: MeshInstance3D, x0: float, x1: float, y0: float, y1: float) -> void:
	var im := malla.mesh as ImmediateMesh
	im.clear_surfaces()
	if x1 <= x0 + 0.0001:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	im.surface_add_vertex(Vector3(x0, y0, 0.0))
	im.surface_add_vertex(Vector3(x1, y0, 0.0))
	im.surface_add_vertex(Vector3(x1, y1, 0.0))
	im.surface_add_vertex(Vector3(x0, y0, 0.0))
	im.surface_add_vertex(Vector3(x1, y1, 0.0))
	im.surface_add_vertex(Vector3(x0, y1, 0.0))
	im.surface_end()


func _redibujar() -> void:
	var x0 := -ANCHO * 0.5
	var y0 := ALTO * 0.5
	var y1 := y0 - ALTO
	_rect(_fondo, x0, x0 + ANCHO, y1, y0)
	_rect(_perdida, x0, x0 + ANCHO * clampf(_perdida_valor, 0.0, 1.0), y1, y0)
	_rect(_relleno, x0, x0 + ANCHO * clampf(_actual, 0.0, 1.0), y1, y0)


## Actualiza la vida. Si baja, la barra aparece unos segundos.
func fijar(actual: float, maxima: float) -> void:
	var nuevo := clampf(actual / maxf(maxima, 0.001), 0.0, 1.0)
	if nuevo < _actual - 0.001:
		_perdida_valor = maxf(_perdida_valor, _actual)
		_mostrar_perdida = 0.45
		_visible_t = 2.6
	elif nuevo >= 0.999:
		_visible_t = 0.0
		_perdida_valor = 1.0
	_actual = nuevo
	if nuevo >= 0.999:
		_perdida_valor = 1.0
	_redibujar()
	visible = _visible_t > 0.0 or nuevo < 0.999


func ocultar() -> void:
	_visible_t = 0.0
	visible = false


func _process(delta: float) -> void:
	if _visible_t > 0.0:
		_visible_t = maxf(_visible_t - delta, 0.0)
	if _mostrar_perdida > 0.0:
		_mostrar_perdida = maxf(_mostrar_perdida - delta, 0.0)
	else:
		_perdida_valor = move_toward(_perdida_valor, _actual, delta * 1.5)
		_redibujar()
	if _visible_t <= 0.0 and _actual >= 0.999:
		visible = false
	elif _visible_t > 0.0 or _actual < 0.999:
		visible = true
