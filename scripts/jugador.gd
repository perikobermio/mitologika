extends "res://scripts/personaje.gd"
class_name Jugador
## Controlador del héroe: entrada de teclado/mando, rayo mágico con carga,
## parry (R1), cubrirse con retroceso (cuadrado), poción de 2 s (triángulo),
## aura, temblor de cámara, fijado de objetivo (L3/Tab) y sincronización con el
## HUD global (Estado). Todo lo común vive en Personaje. El cuerpo 3D mantiene
## orientación continua de 360°.

const RAYO := preload("res://scripts/rayo.gd")
const AURA := preload("res://shaders/aura.gdshader")
const MARCADOR := preload("res://scripts/marcador_objetivo.gd")
const DERRAPE := preload("res://scripts/derrape.gd")

## Botones del mando, con nombres de PlayStation y su equivalente Xbox:
## X (cruz) ataca, L1 lanza magia, círculo rueda, triángulo bebe poción,
## cuadrado se cubre, R1 hace parry, L3 fija y R3 pasa de objetivo.
## La voltereta usa la dirección del stick izquierdo.
const MANDO_BOTONES := {
	"atacar": JOY_BUTTON_A,
	"rayo": JOY_BUTTON_LEFT_SHOULDER,
	"rodar": JOY_BUTTON_B,
	"pocima": JOY_BUTTON_Y,
	"bloquear": JOY_BUTTON_X,
	"parry": JOY_BUTTON_RIGHT_SHOULDER,
	"fijar": JOY_BUTTON_LEFT_STICK,
	"fijar_siguiente": JOY_BUTTON_RIGHT_STICK,
}
## Acciones del mando que van en un eje: R2 corre.
const MANDO_EJES := {
	"correr": [JOY_AXIS_TRIGGER_RIGHT, 0.5],
}
## Movimiento del mando: stick izquierdo (eje, valor) y cruceta (botón).
const MANDO_MOVIMIENTO := {
	"mando_izquierda": [JOY_AXIS_LEFT_X, -1.0, JOY_BUTTON_DPAD_LEFT],
	"mando_derecha": [JOY_AXIS_LEFT_X, 1.0, JOY_BUTTON_DPAD_RIGHT],
	"mando_arriba": [JOY_AXIS_LEFT_Y, -1.0, JOY_BUTTON_DPAD_UP],
	"mando_abajo": [JOY_AXIS_LEFT_Y, 1.0, JOY_BUTTON_DPAD_DOWN],
}
## Zona muerta de los sticks analógicos.
const ZONA_MUERTA_STICK := 0.2

@export_group("Parry")
## Ventana, en segundos desde que se pulsa, en la que el parry anula el golpe.
@export var parry_ventana_inicio := 0.06
@export var parry_ventana_fin := 0.24
## Tiempo que queda aturdido el enemigo al acertar el parry.
@export var parry_aturdimiento := 2.2

@export_group("Rayo")
## Alcance del rayo en estaturas del abade.
@export var alcance_rayo := 7.392
## Radio base del imán como fracción del alcance.
@export_range(0.0, 1.0) var radio_iman := 0.30
## Margen extra del imán, en fracción del radio del enemigo.
@export_range(0.0, 2.0) var margen_radio_enemigo := 0.50
## Fracción final del tramo hasta el enemigo que se curva al impactar.
@export_range(0.0, 0.8) var fraccion_curva := 0.42
## Daño del rayo a cada enemigo y cada cuánto lo aplica.
@export var dano_rayo := 18.0
@export var intervalo_dano_rayo := 0.30
## Apertura del cono de daño frontal.
@export var angulo_rayo := 0.55
## Chispas por segundo que salen del cuerpo mientras dura el rayo.
@export var chispas_por_segundo := 28.0
## Rayos que corren por el suelo desde los pies, abiertos en abanico.
@export var rayos_suelo := 2
## Un toque de Z dura al menos esto; manteniéndola, el lanzamiento sigue.
@export var duracion_min_rayo := 0.45
## Al girarse, lo que tardan en apagarse los rayos de la dirección anterior.
@export var retirada_al_girar := 0.22
## Segundos de rayo que ya paga el coste inicial; a partir de ahí gasta por segundo.
@export var rayo_tiempo_incluido := 0.45
## Con modelo 3D: segundo de "Lanzar_Magia" en el que salen los rayos.
@export var retardo_rayo := 0.32

var _rayos_fuera := false
var _rayo_mira := PI
var _cast_movil := false
var _t_lanzando := 0.0
var _t_dano_rayo := 0.0
var _rayos: Array[Node2D] = []
var _rayo_principal: Node2D = null
var _chispa_t := 0.0
var _tw_aura: Tween
var _aura: Node2D
var _aura_mat: ShaderMaterial
var _aura_luz: PointLight2D
var _tw_camara: Tween
var _cam_sacudida: Camera2D
var _cam_base := Vector2.ZERO
var _debug_capa: CanvasLayer
var _debug_label: Label
var _debug_visible := false
## Ataque pedido durante la voltereta: se ejecuta al terminar de rodar.
var _ataque_tras_rodar := false
## El ataque actual es el encadenado tras la voltereta: mantiene su dirección
## y no deja mover al héroe.
var _ataque_rodar_activo := false

