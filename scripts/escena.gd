extends Node2D
## Base de las escenas jugables: coloca al abade si viene de otra escena y
## difumina lo que lo tapa (nodos del grupo "ocluye"): abre en ello una
## ventana transparente alrededor del abade (scripts/ventana.gdshader).
##
## La ventana se aplica al edificio entero, no tira a tira, y solo empieza a
## abrirse cuando el abade está claramente detrás de su base: así no se
## transparentan edificios que quedan por detrás del héroe.

const VENTANA := preload("res://scripts/ventana.gdshader")
## Radio de la ventana (a escala 1 del abade).
const RADIO := Vector2(56, 72)
const VELOCIDAD := 6.0
## Caja del abade respecto a sus pies (origen).
const CAJA_ABADE := Rect2(-12, -46, 24, 44)

## Multiplica la opacidad de las sombras que proyectan las luces sobre el abade.
@export var intensidad_sombras := 1.0
## Píxeles (a escala 1) que el abade debe estar por detrás de la base del
## edificio antes de abrir la ventana. Evita transparencias prematuras.
@export var margen_oclusion := 12.0

# ---------------------------------------------------------------- Luna ----
## Luz de relleno fría que simula la luna sobre toda la escena. Las farolas y
## velas iluminan solo su radio; esto evita que un enemigo que queda entre dos
## farolas se pierda en negro sin aclarar la noche. Es una DirectionalLight2D:
## ilumina cualquier CanvasItem (incluidos los Sprite2D que salen del
## SubViewport de Cuerpo3D) y no tiene posición, así que vale para las tres
## escenas sin duplicar nodos en cada .tscn generado.
@export var luna_activa := true
## Fría pero poco saturada: blanco grisáceo azulado. Tiñe sin competir con el
## ámbar de las farolas.
@export var luna_color := Color(0.60, 0.66, 0.80)
## Presencia de la luna. Baja a propósito: la noche queda en penumbra y las
## farolas mandan en su charco; subirla lava el contraste del pixel art.
@export_range(0.0, 0.9, 0.01) var luna_energia := 0.26
## Dirección de la luz en grados (0 = cenital). -35 la trae desde arriba a la
## izquierda, como una luna alta en el noroeste.
@export_range(-180.0, 180.0, 1.0) var luna_angulo := -35.0
## Las sombras 2D necesitan LightOccluder2D; las casas son sprites, así que no
## aportan nada y encarecen el dibujado. Apagadas por defecto.
@export var luna_sombras := false

# --------------------------------------------------------------- Noche ----
## Recolorea en runtime el CanvasModulate de la escena (Noche/Penumbra) a una
## noche azul más profunda. Así la luna puede subir sin que el fondo se lave:
## el arte de base queda más oscuro y el relleno frío gana protagonismo. Es
## compatible con las tres escenas y no toca los .tscn generados.
@export var noche_ajustar := true
## Noche de referencia: gris azulado oscuro, sin la saturación del azul
## anterior. El conjunto queda en penumbra y las farolas cálidas destacan.
@export var noche_color := Color(0.24, 0.28, 0.38)

## Luminancia (Rec. 709) de `noche_color`. La luna solo aporta la diferencia
## que falta hasta el relleno; si una escena conserva una noche más clara
## (`noche_ajustar = false`), la luz se reduce sola para no lavar el contraste.
const NOCHE_REF := 0.2787

@onready var _abade: Node2D = $Mundo/Abade
var _imagenes := {}
## Luz de luna creada en runtime (null si `luna_activa` es false).
var luna: DirectionalLight2D


func _ready() -> void:
	_ajustar_noche()
	_crear_luna()
	if Viaje.llegada != Vector2.INF:
		_abade.global_position = Viaje.llegada
		_abade.mirar(Viaje.mirando)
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


## Recolorea el CanvasModulate de la escena (Noche en plaza/Nardiz, Penumbra en
## Santa Eufemia) para que la noche sea más azul y profunda. Es solo
## presentación: no cambia colisiones, Y-sort ni el orden de dibujado.
func _ajustar_noche() -> void:
	if not noche_ajustar:
		return
	for hijo in get_children():
		if hijo is CanvasModulate:
			hijo.color = noche_color


## Monta la luz de luna. Se llama una sola vez al entrar en escena y no crea
## nodos por golpe ni por frame. La luz vive en la raíz (mismo canvas que el
## mundo) para alcanzar a todos los personajes y al fondo, y se apaga con la
## escena.
func _crear_luna() -> void:
	if not luna_activa:
		return
	luna = DirectionalLight2D.new()
	luna.name = "Luna"
	luna.color = luna_color
	luna.energy = luna_energia * _factor_ambiente()
	luna.rotation_degrees = luna_angulo
	luna.shadow_enabled = luna_sombras
	add_child(luna)


## Cuánto relleno hace falta según lo clara que sea la luz ambiente de la
## escena. Sin CanvasModulate se asume la noche de referencia.
func _factor_ambiente() -> float:
	for hijo in get_children():
		if hijo is CanvasModulate:
			var c: Color = hijo.color
			var lum := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			return clampf((1.0 - lum) / (1.0 - NOCHE_REF), 0.0, 1.5)
	return 1.0


func _process(delta: float) -> void:
	var f := 1.0
	var factor = _abade.get("factor_perspectiva")
	if factor != null:
		f = clampf(float(factor), 0.1, 3.0)
	var caja := Rect2(_abade.global_position + CAJA_ABADE.position * f, CAJA_ABADE.size * f)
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


## ¿El sprite se dibuja delante del abade y tiene píxeles opacos encima de él?
## El margen exige que el abade esté claramente por detrás de la base.
func _tapa(spr: Sprite2D, caja: Rect2, margen: float) -> bool:
	if _abade.global_position.y + margen >= spr.global_position.y:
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
