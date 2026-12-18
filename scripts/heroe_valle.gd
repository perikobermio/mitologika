extends CharacterBody3D
## Controlador jugable de Artzai para el valle 3D.
##
## Mantiene aislado el movimiento y el combate 3D del personaje 2D. Las fases,
## daños, costes, zonas, magia y esquivas se leen de las fichas .tres de Artzai.

const DEFINICION := preload("res://definiciones/artzai.tres")
var definicion: DefinicionPersonaje = DEFINICION
const PIXELES_POR_METRO := 25.5
const ESTADO_PATH := NodePath("/root/Estado")
## Segundos que dura el aturdimiento de `hurt` en 3D (clip acelerado para caber).
const DURACION_HURT := 0.55
## El ataque ligero (X/cruz) reproduce el clip entero desde el inicio: su
## ficha no tiene preparación y, con el modelo 3D, el retimado por ventanas
## arrancaba directamente en el fotograma de contacto. A 1,6x el golpe se ve
## completo sin volverse pesado (1,23 s -> 0,77 s).
const VELOCIDAD_CLIP_LIGERO := 1.6
## Ventana para encadenar una pulsación de X durante el ataque en curso
## (cubre el clip completo del ligero y del segundo golpe del combo).
const BUFFER_ATAQUE := 1.0
## Clips de ciclo que conservan la fase al cambiar entre ellos.
const CICLOS := ["walk", "walk_back", "walk_left", "walk_right", "run",
	"run_back", "run_left", "run_right", "run_fijado", "run_back_fijado",
	"crouch_walk", "crouch_walk_back", "crouch_walk_left", "crouch_walk_right",
	"defense_walk", "defense_walk_back", "defense_walk_left", "defense_walk_right",
	"cast_walk"]
## Tiempo de mezcla al entrar en cada animación (como el árbol del cuerpo 2D).
const MEZCLAS := {
	"*": 0.1,
	"idle": 0.2, "idle_unarmed": 0.25,
	"walk": 0.15, "walk_back": 0.15, "walk_left": 0.15, "walk_right": 0.15,
	"run": 0.15, "run_back": 0.15, "run_left": 0.15, "run_right": 0.15,
	"run_fijado": 0.15, "run_back_fijado": 0.15,
	"crouch_idle": 0.15, "crouch_walk": 0.15, "crouch_walk_back": 0.15,
	"crouch_walk_left": 0.15, "crouch_walk_right": 0.15,
	"defense_walk": 0.12, "defense_walk_back": 0.12, "defense_walk_left": 0.12,
	"defense_walk_right": 0.12, "cast_walk": 0.12,
	"block": 0.08, "roll": 0.1, "hurt": 0.08, "die": 0.12, "item": 0.08,
	"cast": 0.08,
	"standing_melee_combo_attack_ver_3_1": 0.05,
	"standing_melee_combo_attack_ver_3_2": 0.05,
	"standing_melee_run_jump_attack": 0.05,
	"standing_melee_attack_backhand": 0.05,
	"estocada": 0.05, "standing_2h_magic_attack_01": 0.08,
}
const ENTRADAS := {
	"valle_ligero": {"tecla": KEY_SPACE, "mando": JOY_BUTTON_A},
	"valle_pesado": {"tecla": KEY_F, "mando": JOY_BUTTON_B},
	"valle_rodar": {"tecla": KEY_X, "mando": JOY_BUTTON_X},
	"valle_bloquear": {"tecla": KEY_Z, "mando": JOY_BUTTON_LEFT_SHOULDER},
	"valle_parry": {"tecla": KEY_V, "mando": JOY_BUTTON_RIGHT_SHOULDER},
	"valle_magia": {"tecla": KEY_C, "mando": -1},
	"valle_pocion": {"tecla": KEY_E, "mando": JOY_BUTTON_DPAD_UP},
	"valle_fijar": {"tecla": KEY_TAB, "mando": JOY_BUTTON_LEFT_STICK},
	"valle_correr": {"tecla": KEY_SHIFT, "mando": -1},
	"valle_inicio": {"tecla": KEY_HOME, "mando": JOY_BUTTON_START},
}

## Margen vertical extra al subir un escalón, avance máximo sondeado para
## encontrar su borde y paso de ese sondeo.
const MARGEN_ESCALON := 0.05
const AVANCE_MAX_ESCALON := 0.5
const PASO_SONDEO_ESCALON := 0.03

@export var velocidad_caminar := 2.94
@export var velocidad_correr := 6.47
@export var aceleracion := 20.0
@export var gravedad := 24.0
@export var giro := 12.0
@export var control_habilitado := true
## Altura máxima de escalón (metros) que el héroe sube solo al caminar.
## 0 desactiva la subida automática.
@export var altura_escalon := 0.35
## Radio de la hurtbox en metros (para la marca del modo debug y su editor).
@export var radio_hurtbox := 0.45

var _inicio := Vector3.ZERO
var _camara: Camera3D
var _anim: AnimationPlayer
var _marcador_objetivo: MeshInstance3D
var _anim_actual := ""
var _estado: Node
var _accion := ""
var _objetivo: Node3D
var _combo := 0
var _tiempo_combo := 0.0
var _def_ataque: DefinicionAtaque
var _ataque_anim := ""
var _ataque_largo := 0.0
var _ataque_contacto := 0.5
var _ataque_velocidad := 1.0
var _tiempo_ataque := 0.0
var _golpe_aplicado := false
var _carga_input := false
var _tiempo_espera_carga := 0.0
var _tiempo_carga := 0.0
var _tiempo_ventana_carga := 0.0
var _carga_lenta := false
var _multiplicador_carga := 1.0
var _en_carga := false
var _ventana_carga_activa := false
var _ventana_t_inicio := 0.0
var _ventana_clock_inicio := 0.0
var _ventana_salida_t := -1.0
var _ventana_clock_salida := 0.0
var _ataque_diferido := ""
var _buffer_ataque := 0.0
var _tiempo_esquiva := 0.0
var _ventana_tras_esquiva := -1.0
var _direccion_esquiva := Vector3.ZERO
var _esquiva_def: DefinicionEsquiva
var _parry_tiempo := -1.0
var _bloqueo := false
var _tiempo_pocion := 0.0
var _tiempo_hurt := 0.0
var _magia_tiempo := 0.0
var _magia_tick := 0.0
var _magia_intervalo := 0.0
var _magia_cast_restante := 0.0
var _magia_en_pose := false
var _rayo_visual: MeshInstance3D
var _rayo_malla: ImmediateMesh
var _rayo_material: StandardMaterial3D
var _agachado := false
var _muerto := false
## Longitud y marcas de cada clip del modelo; velocidades de reproducción por clip.
var _largos := {}
var _marcas_clip := {}
var _velocidades_anim := {}
## Estado temporal mientras se sube un escalón pequeño (sin gravedad).
var _escalon_activo := false
var _escalon_y := 0.0
var _escalon_recorrido := 0.0


