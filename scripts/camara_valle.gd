extends Camera3D
## Cámara ortográfica isométrica que sigue al héroe con suavizado.

@export var desplazamiento := Vector3(22.0, 22.0, 22.0)
@export var tamano_ortografico := 26.0
@export var suavizado := 5.0

var _objetivo: Node3D
var _pos := Vector3.ZERO


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = tamano_ortografico
	near = 0.1
	far = 200.0


func seguir(nodo: Node3D) -> void:
	_objetivo = nodo
	if nodo != null:
		_pos = nodo.global_position
		_colocar()


func _process(delta: float) -> void:
	if _objetivo == null or not is_instance_valid(_objetivo):
		return
	_pos = _pos.lerp(_objetivo.global_position, clampf(suavizado * delta, 0.0, 1.0))
	_colocar()


func _colocar() -> void:
	global_position = _pos + desplazamiento
	look_at(_pos + Vector3(0.0, 0.9, 0.0), Vector3.UP)
