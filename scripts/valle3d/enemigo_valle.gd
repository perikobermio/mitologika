class_name EnemigoValle
extends CharacterBody3D
## Enemigo 3D del valle: misma ficha que el personaje 2D (`DefinicionPersonaje`
## y `DefinicionIA`) pero movido y combatido en el mundo 3D.
##
## Lee el modelo y las animaciones de `definicion.cuerpo`, monta su
## `AnimationPlayer`, patrulla, percibe al héroe (`heroe_3d`), se acerca,
## ejecuta los ataques del combo con sus fases y ventanas, reacciona al daño,
## puede cubrirse y muere/revive. La IA decide aquí; el daño al héroe lo aplica
## `HeroeValle.recibir_golpe_3d` para respetar parry, bloqueo e i-frames.

signal salud_cambiada(actual: float, maxima: float)
signal muerto

const PIXELES_POR_METRO := 25.5
const GRAVEDAD := 24.0
const DURACION_HURT := 0.5
const BarraVida3DScript := preload("res://scripts/valle3d/barra_vida_3d.gd")
## Clips lógicos que deben reproducirse en bucle.
const LOGICOS_BUCLE := ["idle", "walk", "run", "walk_back", "walk_left",
	"walk_right", "run_back", "run_left", "run_right", "block", "cast_walk"]

@export var definicion: DefinicionPersonaje
@export var radio_hurtbox := 0.6
## Maniquí: no se mueve, no patrulla ni percibe; conserva animación, daño,
## muerte y restauración (es el blanco de pruebas 3D).
@export var estatico := false
@export var atacar := true
@export var sparring := false
@export var tiempo_revivir := 2.0
@export var mostrar_barra := true

var vida := 100.0
var vida_max := 100.0
## Alias compatible con el antiguo objetivo de pruebas 3D.
var vida_maxima := 100.0
var velocidad_caminar := 3.0
var velocidad_correr := 3.0
var giro := 10.0

var _muerto := false
var _modelo: Node3D
var _anim: AnimationPlayer
var _animaciones := {}
var _largos := {}
var _velocidad_logica := {}
var _anim_actual := ""
var _clips_ciclo := {}

var _accion := ""
var _def_ataque: DefinicionAtaque
var _ataque_anim := ""
var _ataque_largo := 0.0
var _ataque_contacto := 0.5
var _ataque_velocidad := 1.0
var _ataque_anticipacion := 0.0
var _ataque_duracion := 0.0
var _ataque_tiempo := 0.0
var _ataque_indice := 0
var _ataque_escala := 1.0
var _ataque_yaw := 0.0
var _golpe_aplicado := false
var _ataque_pendiente := -1
var _retardo_pendiente := 0.0
var _indice_combo := 0
var _tiempo_combo := 0.0

var _tiempo_hurt := 0.0
var _tiempo_stun := 0.0
var _bloqueando := false
var _tiempo_bloqueo := 0.0
var _cooldown_bloqueo := 0.0
var _revivir_restante := 0.0

var _objetivo: Node3D
var _home := Vector3.ZERO
var _en_combate := false
var _perdida := 0.0
var _cooldown := 0.0
var _strafe_signo := 1.0
var _strafe_t := 0.0
var _strafe_reloj := 0.0
var _patrulla: Array[Vector3] = []
var _patrulla_indice := 0
var _patrulla_sentido := 1
var _pausa_patrulla := 0.0
var _rng := RandomNumberGenerator.new()
var _barra


func _ready() -> void:
	if definicion == null:
		definicion = preload("res://definiciones/warrok.tres")
	_aplicar_definicion()
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.6
	floor_max_angle = 0.802851
	add_to_group("enemigos_3d")
	_colocar_sobre_suelo()
	_home = global_position
	var semilla := 0
	if definicion.ia != null:
		semilla = definicion.ia.semilla
	if semilla == 0:
		semilla = absi(get_instance_id())
	_rng.seed = semilla + 3571
	_preparar_modelo()
	_preparar_patrulla()
	_crear_barra()
	_reproducir_logico("idle", 0.0, true)
	salud_cambiada.emit(vida, vida_max)


## Si la escena colocó al enemigo a una altura aproximada (p. ej. y = 0), lo
## apoya en la primera superficie sólida de debajo antes de fijar su hogar.
func _colocar_sobre_suelo() -> void:
	if not is_inside_tree():
		return
	var espacio := get_world_3d().direct_space_state
	if espacio == null:
		return
	var consulta := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 15.0, 0.0),
		global_position + Vector3(0.0, -5.0, 0.0))
	consulta.collision_mask = 1
	consulta.exclude = [get_rid()]
	var impacto := espacio.intersect_ray(consulta)
	if not impacto.is_empty():
		global_position.y = (impacto.position as Vector3).y


