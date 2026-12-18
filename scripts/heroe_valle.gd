extends CharacterBody3D
## Héroe 3D para recorrer el valle de P1.
## WASD/flechas o stick izquierdo: moverse en relación a la cámara.
## Shift/R2: correr. R o Start: volver al punto de inicio.

@export var velocidad_caminar := 4.8
@export var velocidad_correr := 8.0
@export var aceleracion := 20.0
@export var gravedad := 24.0
@export var giro := 12.0
## Los tests pueden desactivar la lectura de entrada sin apagar la física.
@export var control_habilitado := true

var _inicio := Vector3.ZERO
var _camara: Camera3D
var _modelo: Node3D
var _anim: AnimationPlayer
var _anim_actual := ""
var _anim_reposo := ""
var _anim_caminar := "walk"
var _anim_correr := "run"


func _ready() -> void:
	_modelo = get_node_or_null("Modelo")
	_anim = _buscar_animation_player(self)
	if _anim != null:
		_anim_reposo = _elegir_animacion(["idle"], "idle", "")
		_anim_caminar = _elegir_animacion(["walk", "Caminar-loop", "Caminar"], "walk", "caminar")
		_anim_correr = _elegir_animacion(["run", "Correr-loop", "Correr"], "run", "correr")
		for nombre in [_anim_reposo, _anim_caminar, _anim_correr]:
			if nombre != "" and _anim.has_animation(nombre):
				_anim.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
		_reposo()


## Prefiere el nombre exacto (Brute: walk/run/idle); si no, busca por subcadena
## (Aventurero: Caminar-loop/Correr-loop).
func _elegir_animacion(exactas: Array, raiz: String, alternativa: String) -> String:
	for nombre in exactas:
		if _anim.has_animation(String(nombre)):
			return String(nombre)
	for nombre in _anim.get_animation_list():
		var n := String(nombre).to_lower()
		if raiz != "" and n.contains(raiz):
			return String(nombre)
		if alternativa != "" and n.contains(alternativa):
			return String(nombre)
	return ""


func establecer_inicio(pos: Vector3) -> void:
	_inicio = pos


func volver_al_inicio() -> void:
	global_position = _inicio + Vector3(0.0, 0.45, 0.0)
	velocity = Vector3.ZERO
	_reposo()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo:
		if evento.physical_keycode == KEY_R:
			volver_al_inicio()


func _physics_process(delta: float) -> void:
	if global_position.y < -8.0:
		volver_al_inicio()
		return
	if _camara == null or not is_instance_valid(_camara):
		_camara = get_viewport().get_camera_3d()
	var entrada := _entrada_movimiento() if control_habilitado else Vector2.ZERO
	var dir := Vector3.ZERO
	if entrada.length() > 0.05:
		if _camara != null:
			var base := _camara.global_transform.basis
			var adelante := -base.z
			adelante.y = 0.0
			adelante = adelante.normalized()
			var derecha := base.x
			derecha.y = 0.0
			derecha = derecha.normalized()
			dir = derecha * entrada.x + adelante * (-entrada.y)
		else:
			dir = Vector3(entrada.x, 0.0, entrada.y)
		dir.y = 0.0
		if dir.length() > 1.0:
			dir = dir.normalized()
	var corriendo := Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
	var velocidad := velocidad_correr if corriendo else velocidad_caminar
	if dir != Vector3.ZERO:
		velocity.x = move_toward(velocity.x, dir.x * velocidad, aceleracion * delta)
		velocity.z = move_toward(velocity.z, dir.z * velocidad, aceleracion * delta)
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(giro * delta, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, aceleracion * 1.4 * delta)
		velocity.z = move_toward(velocity.z, 0.0, aceleracion * 1.4 * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravedad * delta
	move_and_slide()
	_actualizar_animacion(dir, corriendo)


func _entrada_movimiento() -> Vector2:
	var v := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down"))
	if Input.is_key_pressed(KEY_A):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		v.y += 1.0
	var joy := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if joy.length() > 0.25:
		v += joy
	if v.length() > 1.0:
		v = v.normalized()
	return v


func _buscar_animation_player(nodo: Node) -> AnimationPlayer:
	if nodo is AnimationPlayer:
		return nodo as AnimationPlayer
	for hijo in nodo.get_children():
		var encontrado := _buscar_animation_player(hijo)
		if encontrado != null:
			return encontrado
	return null


func _actualizar_animacion(dir: Vector3, corriendo: bool) -> void:
	if _anim == null:
		return
	var moviendo := dir != Vector3.ZERO and Vector2(velocity.x, velocity.z).length() > 0.3
	if moviendo:
		var deseada := _anim_correr if corriendo else _anim_caminar
		if _anim_actual != deseada:
			_anim.play(deseada)
			_anim_actual = deseada
	else:
		_reposo()


func _reposo() -> void:
	if _anim == null:
		return
	if _anim_reposo != "":
		if _anim_actual != _anim_reposo or not _anim.is_playing():
			_anim.play(_anim_reposo)
			_anim_actual = _anim_reposo
		return
	if _anim_actual != "":
		_anim.stop()
		_anim_actual = ""
	if _anim_caminar != "" and _anim.has_animation(_anim_caminar):
		_anim.play(_anim_caminar)
		_anim.pause()
		_anim.seek(0.0, true)