func _ready() -> void:
	_estado = get_node_or_null(ESTADO_PATH)
	_anim = _buscar_animation_player(self)
	_camara = get_viewport().get_camera_3d()
	_configurar_entradas()
	_crear_rayo_visual()
	_crear_marcador_objetivo()
	_preparar_animaciones()
	_reproducir("idle")
	if _estado != null and _estado.has_method("configurar"):
		_estado.configurar(DEFINICION)
		if _estado.has_signal("danado"):
			var callback := Callable(self, "_al_recibir_dano")
			if not _estado.is_connected("danado", callback):
				_estado.connect("danado", callback)
	add_to_group("heroe_3d")


## Prepara bucles, longitudes, marcas de cada clip y velocidades de ciclo
## equivalentes a las del cuerpo 3D del juego 2D (sin patinar los pies).
func _preparar_animaciones() -> void:
	if _anim == null:
		return
	for nombre in _anim.get_animation_list():
		_largos[String(nombre)] = _anim.get_animation(nombre).length
	for nombre in ["idle", "idle_unarmed", "walk", "walk_back", "walk_left",
			"walk_right", "run", "run_back", "run_left", "run_right",
			"run_fijado", "run_back_fijado", "crouch_idle", "crouch_walk",
			"crouch_walk_back", "crouch_walk_left", "crouch_walk_right",
			"defense_walk", "defense_walk_back", "defense_walk_left",
			"defense_walk_right", "block", "cast_walk", "walk_unarmed"]:
		if _anim.has_animation(nombre):
			_anim.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	for recurso in DEFINICION.todos_los_ataques():
		var atk := recurso as DefinicionAtaque
		if atk == null or atk.clip == null:
			continue
		_marcas_clip[String(atk.clip.animacion)] = {
			"inicio": atk.clip.barrido_inicio,
			"contacto": atk.clip.contacto,
			"fin": atk.clip.barrido_fin,
		}
	var mov = DEFINICION.movimiento
	if mov == null:
		return
	var factor_base: float = float(mov.walk_speed) / 110.0
	var walk: float = float(mov.velocidad_anim_caminar) * factor_base
	var run_base: float = float(mov.velocidad_anim_correr) * factor_base
	_velocidades_anim = {
		"idle": 1.0, "idle_unarmed": 1.0, "block": 1.0, "cast": 1.0,
		"item": 1.0, "die": 1.0,
		"walk": walk, "walk_back": walk, "walk_unarmed": walk,
		"walk_left": walk * 0.96, "walk_right": walk * 0.88,
		"crouch_walk": walk * 0.816, "crouch_walk_back": walk * 0.816,
		"crouch_walk_left": walk * 1.10, "crouch_walk_right": walk * 1.03,
		"defense_walk": walk, "defense_walk_back": walk,
		"defense_walk_left": walk * 0.96, "defense_walk_right": walk * 0.88,
		"cast_walk": walk,
		"run": run_base * 1.068,
		"run_back": run_base * 1.381,
		"run_fijado": run_base * 1.142,
		"run_back_fijado": run_base * 1.494,
		"run_left": run_base * 0.62,
		"run_right": run_base * 0.62,
		"roll": float(mov.velocidad_anim_esquivar),
	}
	velocidad_caminar = float(mov.walk_speed) / PIXELES_POR_METRO
	velocidad_correr = velocidad_caminar * float(mov.multiplicador_correr)


func _exit_tree() -> void:
	if _estado != null and is_instance_valid(_estado) and _estado.has_signal("danado"):
		var callback := Callable(self, "_al_recibir_dano")
		if _estado.is_connected("danado", callback):
			_estado.disconnect("danado", callback)


func _configurar_entradas() -> void:
	for nombre in ENTRADAS:
		if not InputMap.has_action(nombre):
			InputMap.add_action(nombre)
		var datos: Dictionary = ENTRADAS[nombre]
		_agregar_evento(nombre, _evento_tecla(int(datos.tecla)))
		if int(datos.mando) >= 0:
			_agregar_evento(nombre, _evento_mando(int(datos.mando)))
	var gatillo := InputEventJoypadMotion.new()
	gatillo.axis = JOY_AXIS_TRIGGER_LEFT
	gatillo.axis_value = 0.5
	_agregar_evento("valle_magia", gatillo)
	var gatillo_correr := InputEventJoypadMotion.new()
	gatillo_correr.axis = JOY_AXIS_TRIGGER_RIGHT
	gatillo_correr.axis_value = 0.5
	_agregar_evento("valle_correr", gatillo_correr)
	if not InputMap.has_action("valle_agachar"):
		InputMap.add_action("valle_agachar")
	_agregar_evento("valle_agachar", _evento_tecla(KEY_CTRL))
	for nombre in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if not InputMap.has_action(nombre):
			InputMap.add_action(nombre)


func _evento_tecla(codigo: int) -> InputEventKey:
	var evento := InputEventKey.new()
	evento.physical_keycode = codigo
	return evento


func _evento_mando(boton: int) -> InputEventJoypadButton:
	var evento := InputEventJoypadButton.new()
	evento.button_index = boton
	return evento


func _agregar_evento(accion: String, evento: InputEvent) -> void:
	for existente in InputMap.action_get_events(accion):
		if existente.is_match(evento, true):
			return
	InputMap.action_add_event(accion, evento)


func establecer_inicio(pos: Vector3) -> void:
	_inicio = pos