func _aplicar_definicion() -> void:
	vida_max = definicion.vida_base if definicion != null else 100.0
	vida = vida_max
	vida_maxima = vida_max
	if definicion != null and definicion.movimiento != null:
		velocidad_caminar = maxf(float(definicion.movimiento.walk_speed) / PIXELES_POR_METRO, 0.1)
		velocidad_correr = velocidad_caminar * maxf(
			float(definicion.movimiento.multiplicador_correr), 1.0)
	radio_hurtbox = maxf(radio_hurtbox, 0.05)


func _preparar_modelo() -> void:
	if definicion == null or definicion.cuerpo == null \
			or definicion.cuerpo.modelo_3d == null:
		return
	_modelo = definicion.cuerpo.modelo_3d.instantiate() as Node3D
	if _modelo == null:
		return
	_modelo.name = "Modelo"
	add_child(_modelo)
	_animaciones = definicion.cuerpo.animaciones_3d
	_anim = _buscar_animation_player(_modelo)
	if _anim == null:
		return
	for nombre in _anim.get_animation_list():
		_largos[String(nombre)] = _anim.get_animation(nombre).length
	for logico in _animaciones:
		var clip := str(_animaciones[logico])
		if clip == "" or not _anim.has_animation(clip):
			continue
		if String(logico) in LOGICOS_BUCLE:
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			_clips_ciclo[clip] = true
	# Velocidades de ciclo equivalentes a las del cuerpo 2D.
	var mov := definicion.movimiento
	if mov != null:
		var factor_base := float(mov.walk_speed) / 110.0
		var walk := maxf(float(mov.velocidad_anim_caminar), 0.05) * factor_base
		var run := maxf(float(mov.velocidad_anim_correr), 0.05) * factor_base
		for logico in ["walk", "walk_back", "walk_left", "walk_right"]:
			_velocidad_logica[logico] = walk
		for logico in ["run", "run_back", "run_left", "run_right"]:
			_velocidad_logica[logico] = run


func _crear_barra() -> void:
	if not mostrar_barra:
		return
	_barra = BarraVida3DScript.new()
	_barra.name = "BarraVida3D"
	var altura := 2.65 if String(definicion.nombre) == "warrok" else 1.65
	_barra.position = Vector3(0.0, altura, 0.0)
	add_child(_barra)


func _preparar_patrulla() -> void:
	if estatico or definicion == null or definicion.ia == null \
			or definicion.ia.movimiento == null:
		return
	var mov_ia = definicion.ia.movimiento
	var ruta = mov_ia.patrulla_puntos
	if ruta is Array and not (ruta as Array).is_empty():
		for p in ruta:
			_patrulla.append(_home + Vector3(float(p.x), 0.0, float(p.y)) / PIXELES_POR_METRO)
		return
	var radio := maxf(float(mov_ia.patrulla_radio) / PIXELES_POR_METRO, 0.5)
	var lados := clampi(int(mov_ia.patrulla_puntos_generados), 2, 12)
	if lados == 4:
		# Circuito cuadrado: más fácil de recorrer entre árboles y rocas.
		for i in 4:
			var signo_x := -1.0 if i in [0, 3] else 1.0
			var signo_z := -1.0 if i in [0, 1] else 1.0
			_patrulla.append(_home + Vector3(signo_x * radio, 0.0, signo_z * radio))
	else:
		for i in lados:
			var a := TAU * float(i) / float(lados)
			_patrulla.append(_home + Vector3(cos(a), 0.0, sin(a)) * radio)


func _physics_process(delta: float) -> void:
	if global_position.y < -8.0:
		if not estatico:
			global_position = _home + Vector3(0.0, 0.5, 0.0)
			velocity = Vector3.ZERO
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_cooldown_bloqueo = maxf(_cooldown_bloqueo - delta, 0.0)
	_tiempo_combo += delta
	if _tiempo_combo > 2.2:
		_indice_combo = 0
		_ataque_pendiente = -1

	if _muerto:
		if _accion != "die":
			_terminar_estado()
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		if sparring:
			_revivir_restante -= delta
			if _revivir_restante <= 0.0:
				restaurar()
		return

	if _accion == "hurt":
		_tiempo_hurt -= delta
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		if _tiempo_hurt <= 0.0:
			_terminar_estado()
			_reproducir_logico("idle")
		return

	if _accion == "stun":
		_tiempo_stun -= delta
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		if _tiempo_stun <= 0.0:
			_terminar_estado()
			_reproducir_logico("idle")
		return

	if _accion == "block":
		_tiempo_bloqueo -= delta
		_enfrentar_objetivo(delta)
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		if _tiempo_bloqueo <= 0.0:
			_bloqueando = false
			_terminar_estado()
			_reproducir_logico("idle")
		return

	if _accion == "ataque":
		_seguir_ataque(delta)
		return

	if _retardo_pendiente > 0.0:
		_retardo_pendiente -= delta
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		_reproducir_logico("idle")
		return

	if estatico:
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		_reproducir_logico("idle")
		return

	_actualizar_objetivo()
	if _objetivo == null:
		_patrullar(delta)
		return
	if not _en_combate:
		if _percibe(_objetivo):
			_entrar_combate()
		else:
			_patrullar(delta)
			return
	_combatir(delta)


