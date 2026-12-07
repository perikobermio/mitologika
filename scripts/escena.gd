extends Node2D
## Base de las escenas jugables: coloca al abade si viene de otra escena y
## difumina lo que lo tapa (nodos del grupo "ocluye"). La transparencia se
## aplica por tira de sprite, no por edificio entero: solo se abre la parte
## que realmente cubre al abade, y nunca si el abade está delante del edificio.

const VENTANA := preload("res://scripts/ventana.gdshader")
## Radio de la ventana (a escala 1 del abade).
const RADIO := Vector2(56, 72)
const VELOCIDAD := 6.0
## Caja del abade respecto a sus pies (origen).
const CAJA_ABADE := Rect2(-12, -46, 24, 44)

## Multiplica la opacidad de las sombras que proyectan las luces sobre el abade.
@export var intensidad_sombras := 1.0

@onready var _abade: Node2D = $Mundo/Abade
var _imagenes := {}
## Todas las tiras de sprites que pueden ocultar al abade.
var _tiras: Array[Sprite2D] = []


func _ready() -> void:
	if Viaje.llegada != Vector2.INF:
		_abade.global_position = Viaje.llegada
		_abade.mirar(Viaje.mirando)
		Viaje.llegada = Vector2.INF
	for nodo in get_tree().get_nodes_in_group("ocluye"):
		if nodo is Sprite2D:
			_preparar_tira(nodo)
		else:
			for hijo in nodo.get_children():
				if hijo is Sprite2D:
					_preparar_tira(hijo)


func _preparar_tira(spr: Sprite2D) -> void:
	if _tiras.has(spr):
		return
	var mat := spr.material as ShaderMaterial
	if mat == null or mat.shader != VENTANA:
		mat = ShaderMaterial.new()
		mat.shader = VENTANA
		spr.material = mat
	mat.set_shader_parameter("fuerza", 0.0)
	spr.use_parent_material = false
	_tiras.append(spr)


func _process(delta: float) -> void:
	var f := 1.0
	var factor = _abade.get("factor_perspectiva")
	if factor != null:
		f = clampf(float(factor), 0.1, 3.0)
	var caja := Rect2(_abade.global_position + CAJA_ABADE.position * f, CAJA_ABADE.size * f)
	for spr in _tiras:
		if not is_instance_valid(spr) or not spr.is_visible_in_tree():
			continue
		var mat := spr.material as ShaderMaterial
		if mat == null:
			continue
		var detras := _tapa(spr, caja)
		var v = mat.get_shader_parameter("fuerza")
		var fuerza: float = v if v != null else 0.0
		if not detras and fuerza <= 0.0:
			continue
		fuerza = move_toward(fuerza, 1.0 if detras else 0.0, VELOCIDAD * delta)
		mat.set_shader_parameter("fuerza", fuerza)
		mat.set_shader_parameter("centro", caja.get_center())
		mat.set_shader_parameter("radio", RADIO * f)


## ¿Esta tira se dibuja delante del abade y tiene píxeles opacos encima de él?
func _tapa(spr: Sprite2D, caja: Rect2) -> bool:
	if _abade.global_position.y >= spr.global_position.y:
		return false
	var xf := spr.get_global_transform()
	if not (xf * spr.get_rect()).intersects(caja):
		return false
	var img := _imagen(spr)
	var base := spr.region_rect.position if spr.region_enabled else Vector2.ZERO
	var inv := xf.affine_inverse()
	for fx in [0.15, 0.5, 0.85]:
		for fy in [0.1, 0.35, 0.6, 0.85]:
			var p: Vector2 = inv * (caja.position + caja.size * Vector2(fx, fy)) - spr.offset
			var r := spr.get_rect().size
			if p.x < 0 or p.y < 0 or p.x >= r.x or p.y >= r.y:
				continue
			if img.get_pixelv(Vector2i(base + p)).a > 0.5:
				return true
	return false


func _imagen(spr: Sprite2D) -> Image:
	var tex := spr.texture
	if not _imagenes.has(tex):
		_imagenes[tex] = tex.get_image()
	return _imagenes[tex]