## Enemigo fijado con L3/Tab. Mientras `_fijado` sea true, el héroe lo mira y
## dirige allí todos sus ataques y magias hasta volver a pulsar el botón.
var _fijado := false
var _objetivo: Node2D
var _marcador: Node2D


func _ready() -> void:
	if definicion == null:
		definicion = preload("res://definiciones/abade.tres")
	super._ready()
	_aplicar_magia_def()
	_crear_aura()
	_crear_debug()
	var estado := _estado()
	if estado:
		estado.configurar(definicion)
		vida = estado.ps
		vida_max = estado.ps_max
		magia = estado.magia
		magia_max = estado.magia_max
		if estado.has_signal("danado"):
			estado.danado.connect(_al_recibir_dano)


## Copia los parámetros del rayo desde la primera magia de la definición.
func _aplicar_magia_def() -> void:
	var def := _magia_por_indice(0)
	if def == null:
		return
	alcance_rayo = def.alcance
	radio_iman = def.radio_iman
	margen_radio_enemigo = def.margen_radio_enemigo
	fraccion_curva = def.fraccion_curva
	dano_rayo = def.dano
	intervalo_dano_rayo = def.intervalo
	angulo_rayo = def.angulo
	chispas_por_segundo = def.chispas_por_segundo
	rayos_suelo = def.rayos_suelo
	duracion_min_rayo = def.duracion_min
	rayo_tiempo_incluido = def.tiempo_incluido
	retardo_rayo = def.retardo
	pose_lanzar = def.pose


func _configurar_control() -> void:
	_add_inputs()


## Antes de la lógica común, si hay objetivo fijado se actualiza la mirada
## hacia él cada frame (también mientras ataca o lanza magia).
func _physics_process(delta: float) -> void:
	if _ataque_rodar_activo and _accion != "attack":
		_ataque_rodar_activo = false
	if _accion == "roll" and Input.is_action_just_pressed("atacar"):
		_ataque_tras_rodar = true
	if not _muerto and Input.is_action_just_pressed("fijar"):
		_alternar_fijado()
	if not _muerto and Input.is_action_just_pressed("fijar_siguiente"):
		_fijar_siguiente()
	if _fijado:
		if _objetivo_activo():
			# Durante la voltereta manda el stick izquierdo y, en el ataque
			# encadenado, se conserva la dirección de la rodada: no se vuelve
			# a mirar al objetivo hasta que termina.
			if _accion != "roll" and not _ataque_rodar_activo:
				_mira = _angulo_hacia(_objetivo.global_position)
				_dir = _dir_de(Vector2(sin(_mira), -cos(_mira)))
				if _cuerpo:
					_cuerpo.orientar(_mira)
		elif _objetivo != null:
			# El objetivo murió o desapareció: se conserva el fijado hasta que
			# el jugador pulse L3 otra vez, pero ya no hay a quién mirar.
			_objetivo = null
			if _marcador != null and is_instance_valid(_marcador):
				_marcador.queue_free()
			_marcador = null
	super._physics_process(delta)


func _actualizar_control(_delta: float) -> void:
	var input := _leer_movimiento()
	if _objetivo_activo():
		_mira = _angulo_hacia(_objetivo.global_position)
		_dir = _dir_de(Vector2(sin(_mira), -cos(_mira)))
	elif input != Vector2.ZERO:
		_dir = _dir_de(input)
		_mira = _angulo_de(input)
	if Input.is_action_just_pressed("parry"):
		_empezar_parry()
		return
	if Input.is_action_just_pressed("atacar"):
		_empezar_ataque(1)
		return
	if Input.is_action_just_pressed("rayo"):
		_empezar_lanzamiento()
		return
	if Input.is_action_just_pressed("bloquear"):
		_empezar_accion("block")
		return
	if Input.is_action_just_pressed("rodar"):
		_empezar_rodar()
		return
	if Input.is_action_just_pressed("pocima"):
		_empezar_pocima()
		return
	var corre := Input.is_action_pressed("correr") and _puede("run")
	_mover(input, corre)
	if input == Vector2.ZERO:
		_anim("idle")
	else:
		_anim("run" if corre else "walk")
	if _cuerpo:
		_cuerpo.orientar(_mira)


func _quiere_encadenar_ataque() -> bool:
	return Input.is_action_just_pressed("atacar")


## El primer golpe se puede hacer sin dejar de moverse; el segundo y el
## tercero paran al héroe para atacar. El ataque encadenado tras la voltereta
## también lo deja quieto.
func _permite_movimiento_ataque(indice: int) -> bool:
	return indice <= 1 and not _ataque_rodar_activo