func _actualizar_objetivo() -> void:
	if _objetivo != null and (not is_instance_valid(_objetivo) \
			or bool(_objetivo.get("_muerto"))):
		_objetivo = null
	if _objetivo == null:
		var heroe := get_tree().get_first_node_in_group("heroe_3d")
		if heroe is Node3D and not bool(heroe.get("_muerto")):
			_objetivo = heroe as Node3D


func _percibe(heroe: Node3D) -> bool:
	if definicion == null or definicion.ia == null \
			or definicion.ia.percepcion == null:
		return false
	var perc = definicion.ia.percepcion
	var a_heroe := heroe.global_position - global_position
	a_heroe.y = 0.0
	var dist := a_heroe.length()
	var rango_vista := float(perc.vision_rango) / PIXELES_POR_METRO
	if dist <= rango_vista:
		var cerca := float(perc.vision_rango_cercano) / PIXELES_POR_METRO
		var en_cono := dist <= cerca or dist < 0.01
		if not en_cono:
			var semiangulo := deg_to_rad(float(perc.vision_angulo) * 0.5)
			en_cono = _direccion_mirada().dot(a_heroe / dist) >= cos(semiangulo)
		if en_cono and (not bool(perc.requiere_linea_vision) or _linea_vision(heroe)):
			return true
	# Oído: pasos (más lejos corriendo) y ataques/magia.
	var velocidad_heroe := 0.0
	var v: Variant = heroe.get("velocity")
	if v is Vector3:
		velocidad_heroe = Vector2(v.x, v.z).length()
	var corriendo := false
	var vc: Variant = heroe.get("velocidad_caminar")
	if vc != null:
		corriendo = velocidad_heroe > float(vc) * 1.35
	var radio_oido := float(perc.oido_radio_correr if corriendo else perc.oido_radio) / PIXELES_POR_METRO
	if velocidad_heroe > 0.25 and dist <= radio_oido:
		return true
	var accion_h := String(heroe.get("_accion")) if heroe.get("_accion") != null else ""
	if accion_h in ["ataque", "carga", "magia"] and dist <= float(perc.oido_radio_ataque) / PIXELES_POR_METRO:
		return true
	return false


func _linea_vision(objetivo: Node3D) -> bool:
	if objetivo == null or not is_instance_valid(objetivo):
		return false
	var espacio := get_world_3d().direct_space_state
	if espacio == null:
		return true
	var desde := global_position + Vector3(0.0, 1.2, 0.0)
	var hasta := objetivo.global_position + Vector3(0.0, 1.0, 0.0)
	var consulta := PhysicsRayQueryParameters3D.create(desde, hasta)
	consulta.collision_mask = 1
	var excluir: Array[RID] = [get_rid()]
	if objetivo is CollisionObject3D:
		excluir.append((objetivo as CollisionObject3D).get_rid())
	consulta.exclude = excluir
	return espacio.intersect_ray(consulta).is_empty()


func _entrar_combate() -> void:
	if estatico:
		return
	_en_combate = true
	_perdida = 0.0
	if definicion.ia == null or definicion.ia.percepcion == null:
		return
	var radio := float(definicion.ia.percepcion.radio_alerta_aliados) / PIXELES_POR_METRO
	for aliado in get_tree().get_nodes_in_group("enemigos_3d"):
		if aliado == self or not is_instance_valid(aliado) or not (aliado is Node3D):
			continue
		if aliado.has_method("_alertar") \
				and (aliado as Node3D).global_position.distance_to(global_position) <= radio:
			aliado.call("_alertar", _objetivo)


func _alertar(heroe: Node3D) -> void:
	if estatico or _muerto or _en_combate:
		return
	_objetivo = heroe
	_entrar_combate()


func _salir_combate() -> void:
	_en_combate = false
	_perdida = 0.0
	_indice_combo = 0
	_ataque_pendiente = -1