func volver_al_inicio() -> void:
	global_position = _inicio + Vector3(0.0, 0.45, 0.0)
	velocity = Vector3.ZERO
	_accion = ""
	_muerto = false
	_objetivo = null
	_def_ataque = null
	_ataque_anim = ""
	_carga_input = false
	_en_carga = false
	_carga_lenta = false
	_ventana_carga_activa = false
	_ventana_salida_t = -1.0
	_ataque_diferido = ""
	_buffer_ataque = 0.0
	_combo = 0
	_tiempo_combo = 0.0
	_tiempo_hurt = 0.0
	_agachado = false
	_tiempo_esquiva = 0.0
	_bloqueo = false
	_parry_tiempo = -1.0
	_ventana_tras_esquiva = -1.0
	_magia_cast_restante = 0.0
	_magia_en_pose = false
	_escalon_activo = false
	_escalon_recorrido = 0.0
	if _anim != null:
		_anim.speed_scale = 1.0
		_anim.play("idle", 0.1)
		_anim_actual = "idle"
	if _rayo_visual != null:
		_rayo_visual.visible = false
	_actualizar_marcador_objetivo()
	if _estado != null:
		_estado.ps = _estado.ps_max
		_estado.magia = _estado.magia_max
		_estado.stamina = _estado.stamina_max
		_estado.call("emit_signal", "cambio")
	_reproducir("idle")


func revivir() -> void:
	volver_al_inicio()


func fijar_objetivo(objetivo: Node3D) -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		_objetivo = null
		_actualizar_marcador_objetivo()
		return
	_objetivo = objetivo
	_encarar_objetivo()
	_actualizar_marcador_objetivo()


func recibir_golpe_3d(cantidad: float, atacante: Node3D = null,
		ataque: DefinicionAtaque = null) -> float:
	if _muerto or cantidad <= 0.0:
		return 0.0
	if _es_invulnerable():
		return 0.0
	if _parry_tiempo >= 0.06 and _parry_tiempo <= 0.24 \
			and (ataque == null or ataque.parryable):
		_parry_tiempo = -1.0
		if _accion == "parry":
			_accion = ""
		if atacante != null and atacante.has_method("aturdir"):
			atacante.call("aturdir", 2.2)
		return 0.0
	var dano := cantidad
	if _bloqueo and _ataque_en_arco(atacante):
		if _gastar_stamina(10.0):
			dano *= 0.2
		else:
			_bloqueo = false
	elif _bloqueo:
		_bloqueo = false
	if _estado != null:
		_estado.danar(dano)
	return dano


func _physics_process(delta: float) -> void:
	if global_position.y < -8.0:
		volver_al_inicio()
		return
	if control_habilitado and Input.is_action_just_pressed("valle_inicio"):
		volver_al_inicio()
		return
	# El combo se conserva mientras dura el golpe y 0,8 s después de él.
	if _accion in ["ataque", "carga"]:
		_tiempo_combo = 0.0
	else:
		_tiempo_combo += delta
		if _tiempo_combo > 0.8:
			_combo = 0
	if _buffer_ataque > 0.0:
		_buffer_ataque = maxf(_buffer_ataque - delta, 0.0)
	if _parry_tiempo >= 0.0:
		_parry_tiempo += delta
		if _parry_tiempo > 0.45 and _accion != "parry":
			_parry_tiempo = -1.0
	if _ventana_tras_esquiva >= 0.0:
		_ventana_tras_esquiva += delta
		if _ventana_tras_esquiva > 0.7:
			_ventana_tras_esquiva = -1.0
	if _estado != null:
		_estado.bloqueando = _bloqueo and not _muerto
	if _muerto:
		_aplicar_gravedad(delta)
		move_and_slide()
		return
	_actualizar_camara()
	var entrada := _entrada_movimiento() if control_habilitado else Vector2.ZERO
	_procesar_entrada(delta, entrada)
	if _procesar_accion(delta, entrada):
		_aplicar_gravedad(delta)
		_moverse(delta)
		return
	_mover(entrada, delta)
	_actualizar_animacion_movimiento(entrada)


func _procesar_entrada(delta: float, entrada: Vector2) -> void:
	if not control_habilitado:
		_bloqueo = false
		return
	if Input.is_action_just_pressed("valle_fijar"):
		if _objetivo != null and is_instance_valid(_objetivo):
			_objetivo = null
		else:
			_objetivo = _objetivo_mas_cercano()
	if _objetivo != null and (not is_instance_valid(_objetivo)
			or bool(_objetivo.get("_muerto"))):
		_objetivo = _objetivo_mas_cercano()
	_actualizar_marcador_objetivo()
	if Input.is_action_just_pressed("valle_pocion") and _accion == "":
		_empezar_pocion()
	if Input.is_action_just_pressed("valle_parry") and _accion == "" \
			and _gastar_stamina(8.0):
		_parry_tiempo = 0.0
		_accion = "parry"
		_reproducir("block")
	_bloqueo = Input.is_action_pressed("valle_bloquear") and _accion == ""
	if Input.is_action_just_pressed("valle_agachar"):
		_agachado = not _agachado
	if Input.is_action_just_pressed("valle_rodar") and _accion == "":
		_empezar_esquiva(entrada)
	if Input.is_action_just_pressed("valle_pesado") and _accion == "":
		_carga_input = true
		_tiempo_espera_carga = 0.0
		_tiempo_carga = 0.0
	if _carga_input and Input.is_action_pressed("valle_pesado"):
		_tiempo_espera_carga += delta
		var cargado := DEFINICION.ataque_por_id("ataque_cargado")
		if cargado != null and _tiempo_espera_carga >= cargado.carga_umbral:
			_empezar_ataque(cargado, String(cargado.animacion), true)
			_carga_input = false
	if _carga_input and Input.is_action_just_released("valle_pesado"):
		_carga_input = false
		var pesado := DEFINICION.ataque_por_id("ataque_pesado")
		_empezar_ataque(pesado, String(pesado.animacion) if pesado != null else "", false)
	if Input.is_action_just_pressed("valle_ligero"):
		if _accion == "esquiva":
			_ataque_diferido = "ataque_tras_paso"
		else:
			_empezar_ataque_ligero(entrada)
	if Input.is_action_just_pressed("valle_magia") and _accion == "":
		_empezar_magia()
	if _accion == "magia" and not Input.is_action_pressed("valle_magia"):
		_terminar_magia()


