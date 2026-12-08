class_name ControladorAnimacion3D
extends AnimationTree
## Construye un AnimationTree con una máquina de estados para locomoción,
## ataques, reacción y muerte. Aprovecha las animaciones del GLB y genera
## idle y los mandobles 2/3 cuando el modelo no los trae.

const ESTADOS := ["idle", "walk", "run", "attack1", "attack2", "attack3", "block", "dodge", "magic", "item", "hit", "die"]

var _modelo: Node3D
var _player: AnimationPlayer
var _playback: AnimationNodeStateMachinePlayback
var _maquina: MaquinaEstados3D
var _mapa := {}


func configurar(modelo: Node3D, maquina: MaquinaEstados3D) -> void:
	_modelo = modelo
	_maquina = maquina
	_player = modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _player == null:
		push_error("El modelo no tiene AnimationPlayer")
		return
	anim_player = _player.get_path()
	_crear_idle()
	_preparar_bucles()
	_crear_ataques_procedurales()
	_crear_arbol()
	active = true
	_playback = get("parameters/playback") as AnimationNodeStateMachinePlayback
	if _maquina:
		_maquina.cambio_accion.connect(_al_cambiar_accion)
		_maquina.cambio_locomocion.connect(_al_cambiar_locomocion)
	_playback.start("idle")


func reproducir(nombre: String, reiniciar := false) -> void:
	if _playback == null or not _mapa.has(nombre):
		return
	if _playback.get_current_node() == nombre:
		if not reiniciar:
			return
		_playback.stop()
		_playback.start(nombre)
		return
	_playback.travel(nombre)


func actualizar_locomocion() -> void:
	if _maquina == null or _maquina.accion != MaquinaEstados3D.Accion.NEUTRAL:
		return
	var nombre := "idle"
	if _maquina.locomocion == MaquinaEstados3D.Locomocion.WALK:
		nombre = "walk"
	elif _maquina.locomocion == MaquinaEstados3D.Locomocion.RUN:
		nombre = "run"
	reproducir(nombre)


func _al_cambiar_accion(_anterior: int, nueva: int) -> void:
	match nueva:
		MaquinaEstados3D.Accion.ATTACK1:
			reproducir("attack1")
		MaquinaEstados3D.Accion.ATTACK2:
			reproducir("attack2")
		MaquinaEstados3D.Accion.ATTACK3:
			reproducir("attack3")
		MaquinaEstados3D.Accion.RECUPERACION:
			pass
		MaquinaEstados3D.Accion.BLOCK, MaquinaEstados3D.Accion.PARRY:
			reproducir("block")
		MaquinaEstados3D.Accion.DODGE:
			reproducir("dodge")
		MaquinaEstados3D.Accion.MAGIC:
			reproducir("magic")
		MaquinaEstados3D.Accion.ITEM:
			reproducir("item")
		MaquinaEstados3D.Accion.HIT, MaquinaEstados3D.Accion.STUN:
			reproducir("hit", true)
		MaquinaEstados3D.Accion.DEATH:
			reproducir("die")
		MaquinaEstados3D.Accion.NEUTRAL:
			actualizar_locomocion()


func _al_cambiar_locomocion(_anterior: int, _nueva: int) -> void:
	actualizar_locomocion()


func _crear_arbol() -> void:
	var sm := AnimationNodeStateMachine.new()
	_mapa.clear()
	for estado in ESTADOS:
		var anim := _animacion(estado)
		if anim == "":
			continue
		var nodo := AnimationNodeAnimation.new()
		nodo.animation = anim
		sm.add_node(estado, nodo)
		_mapa[estado] = true
	for a in ESTADOS:
		if not _mapa.has(a):
			continue
		for b in ESTADOS:
			if a == b or not _mapa.has(b):
				continue
			var t := AnimationNodeStateMachineTransition.new()
			t.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
			t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_DISABLED
			t.xfade_time = 0.12
			sm.add_transition(a, b, t)
	tree_root = sm