## Arranca la voltereta. La dirección la elige el stick izquierdo; si está
## centrado, se mantiene la mirada actual (objetivo fijado o última dirección).
func _empezar_rodar(direccion := Vector2.ZERO) -> void:
	_ataque_tras_rodar = false
	_ataque_rodar_activo = false
	if direccion == Vector2.ZERO:
		direccion = _leer_movimiento()
	if direccion != Vector2.ZERO:
		_mira = _angulo_de(direccion)
		_dir = _dir_de(direccion)
	_empezar_accion("roll")


## Al acabar la voltereta: si se pidió ataque, arranca un golpe en la misma
## dirección de la rodada y con fase de reposo al final.
func _fin_accion(nombre: String) -> void:
	if nombre == "roll" and _ataque_tras_rodar:
		_ataque_tras_rodar = false
		_ataque_rodar_activo = true
		_accion = ""
		_cola_ataque = false
		_dejar_derrape()
		_empezar_ataque(1, true, "estocada")
		return
	var era_rodar := _ataque_rodar_activo
	super._fin_accion(nombre)
	if era_rodar and _accion != "attack":
		_ataque_rodar_activo = false


## Deja la marca de derrape en el suelo, justo detrás de la estocada.
func _dejar_derrape() -> void:
	var dir := Vector2(sin(_mira), -cos(_mira) * 0.5).normalized()
	var d := DERRAPE.new()
	add_child(d)
	d.position = Vector2(0, -2)
	d.rotation = dir.angle()


func _mantiene_bloqueo() -> bool:
	return Input.is_action_pressed("bloquear")


## Con objetivo fijado, la mirada no la cambia el movimiento al cubrirse.
func _mirada_fija() -> bool:
	return _objetivo_activo()


## Ángulo continuo (0 = norte, PI/2 = este) hacia un punto.
func _angulo_hacia(pos: Vector2) -> float:
	var v := pos - global_position
	return atan2(v.x, -v.y)


## Fija el enemigo visible más cercano. Si ya hay fijado, lo suelta.
func _alternar_fijado() -> void:
	if _fijado:
		_soltar_objetivo()
		return
	var enemigo := _enemigo_a_la_vista()
	if enemigo == null:
		return
	_fijar(enemigo)


## Pasa al siguiente enemigo visible (R3). Si no había fijado, fija el primero.
func _fijar_siguiente() -> void:
	var lista := _enemigos_a_la_vista()
	if lista.is_empty():
		return
	var indice := 0
	if _objetivo_activo():
		var actual := lista.find(_objetivo)
		if actual >= 0:
			indice = (actual + 1) % lista.size()
	_fijar(lista[indice])


func _fijar(enemigo: Node2D) -> void:
	_fijado = true
	_objetivo = enemigo
	_mira = _angulo_hacia(enemigo.global_position)
	_dir = _dir_de(Vector2(sin(_mira), -cos(_mira)))
	_crear_marcador()


## Enemigo más cercano que esté en pantalla y con línea de visión libre.
func _enemigo_a_la_vista() -> Node2D:
	var lista := _enemigos_a_la_vista()
	return lista[0] if not lista.is_empty() else null


## Lista de enemigos visibles ordenada de más cercano a más lejano.
func _enemigos_a_la_vista() -> Array[Node2D]:
	var lista: Array[Node2D] = []
	var vp := get_viewport().get_visible_rect().grow(8.0)
	var xf := get_viewport().get_canvas_transform()
	for e in get_tree().get_nodes_in_group("enemigos"):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.get("_muerto"):
			continue
		var candidato := e as Node2D
		if not vp.has_point(xf * candidato.global_position):
			continue
		if not _linea_vision(candidato):
			continue
		lista.append(candidato)
	lista.sort_custom(func(a, b):
		return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position)
	)
	return lista


## ¿Hay una pared/objeto estático entre el héroe y el objetivo?
func _linea_vision(objetivo: Node2D) -> bool:
	var espacio := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position, objetivo.global_position)
	q.collision_mask = 1
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.exclude = [get_rid()]
	var hit := espacio.intersect_ray(q)
	if hit.is_empty():
		return true
	return not (hit.get("collider") is StaticBody2D)


## El objetivo sigue existiendo y vivo. No se comprueba pantalla ni visión:
## una vez fijado se mantiene hasta pulsar L3 otra vez.
func _objetivo_activo() -> bool:
	return _objetivo != null and is_instance_valid(_objetivo) and not _objetivo.get("_muerto")


func _soltar_objetivo() -> void:
	_fijado = false
	_objetivo = null
	if _marcador != null and is_instance_valid(_marcador):
		_marcador.queue_free()
	_marcador = null


func _crear_marcador() -> void:
	if _marcador != null and is_instance_valid(_marcador):
		_marcador.queue_free()
	var m: Node2D = MARCADOR.new()
	m.set("objetivo", _objetivo)
	var raiz := get_tree().current_scene
	if raiz == null:
		raiz = get_tree().root
	raiz.add_child(m)
	_marcador = m