func _combatir(delta: float) -> void:
	var heroe := _objetivo
	if heroe == null or not is_instance_valid(heroe) or bool(heroe.get("_muerto")):
		_salir_combate()
		return
	var a_heroe := heroe.global_position - global_position
	a_heroe.y = 0.0
	var dist := a_heroe.length()
	var dir_heroe := a_heroe / dist if dist > 0.01 else _direccion_mirada()

	# Leash y pérdida de vista.
	var ia_mov = definicion.ia.movimiento if definicion.ia != null else null
	if ia_mov != null and float(ia_mov.leash_radio) > 0.0:
		var desde_home := Vector2(global_position.x - _home.x,
			global_position.z - _home.z).length()
		if desde_home > float(ia_mov.leash_radio) / PIXELES_POR_METRO:
			_salir_combate()
			return
	if definicion.ia != null and definicion.ia.percepcion != null:
		if not _linea_vision(heroe):
			_perdida += delta
			if _perdida > float(definicion.ia.percepcion.memoria_segundos):
				_salir_combate()
				return
		else:
			_perdida = 0.0

	_enfrentar_objetivo(delta, dir_heroe)

	var comb = definicion.ia.combate if definicion.ia != null else null
	if atacar and _accion == "" and _cooldown <= 0.0 and _retardo_pendiente <= 0.0:
		var eleccion := _elegir_ataque(heroe, dist)
		if not eleccion.is_empty():
			_empezar_ataque(eleccion[0], int(eleccion[1]), float(eleccion[2]))
			return
	if atacar and _ataque_pendiente >= 0 and _accion == "" and _retardo_pendiente <= 0.0:
		var pendiente: Variant = _ataque_por_indice(_ataque_pendiente)
		if pendiente != null:
			_empezar_ataque(pendiente[0], _ataque_pendiente, float(pendiente[1]))
			return
		_ataque_pendiente = -1

	# Guardia ocasional (opt-in en la ficha de IA).
	if comb != null and comb.puede_bloquear and _accion == "" and not _bloqueando \
			and _cooldown_bloqueo <= 0.0 and _cooldown > 0.0 \
			and dist <= float(comb.bloqueo_distancia) / PIXELES_POR_METRO \
			and _rng.randf() < float(comb.bloqueo_probabilidad):
		_empezar_bloqueo(comb)
		return

	# Spacing, strafe y persecución.
	var preferida := float(comb.distancia_preferida) / PIXELES_POR_METRO if comb != null else 2.5
	var banda := float(comb.banda_muerta) / PIXELES_POR_METRO if comb != null else 0.3
	var retroceso := float(comb.distancia_retroceso) / PIXELES_POR_METRO if comb != null else 1.5
	var dir_mov := Vector3.ZERO
	var rapidez := 0.0
	if dist > preferida + banda:
		dir_mov = dir_heroe
		var correr := comb != null and bool(comb.correr_persecucion) and _tiene_logico("run")
		rapidez = velocidad_correr if correr else velocidad_caminar
		if comb != null:
			rapidez *= maxf(float(comb.acecho_rapidez), 0.05)
		_reproducir_logico("run" if correr else "walk")
	elif dist < retroceso and comb != null and bool(comb.retroceder_si_cerca):
		dir_mov = -dir_heroe
		var factor := maxf(float(comb.retroceso_rapidez), 0.05)
		rapidez = velocidad_caminar * factor
		_reproducir_logico("walk_back" if _tiene_logico("walk_back") else "walk")
	else:
		var moviendo_strafe := false
		rapidez = 0.0
		if comb != null and bool(comb.strafe):
			_strafe_t += delta
			if _strafe_t >= maxf(float(comb.strafe_cambio), 0.05):
				_strafe_t = 0.0
				_strafe_signo = -_strafe_signo
			_strafe_reloj += delta
			var en_rafaga := true
			if float(comb.strafe_duracion) > 0.0 or float(comb.strafe_pausa) > 0.0:
				var ciclo := maxf(float(comb.strafe_duracion) + float(comb.strafe_pausa), 0.05)
				en_rafaga = fmod(_strafe_reloj, ciclo) < maxf(float(comb.strafe_duracion), 0.0)
			if en_rafaga:
				var lateral := Vector3(-dir_heroe.z, 0.0, dir_heroe.x) * _strafe_signo
				var correccion := dir_heroe * clampf((dist - preferida) / maxf(preferida, 0.5), -0.4, 0.4)
				dir_mov = (lateral * maxf(float(comb.strafe_velocidad), 0.05) + correccion).normalized()
				rapidez = velocidad_caminar * maxf(float(comb.strafe_rapidez), 0.05)
				moviendo_strafe = dir_mov.length() > 0.01
		if moviendo_strafe:
			_reproducir_logico("walk")
		else:
			_reproducir_logico("idle")
	_mover(dir_mov, rapidez, delta)


func _elegir_ataque(heroe: Node3D, dist: float) -> Array:
	var opciones := _ataques_combo()
	if opciones.is_empty():
		return []
	var radio_heroe := 0.45
	var rh: Variant = heroe.get("radio_hurtbox")
	if rh != null:
		radio_heroe = float(rh)
	# Si veníamos encadenando un combo, el siguiente golpe tiene prioridad.
	if _ataque_pendiente > 0:
		var sig: Variant = _ataque_por_indice(_ataque_pendiente)
		if sig != null and _alcanza_ataque(sig[0] as DefinicionAtaque, dist, radio_heroe):
			return [sig[0], _ataque_pendiente, sig[1]]
		_ataque_pendiente = -1
	# Combos con varios golpes: continúa la cadena 1→2→3 en orden; si el
	# siguiente no llega, reinicia desde el primero.
	if opciones.size() > 1:
		var siguiente := _indice_combo + 1
		if siguiente >= 1 and siguiente <= opciones.size():
			var par_sig: Variant = _ataque_por_indice(siguiente)
			if par_sig != null and _alcanza_ataque(par_sig[0] as DefinicionAtaque, dist, radio_heroe) \
					and _peso_ataque(siguiente) > 0.0:
				return [par_sig[0], siguiente, par_sig[1]]
		_indice_combo = 0
		var par_ini: Variant = _ataque_por_indice(1)
		if par_ini != null and _alcanza_ataque(par_ini[0] as DefinicionAtaque, dist, radio_heroe) \
				and _peso_ataque(1) > 0.0:
			return [par_ini[0], 1, par_ini[1]]
	# Golpe único o respaldo: primer ataque habilitado que alcance.
	for i in range(1, opciones.size() + 1):
		if _peso_ataque(i) <= 0.0:
			continue
		var par: Variant = _ataque_por_indice(i)
		if par == null:
			continue
		if _alcanza_ataque(par[0] as DefinicionAtaque, dist, radio_heroe):
			return [par[0], i, par[1]]
	return []


