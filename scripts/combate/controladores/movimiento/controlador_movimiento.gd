class_name ControladorMovimiento3D
extends Node
## Movimiento relativo a la cámara sobre el plano XZ, con aceleración, frenado,
## gravedad y orientación del personaje. El modelo mira hacia +Z local.

@export var velocidad_caminar := 3.5
@export var velocidad_correr := 7.0
@export var aceleracion := 18.0
@export var frenado := 24.0
@export var gravedad := 20.0
@export var giro := 12.0

var cuerpo: CharacterBody3D
var maquina: MaquinaEstados3D
var camara: Camera3D
var _t_empuje := 0.0


func configurar(
	c: CharacterBody3D,
	m: MaquinaEstados3D,
	cam: Camera3D,
	vel_caminar: float,
	vel_correr: float,
	acel: float,
	freno: float,
	grav: float,
	giro_: float
) -> void:
	cuerpo = c
	maquina = m
	camara = cam
	velocidad_caminar = vel_caminar
	velocidad_correr = vel_correr
	aceleracion = acel
	frenado = freno
	gravedad = grav
	giro = giro_


func velocidad_actual() -> float:
	if cuerpo == null:
		return 0.0
	return Vector2(cuerpo.velocity.x, cuerpo.velocity.z).length()


func esta_corriendo() -> bool:
	return velocidad_actual() > (velocidad_caminar + 0.25)


## Aplica entrada de movimiento. `entrada` usa x=derecha, y=abajo (WASD/stick).
func mover(entrada: Vector2, correr: bool, delta: float) -> void:
	if cuerpo == null:
		return
	var direccion := Vector3.ZERO
	var puede := maquina == null or maquina.puede_moverse()
	if puede and entrada.length() > 0.05:
		direccion = _direccion_camara(entrada)
		var rapidez := velocidad_correr if correr else velocidad_caminar
		var objetivo := direccion * rapidez
		var actual := Vector3(cuerpo.velocity.x, 0.0, cuerpo.velocity.z)
		actual = actual.move_toward(objetivo, aceleracion * delta)
		cuerpo.velocity.x = actual.x
		cuerpo.velocity.z = actual.z
		if direccion.length() > 0.01:
			var yaw := atan2(direccion.x, direccion.z)
			cuerpo.rotation.y = lerp_angle(cuerpo.rotation.y, yaw, clampf(giro * delta, 0.0, 1.0))
	else:
		_frenar(delta)
	_aplicar_gravedad(delta)
	cuerpo.move_and_slide()


## Detiene el avance y solo aplica gravedad (para idle, ataques, hit o muerte).
func detener(delta: float) -> void:
	if cuerpo == null:
		return
	_frenar(delta)
	_aplicar_gravedad(delta)
	cuerpo.move_and_slide()


## Impulso de retroceso al recibir un golpe.
func impulsar(direccion: Vector3, fuerza: float) -> void:
	if cuerpo == null:
		return
	direccion.y = 0.0
	if direccion.length() < 0.01:
		return
	direccion = direccion.normalized()
	cuerpo.velocity.x = direccion.x * fuerza
	cuerpo.velocity.z = direccion.z * fuerza
	_t_empuje = 0.16


func orientar_hacia(pos: Vector3, delta: float) -> void:
	if cuerpo == null:
		return
	var dir := pos - cuerpo.global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var yaw := atan2(dir.x, dir.z)
	cuerpo.rotation.y = lerp_angle(cuerpo.rotation.y, yaw, clampf(giro * delta, 0.0, 1.0))


func _direccion_camara(entrada: Vector2) -> Vector3:
	var cam := camara
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(entrada.x, 0.0, entrada.y).normalized()
	var adelante := -cam.global_transform.basis.z
	adelante.y = 0.0
	if adelante.length() < 0.01:
		adelante = Vector3.FORWARD
	adelante = adelante.normalized()
	var derecha := cam.global_transform.basis.x
	derecha.y = 0.0
	if derecha.length() < 0.01:
		derecha = Vector3.RIGHT
	derecha = derecha.normalized()
	var dir := derecha * entrada.x + adelante * (-entrada.y)
	return dir.limit_length(1.0)


func _frenar(delta: float) -> void:
	if _t_empuje > 0.0:
		_t_empuje = maxf(_t_empuje - delta, 0.0)
		return
	var actual := Vector3(cuerpo.velocity.x, 0.0, cuerpo.velocity.z)
	actual = actual.move_toward(Vector3.ZERO, frenado * delta)
	cuerpo.velocity.x = actual.x
	cuerpo.velocity.z = actual.z


func _aplicar_gravedad(delta: float) -> void:
	if cuerpo.is_on_floor():
		cuerpo.velocity.y = -0.5
	else:
		cuerpo.velocity.y -= gravedad * delta