func _al_onda() -> void:
	_sacudir_camara()


## Golpe al héroe: el parry perfecto lo anula; si falla, bloqueo y voltereta
## modifican el daño y el resto va a los PS globales.
func recibir_golpe(cantidad: float, atacante: Node = null) -> void:
	if _muerto:
		return
	if _accion == "parry" and _en_ventana_parry():
		_parry_exitoso(atacante)
		return
	if _accion == "roll" and invulnerable_rodando:
		return
	# Si el héroe estaba atacando, el impacto corta su golpe pendiente.
	_interrumpir_ataque()
	if _accion == "block":
		cantidad *= 1.0 - reduccion_bloqueo
		_aplicar_retroceso(atacante)
	var estado := _estado()
	if estado:
		estado.danar(cantidad)
	else:
		super.recibir_golpe(cantidad, atacante)


func _empezar_parry() -> void:
	if not _puede_parry():
		return
	_accion = "parry"
	_t_parry = 0.0
	_anim("block")
	if _cuerpo:
		_cuerpo.retener(pose_bloqueo)


func _puede_parry() -> bool:
	return _accion == "" and not _muerto and _aturdido <= 0.0 \
		and _cuerpo != null and _puede("block")


func _en_ventana_parry() -> bool:
	return _accion == "parry" and _t_parry >= parry_ventana_inicio \
		and _t_parry <= parry_ventana_fin


## Parry perfecto: anula el golpe, aturde al atacante y deja al héroe libre
## para contraatacar durante el aturdimiento.
func _parry_exitoso(atacante: Node) -> void:
	if atacante != null and is_instance_valid(atacante) and atacante.has_method("aturdir"):
		atacante.aturdir(parry_aturdimiento)
	_accion = ""
	_t_parry = 0.0
	if _cuerpo:
		_cuerpo.liberar()
	_anim("idle")
	_sacudir_camara(5.0, 0.16)
	_visual.modulate = Color(1.8, 1.8, 1.8, 1.0)
	var tw := create_tween()
	tw.tween_property(_visual, "modulate", Color.WHITE, 0.20)


## Poción: 2 s bebiendo e indefenso. Al terminar, recupera todos los PS.
func _empezar_pocima() -> void:
	if _accion != "" or _muerto or _aturdido > 0.0:
		return
	_accion = "pocima"
	_t_pocima = 0.0
	_anim("item")


func _al_terminar_pocima() -> void:
	var estado := _estado()
	if estado:
		estado.curar(estado.ps_max)
	else:
		vida = vida_max
	_visual.modulate = Color(0.65, 1.0, 0.65, 1.0)
	var tw := create_tween()
	tw.tween_property(_visual, "modulate", Color.WHITE, 0.25)


func _al_recibir_dano(_cantidad: float) -> void:
	var estado := _estado()
	if _magia_activa:
		_terminar_lanzamiento()
	var sin_ps: bool = (estado.ps <= 0.0) if estado else (vida <= 0.0)
	if sin_ps:
		_aplicar_agachado(false)
		if sparring:
			_morir_sparring()
		else:
			_muerto = true
			_accion = "die"
			_anim("die")
	elif _accion == "pocima":
		# Bebiendo: sigue indefenso y bebiendo aunque reciba daño. Si muere,
		# no llega a curarse.
		pass
	elif _accion != "block" and _puede("hurt"):
		_aplicar_agachado(false)
		_accion = "hurt"
		_anim("hurt")


## Al revivir en sparring, restaura los PS globales y limpia el rayo/aura.
func _al_revivir() -> void:
	var estado := _estado()
	if estado:
		estado.curar(estado.ps_max)
		vida = estado.ps
		vida_max = estado.ps_max
	_magia_activa = false
	_cast_movil = false
	_rayos_fuera = false
	_t_lanzando = 0.0
	_ataque_tras_rodar = false
	_ataque_rodar_activo = false
	_soltar_rayos()
	_apagar_aura()


## Autoload con PS y magia (scenes/estado.tscn); null si no está cargado.
func _estado() -> Node:
	return get_node_or_null("/root/Estado")


func _empezar_lanzamiento() -> void:
	var def := _magia_por_indice(0)
	if def:
		_magia_def = def
	var estado := _estado()
	var coste: float = def.coste if def else (estado.coste_rayo if estado else 10.0)
	# Solo se comprueba: el coste se paga cuando la carga pasa a ataque.
	if estado:
		if not estado.tiene_magia(coste):
			return   # sin magia suficiente: la barra parpadea
	elif magia < coste:
		return
	_magia_activa = true
	_t_lanzando = 0.0
	_t_dano_rayo = 0.0
	var en_movimiento := _leer_movimiento() != Vector2.ZERO
	if en_movimiento and _puede("cast_walk"):
		_anim("cast_walk")
		_cuerpo.orientar(_mira)
		_cast_movil = true
		_rayos_fuera = false
	elif _puede("cast"):
		_anim("cast")
		_cuerpo.retener(pose_lanzar)   # brazo extendido mientras se mantenga Z
		_cuerpo.orientar(_mira)
		_cast_movil = false
		_rayos_fuera = false
	else:
		_anim("idle")
		_cast_movil = false
		_rayos_fuera = false
	# el abade irradia mientras carga
	_aura.visible = true
	if _tw_aura:
		_tw_aura.kill()
	_tw_aura = create_tween()
	_tw_aura.tween_method(_brillo, float(_aura_mat.get_shader_parameter("intensidad")), 1.0, 0.12)