func _peso_ataque(indice: int) -> float:
	if definicion.ia == null or definicion.ia.combate == null:
		return 1.0
	var pesos: Array = definicion.ia.combate.ataques_pesos
	if indice - 1 >= 0 and indice - 1 < pesos.size():
		return float(pesos[indice - 1])
	return 1.0


func _ataques_combo() -> Array:
	if definicion == null:
		return []
	var combo := definicion.combo_por_defecto()
	var salida: Array = []
	if combo != null:
		for i in range(1, combo.total() + 1):
			var atk := combo.ataque(i)
			if atk != null and atk.habilitado:
				salida.append(atk)
		return salida
	for a in definicion.combo:
		if a is DefinicionAtaque and (a as DefinicionAtaque).habilitado:
			salida.append(a)
	return salida


func _ataque_por_indice(indice: int) -> Variant:
	var combo := definicion.combo_por_defecto() if definicion != null else null
	if combo != null:
		if indice < 1 or indice > combo.total():
			return null
		var atk := combo.ataque(indice)
		if atk == null:
			return null
		return [atk, combo.multiplicador_dano(indice)]
	var lista := definicion.combo if definicion != null else []
	if indice < 1 or indice > lista.size():
		return null
	var a := lista[indice - 1] as DefinicionAtaque
	return [a, 1.0] if a != null else null


func _alcanza_ataque(atk: DefinicionAtaque, dist: float, radio_objetivo: float) -> bool:
	if atk == null or atk.zona == null:
		return false
	var alcance := float(atk.zona.radio) / PIXELES_POR_METRO + radio_objetivo
	return dist <= alcance * 0.95


func _empezar_ataque(def: DefinicionAtaque, indice: int, escala: float) -> void:
	if def == null or _muerto:
		return
	_def_ataque = def
	_accion = "ataque"
	_ataque_indice = indice
	_ataque_escala = escala
	_ataque_anim = String(def.animacion)
	_ataque_contacto = def.contacto_clip()
	_ataque_anticipacion = maxf(def.anticipacion_efectiva(), 0.001)
	_ataque_tiempo = 0.0
	_golpe_aplicado = false
	_ataque_yaw = rotation.y
	_ataque_pendiente = -1
	_retardo_pendiente = 0.0
	_ataque_largo = 0.0
	var clip := _clip_de(_ataque_anim)
	if _anim != null and clip != "" and _anim.has_animation(clip):
		_ataque_largo = float(_largos.get(clip, 0.0))
	else:
		clip = ""
	_ataque_velocidad = clampf(_ataque_contacto * _ataque_largo / _ataque_anticipacion,
		0.35, 3.5) if _ataque_largo > 0.01 else 1.0
	_ataque_duracion = def.duracion_total()
	if _ataque_largo > 0.01:
		_ataque_duracion = maxf(_ataque_duracion, _ataque_largo / _ataque_velocidad)
	_encarar_objetivo()
	if _anim != null and clip != "":
		_anim.play(clip, 0.06)
		_anim.speed_scale = _ataque_velocidad
		_anim_actual = clip