func _animacion(logico: String) -> String:
	match logico:
		"idle":
			return "idle" if _tiene("idle") else _primera(["walk", "Caminar"])
		"walk":
			return _primera(["walk", "Caminar"])
		"run":
			return _primera(["run", "Correr"])
		"attack1":
			return _primera(["attack", "Ataque_Espada"])
		"attack2":
			var a2 := _primera(["ataque2", "attack2"])
			return a2 if a2 != "" else _animacion("attack1")
		"attack3":
			var a3 := _primera(["ataque3", "attack3"])
			return a3 if a3 != "" else _animacion("attack1")
		"block":
			return _primera(["Bloquear", "block"])
		"dodge":
			return _primera(["Esquivar_Rodando", "dodge", "roll"])
		"magic":
			return _primera(["Lanzar_Magia", "cast_magic", "cast"])
		"item":
			return _primera(["Activar_Item", "item", "cast_magic"])
		"hit":
			return _primera(["Recibir_Dano", "dodge", "hurt"])
		"die":
			return _primera(["die", "Morir"])
	return ""


func _primera(nombres: Array) -> String:
	for n in nombres:
		if _tiene(n):
			return n
	return ""


func _tiene(nombre: String) -> bool:
	return _player != null and _player.has_animation(nombre)


func _crear_idle() -> void:
	if _tiene("idle"):
		return
	var base := _primera(["walk", "Caminar", "run", "Correr"])
	if base == "":
		return
	var idle: Animation = _player.get_animation(base).duplicate()
	idle.length = 0.04
	idle.loop_mode = Animation.LOOP_LINEAR
	_libreria().add_animation("idle", idle)


func _crear_ataques_procedurales() -> void:
	if _player == null or _modelo == null:
		return
	if _modelo.find_child("staff", true, false) == null:
		return
	if not _tiene("ataque2"):
		_libreria().add_animation("ataque2", _anim_mandoble(true))
	if not _tiene("ataque3"):
		_libreria().add_animation("ataque3", _anim_mandoble(false))


func _libreria() -> AnimationLibrary:
	var lib := _player.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		_player.add_animation_library("", lib)
	return lib


func _preparar_bucles() -> void:
	for n in ["idle", "walk", "run", "Caminar", "Correr"]:
		if _tiene(n):
			_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR


func _anim_mandoble(subida: bool) -> Animation:
	var an := Animation.new()
	an.step = 1.0 / 30.0
	if subida:
		an.length = 1.10
		_pista_rot(an, "world/root/hips", [
			[0.0, Vector3.ZERO], [0.20, Vector3(0, 0, -7)], [0.42, Vector3(0, 0, 9)],
			[0.64, Vector3(0, 0, 3)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest", [
			[0.0, Vector3.ZERO], [0.12, Vector3(10, -8, 0)], [0.22, Vector3(14, -10, 0)],
			[0.30, Vector3(0, 4, 0)], [0.40, Vector3(15, 12, 0)],
			[0.52, Vector3(18, 16, 0)], [0.72, Vector3(4, 8, 0)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR", [
			[0.0, Vector3.ZERO], [0.10, Vector3(-32, 10, 0)], [0.22, Vector3(-50, 14, 0)],
			[0.31, Vector3(-68, 8, 0)], [0.40, Vector3(-92, 2, 0)],
			[0.50, Vector3(-120, -4, 0)], [0.62, Vector3(-158, -10, 0)],
			[0.74, Vector3(-140, -6, 0)], [0.90, Vector3(-60, 0, 0)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR", [
			[0.0, Vector3.ZERO], [0.22, Vector3(16, 0, 0)], [0.38, Vector3(4, 0, 0)],
			[0.50, Vector3(-12, 0, 0)], [0.72, Vector3(0, 0, 0)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armL", [
			[0.0, Vector3.ZERO], [0.22, Vector3(16, 0, 0)],
			[0.44, Vector3(34, 0, 0)], [0.64, Vector3(20, 0, 0)], [1.10, Vector3.ZERO],
		])
		_pista_pos(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3(0, -0.045, -0.23)], [0.22, Vector3(0, -0.045, -0.30)],
			[0.38, Vector3(0, -0.045, -0.78)], [0.48, Vector3(0, -0.045, -0.80)],
			[0.62, Vector3(0, -0.045, -0.60)], [0.86, Vector3(0, -0.045, -0.28)],
			[1.10, Vector3(0, -0.045, -0.23)],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3.ZERO], [0.22, Vector3(10, 0, 0)], [0.38, Vector3(-16, 0, 0)],
			[0.50, Vector3(-12, 0, 0)], [0.72, Vector3(4, 0, 0)], [1.10, Vector3.ZERO],
		])
	else:
		an.length = 1.40
		_pista_rot(an, "world/root/hips", [
			[0.0, Vector3.ZERO], [0.24, Vector3(0, 0, -9)], [0.48, Vector3(0, 0, 7)],
			[0.74, Vector3(0, 0, 3)], [1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest", [
			[0.0, Vector3.ZERO], [0.14, Vector3(-14, -7, 0)], [0.26, Vector3(-20, -9, 0)],
			[0.34, Vector3(8, 4, 0)], [0.44, Vector3(26, 10, 0)],
			[0.52, Vector3(34, 12, 0)], [0.64, Vector3(22, 8, 0)],
			[0.88, Vector3(8, 3, 0)], [1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR", [
			[0.0, Vector3.ZERO], [0.14, Vector3(-150, 8, 0)], [0.26, Vector3(-172, 6, 0)],
			[0.34, Vector3(-134, 0, 0)], [0.42, Vector3(-104, 0, 0)],
			[0.48, Vector3(-90, 0, 0)], [0.56, Vector3(-76, 0, 0)],
			[0.70, Vector3(-40, 0, 0)], [0.88, Vector3(-14, 0, 0)],
			[1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR", [
			[0.0, Vector3.ZERO], [0.14, Vector3(28, 0, 0)], [0.26, Vector3(20, 0, 0)],
			[0.44, Vector3(0, 0, 0)], [0.48, Vector3(-8, 0, 0)],
			[0.72, Vector3(4, 0, 0)], [1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armL", [
			[0.0, Vector3.ZERO], [0.14, Vector3(40, 0, 0)], [0.36, Vector3(-14, 0, 0)],
			[0.50, Vector3(16, 0, 0)], [0.82, Vector3(8, 0, 0)], [1.40, Vector3.ZERO],
		])
		_pista_pos(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3(0, -0.045, -0.23)], [0.26, Vector3(0, -0.045, -0.30)],
			[0.36, Vector3(0, -0.045, -0.62)], [0.48, Vector3(0, -0.045, -0.80)],
			[0.56, Vector3(0, -0.045, -0.74)], [0.72, Vector3(0, -0.045, -0.48)],
			[0.94, Vector3(0, -0.045, -0.28)], [1.40, Vector3(0, -0.045, -0.23)],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3.ZERO], [0.26, Vector3.ZERO], [0.36, Vector3(-10, 0, 0)],
			[0.46, Vector3(-18, 0, 0)], [0.54, Vector3(-14, 0, 0)],
			[0.72, Vector3(-4, 0, 0)], [0.94, Vector3.ZERO], [1.40, Vector3.ZERO],
		])
	return an


func _pista_rot(an: Animation, ruta: String, claves: Array) -> void:
	var t := an.add_track(Animation.TYPE_ROTATION_3D)
	an.track_set_path(t, NodePath(ruta))
	for c in claves:
		var e: Vector3 = c[1]
		var q := Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
		an.track_insert_key(t, float(c[0]), q)


func _pista_pos(an: Animation, ruta: String, claves: Array) -> void:
	var t := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(t, NodePath(ruta))
	for c in claves:
		an.track_insert_key(t, float(c[0]), c[1])