func _procesar_accion(delta: float, entrada: Vector2 = Vector2.ZERO) -> bool:
	if _accion == "":
		return false
	match _accion:
		"ataque", "carga":
			_seguir_ataque(delta)
		"esquiva":
			_seguir_esquiva(delta)
		"pocion":
			_tiempo_pocion += delta
			_frenar(delta)
			if _tiempo_pocion >= 2.0:
				if _estado != null:
					_estado.curar(_estado.ps_max)
				_tiempo_pocion = 0.0
				_accion = ""
				_reproducir("idle")
		"magia":
			_seguir_magia(delta, entrada)
		"parry":
			_frenar(delta)
			if _parry_tiempo > 0.45:
				_parry_tiempo = -1.0
				_accion = ""
		"hurt":
			_tiempo_hurt += delta
			_frenar(delta)
			if _tiempo_hurt >= DURACION_HURT:
				_tiempo_hurt = 0.0
				_accion = ""
				_reproducir("idle")
		"cast":
			_frenar(delta)
			_magia_cast_restante -= delta
			if _magia_cast_restante <= 0.0:
				_magia_cast_restante = 0.0
				_accion = ""
				_reproducir("idle")
		_:
			_accion = ""
	return _accion != ""


func _empezar_ataque_ligero(entrada: Vector2) -> void:
	# Pulsación durante un ataque en curso: se guarda y sale al terminar.
	if _accion in ["ataque", "carga"]:
		_buffer_ataque = BUFFER_ATAQUE
		return
	if _accion != "":
		return
	var id := "ataque_ligero"
	var velocidad_actual := Vector2(velocity.x, velocity.z).length()
	if Input.is_action_pressed("valle_correr") and entrada.length() > 0.1 \
			and velocidad_actual > velocidad_caminar * 0.65:
		id = "ataque_carrera"
	elif _ventana_tras_esquiva >= 0.0 and _ventana_tras_esquiva <= 0.7:
		id = "ataque_tras_paso"
	elif _combo % 2 == 1:
		id = "ataque_ligero"
	var def := DEFINICION.ataque_por_id(id)
	if def == null:
		return
	_combo += 1
	_tiempo_combo = 0.0
	var anim := String(def.animacion)
	if id == "ataque_ligero" and _combo % 2 == 0:
		anim = "standing_melee_combo_attack_ver_3_2"
	_empezar_ataque(def, anim, false)


func _empezar_ataque(def: DefinicionAtaque, animacion: String, cargable: bool) -> void:
	if def == null or _muerto \
			or _accion in ["ataque", "carga", "pocion", "magia", "hurt", "parry", "cast"]:
		return
	if _estado != null and not _estado.gastar_stamina(def.coste_stamina):
		return
	_def_ataque = def
	_ataque_anim = animacion if animacion != "" else String(def.animacion)
	_ataque_largo = float(_largos.get(_ataque_anim, 0.0))
	var marcas: Dictionary = _marcas_clip.get(_ataque_anim, {})
	_ataque_contacto = clampf(float(marcas.get("contacto", 0.5)), 0.001, 1.0)
	_ataque_velocidad = _velocidad_nativa_ataque(def, _ataque_largo, _ataque_contacto)
	_tiempo_ataque = 0.0
	_tiempo_carga = 0.0
	_tiempo_ventana_carga = 0.0
	_carga_lenta = false
	_en_carga = cargable
	_multiplicador_carga = 1.0
	_golpe_aplicado = false
	_accion = "carga" if cargable else "ataque"
	_encarar_objetivo()
	_iniciar_anim_ataque()


## Velocidad de reproducción nativa del clip: el ataque ligero usa 1,6x fijo;
## en el resto se elige para que el contacto real del clip caiga en la
## anticipación de la ficha (pesado ~1,2x, cargado ~2,1x, carrera ~2,0x...).
func _velocidad_nativa_ataque(def: DefinicionAtaque, largo: float,
		contacto: float) -> float:
	if def.id == "ataque_ligero":
		return VELOCIDAD_CLIP_LIGERO
	var anticipo := def.anticipacion_efectiva()
	if anticipo > 0.01 and largo > 0.01:
		return clampf(contacto * largo / anticipo, 0.4, 3.5)
	return maxf(float(def.velocidad), 0.1)


func _iniciar_anim_ataque() -> void:
	if _anim == null or _ataque_anim == "" or not _anim.has_animation(_ataque_anim):
		return
	var mezcla := float(MEZCLAS.get(_ataque_anim, MEZCLAS["*"]))
	# Reproducción nativa (nunca seek con speed_scale=0): AnimationPlayer debe
	# mezclar y avanzar el esqueleto con normalidad.
	_anim.play(_ataque_anim, mezcla)
	_anim.speed_scale = _ataque_velocidad
	_anim_actual = _ataque_anim


func _posicion_anim_ataque() -> float:
	if _anim != null and _anim_actual == _ataque_anim:
		return _anim.current_animation_position
	return _tiempo_ataque * _ataque_velocidad


func _seguir_ataque(delta: float) -> void:
	if _def_ataque == null or _ataque_anim == "":
		_accion = ""
		return
	_tiempo_ataque += delta
	var pos := _posicion_anim_ataque()
	if _accion == "carga":
		_tiempo_carga += delta
		if _en_carga and Input.is_action_pressed("valle_pesado"):
			if not _carga_lenta and pos >= _def_ataque.carga_ventana_clip_inicio * _ataque_largo:
				_carga_lenta = true
				if _anim != null:
					_anim.speed_scale = _ataque_velocidad \
							* _def_ataque.carga_ventana_escala
			if _carga_lenta:
				_tiempo_ventana_carga += delta
				if _tiempo_ventana_carga >= _def_ataque.duracion_ventana_carga():
					_multiplicador_carga = _def_ataque.carga_dano_max
					_carga_lenta = false
					_en_carga = false
					_accion = "ataque"
					if _anim != null:
						_anim.speed_scale = _ataque_velocidad
		else:
			if _carga_lenta:
				_multiplicador_carga = _def_ataque.multiplicador_carga(_tiempo_ventana_carga)
			_carga_lenta = false
			_en_carga = false
			_accion = "ataque"
			if _anim != null:
				_anim.speed_scale = _ataque_velocidad
	if not _aplicar_avance_ataque():
		_frenar(delta)
	pos = _posicion_anim_ataque()
	if not _golpe_aplicado and pos >= _ataque_contacto * _ataque_largo:
		var mult := _multiplicador_carga if _def_ataque.cargable else 1.0
		_aplicar_ataque(_def_ataque, mult)
		_golpe_aplicado = true
	if pos >= _ataque_largo - 0.01 or (_anim != null and not _anim.is_playing()):
		_terminar_ataque()