func _seguir_ataque(delta: float) -> void:
	if _def_ataque == null:
		_terminar_estado()
		return
	_ataque_tiempo += delta
	# Seguimiento durante la anticipación (compromiso del ataque).
	var comb = definicion.ia.combate if definicion.ia != null else null
	var seg := float(_def_ataque.seguimiento)
	if seg < 0.0:
		seg = float(comb.seguimiento_ataque) if comb != null else 0.0
	var fraccion := _ataque_tiempo / maxf(_ataque_anticipacion, 0.001)
	if seg > 0.0 and fraccion <= seg and _objetivo != null and is_instance_valid(_objetivo):
		var giro_vel := deg_to_rad(float(comb.giro_ataque)) if comb != null else deg_to_rad(180.0)
		var giro_max := deg_to_rad(float(comb.giro_ataque_max)) if comb != null else deg_to_rad(60.0)
		var a_obj := _objetivo.global_position - global_position
		a_obj.y = 0.0
		if a_obj.length() > 0.01:
			var deseado := atan2(a_obj.x, a_obj.z)
			var paso := clampf(angle_difference(rotation.y, deseado), -giro_vel * delta, giro_vel * delta)
			var propuesto := rotation.y + paso
			var desvio := angle_difference(_ataque_yaw, propuesto)
			rotation.y = _ataque_yaw + clampf(desvio, -giro_max, giro_max)
	# Avance opcional definido en px sobre el suelo.
	if not _aplicar_avance_ataque():
		_frenar(delta)
	_aplicar_gravedad(delta)
	move_and_slide()
	if _accion != "ataque":
		return
	if not _golpe_aplicado and _ataque_tiempo >= _ataque_anticipacion:
		_golpe_aplicado = true
		_aplicar_golpe()
		if _accion != "ataque":
			return
	if _ataque_tiempo >= _ataque_duracion:
		_terminar_ataque()


func _aplicar_avance_ataque() -> bool:
	if _def_ataque == null or _def_ataque.avance <= 0.0:
		return false
	var inicio := float(_def_ataque.avance_inicio)
	var fin := float(_def_ataque.avance_fin)
	if fin <= 0.0:
		fin = _ataque_anticipacion
	if fin <= inicio or _ataque_tiempo < inicio or _ataque_tiempo > fin:
		return false
	var distancia := float(_def_ataque.avance) / PIXELES_POR_METRO
	var rapidez := distancia / (fin - inicio)
	var dir := _direccion_mirada()
	velocity.x = dir.x * rapidez
	velocity.z = dir.z * rapidez
	return true


func _aplicar_golpe() -> void:
	if _def_ataque == null or _def_ataque.zona == null:
		return
	var heroe := _objetivo
	if heroe == null or not is_instance_valid(heroe):
		heroe = get_tree().get_first_node_in_group("heroe_3d") as Node3D
	if heroe == null or bool(heroe.get("_muerto")):
		return
	if not _linea_vision(heroe):
		return
	var zona := _def_ataque.zona
	var dir := _direccion_mirada()
	var centro := global_position + Vector3(zona.desplazamiento.x, 0.0,
		zona.desplazamiento.y) / PIXELES_POR_METRO
	if _zona_alcanza(zona, centro, dir, heroe):
		heroe.call("recibir_golpe_3d", float(_def_ataque.dano) * _ataque_escala,
			self, _def_ataque)


func _zona_alcanza(zona: DefinicionZona, centro: Vector3, dir: Vector3,
		objetivo: Node3D) -> bool:
	if zona == null:
		return false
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


func _terminar_ataque() -> void:
	var indice_actual := _ataque_indice
	var combo := definicion.combo_por_defecto() if definicion != null else null
	var total := combo.total() if combo != null else _ataques_combo().size()
	if _def_ataque != null and _def_ataque.id != "" and not _muerto:
		_indice_combo = indice_actual
		_tiempo_combo = 0.0
	# Encadena el siguiente golpe del combo si el objetivo sigue cerca.
	if combo != null and indice_actual >= 1 and indice_actual < total and not _muerto:
		var siguiente: Variant = _ataque_por_indice(indice_actual + 1)
		if siguiente != null and _objetivo != null and is_instance_valid(_objetivo):
			var dist := Vector2(_objetivo.global_position.x - global_position.x,
				_objetivo.global_position.z - global_position.z).length()
			var radio_obj := 0.45
			if _objetivo.get("radio_hurtbox") != null:
				radio_obj = float(_objetivo.get("radio_hurtbox"))
			if _alcanza_ataque(siguiente[0] as DefinicionAtaque, dist, radio_obj):
				_ataque_pendiente = indice_actual + 1
				_terminar_estado()
				_reproducir_logico("idle")
				return
	_indice_combo = 0
	_ataque_pendiente = -1
	_terminar_estado()
	_fijar_cooldown()
	_reproducir_logico("idle")


func _fijar_cooldown() -> void:
	var comb = definicion.ia.combate if definicion.ia != null else null
	if comb != null and (float(comb.cooldown_min) > 0.0 or float(comb.cooldown_max) > 0.0):
		var minimo := maxf(float(comb.cooldown_min), 0.0)
		var maximo := maxf(float(comb.cooldown_max), minimo)
		_cooldown = _rng.randf_range(minimo, maximo)
	else:
		var ajustes = definicion.ia.ajustes if definicion.ia != null else null
		if ajustes != null and float(ajustes.cooldown_ataque) > 0.0:
			_cooldown = float(ajustes.cooldown_ataque)
		else:
			_cooldown = 2.5


func _empezar_bloqueo(comb) -> void:
	_bloqueando = true
	_accion = "block"
	_tiempo_bloqueo = maxf(float(comb.bloqueo_duracion), 0.1)
	_cooldown_bloqueo = maxf(float(comb.bloqueo_cooldown), _tiempo_bloqueo)
	_reproducir_logico("block", 0.1, true)