## La base llama a este hook mientras _magia_activa está a true.
func _seguir_magia(delta: float) -> void:
	_seguir_lanzando(delta)


## Mientras se mantiene Z (o hasta la duración mínima): se puede andar y
## apuntar; los rayos de antes se apagan y salen otros hacia donde apunta.
func _seguir_lanzando(delta: float) -> void:
	_t_lanzando += delta
	var input := _leer_movimiento()
	var en_movimiento := input != Vector2.ZERO
	if en_movimiento:
		_dir = _dir_de(input)
		if not _objetivo_activo():
			_mira = _angulo_de(input)
	# Alterna entre la pose de casteo quieto y el ciclo de andar lanzando.
	if en_movimiento != _cast_movil:
		if en_movimiento and _puede("cast_walk"):
			_anim("cast_walk")
			_cast_movil = true
		elif not en_movimiento and _puede("cast"):
			_anim("cast")
			_cuerpo.retener(pose_lanzar)
			_cast_movil = false
	if _cuerpo:
		_cuerpo.orientar(_mira)
	# Mientras lanza también se mueve (a velocidad de caminar).
	if input == Vector2.ZERO:
		velocity = Vector2.ZERO
	else:
		velocity = Vector2(input.x, input.y * 0.5).normalized() * walk_speed
	move_and_slide()

	if not _rayos_fuera:
		# Si se suelta antes de completar la carga, no se lanza ni se gasta.
		if not Input.is_action_pressed("rayo"):
			_cancelar_lanzamiento()
			return
		if _t_lanzando < retardo_rayo:
			return
		if not _pagar_coste_rayo():
			_cancelar_lanzamiento()
			return
		_lanzar_rayos()
		_rayos_fuera = true
		_t_lanzando = 0.0   # desde aquí cuentan la duración mínima y el gasto
		_t_dano_rayo = 0.0
		_dano_rayo()
	elif (_objetivo_activo() or input != Vector2.ZERO) and absf(wrapf(_mira - _rayo_mira, -PI, PI)) > 0.08:
		# El apuntado es continuo: al cambiar de ángulo se renuevan los rayos.
		# Con objetivo fijado también se renuevan si el enemigo se mueve.
		_soltar_rayos(retirada_al_girar)
		_lanzar_rayos()
	# El rayo grande se curva hacia el enemigo más cercano dentro del imán.
	_imantar_rayo()
	# Daño del rayo mientras se mantiene la invocación.
	_t_dano_rayo += delta
	if _t_dano_rayo >= intervalo_dano_rayo:
		_t_dano_rayo = 0.0
		_dano_rayo()
	_chispa_t += delta * chispas_por_segundo
	while _chispa_t >= 1.0:
		_chispa_t -= 1.0
		_lanzar_chispa()
	if _t_lanzando >= duracion_min_rayo and not Input.is_action_pressed("rayo"):
		_terminar_lanzamiento()
		return
	var estado := _estado()
	if estado and _t_lanzando > rayo_tiempo_incluido and not estado.consumir_magia(estado.coste_rayo_por_segundo * delta):
		_terminar_lanzamiento()   # se acabó la magia


func _terminar_lanzamiento() -> void:
	var estaba_movil := _cast_movil
	_magia_activa = false
	_cast_movil = false
	_t_dano_rayo = 0.0
	_soltar_rayos()
	# La pose de invocación quieta solo se remata si no nos estábamos moviendo.
	if not estaba_movil and _puede("cast"):
		_accion = "cast"    # termina la animación (baja el brazo) antes de moverse
		_anim("cast")
		_cuerpo.liberar()
	_apagar_aura()


## Carga cancelada antes de pasar a ataque: no se gasta magia ni sale el rayo.
func _cancelar_lanzamiento() -> void:
	_magia_activa = false
	_cast_movil = false
	_t_lanzando = 0.0
	_t_dano_rayo = 0.0
	_rayos_fuera = false
	_soltar_rayos()
	if _cuerpo:
		_cuerpo.liberar()
	_accion = ""
	_anim("idle")
	_apagar_aura()


## Paga el coste inicial del rayo cuando la carga se completa.
func _pagar_coste_rayo() -> bool:
	var coste: float = _magia_def.coste if _magia_def else 10.0
	var estado := _estado()
	if estado:
		return bool(estado.gastar_magia(coste))
	return gastar_magia(coste)