func _terminar_ataque() -> void:
	_def_ataque = null
	_ataque_anim = ""
	_ataque_largo = 0.0
	_accion = ""
	_en_carga = false
	_carga_lenta = false
	_ventana_carga_activa = false
	_ventana_salida_t = -1.0
	_multiplicador_carga = 1.0
	if _anim != null:
		_anim.speed_scale = 1.0
	if _ataque_diferido != "":
		var id := _ataque_diferido
		_ataque_diferido = ""
		var diferido := DEFINICION.ataque_por_id(id)
		if diferido != null:
			_empezar_ataque(diferido, String(diferido.animacion), false)
	if _accion == "" and _buffer_ataque > 0.0:
		_buffer_ataque = 0.0
		_empezar_ataque_ligero(Vector2.ZERO)


func _aplicar_avance_ataque() -> bool:
	if _def_ataque == null or _def_ataque.avance <= 0.0:
		return false
	var inicio := _def_ataque.avance_inicio
	var fin := _def_ataque.avance_fin
	if fin <= 0.0:
		fin = _def_ataque.anticipacion_efectiva()
	if fin <= inicio or _tiempo_ataque < inicio or _tiempo_ataque > fin:
		return false
	var distancia := _def_ataque.avance / PIXELES_POR_METRO
	var rapidez := distancia / (fin - inicio)
	var dir := _direccion_mirada()
	velocity.x = dir.x * rapidez
	velocity.z = dir.z * rapidez
	return true


func _aplicar_ataque(def: DefinicionAtaque, multiplicador: float) -> void:
	var zona: DefinicionZona = def.zona
	if zona == null:
		return
	var dir := _direccion_mirada()
	var desplazamiento := Vector3(zona.desplazamiento.x, 0.0, zona.desplazamiento.y) / PIXELES_POR_METRO
	var centro := global_position + desplazamiento
	for objetivo in get_tree().get_nodes_in_group("enemigos_3d"):
		if not is_instance_valid(objetivo) or objetivo == self \
				or not objetivo.has_method("recibir_dano_3d"):
			continue
		if _zona_alcanza(zona, centro, dir, objetivo as Node3D):
			objetivo.call("recibir_dano_3d", def.dano * multiplicador, self, def)


func _zona_alcanza(zona: DefinicionZona, centro: Vector3, dir: Vector3,
		objetivo: Node3D) -> bool:
	var relativo := objetivo.global_position - centro
	relativo.y = 0.0
	var radio_objetivo := 0.45
	var dato: Variant = objetivo.get("radio_hurtbox")
	if dato != null:
		radio_objetivo = float(dato)
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			return relativo.length() <= zona.radio / PIXELES_POR_METRO + radio_objetivo
		DefinicionZona.Forma.CONO:
			if relativo.length() > zona.radio / PIXELES_POR_METRO + radio_objetivo:
				return false
			return relativo.length() < 0.01 or dir.dot(relativo.normalized()) >= cos(zona.angulo)
		DefinicionZona.Forma.RECTANGULO:
			var adelante := relativo.dot(dir)
			var lateral := relativo.dot(Vector3.UP.cross(dir).normalized())
			return absf(adelante) <= zona.tamano.x * 0.5 / PIXELES_POR_METRO + radio_objetivo \
					and absf(lateral) <= zona.tamano.y * 0.5 / PIXELES_POR_METRO + radio_objetivo \
					and adelante >= -radio_objetivo
	return false


func _empezar_esquiva(entrada: Vector2) -> void:
	_esquiva_def = DEFINICION.esquiva_por_id("voltereta")
	if _esquiva_def == null or _muerto:
		return
	if _estado != null and not _estado.gastar_stamina(_esquiva_def.coste_stamina):
		return
	var direccion := _vector_mundo(entrada)
	if direccion.length() < 0.01:
		direccion = _direccion_mirada()
	_direccion_esquiva = direccion.normalized()
	_tiempo_esquiva = 0.0
	_ventana_tras_esquiva = -1.0
	_accion = "esquiva"
	_bloqueo = false
	rotation.y = atan2(_direccion_esquiva.x, _direccion_esquiva.z)
	var nombre := String(_esquiva_def.animacion)
	if _anim != null and _anim.has_animation(nombre):
		var largo := float(_largos.get(nombre, 0.0))
		var total := maxf(_esquiva_def.duracion_total(), 0.01)
		# El clip roll dura 1,17 s y la voltereta 0,58 s: se acelera para que
		# empiece y acabe con el dash, como en el cuerpo 3D del juego 2D.
		_anim.play(nombre, float(MEZCLAS.get(nombre, 0.1)))
		_anim.speed_scale = maxf(largo / total, 0.1)
		_anim_actual = nombre


func _seguir_esquiva(delta: float) -> void:
	_tiempo_esquiva += delta
	var r := clampf(_tiempo_esquiva / maxf(_esquiva_def.duracion, 0.01), 0.0, 1.0)
	var fuera_del_dash := _tiempo_esquiva >= _esquiva_def.duracion
	var velocidad_dash := _esquiva_def.distancia / PIXELES_POR_METRO \
			/ maxf(_esquiva_def.duracion, 0.01) * maxf(_esquiva_def.curva, 1.0)
	if fuera_del_dash:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		velocity.x = _direccion_esquiva.x * velocidad_dash * pow(1.0 - r, _esquiva_def.curva - 1.0)
		velocity.z = _direccion_esquiva.z * velocidad_dash * pow(1.0 - r, _esquiva_def.curva - 1.0)
	if _tiempo_esquiva >= _esquiva_def.duracion_total():
		_accion = ""
		_tiempo_esquiva = 0.0
		_ventana_tras_esquiva = 0.0
		if _ataque_diferido != "":
			var id := _ataque_diferido
			_ataque_diferido = ""
			var diferido := DEFINICION.ataque_por_id(id)
			_empezar_ataque(diferido, String(diferido.animacion) if diferido != null else "", false)
		else:
			_reproducir("idle")