func _terminar_estado() -> void:
	_accion = ""
	_bloqueando = false
	_def_ataque = null
	_ataque_anim = ""
	_ataque_largo = 0.0
	_ataque_tiempo = 0.0
	_golpe_aplicado = false
	if _anim != null:
		_anim.speed_scale = 1.0


func _frenar(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)


func _aplicar_gravedad(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVEDAD * delta


func _mover(dir: Vector3, rapidez: float, delta: float) -> void:
	dir.y = 0.0
	if dir.length_squared() > 0.0001 and rapidez > 0.01:
		dir = dir.normalized()
		velocity.x = move_toward(velocity.x, dir.x * rapidez, 18.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * rapidez, 18.0 * delta)
		if _accion == "":
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z),
				clampf(giro * delta, 0.0, 1.0))
	else:
		_frenar(delta)
	_aplicar_gravedad(delta)
	move_and_slide()


func _enfrentar_objetivo(delta: float, dir := Vector3.ZERO) -> void:
	if _objetivo != null and is_instance_valid(_objetivo):
		var a := _objetivo.global_position - global_position
		a.y = 0.0
		if a.length() > 0.01:
			dir = a.normalized()
	if dir.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z),
			clampf(giro * delta, 0.0, 1.0))


func _encarar_objetivo() -> void:
	if _objetivo == null or not is_instance_valid(_objetivo):
		return
	var a := _objetivo.global_position - global_position
	a.y = 0.0
	if a.length() > 0.01:
		rotation.y = atan2(a.x, a.z)


func _patrullar(delta: float) -> void:
	if _patrulla.is_empty():
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		_reproducir_logico("idle")
		return
	if _pausa_patrulla > 0.0:
		_pausa_patrulla -= delta
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		_reproducir_logico("idle")
		return
	var meta := _patrulla[_patrulla_indice]
	var dir := meta - global_position
	dir.y = 0.0
	if dir.length() < 0.4:
		var ia_mov = definicion.ia.movimiento if definicion.ia != null else null
		var pmin := float(ia_mov.patrulla_pausa_min) if ia_mov != null else 0.8
		var pmax := float(ia_mov.patrulla_pausa_max) if ia_mov != null else 2.5
		_pausa_patrulla = _rng.randf_range(minf(pmin, pmax), maxf(pmin, pmax))
		_avanzar_patrulla()
		_reproducir_logico("idle")
		_frenar(delta)
		_aplicar_gravedad(delta)
		move_and_slide()
		return
	var ia_mov2 = definicion.ia.movimiento if definicion.ia != null else null
	var correr := ia_mov2 != null and bool(ia_mov2.correr_patrulla) and _tiene_logico("run")
	var rapidez := velocidad_correr if correr else velocidad_caminar
	_mover(dir, rapidez, delta)
	_reproducir_logico("run" if correr else "walk")


func _avanzar_patrulla() -> void:
	var ia_mov = definicion.ia.movimiento if definicion.ia != null else null
	var ida_y_vuelta := ia_mov == null or bool(ia_mov.patrulla_ida_y_vuelta)
	if ida_y_vuelta:
		var siguiente := _patrulla_indice + _patrulla_sentido
		if siguiente >= _patrulla.size() or siguiente < 0:
			_patrulla_sentido = -_patrulla_sentido
			siguiente = _patrulla_indice + _patrulla_sentido
		_patrulla_indice = clampi(siguiente, 0, _patrulla.size() - 1)
	else:
		_patrulla_indice = (_patrulla_indice + 1) % _patrulla.size()


# --- API de combate -------------------------------------------------------

func recibir_dano_3d(cantidad: float, atacante: Node3D = null,
		ataque: Resource = null) -> void:
	if _muerto or cantidad <= 0.0:
		return
	var dano := cantidad
	if _accion == "block" and _bloqueado_por_arco(atacante):
		var mov := definicion.movimiento
		var reduccion := float(mov.reduccion_bloqueo) if mov != null else 0.0
		dano *= clampf(1.0 - reduccion, 0.0, 1.0)
		_reproducir_logico("block_react", 0.05, true)
	elif atacante != null and is_instance_valid(atacante) \
			and atacante.is_in_group("heroe_3d") and _accion == "block":
		_bloqueando = false
		_terminar_estado()
	vida = maxf(vida - dano, 0.0)
	salud_cambiada.emit(vida, vida_max)
	if _barra != null:
		_barra.call("fijar", vida, vida_max)
	if atacante != null and is_instance_valid(atacante) and atacante.is_in_group("heroe_3d"):
		_objetivo = atacante
		if not estatico and not _en_combate:
			_entrar_combate()
	if vida <= 0.0:
		_morir()
		return
	if _accion == "block":
		return
	if _accion == "ataque" and _def_ataque != null and bool(_def_ataque.hiperarmadura):
		return
	_reaccionar_hurt()


