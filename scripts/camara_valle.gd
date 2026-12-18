extends Camera3D
## Cámara ortográfica isométrica que sigue al héroe con suavizado y orbita a su
## alrededor con el stick derecho (el héroe es siempre el punto de referencia).
##
## El stick derecho gira la cámara en rumbo (horizontal) y elevación
## (vertical) alrededor del objetivo; el desplazamiento inicial define el
## ángulo y la distancia de partida. El movimiento del héroe sigue siendo
## relativo a la cámara (`Heroe._vector_mundo`), así que al girar la vista
## también giran las direcciones de avance.

@export var desplazamiento := Vector3(22.0, 22.0, 22.0)
@export var tamano_ortografico := 26.0
@export var suavizado := 5.0
## Grados por segundo con el stick derecho a fondo.
@export var velocidad_giro := 90.0
@export var velocidad_elevacion := 60.0
## Zona muerta radial del stick derecho.
@export_range(0.0, 0.9, 0.01) var zona_muerta_stick := 0.2
## Límites de inclinación de la cámara (grados sobre la horizontal).
@export var elevacion_min := 18.0
@export var elevacion_max := 72.0
## Suavizado del giro orbital (mayor = responde antes).
@export var suavizado_giro := 18.0
## Si es false ignora el stick derecho (tests o cinemáticas).
@export var control_stick := true

## Acciones de InputMap para el stick derecho (se registran en runtime, como
## las del resto de controles del proyecto).
const ACCIONES := {
	"camara_izquierda": [JOY_AXIS_RIGHT_X, -1.0],
	"camara_derecha": [JOY_AXIS_RIGHT_X, 1.0],
	"camara_arriba": [JOY_AXIS_RIGHT_Y, -1.0],
	"camara_abajo": [JOY_AXIS_RIGHT_Y, 1.0],
}

var _objetivo: Node3D
var _pos := Vector3.ZERO
var _distancia := 0.0
## Rumbo y elevación actuales (radianes) y sus destinos suavizados.
var rumbo := 0.0
var elevacion := 0.0
var _rumbo_deseado := 0.0
var _elevacion_deseada := 0.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = tamano_ortografico
	near = 0.1
	far = 200.0
	_configurar_entradas()
	_inicializar_orbita()


func _configurar_entradas() -> void:
	for nombre in ACCIONES:
		if not InputMap.has_action(nombre):
			InputMap.add_action(nombre, zona_muerta_stick)
		var datos: Array = ACCIONES[nombre]
		var evento := InputEventJoypadMotion.new()
		evento.axis = int(datos[0])
		evento.axis_value = float(datos[1])
		var existe := false
		for actual in InputMap.action_get_events(nombre):
			if actual.is_match(evento, true):
				existe = true
				break
		if not existe:
			InputMap.action_add_event(nombre, evento)


func _inicializar_orbita() -> void:
	_distancia = desplazamiento.length()
	if _distancia <= 0.001:
		_distancia = 1.0
	var horizontal := Vector2(desplazamiento.x, desplazamiento.z).length()
	rumbo = atan2(desplazamiento.x, desplazamiento.z) if horizontal > 0.001 else 0.0
	elevacion = atan2(desplazamiento.y, maxf(horizontal, 0.001))
	elevacion = clampf(elevacion, deg_to_rad(elevacion_min),
		deg_to_rad(elevacion_max))
	_rumbo_deseado = rumbo
	_elevacion_deseada = elevacion
	_colocar()


func seguir(nodo: Node3D) -> void:
	_objetivo = nodo
	if nodo != null:
		_pos = nodo.global_position
		_colocar()


func _process(delta: float) -> void:
	if _objetivo == null or not is_instance_valid(_objetivo):
		return
	_pos = _pos.lerp(_objetivo.global_position, clampf(suavizado * delta, 0.0, 1.0))
	_actualizar_orbita(delta)
	_colocar()


func _actualizar_orbita(delta: float) -> void:
	if control_stick:
		var stick := _leer_stick_derecho()
		if stick != Vector2.ZERO:
			_rumbo_deseado -= deg_to_rad(velocidad_giro) * stick.x * delta
			_elevacion_deseada = clampf(
				_elevacion_deseada - deg_to_rad(velocidad_elevacion) * stick.y * delta,
				deg_to_rad(elevacion_min), deg_to_rad(elevacion_max))
	var peso := 1.0 - exp(-suavizado_giro * delta)
	rumbo = lerp_angle(rumbo, _rumbo_deseado, peso)
	elevacion = lerpf(elevacion, _elevacion_deseada, peso)


## Stick derecho con más desvío (combina las acciones `camara_*` con la lectura
## cruda de los ejes para que funcione también con eventos de mando directos).
func _leer_stick_derecho() -> Vector2:
	var stick := Vector2.ZERO
	for d in range(8):
		var eje := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
		if eje.length() > stick.length():
			stick = eje
	var acciones := Vector2(
		Input.get_action_strength("camara_derecha") \
			- Input.get_action_strength("camara_izquierda"),
		Input.get_action_strength("camara_abajo") \
			- Input.get_action_strength("camara_arriba"))
	if acciones.length() > stick.length():
		stick = acciones
	var largo := stick.length()
	if largo <= zona_muerta_stick:
		return Vector2.ZERO
	var fuerza := clampf((largo - zona_muerta_stick) / (1.0 - zona_muerta_stick),
		0.0, 1.0)
	return stick / largo * fuerza


func _colocar() -> void:
	var horizontal := cos(elevacion) * _distancia
	var offset := Vector3(
		sin(rumbo) * horizontal,
		sin(elevacion) * _distancia,
		cos(rumbo) * horizontal)
	global_position = _pos + offset
	look_at(_pos + Vector3(0.0, 0.9, 0.0), Vector3.UP)
