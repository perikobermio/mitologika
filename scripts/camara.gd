class_name Camara
extends Camera2D
## Cámara isométrica estable (roadmap, fase 1.5).
##
## - Ángulo y zoom fijos: nunca gira ni se inclina, así los controles relativos
##   a cámara (fase 1.1) siempre significan lo mismo.
## - Límites = el fondo del escenario (nodo "Fondo"): nunca enseña nada fuera.
## - Si el escenario cabe en pantalla (todos los actuales), se queda quieta y
##   centrada. Si es más grande, sigue al héroe con suavizado y una zona muerta,
##   sin salirse de los límites.
## - Siempre en píxeles enteros, para que el pixel art no se emborrone.
## - Temblor (`sacudir`) como efecto puntual que vuelve exactamente a su sitio.
##
## La monta el Jugador al entrar en escena (`asegurar`) si la escena no trae
## ya otra cámara activa.

## Cuánto se puede alejar el héroe del centro (fracción de media pantalla)
## antes de que la cámara empiece a seguirlo.
@export_range(0.0, 1.0) var zona_muerta := 0.15
## Rapidez del seguimiento (mayor = sigue más pegado).
@export var suavizado := 6.0
## Cada cuánto cambia el desvío del temblor (s).
const PASO_TEMBLOR := 0.035

## Rectángulo del escenario en coordenadas del mundo.
var limites := Rect2()
## Posición sin temblor (con decimales; la cámara usa su redondeo).
var _base := Vector2.ZERO
var _seguido: Node2D
var _fuerza := 0.0
var _duracion := 0.0
var _t_temblor := 0.0
var _t_paso := 0.0


## Pone una Camara en la escena actual si no hay ya una cámara activa (los
## tests y escenas especiales pueden traer la suya).
static func asegurar(seguido: Node2D) -> Camara:
	var vp := seguido.get_viewport()
	var actual := vp.get_camera_2d()
	if actual is Camara:
		(actual as Camara).seguir(seguido)
		return actual
	if actual != null:
		return null
	var raiz: Node = seguido.get_tree().current_scene
	if raiz == null:
		raiz = seguido.get_tree().root
	var cam := Camara.new()
	cam.name = "Camara"
	raiz.add_child(cam)
	cam.seguir(seguido)
	cam.make_current()
	return cam


## La Camara activa del viewport de `nodo` (o null).
static func de(nodo: Node) -> Camara:
	var actual := nodo.get_viewport().get_camera_2d()
	return actual as Camara


## Pide un temblor a la cámara activa (si es una Camara).
static func sacudir_en(nodo: Node, fuerza := 9.0, duracion := 0.32) -> void:
	var cam := de(nodo)
	if cam:
		cam.sacudir(fuerza, duracion)


func _ready() -> void:
	ignore_rotation = true
	rotation = 0.0
	zoom = Vector2.ONE
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	position_smoothing_enabled = false   # el suavizado es propio (en enteros)
	limites = _calcular_limites()
	_base = _encuadre(_base if _seguido == null else _seguido.global_position)
	if _seguido == null and _cabe_en_pantalla():
		_base = limites.get_center()
	position = _base.round()


## Sigue a este nodo (normalmente el héroe).
func seguir(nodo: Node2D) -> void:
	_seguido = nodo
	if is_inside_tree():
		_base = _encuadre(nodo.global_position)
		position = _base.round()


## Temblor de `fuerza` píxeles que se apaga en `duracion` segundos.
func sacudir(fuerza := 9.0, duracion := 0.32) -> void:
	_fuerza = fuerza
	_duracion = maxf(duracion, 0.001)
	_t_temblor = _duracion
	_t_paso = 0.0


func _process(delta: float) -> void:
	if _seguido != null and is_instance_valid(_seguido):
		var deseada := _encuadre(_destino(_seguido.global_position))
		_base = _base.lerp(deseada, 1.0 - exp(-suavizado * delta))
		if _base.distance_to(deseada) < 0.5:
			_base = deseada
	position = _base.round()
	_actualizar_temblor(delta)


## Punto al que debe ir el centro de la cámara: solo se mueve cuando el héroe
## sale de la zona muerta alrededor del centro actual.
func _destino(objetivo: Vector2) -> Vector2:
	var margen := _medio_visible() * zona_muerta
	var d := objetivo - _base
	var destino := _base
	if absf(d.x) > margen.x:
		destino.x = objetivo.x - signf(d.x) * margen.x
	if absf(d.y) > margen.y:
		destino.y = objetivo.y - signf(d.y) * margen.y
	return destino


## Ajusta un centro de cámara para que la vista no salga del escenario; en un
## eje donde el escenario cabe entero, la deja centrada.
func _encuadre(centro: Vector2) -> Vector2:
	var medio := _medio_visible()
	var r := limites
	var c := centro
	if r.size.x <= medio.x * 2.0:
		c.x = r.get_center().x
	else:
		c.x = clampf(c.x, r.position.x + medio.x, r.end.x - medio.x)
	if r.size.y <= medio.y * 2.0:
		c.y = r.get_center().y
	else:
		c.y = clampf(c.y, r.position.y + medio.y, r.end.y - medio.y)
	return c


func _cabe_en_pantalla() -> bool:
	var medio := _medio_visible()
	return limites.size.x <= medio.x * 2.0 and limites.size.y <= medio.y * 2.0


func _medio_visible() -> Vector2:
	return get_viewport_rect().size / zoom * 0.5


## El fondo del escenario (Sprite2D "Fondo") o, si no hay, la pantalla.
func _calcular_limites() -> Rect2:
	var raiz: Node = get_parent()
	var fondo := raiz.get_node_or_null("Fondo") as Sprite2D if raiz else null
	if fondo and fondo.texture:
		var tam := fondo.texture.get_size() * fondo.global_scale
		var origen := fondo.global_position
		if fondo.centered:
			origen -= tam * 0.5
		return Rect2(origen, tam)
	return Rect2(Vector2.ZERO, get_viewport_rect().size)


## Desvío en píxeles enteros que se apaga; al acabar vuelve exactamente a 0.
func _actualizar_temblor(delta: float) -> void:
	if _t_temblor <= 0.0:
		offset = Vector2.ZERO
		return
	_t_temblor = maxf(_t_temblor - delta, 0.0)
	_t_paso -= delta
	if _t_temblor == 0.0:
		offset = Vector2.ZERO
		return
	if _t_paso <= 0.0:
		_t_paso = PASO_TEMBLOR
		var f := _fuerza * (_t_temblor / _duracion)
		offset = (Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * f).round()