func _es_invulnerable() -> bool:
	return _accion == "esquiva" and _esquiva_def != null \
			and _esquiva_def.invulnerable_en(_tiempo_esquiva)


func _empezar_pocion() -> void:
	_accion = "pocion"
	_tiempo_pocion = 0.0
	_bloqueo = false
	_reproducir("item")


func _empezar_magia() -> void:
	if DEFINICION.magias.is_empty():
		return
	var magia: DefinicionMagia = DEFINICION.magias[0]
	if _estado != null and not _estado.gastar_magia(magia.coste):
		return
	_accion = "magia"
	_magia_tiempo = 0.0
	_magia_tick = 0.0
	_magia_intervalo = magia.intervalo
	_magia_en_pose = false
	if _rayo_visual != null:
		_rayo_visual.visible = true


## Reproduce `cast` de forma nativa mientras se mantiene el rayo. Nunca se
## congela con seek/speed 0: así la mezcla desde idle avanza y el gesto se ve.
func _pose_cast(magia: DefinicionMagia) -> void:
	if _anim == null:
		return
	var nombre := String(magia.animacion)
	if not _anim.has_animation(nombre):
		return
	if _anim_actual == nombre and _anim.is_playing():
		return
	_reproducir(nombre, 0.08, true)
	if _anim != null:
		_anim.speed_scale = 1.6
	_magia_en_pose = true


func _seguir_magia(delta: float, entrada: Vector2) -> void:
	var magia: DefinicionMagia = DEFINICION.magias[0]
	_magia_tiempo += delta
	_magia_tick += delta
	var objetivo := _objetivo if _objetivo != null and is_instance_valid(_objetivo) else _objetivo_mas_cercano()
	_actualizar_rayo(objetivo, magia)
	if _magia_tiempo > magia.tiempo_incluido and _estado != null:
		if not _estado.consumir_magia(magia.coste_por_segundo * delta):
			_terminar_magia()
			return
	if _magia_tick >= _magia_intervalo:
		_magia_tick = 0.0
		if objetivo != null and _objetivo_en_rayo(objetivo, magia):
			objetivo.call("recibir_dano_3d", magia.dano, self, null)
	# Quieto: clip cast normal; andando: ciclo cast_walk.
	if entrada.length() > 0.05:
		_magia_en_pose = false
		var dir := _vector_mundo(entrada).normalized()
		velocity.x = move_toward(velocity.x, dir.x * velocidad_caminar, aceleracion * delta)
		velocity.z = move_toward(velocity.z, dir.z * velocidad_caminar, aceleracion * delta)
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(giro * delta, 0.0, 1.0))
		_reproducir("cast_walk")
	else:
		_frenar(delta)
		_pose_cast(magia)


func _objetivo_en_rayo(objetivo: Node3D, magia: DefinicionMagia) -> bool:
	var delta := objetivo.global_position - global_position
	delta.y = 0.0
	if delta.length() > magia.alcance:
		return false
	return delta.length() < 0.01 or _direccion_mirada().dot(delta.normalized()) >= cos(magia.angulo)


func _terminar_magia() -> void:
	if _accion == "magia":
		_accion = ""
	if _rayo_visual != null:
		_rayo_visual.visible = false
	_magia_en_pose = false
	_magia_cast_restante = 0.0
	_reproducir("idle")


func _crear_rayo_visual() -> void:
	_rayo_malla = ImmediateMesh.new()
	_rayo_material = StandardMaterial3D.new()
	_rayo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rayo_material.albedo_color = Color(0.65, 0.8, 1.0, 0.9)
	_rayo_material.emission_enabled = true
	_rayo_material.emission = Color(0.3, 0.65, 1.0)
	_rayo_material.emission_energy_multiplier = 3.0
	_rayo_visual = MeshInstance3D.new()
	_rayo_visual.name = "RayoMagico"
	_rayo_visual.mesh = _rayo_malla
	_rayo_visual.visible = false
	add_child(_rayo_visual)


func _crear_marcador_objetivo() -> void:
	var esfera := SphereMesh.new()
	esfera.radius = 0.16
	esfera.height = 0.32
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.78, 0.28, 0.92)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.55, 0.12)
	material.emission_energy_multiplier = 1.5
	_marcador_objetivo = MeshInstance3D.new()
	_marcador_objetivo.name = "MarcadorObjetivo3D"
	_marcador_objetivo.mesh = esfera
	_marcador_objetivo.material_override = material
	_marcador_objetivo.visible = false
	add_child(_marcador_objetivo)


func _actualizar_marcador_objetivo() -> void:
	if _marcador_objetivo == null:
		return
	var activo := _objetivo != null and is_instance_valid(_objetivo) \
			and not bool(_objetivo.get("_muerto"))
	_marcador_objetivo.visible = activo
	if activo:
		_marcador_objetivo.global_position = _objetivo.global_position + Vector3(0.0, 2.4, 0.0)


func _actualizar_rayo(objetivo: Node3D, magia: DefinicionMagia) -> void:
	if _rayo_malla == null:
		return
	var inicio := global_position + Vector3(0.0, 1.25, 0.0)
	var fin := inicio + _direccion_mirada() * magia.alcance
	if objetivo != null and _objetivo_en_rayo(objetivo, magia):
		fin = objetivo.global_position + Vector3(0.0, 0.8, 0.0)
	_rayo_malla.clear_surfaces()
	_rayo_malla.surface_begin(Mesh.PRIMITIVE_LINES, _rayo_material)
	_rayo_malla.surface_add_vertex(to_local(inicio))
	_rayo_malla.surface_add_vertex(to_local(fin))
	_rayo_malla.surface_end()