func _apagar_aura() -> void:
	if _tw_aura:
		_tw_aura.kill()
	_tw_aura = create_tween()
	_tw_aura.tween_method(_brillo, float(_aura_mat.get_shader_parameter("intensidad")), 0.0, 0.4)
	_tw_aura.tween_callback(func(): _aura.visible = false)


func _soltar_rayos(tiempo := -1.0) -> void:
	for r in _rayos:
		if is_instance_valid(r):
			r.soltar(tiempo)
	_rayos.clear()
	_rayo_principal = null


## Radio aproximado del cuerpo del enemigo, en píxeles de pantalla.
func _radio_enemigo(objetivo: Node2D) -> float:
	var f := factor_perspectiva
	var fp = objetivo.get("factor_perspectiva")
	if fp != null:
		f = float(fp)
	return ESTATURA * f * 0.30


## Enemigo más pegado al haz que esté dentro del radio del imán (o null).
func _enemigo_iman() -> Node2D:
	# Con objetivo fijado, el rayo va directamente a él.
	if _objetivo_activo():
		return _objetivo
	var dir := Vector2(sin(_mira), -cos(_mira) * 0.5)
	if dir.length() < 0.001:
		return null
	var dir_n := dir.normalized()
	var perp := Vector2(-dir_n.y, dir_n.x)
	var alcance := alcance_rayo * ESTATURA * factor_perspectiva * dir.length()
	var mejor: Node2D = null
	var mejor_lateral := INF
	var mejor_avance := INF
	for enemigo in get_tree().get_nodes_in_group("enemigos"):
		if not is_instance_valid(enemigo) or not (enemigo is Node2D):
			continue
		if enemigo.get("_muerto"):
			continue
		var objetivo := enemigo as Node2D
		var v: Vector2 = objetivo.global_position - global_position
		var avance := v.dot(dir_n)
		if avance < 0.0 or avance > alcance + 14.0:
			continue
		var radio := radio_iman * alcance + margen_radio_enemigo * _radio_enemigo(objetivo)
		var lateral := absf(v.dot(perp))
		if lateral > radio:
			continue
		if lateral < mejor_lateral - 0.5 or (absf(lateral - mejor_lateral) <= 0.5 and avance < mejor_avance):
			mejor = objetivo
			mejor_lateral = lateral
			mejor_avance = avance
	return mejor


## Curva el rayo principal para que pase por el enemigo más cercano que esté
## dentro del radio del imán. Si no hay ninguno, lo deja recto.
func _imantar_rayo() -> void:
	if not is_instance_valid(_rayo_principal) or not _rayos_fuera:
		return
	var rayo := _rayo_principal
	var objetivo := _enemigo_iman()
	if objetivo:
		var f_obj := factor_perspectiva
		var fp = objetivo.get("factor_perspectiva")
		if fp != null:
			f_obj = float(fp)
		var centro := objetivo.global_position + Vector2(0.0, -ESTATURA * 0.5 * f_obj)
		rayo.call("apuntar_a", rayo.to_local(centro), fraccion_curva)
	else:
		rayo.call("apuntar_a", Vector2(float(rayo.get("largo")), 0.0), fraccion_curva)


## Aplica el daño del rayo: cono frontal y corredor del imán.
func _dano_rayo() -> void:
	var a := _mira
	var dir := Vector2(sin(a), -cos(a) * 0.5)
	if dir.length() < 0.001:
		return
	var alcance := alcance_rayo * ESTATURA * factor_perspectiva * dir.length()
	var dir_n := dir.normalized()
	var perp := Vector2(-dir_n.y, dir_n.x)
	var cos_limite := cos(angulo_rayo)
	for enemigo in get_tree().get_nodes_in_group("enemigos"):
		if not is_instance_valid(enemigo) or not (enemigo is Node2D):
			continue
		if enemigo.get("_muerto"):
			continue
		var objetivo := enemigo as Node2D
		var v: Vector2 = objetivo.global_position - global_position
		var dist := v.length()
		if dist < 1.0 or dist > alcance + 14.0:
			continue
		var avance := v.dot(dir_n)
		var radio := radio_iman * alcance + margen_radio_enemigo * _radio_enemigo(objetivo)
		var en_cono := dir_n.dot(v / dist) >= cos_limite
		var en_iman := avance >= 0.0 and absf(v.dot(perp)) <= radio
		if not (en_cono or en_iman):
			continue
		if enemigo.has_method("recibir_golpe"):
			enemigo.recibir_golpe(dano_rayo)


