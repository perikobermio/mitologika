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

## Estela que se revela detras de la punta del baston.
const ESTELA_SHADER := preload("res://shaders/estela.gdshader")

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
## Tamaño del encuadre en metros (cabe el modelo con el ataque extendido).
var encuadre := 7.0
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
## Estela de la espada (malla incluida en el modelo) y su material.
var _estela: Node3D
var _estela_mat: ShaderMaterial
## Tiempo que la estela sigue visible (y apagándose) después del ataque.
var _estela_restante := 0.0
const ESTELA_LINGER := 0.22
## Baston: guardamos su transformacion de reposo para devolverlo tras el golpe.
var _staff: Node3D
var _staff_rest := Transform3D.IDENTITY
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
	entorno.ambient_light_color = Color(0.45, 0.5, 0.65)
	entorno.ambient_light_energy = 0.15
	entorno.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = entorno
	_vp.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.light_energy = 0.35
	sol.rotation_degrees = Vector3(-50, 35, 0)
	_vp.add_child(sol)
	var relleno := DirectionalLight3D.new()
	relleno.light_energy = 0.08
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
		_preparar_materiales(m)
		_raiz.add_child(m)
		var aps := m.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			_ap = aps[0]
			_ap.animation_finished.connect(_fin_animacion)
			# Algunos modelos traen caminar/correr sin bucle: el héroe se pararía
			# en el último fotograma. Los ciclos siempre se repiten.
			for nombre in ["idle", "walk", "run", "cast_walk"]:
				if tiene(nombre):
					_ap.get_animation(animaciones[nombre]).loop_mode = Animation.LOOP_LINEAR
		_preparar_estela(m)
		_staff = m.find_child("staff", true, false)
		if _staff:
			_staff_rest = _staff.transform

	texture = _vp.get_texture()
	scale = Vector2.ONE / resolucion
	# los pies (origen del modelo) en el origen del sprite
	offset = -_cam.unproject_position(Vector3.ZERO)


## Algunos modelos pintan el color en los vértices en vez de en una textura.
## Godot no lo activa al importar: sin esto el cuerpo sale de un color plano.
func _preparar_materiales(raiz_modelo: Node) -> void:
	for mi in raiz_modelo.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			if arrays.size() <= Mesh.ARRAY_COLOR or arrays[Mesh.ARRAY_COLOR] == null:
				continue
			var mat: Material = mi.get_active_material(i)
			if mat is BaseMaterial3D:
				(mat as BaseMaterial3D).vertex_color_use_as_albedo = true


## Prepara la estela incluida en el modelo: material propio, translúcido y
## apagado en reposo. Se enciende desde _process durante el ataque.
func _preparar_estela(raiz_modelo: Node) -> void:
	_estela = raiz_modelo.find_child("Estela", true, false)
	if _estela == null:
		return
	var mi := _estela as MeshInstance3D
	if mi:
		var mat := ShaderMaterial.new()
		mat.shader = ESTELA_SHADER
		mat.set_shader_parameter("progreso", 0.0)
		mat.set_shader_parameter("cola", 0.72)
		mat.set_shader_parameter("intensidad", 0.0)
		mi.set_surface_override_material(0, mat)
		_estela_mat = mat
	_estela.visible = false


func _process(delta: float) -> void:
	var dif := wrapf(_yaw_obj - _yaw, -PI, PI)
	var paso := deg_to_rad(giro) * delta
	_yaw = _yaw_obj if absf(dif) <= paso else _yaw + signf(dif) * paso
	_raiz.rotation.y = _yaw
	if _ap and _retener >= 0.0 and _ap.is_playing() and _ap.current_animation_position >= _retener:
		_ap.pause()
	# La estela se enciende durante la parte central del ataque y se apaga.
	if _estela and _estela_mat and _anim == "attack" and _ap:
		var anim := _ap.get_animation(animaciones["attack"])
		if anim:
			var dur := anim.length
			var t := _ap.current_animation_position / dur
			# La cinta cubre los fotogramas 13..22 del ataque: la punta avanza
			# con el baston y la cola se va apagando desde el inicio.
			var p := clampf((t - 13.0 / 30.0) / (9.0 / 30.0), 0.0, 1.0)
			var fuera := smoothstep(0.0, 0.05, p) * (1.0 - smoothstep(0.92, 1.0, p))
			_estela_mat.set_shader_parameter("progreso", p)
			_estela_mat.set_shader_parameter("intensidad", fuera)
			_estela.visible = fuera > 0.01
	elif _estela and _estela_mat and _estela_restante > 0.0:
		# El golpe ya terminó: la estela se queda un instante y se apaga.
		_estela_restante = maxf(_estela_restante - delta, 0.0)
		_estela_mat.set_shader_parameter("progreso", 1.0)
		_estela_mat.set_shader_parameter("intensidad", _estela_restante / ESTELA_LINGER)
		_estela.visible = _estela_restante > 0.01
		if _estela_restante <= 0.0:
			_estela_mat.set_shader_parameter("intensidad", 0.0)
			_estela.visible = false


## ¿Tiene el modelo esta animación (nombre lógico)?
func tiene(nombre: String) -> bool:
	var n: String = animaciones.get(nombre, "")
	return _ap != null and n != "" and _ap.has_animation(n)


## Orienta el modelo a un ángulo continuo (radianes; 0 = norte, PI/2 = este),
## sin pasar por las 8 direcciones de las animaciones.
func orientar(angulo: float) -> void:
	_yaw_obj = atan2(sin(angulo), -cos(angulo))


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
	# El ataque desplaza el baston en la mano: al volver a otra animacion,
	# lo devolvemos a su sitio (tambien si el ataque se interrumpe).
	if _staff and nombre != "attack":
		_staff.transform = _staff_rest
	if _estela:
		if nombre == "attack":
			_estela_restante = 0.0
			_estela.visible = true
			if _estela_mat:
				_estela_mat.set_shader_parameter("progreso", 0.0)
				_estela_mat.set_shader_parameter("intensidad", 0.0)
		elif _estela_restante <= 0.0:
			# Si viene de un golpe, deja que la estela termine de apagarse.
			_estela.visible = false
			if _estela_mat:
				_estela_mat.set_shader_parameter("intensidad", 0.0)
	if tiene(nombre):
		var mezcla := 0.15 if nombre in ["walk", "run", "idle", "cast_walk"] else 0.08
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
	# Puede haber varias acciones lógicas que compartan una animación del modelo
	# (p. ej. bloqueo y magia): manda la acción que está en curso, no la primera
	# del diccionario.
	if _anim == "" or animaciones.get(_anim, "") != String(nombre):
		return
	var logico := _anim
	_anim = ""
	if logico == "attack" and _estela:
		# Deja la estela un poco más de tiempo, apagándose desde el inicio.
		_estela_restante = ESTELA_LINGER
		_estela.visible = true
		if _estela_mat:
			_estela_mat.set_shader_parameter("progreso", 1.0)
			_estela_mat.set_shader_parameter("intensidad", 1.0)
	accion_terminada.emit(logico)