func _al_recibir_dano(_cantidad: float) -> void:
	if _estado == null:
		return
	_accion = ""
	_def_ataque = null
	_ataque_anim = ""
	_carga_input = false
	_en_carga = false
	_carga_lenta = false
	_ventana_carga_activa = false
	_ventana_salida_t = -1.0
	_ataque_diferido = ""
	_parry_tiempo = -1.0
	_magia_en_pose = false
	_magia_cast_restante = 0.0
	if _rayo_visual != null:
		_rayo_visual.visible = false
	if _estado.ps <= 0.0:
		_muerto = true
		_bloqueo = false
		_escalon_activo = false
		_reproducir("die", float(MEZCLAS.get("die", 0.12)), true)
		return
	if _bloqueo:
		return
	# Reacción de daño: el clip `hurt` (1,6 s) se acelera para durar
	# DURACION_HURT y bloquear la acciones mientras se reproduce entero.
	_accion = "hurt"
	_tiempo_hurt = 0.0
	_escalon_activo = false
	_reproducir("hurt", float(MEZCLAS.get("hurt", 0.08)), true)
	if _anim != null and _anim.has_animation("hurt"):
		_anim.speed_scale = maxf(float(_largos.get("hurt", DURACION_HURT)) / DURACION_HURT, 0.1)


func _ataque_en_arco(atacante: Node3D) -> bool:
	if atacante == null:
		return true
	var hacia := atacante.global_position - global_position
	hacia.y = 0.0
	return hacia.length() < 0.01 or _direccion_mirada().dot(hacia.normalized()) >= 0.0


func _gastar_stamina(cantidad: float) -> bool:
	if _estado == null:
		return true
	return _estado.gastar_stamina(cantidad)


func _objetivo_mas_cercano() -> Node3D:
	var mejor: Node3D
	var distancia := INF
	for candidato in get_tree().get_nodes_in_group("enemigos_3d"):
		if not candidato is Node3D or bool(candidato.get("_muerto")):
			continue
		var d := global_position.distance_squared_to((candidato as Node3D).global_position)
		if d < distancia:
			distancia = d
			mejor = candidato as Node3D
	return mejor


func _encarar_objetivo() -> void:
	if _objetivo == null or not is_instance_valid(_objetivo):
		return
	var d := _objetivo.global_position - global_position
	d.y = 0.0
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.z)


func _mover(entrada: Vector2, delta: float, multiplicador := 1.0) -> void:
	var dir := _vector_mundo(entrada)
	var corriendo := Input.is_action_pressed("valle_correr") and entrada.length() > 0.05
	var velocidad := velocidad_correr if corriendo else velocidad_caminar
	if _bloqueo:
		velocidad *= 0.45
	if _agachado:
		velocidad *= 0.45
	if dir.length() > 0.01:
		dir = dir.normalized()
		velocity.x = move_toward(velocity.x, dir.x * velocidad * multiplicador, aceleracion * delta)
		velocity.z = move_toward(velocity.z, dir.z * velocidad * multiplicador, aceleracion * delta)
		if not _bloqueo and _objetivo == null:
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(giro * delta, 0.0, 1.0))
	else:
		_frenar(delta)
	_aplicar_gravedad(delta)
	_moverse(delta)


## Avanza al personaje; si un escalón pequeño bloquea el paso horizontal, lo
## sube con margen en vez de dejarlo clavado contra el canto.
func _moverse(delta: float) -> void:
	if _escalon_activo:
		_continuar_escalon(delta)
		return
	if _empezar_escalon(delta):
		return
	move_and_slide()


func _empezar_escalon(delta: float) -> bool:
	if altura_escalon <= 0.0 or not is_on_floor() or velocity.y > 0.01:
		return false
	var horizontal := Vector3(velocity.x, 0.0, velocity.z) * delta
	if horizontal.length_squared() < 0.0000001:
		return false
	var choque := KinematicCollision3D.new()
	if not test_move(global_transform, horizontal, choque):
		return false
	if choque.get_normal().y >= cos(floor_max_angle):
		return false
	var altura := _probar_escalon(horizontal)
	if altura < 0.0:
		return false
	_escalon_y = global_position.y
	_escalon_recorrido = 0.0
	global_position.y += altura + MARGEN_ESCALON
	_escalon_activo = true
	velocity.y = 0.0
	return true


## Comprueba si el obstáculo que bloquea el paso es un escalón pisable: sube
## la cápsula la altura máxima y avanza un poco buscando suelo firme por encima
## del suelo actual. Devuelve la altura del escalón, o -1 si no es pisable.
func _probar_escalon(horizontal: Vector3) -> float:
	var subida := Vector3.UP * (altura_escalon + MARGEN_ESCALON)
	if test_move(global_transform, subida):
		return -1.0
	var dir := horizontal
	dir.y = 0.0
	dir = dir.normalized()
	var t := global_transform.translated(subida)
	var avance := 0.0
	while avance < AVANCE_MAX_ESCALON:
		var paso := dir * PASO_SONDEO_ESCALON
		if test_move(t, paso):
			return -1.0
		t.origin += paso
		avance += PASO_SONDEO_ESCALON
		var golpe := _suelo_bajo(t.origin, altura_escalon + MARGEN_ESCALON)
		if golpe.is_empty():
			continue
		var normal: Vector3 = golpe["normal"]
		if normal.y < cos(floor_max_angle):
			continue
		var altura: float = float((golpe["position"] as Vector3).y) - global_position.y
		if altura > 0.02 and altura <= altura_escalon + 0.005:
			return altura
	return -1.0


func _continuar_escalon(delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z) * delta
	_escalon_recorrido += horizontal.length()
	if horizontal.length_squared() < 0.0000001 or _escalon_recorrido > AVANCE_MAX_ESCALON \
			or test_move(global_transform, horizontal):
		_escalon_activo = false
		move_and_slide()
		return
	global_position += horizontal
	velocity.y = 0.0
	var golpe := _suelo_bajo(global_position, altura_escalon + MARGEN_ESCALON + 0.3)
	if golpe.is_empty():
		return
	var normal: Vector3 = golpe["normal"]
	if normal.y < cos(floor_max_angle):
		return
	var suelo_y := float((golpe["position"] as Vector3).y)
	if suelo_y <= _escalon_y + 0.02:
		return
	global_position.y = suelo_y
	velocity.y = 0.0
	_escalon_activo = false


## Rayo vertical bajo los pies para encontrar el suelo pisable del escalón.
func _suelo_bajo(posicion: Vector3, altura_max: float) -> Dictionary:
	var espacio := get_world_3d().direct_space_state
	var desde := posicion + Vector3.UP * 0.1
	var hasta := posicion + Vector3.DOWN * (altura_max + 0.1)
	var consulta := PhysicsRayQueryParameters3D.create(desde, hasta, collision_mask)
	consulta.exclude = [get_rid()]
	return espacio.intersect_ray(consulta)