## Rayo hacia donde apunta, sobre el plano del suelo (isométrico 2:1).
func _lanzar_rayos() -> void:
	var a := _mira
	_rayo_mira = a
	var f := factor_perspectiva
	var suelo := Vector2(sin(a), -cos(a) * 0.5)
	var rayo: Node2D = RAYO.new()
	rayo.largo = alcance_rayo * ESTATURA * f * suelo.length()
	rayo.ancho = 30.0 * f
	rayo.ramas = 7
	rayo.margen = 2.2
	rayo.rotation = suelo.angle()
	rayo.position = Vector2(0, -ESTATURA * 0.55 * f) + suelo.normalized() * 8.0 * f
	add_child(rayo)
	_rayos.append(rayo)
	_rayo_principal = rayo
	for k in rayos_suelo:
		var abre := 0.0 if rayos_suelo == 1 else lerpf(-0.35, 0.35, float(k) / (rayos_suelo - 1))
		var b := a + abre + randf_range(-0.08, 0.08)
		var dir_suelo := Vector2(sin(b), -cos(b) * 0.5)
		var r: Node2D = RAYO.new()
		r.largo = alcance_rayo * ESTATURA * f * dir_suelo.length() * randf_range(0.55, 0.8)
		r.ancho = 16.0 * f
		r.hilos = 1
		r.con_luz = false
		r.fuerza = 0.6
		r.t_avance = 0.18 + 0.06 * k
		r.rotation = dir_suelo.angle()
		r.position = Vector2(0, -1.0) + dir_suelo.normalized() * 4.0 * f
		add_child(r)
		move_child(r, 0)   # por debajo del abade: van por el suelo
		_rayos.append(r)


## Rayito corto que sale de un punto del cuerpo hacia fuera.
func _lanzar_chispa() -> void:
	var f := factor_perspectiva
	var desde := Vector2(randf_range(-9, 9), randf_range(-42, -6)) * f
	var centro := Vector2(0, -ESTATURA * 0.5) * f
	var hacia := (desde - centro).normalized().rotated(randf_range(-0.6, 0.6))
	if hacia == Vector2.ZERO:
		hacia = Vector2.RIGHT.rotated(randf() * TAU)
	var c: Node2D = RAYO.new()
	c.largo = randf_range(18, 38) * f
	c.ancho = 12.0 * f
	c.hilos = 1 + randi() % 2
	c.ramas = 2
	c.margen = 2.0
	c.con_luz = false
	c.t_avance = 0.04
	c.duracion = randf_range(0.03, 0.09)
	c.t_retirada = 0.08
	c.rotation = hacia.angle()
	c.position = desde
	add_child(c)


## Copia del sprite con el shader de aura encima, y una luz en el pecho.
func _crear_aura() -> void:
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = AURA
	_aura_mat.set_shader_parameter("intensidad", 0.0)
	if _cuerpo:
		var s := Sprite2D.new()   # comparte la textura viva del viewport
		s.texture = _cuerpo.texture
		s.centered = false
		s.offset = _cuerpo.offset
		s.scale = _cuerpo.scale
		_aura_mat.set_shader_parameter("radio", 9.0 * 0.42 / _cuerpo.scale.x)
		_aura = s
	else:
		var a := AnimatedSprite2D.new()
		a.sprite_frames = _sprite.sprite_frames
		a.centered = false
		a.offset = _sprite.offset
		a.scale = _sprite.scale
		a.speed_scale = 0.0
		_aura = a
	_aura.name = "Aura"
	_aura.material = _aura_mat
	_aura.visible = false
	_visual.add_child(_aura)
	_aura_luz = PointLight2D.new()
	_aura_luz.texture = RAYO._textura_luz()
	_aura_luz.color = Color(0.45, 0.7, 1.0)
	_aura_luz.texture_scale = 0.45
	_aura_luz.position = Vector2(0, -ESTATURA * 0.55)
	_aura_luz.energy = 0.0
	_visual.add_child(_aura_luz)


func _brillo(v: float) -> void:
	_aura_mat.set_shader_parameter("intensidad", v)
	_aura_luz.energy = 1.3 * v


## Overlay de depuración (F3): ejes crudos, vector de entrada, velocidad y
## orientación. Sirve para comprobar mandos y el movimiento de 360°.
func _crear_debug() -> void:
	_debug_capa = CanvasLayer.new()
	_debug_capa.layer = 20
	add_child(_debug_capa)
	_debug_label = Label.new()
	_debug_label.position = Vector2(16, 96)
	_debug_label.add_theme_font_size_override("font_size", 13)
	_debug_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.55))
	_debug_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_debug_label.add_theme_constant_override("outline_size", 3)
	_debug_label.visible = false
	_debug_capa.add_child(_debug_label)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_debug_visible = not _debug_visible
		if _debug_label:
			_debug_label.visible = _debug_visible


func _actualizar_debug() -> void:
	if not _debug_visible or _debug_label == null:
		return
	var raw := Vector2.ZERO
	var lineas := ""
	for d in range(8):
		var eje := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		)
		if eje.length() > 0.01:
			lineas += "  d%d=%s\n" % [d, eje]
		if eje.length() > raw.length():
			raw = eje
	var entrada := _leer_movimiento()
	var yaw := 0.0
	if _cuerpo:
		yaw = float(_cuerpo.get("_yaw_obj"))
	_debug_label.text = "F3  pads=%s\nraw=%s\n%sinput=%s\nvel=%s\nmira=%.2f dir=%d yaw=%.2f" % [
		str(Input.get_connected_joypads()), raw, lineas, entrada, velocity, _mira, _dir, yaw]


