extends Node2D
## Base de las escenas jugables: coloca al artzai si viene de otra escena y
## difumina lo que lo tapa (nodos del grupo "ocluye"): abre en ello una
## ventana transparente alrededor del artzai (scripts/ventana.gdshader).
##
## La ventana se aplica al edificio entero, no tira a tira, y solo empieza a
## abrirse cuando el artzai está claramente detrás de su base: así no se
## transparentan edificios que quedan por detrás del héroe.

const VENTANA := preload("res://scripts/ventana.gdshader")
## Radio de la ventana (a escala 1 del artzai).
const RADIO := Vector2(56, 72)
const VELOCIDAD := 6.0
## Caja del artzai respecto a sus pies (origen).
const CAJA_ARTZAI := Rect2(-12, -46, 24, 44)

## Multiplica la opacidad de las sombras que proyectan las luces sobre el artzai.
@export var intensidad_sombras := 1.0
## Píxeles (a escala 1) que el artzai debe estar por detrás de la base del
## edificio antes de abrir la ventana. Evita transparencias prematuras.
@export var margen_oclusion := 12.0

@onready var _artzai: Node2D = $Mundo/Artzai
var _imagenes := {}


func _ready() -> void:
	if Viaje.llegada != Vector2.INF:
		_artzai.global_position = Viaje.llegada
		_artzai.mirar(Viaje.mirando)
		Viaje.llegada = Vector2.INF
	for nodo in get_tree().get_nodes_in_group("ocluye"):
		if nodo.material != null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = VENTANA
		nodo.material = mat
		for hijo in nodo.get_children():
			if hijo is CanvasItem and hijo.material == null:
				hijo.use_parent_material = true


func _process(delta: float) -> void:
	var f := 1.0
	var factor = _artzai.get("factor_perspectiva")
	if factor != null:
		f = clampf(float(factor), 0.1, 3.0)
	var caja := Rect2(_artzai.global_position + CAJA_ARTZAI.position * f, CAJA_ARTZAI.size * f)
	var margen := margen_oclusion * f
	for nodo in get_tree().get_nodes_in_group("ocluye"):
		var detras := false
		if nodo is Sprite2D:
			detras = _tapa(nodo, caja, margen)
		else:
			for hijo in nodo.get_children():
				if hijo is Sprite2D and _tapa(hijo, caja, margen):
					detras = true
					break
		var mat := nodo.material as ShaderMaterial
		if mat == null:
			continue
		var v = mat.get_shader_parameter("fuerza")
		var fuerza: float = v if v != null else 0.0
		fuerza = move_toward(fuerza, 1.0 if detras else 0.0, VELOCIDAD * delta)
		mat.set_shader_parameter("fuerza", fuerza)
		mat.set_shader_parameter("centro", caja.get_center())
		mat.set_shader_parameter("radio", RADIO * f)


## ¿El sprite se dibuja delante del artzai y tiene píxeles opacos encima de él?
## El margen exige que el artzai esté claramente por detrás de la base.
func _tapa(spr: Sprite2D, caja: Rect2, margen: float) -> bool:
	if _artzai.global_position.y + margen >= spr.global_position.y:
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