## ¿El modo debug F2 está editando un personaje? Entonces las flechas no mueven
## al héroe (WASD y el stick siguen disponibles), como en el Jugador 2D.
func _editando_debug() -> bool:
	var modo := get_node_or_null("/root/ModoDebug")
	return modo != null and bool(modo.get("activo")) and modo.get("seleccionado") != null


func _vector_mundo(entrada: Vector2) -> Vector3:
	if entrada.length() <= 0.01:
		return Vector3.ZERO
	if _camara == null or not is_instance_valid(_camara):
		_actualizar_camara()
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if _camara != null:
		var base := _camara.global_transform.basis
		var adelante := -base.z
		adelante.y = 0.0
		adelante = adelante.normalized()
		var derecha := base.x
		derecha.y = 0.0
		derecha = derecha.normalized()
		dir = derecha * entrada.x + adelante * (-entrada.y)
	dir.y = 0.0
	return dir.limit_length(1.0)


func _entrada_movimiento() -> Vector2:
	var entrada := Vector2.ZERO
	if not _editando_debug():
		entrada = Vector2(
			Input.get_axis("ui_left", "ui_right"),
			Input.get_axis("ui_up", "ui_down")
		)
	for codigo in [KEY_A, KEY_D, KEY_W, KEY_S]:
		if Input.is_physical_key_pressed(codigo):
			match codigo:
				KEY_A: entrada.x -= 1.0
				KEY_D: entrada.x += 1.0
				KEY_W: entrada.y -= 1.0
				KEY_S: entrada.y += 1.0
	var stick := Vector2.ZERO
	for dispositivo in 8:
		var candidato := Vector2(
			Input.get_joy_axis(dispositivo, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(dispositivo, JOY_AXIS_LEFT_Y))
		if candidato.length_squared() > stick.length_squared():
			stick = candidato
	if stick.length() > 0.2:
		entrada += stick
	return entrada.limit_length(1.0)


func _actualizar_animacion_movimiento(entrada: Vector2) -> void:
	if _anim == null:
		return
	var velocidad := Vector2(velocity.x, velocity.z).length()
	var moviendo := entrada.length() > 0.05 and velocidad > 0.15
	var corriendo := Input.is_action_pressed("valle_correr")
	if _bloqueo:
		if moviendo:
			_reproducir(_anim_direccional(entrada, false, true))
		else:
			_reproducir("block")
		return
	if _agachado:
		if moviendo:
			_reproducir(_anim_direccional(entrada, false, false, "crouch_walk"))
		else:
			_reproducir("crouch_idle")
		return
	if moviendo:
		if _objetivo != null and is_instance_valid(_objetivo):
			_reproducir(_anim_direccional(entrada, corriendo, false))
		else:
			_reproducir("run" if corriendo else "walk")
	else:
		_reproducir("idle")


## Clip de locomoción según la dirección relativa a la mirada (para fijado,
## guardia o cuclillas). `prefijo` permite usar los clips crouch_walk*.
func _anim_direccional(entrada: Vector2, corriendo: bool, bloqueo: bool,
		prefijo := "") -> String:
	var dir := _vector_mundo(entrada)
	var local := global_transform.basis.inverse() * dir
	if prefijo != "":
		if absf(local.x) > absf(local.z) * 0.65:
			return prefijo + ("_right" if local.x > 0.0 else "_left")
		if local.z < -0.25:
			return prefijo + "_back"
		return prefijo
	if bloqueo:
		if absf(local.x) > absf(local.z) * 0.65:
			return "defense_walk_right" if local.x > 0.0 else "defense_walk_left"
		if local.z < -0.25:
			return "defense_walk_back"
		return "defense_walk"
	if absf(local.x) > absf(local.z) * 0.65:
		if corriendo:
			return "run_right" if local.x > 0.0 else "run_left"
		return "walk_right" if local.x > 0.0 else "walk_left"
	if local.z < -0.25:
		if corriendo:
			return "run_back_fijado" if _anim.has_animation("run_back_fijado") else "run_back"
		return "walk_back"
	if corriendo:
		return "run_fijado" if _anim.has_animation("run_fijado") else "run"
	return "walk"


func _aplicar_gravedad(delta: float) -> void:
	if _escalon_activo:
		velocity.y = 0.0
		return
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravedad * delta


func _frenar(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, aceleracion * 1.4 * delta)
	velocity.z = move_toward(velocity.z, 0.0, aceleracion * 1.4 * delta)


func _direccion_mirada() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()


func _actualizar_camara() -> void:
	if _camara == null or not is_instance_valid(_camara):
		_camara = get_viewport().get_camera_3d()


func _buscar_animation_player(nodo: Node) -> AnimationPlayer:
	if nodo is AnimationPlayer:
		return nodo as AnimationPlayer
	for hijo in nodo.get_children():
		var encontrado := _buscar_animation_player(hijo)
		if encontrado != null:
			return encontrado
	return null


## Reproduce un clip con mezcla; los ciclos de locomoción conservan la fase
## normalizada al alternar (andar/correr/laterales) y cada clip usa la
## velocidad de ciclo que le toca para no patinar.
func _reproducir(nombre: String, mezcla := -1.0, forzar := false) -> void:
	if _anim == null or nombre == "" or not _anim.has_animation(nombre):
		return
	if not forzar and _anim_actual == nombre and _anim.is_playing():
		return
	var m := mezcla
	if m < 0.0:
		m = float(MEZCLAS.get(nombre, MEZCLAS["*"]))
	var fase := -1.0
	if not forzar and _anim_actual != "" and _anim_actual != nombre \
			and _anim_actual in CICLOS and nombre in CICLOS and _anim.is_playing():
		var largo_previo := float(_largos.get(_anim_actual, 0.0))
		if largo_previo > 0.0:
			var actual := _anim.current_animation_position
			fase = fposmod(actual, largo_previo) / largo_previo
	_anim.play(nombre, m)
	_anim.speed_scale = float(_velocidades_anim.get(nombre, 1.0))
	if forzar:
		_anim.seek(0.0, true)
	elif fase >= 0.0 and nombre in CICLOS:
		var largo := float(_largos.get(nombre, 0.0))
		if largo > 0.0:
			_anim.seek(fase * largo, true)
	_anim_actual = nombre
