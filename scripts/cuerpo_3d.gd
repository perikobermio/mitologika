extends Sprite2D
## Cuerpo del abade hecho con un modelo 3D: lo dibuja en un SubViewport con
## cámara ortográfica isométrica (2:1) y lo muestra como un sprite más, con
## los pies en el origen. Así sigue valiendo todo lo 2D: Y-sort, luces y
## CanvasModulate, sombras de las farolas, aura, oclusión de las casas...
##
## Animaciones: nombres lógicos ("idle", "walk", "run", "attack", "cast",
## "hurt", "die", "block", "roll", "item") traducidos a los del modelo con
## `animaciones`. Si no trae reposo, la pose de reposo del esqueleto (o, con
## `pose_reposo` >= 0, la de caminar congelada en ese segundo).

## Al acabar una animación que no va en bucle (nombre lógico).
signal accion_terminada(nombre: String)

## Escena del modelo (un .glb importado) con su AnimationPlayer.
var modelo: PackedScene
## Nombre lógico -> animación del modelo ("" = no la tiene).
var animaciones := {
	"idle": "", "walk": "Caminar", "run": "Correr", "attack": "Ataque_Espada",
	"cast": "Lanzar_Magia", "hurt": "Recibir_Dano", "die": "Morir",
	"block": "Bloquear", "roll": "Esquivar_Rodando", "item": "Activar_Item",
}
## Segundo de la animación de caminar que hace de pose de reposo (< 0: la del esqueleto).
var pose_reposo := -1.0
## Píxeles de pantalla por metro del modelo (a escala 1 del abade).
var px_por_metro := 25.5
## El viewport se dibuja a esta resolución extra y se reduce (más nítido).
var resolucion := 3.0
## Tamaño del encuadre en metros (cabe el modelo con la espada extendida).
var encuadre := 2.8
## Elevación de la cámara: 30° da la proyección 2:1 de los escenarios.
var elevacion := 30.0
## Grados por segundo a los que se gira hacia la nueva dirección.
var giro := 900.0
## Velocidad de cada animación (nombre lógico -> multiplicador; 1 si no está).
var velocidades := {}

var _vp: SubViewport
var _cam: Camera3D
var _raiz: Node3D
var _ap: AnimationPlayer
var _yaw := 0.0
var _yaw_obj := 0.0
var _anim := ""
var _retener := -1.0   # segundo en el que se congela la animación en curso


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var lado := int(ceil(encuadre * px_por_metro * resolucion))
	_vp = SubViewport.new()
	_vp.size = Vector2i(lado, lado)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	var entorno := Environment.new()
	entorno.background_mode = Environment.BG_CLEAR_COLOR
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.75, 0.78, 0.85)
	entorno.ambient_light_energy = 0.55
	entorno.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = entorno
	_vp.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.light_energy = 1.1
	sol.rotation_degrees = Vector3(-50, 35, 0)
	_vp.add_child(sol)
	var relleno := DirectionalLight3D.new()
	relleno.light_energy = 0.35
	relleno.rotation_degrees = Vector3(-20, -140, 0)
	_vp.add_child(relleno)

	# cámara: mira al centro del cuerpo desde el "sur" de la pantalla
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = encuadre
	_cam.near = 0.05
	_cam.far = 50.0
	var centro := Vector3(0, encuadre * 0.4, 0)
	var e := deg_to_rad(elevacion)
	_cam.position = centro + Vector3(0, sin(e), cos(e)) * 10.0
	_vp.add_child(_cam)
	_cam.look_at(centro, Vector3.UP)

	_raiz = Node3D.new()
	_vp.add_child(_raiz)
	if modelo:
		var m := modelo.instantiate()
		_raiz.add_child(m)
		var aps := m.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			_ap = aps[0]
			_ap.animation_finished.connect(_fin_animacion)

	texture = _vp.get_texture()
	scale = Vector2.ONE / resolucion
	# los pies (origen del modelo) en el origen del sprite
	offset = -_cam.unproject_position(Vector3.ZERO)


func _process(delta: float) -> void:
	var dif := wrapf(_yaw_obj - _yaw, -PI, PI)
	var paso := deg_to_rad(giro) * delta
	_yaw = _yaw_obj if absf(dif) <= paso else _yaw + signf(dif) * paso
	_raiz.rotation.y = _yaw
	if _ap and _retener >= 0.0 and _ap.is_playing() and _ap.current_animation_position >= _retener:
		_ap.pause()


## ¿Tiene el modelo esta animación (nombre lógico)?
func tiene(nombre: String) -> bool:
	var n: String = animaciones.get(nombre, "")
	return _ap != null and n != "" and _ap.has_animation(n)


## Pone la animación (nombre lógico) mirando a la dirección 0..7 (n, ne, e...).
func poner(nombre: String, dir: int, al_instante := false) -> void:
	# dirección de pantalla -> dirección sobre el suelo (pantalla arriba = -Z)
	var a := dir * PI / 4.0
	_yaw_obj = atan2(sin(a), -cos(a))
	if al_instante:
		_yaw = _yaw_obj
	if _ap == null or nombre == _anim:
		return
	_anim = nombre
	_retener = -1.0
	_ap.active = true
	if tiene(nombre):
		var mezcla := 0.15 if nombre in ["walk", "run", "idle"] else 0.08
		_ap.play(animaciones[nombre], mezcla, velocidades.get(nombre, 1.0))
	elif pose_reposo >= 0.0 and tiene("walk"):
		_ap.play(animaciones["walk"])
		_ap.seek(pose_reposo, true)
		_ap.pause()
	else:
		# el reproductor se desactiva: si no, vuelve a aplicar la última animación
		_ap.stop()
		_ap.active = false
		for sk in _raiz.find_children("*", "Skeleton3D", true, false):
			sk.reset_bone_poses()


## Congela la animación en curso al llegar al segundo t (p. ej. el brazo
## extendido mientras se mantiene el rayo).
func retener(t: float) -> void:
	_retener = t


## Deja seguir la animación congelada hasta el final.
func liberar() -> void:
	_retener = -1.0
	if _ap and not _ap.is_playing() and _ap.active and _ap.assigned_animation != "":
		_ap.play()


func _fin_animacion(nombre: StringName) -> void:
	for k in animaciones:
		if animaciones[k] == String(nombre) and k == _anim:
			_anim = ""
			accion_terminada.emit(k)
			return
