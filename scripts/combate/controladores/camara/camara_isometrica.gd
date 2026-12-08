extends Camera3D
## Cámara isométrica estable: mantiene un ángulo fijo, sigue al jugador con
## suavizado y permite pequeñas sacudidas al conectar golpes.

@export var objetivo_path: NodePath
@export var offset := Vector3(9.0, 11.0, 9.0)
@export var suavizado := 6.0
@export var tamano := 11.0
## Si es false, la cámara queda fija mirando a `centro` (plaza 2D).
@export var seguir := true
@export var centro := Vector3.ZERO

var _objetivo: Node3D
var _sacudida := 0.0


func _ready() -> void:
	add_to_group("camara")
	projection = PROJECTION_ORTHOGONAL
	size = tamano
	if objetivo_path != NodePath():
		_objetivo = get_node_or_null(objetivo_path) as Node3D
	if _objetivo == null:
		_objetivo = get_tree().get_first_node_in_group("jugador") as Node3D
	if seguir and _objetivo:
		global_position = _objetivo.global_position + offset
		look_at(_objetivo.global_position + Vector3.UP, Vector3.UP)
	else:
		global_position = centro + offset
		look_at(centro + Vector3.UP, Vector3.UP)


func _process(delta: float) -> void:
	if seguir:
		if _objetivo == null:
			_objetivo = get_tree().get_first_node_in_group("jugador") as Node3D
		if _objetivo and is_instance_valid(_objetivo):
			var foco := _objetivo.global_position + Vector3.UP
			var destino := foco + offset
			global_position = global_position.lerp(destino, 1.0 - exp(-suavizado * delta))
			look_at(foco, Vector3.UP)
	else:
		global_position = centro + offset
		look_at(centro + Vector3.UP, Vector3.UP)
	if _sacudida > 0.0:
		_sacudida = maxf(_sacudida - delta * 4.0, 0.0)
		h_offset = randf_range(-1.0, 1.0) * _sacudida
		v_offset = randf_range(-1.0, 1.0) * _sacudida
	else:
		h_offset = lerpf(h_offset, 0.0, 0.2)
		v_offset = lerpf(v_offset, 0.0, 0.2)


func sacudir(fuerza := 0.35) -> void:
	_sacudida = maxf(_sacudida, fuerza)