func _process(_delta: float) -> void:
	var estado := _estado()
	if estado:
		vida = estado.ps
		vida_max = estado.ps_max
		magia = estado.magia
		magia_max = estado.magia_max
	if _aura is AnimatedSprite2D and _aura.visible:
		_aura.animation = _sprite.animation
		_aura.frame = _sprite.frame
	_actualizar_debug()


## Mini terremoto: desplaza la cámara unos píxeles con un temblor que se apaga.
func _sacudir_camara(fuerza := 9.0, duracion := 0.32) -> void:
	if _cam_sacudida == null or not is_instance_valid(_cam_sacudida):
		_cam_sacudida = get_viewport().get_camera_2d()
		if _cam_sacudida == null:
			_cam_sacudida = Camera2D.new()
			_cam_sacudida.position = get_viewport().get_visible_rect().size * 0.5
			var raiz := get_tree().current_scene
			if raiz == null:
				raiz = get_tree().root
			raiz.add_child(_cam_sacudida)
			_cam_sacudida.make_current()
		_cam_base = _cam_sacudida.offset
	if _tw_camara and _tw_camara.is_valid():
		_tw_camara.kill()
		_cam_sacudida.offset = _cam_base
	_tw_camara = create_tween()
	var pasos := 9
	for i in pasos:
		var f := 1.0 - float(i) / float(pasos)
		var desvio := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * fuerza * f
		_tw_camara.tween_property(_cam_sacudida, "offset", _cam_base + desvio, duracion / pasos)
	_tw_camara.tween_property(_cam_sacudida, "offset", _cam_base, 0.04)


## Lee el movimiento con teclas físicas (flechas y WASD) y con el mando.
func _leer_movimiento() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		v.y += 1.0
	# Stick izquierdo: leer el eje crudo del mando para conservar el ángulo
	# analógico. Si está centrado, se usa la cruceta mediante las acciones.
	var mando := Vector2.ZERO
	for d in range(8):
		var eje := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		)
		if eje.length() > mando.length():
			mando = eje
	if mando.length() > ZONA_MUERTA_STICK:
		v += mando
	else:
		v += Input.get_vector("mando_izquierda", "mando_derecha", "mando_arriba", "mando_abajo")
	return v.limit_length(1.0)


func _add_inputs() -> void:
	# Cursores ya están en ui_*; se añade WASD como alternativa.
	var keys := {"ui_left": KEY_A, "ui_right": KEY_D, "ui_up": KEY_W, "ui_down": KEY_S}
	for action in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
		_agregar_evento(action, ev)

	# Teclado: espacio ataca, Z magia, Mayús corre, C cubre, X rueda, E poción, V parry.
	var acciones := {"atacar": KEY_SPACE, "rayo": KEY_Z, "correr": KEY_SHIFT, "bloquear": KEY_C, "rodar": KEY_X, "pocima": KEY_E, "parry": KEY_V, "fijar": KEY_TAB, "fijar_siguiente": KEY_R}
	for nombre in acciones:
		_preparar_accion(nombre, 0.2)
		var ev := InputEventKey.new()
		ev.physical_keycode = acciones[nombre]
		_agregar_evento(nombre, ev)

	# Mando: los mismos botones para las acciones y el stick/cruceta para andar.
	for nombre in MANDO_BOTONES:
		_preparar_accion(nombre, 0.2)
		var boton := InputEventJoypadButton.new()
		boton.button_index = MANDO_BOTONES[nombre]
		_agregar_evento(nombre, boton)
	for nombre in MANDO_EJES:
		_preparar_accion(nombre, 0.2)
		var datos_eje: Array = MANDO_EJES[nombre]
		var eje := InputEventJoypadMotion.new()
		eje.axis = datos_eje[0]
		eje.axis_value = datos_eje[1]
		_agregar_evento(nombre, eje)
	for nombre in MANDO_MOVIMIENTO:
		_preparar_accion(nombre, 0.25)
		var datos: Array = MANDO_MOVIMIENTO[nombre]
		var eje := InputEventJoypadMotion.new()
		eje.axis = datos[0]
		eje.axis_value = datos[1]
		_agregar_evento(nombre, eje)
		var cruceta := InputEventJoypadButton.new()
		cruceta.button_index = datos[2]
		_agregar_evento(nombre, cruceta)


## Crea la acción si no existe y fija su zona muerta (para el stick).
func _preparar_accion(nombre: String, deadzone: float) -> void:
	if not InputMap.has_action(nombre):
		InputMap.add_action(nombre, deadzone)
	else:
		InputMap.action_set_deadzone(nombre, deadzone)


## Añade un evento a una acción sin duplicarlo (las escenas recargan el héroe).
func _agregar_evento(nombre: String, ev: InputEvent) -> void:
	for existente in InputMap.action_get_events(nombre):
		if existente.is_match(ev, true):
			return
	InputMap.action_add_event(nombre, ev)