func _bloqueado_por_arco(atacante: Node3D) -> bool:
	if atacante == null or not is_instance_valid(atacante):
		return true
	var mov := definicion.movimiento if definicion != null else null
	var arco := deg_to_rad(float(mov.arco_bloqueo) if mov != null else 180.0)
	var hacia := atacante.global_position - global_position
	hacia.y = 0.0
	if hacia.length() < 0.01:
		return true
	return _direccion_mirada().dot(hacia.normalized()) >= cos(arco * 0.5)


func _reaccionar_hurt() -> void:
	_ataque_pendiente = -1
	_retardo_pendiente = 0.0
	_indice_combo = 0
	_tiempo_combo = 99.0
	_cooldown = maxf(_cooldown, 0.35)
	_def_ataque = null
	_ataque_anim = ""
	_accion = "hurt"
	_tiempo_hurt = DURACION_HURT
	_reproducir_logico("hurt", 0.05, true)
	if _anim != null and _anim_actual != "" and _anim.has_animation(_anim_actual):
		var largo := float(_largos.get(_anim_actual, 0.0))
		if largo > 0.01:
			_anim.speed_scale = maxf(largo / DURACION_HURT, 0.1)


func _morir() -> void:
	_muerto = true
	_terminar_estado()
	_accion = "die"
	_bloqueo_reset()
	velocity.x = 0.0
	velocity.z = 0.0
	_ataque_pendiente = -1
	_reproducir_logico("die", 0.08, true)
	_revivir_restante = maxf(tiempo_revivir, 0.1)
	muerto.emit()


func _bloqueo_reset() -> void:
	_bloqueando = false
	_tiempo_bloqueo = 0.0


func aturdir(duracion: float) -> void:
	if _muerto:
		return
	_terminar_estado()
	_ataque_pendiente = -1
	_retardo_pendiente = 0.0
	_bloqueo_reset()
	_accion = "stun"
	_tiempo_stun = maxf(duracion, 0.1)
	_reproducir_logico("hurt" if _tiene_logico("hurt") else "idle", 0.05, true)
	velocity.x = 0.0
	velocity.z = 0.0


func restaurar() -> void:
	_muerto = false
	vida = vida_max
	vida_maxima = vida_max
	_terminar_estado()
	_bloqueo_reset()
	_accion = ""
	_tiempo_hurt = 0.0
	_tiempo_stun = 0.0
	_cooldown = 0.0
	_cooldown_bloqueo = 0.0
	_ataque_pendiente = -1
	_retardo_pendiente = 0.0
	_indice_combo = 0
	_tiempo_combo = 0.0
	_en_combate = false
	_perdida = 0.0
	_objetivo = null
	_pausa_patrulla = 0.0
	_patrulla_indice = 0
	_patrulla_sentido = 1
	velocity = Vector3.ZERO
	_reproducir_logico("idle", 0.1, true)
	salud_cambiada.emit(vida, vida_max)
	if _barra != null:
		_barra.call("ocultar")


func esta_oculto_inactivo() -> bool:
	return false


# --- Animación ------------------------------------------------------------

func _tiene_logico(logico: String) -> bool:
	var clip := _clip_de(logico)
	return clip != "" and _anim != null and _anim.has_animation(clip)


func _clip_de(logico: String) -> String:
	if _animaciones.has(logico):
		return str(_animaciones[logico])
	if _anim != null and _anim.has_animation(logico):
		return logico
	return ""


func _reproducir_logico(logico: String, mezcla := -1.0, forzar := false,
		velocidad := -1.0) -> void:
	if _anim == null:
		return
	var clip := _clip_de(logico)
	if clip == "" or not _anim.has_animation(clip):
		return
	if not forzar and _anim_actual == clip and _anim.is_playing():
		return
	var m := mezcla if mezcla >= 0.0 else 0.15
	var fase := -1.0
	if not forzar and _anim_actual != "" and _anim_actual != clip \
			and _clips_ciclo.has(_anim_actual) and _clips_ciclo.has(clip) \
			and _anim.is_playing():
		var largo_previo := float(_largos.get(_anim_actual, 0.0))
		if largo_previo > 0.0:
			fase = fposmod(_anim.current_animation_position, largo_previo) / largo_previo
	_anim.play(clip, m)
	var v := velocidad
	if v < 0.0:
		v = float(_velocidad_logica.get(logico, 1.0))
	_anim.speed_scale = maxf(v, 0.05)
	if forzar:
		_anim.seek(0.0, true)
	elif fase >= 0.0:
		var largo := float(_largos.get(clip, 0.0))
		if largo > 0.0:
			_anim.seek(fase * largo, true)
	_anim_actual = clip


func _direccion_mirada() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()


func _buscar_animation_player(nodo: Node) -> AnimationPlayer:
	if nodo is AnimationPlayer:
		return nodo as AnimationPlayer
	for hijo in nodo.get_children():
		var encontrado := _buscar_animation_player(hijo)
		if encontrado != null:
			return encontrado
	return null
