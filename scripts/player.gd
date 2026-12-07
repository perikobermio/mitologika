extends CharacterBody2D
## El héroe: camina en todas direcciones con los cursores (Mayús: corre; la
## postura usa 8 direcciones), ataca con espacio, lanza rayos mágicos con Z
## (scripts/rayo.gd), bloquea con C, rueda con X y usa objetos con E. También
## se juega con mando: stick/cruceta para moverse, A (verde) ataca, X (azul)
## lanza magia, B (rojo) esquiva, Y (amarillo) usa objetos, LB bloquea y RB corre.
## El tercer golpe del combo remata con una onda expansiva (scripts/onda.gd) y
## deja al abade un segundo expuesto en recuperación.
## recibir_golpe() le quita PS (scripts/estado.gd).
## El origen del nodo son sus pies (para el Y Sort) y la colisión es una pequeña
## forma en los pies.
##
## Cuerpo: un modelo 3D (`modelo_3d`, dibujado por scripts/cuerpo_3d.gd) o, si
## no hay modelo, los sprites de res://assets/characters/ABADEA/<anim>/
## ABADEA_<anim>_<dir>.png con su .json (PixelOver) de frames y fps.

const DIRS: Array[String] = ["n", "ne", "e", "se", "s", "so", "o", "no"]  # sentido horario
const RUTA := "res://assets/characters/ABADEA/%s/ABADEA_%s_%s"
const ANIMS := {"idle": true, "walk": true, "attack": false}  # nombre -> en bucle
## Botones del mando (Xbox): A es el verde, X el azul y B el rojo.
const MANDO_BOTONES := {
	"atacar": JOY_BUTTON_A,
	"rayo": JOY_BUTTON_X,
	"rodar": JOY_BUTTON_B,
	"usar": JOY_BUTTON_Y,
	"bloquear": JOY_BUTTON_LEFT_SHOULDER,
	"correr": JOY_BUTTON_RIGHT_SHOULDER,
}
## Movimiento del mando: stick izquierdo (eje, valor) y cruceta (botón).
const MANDO_MOVIMIENTO := {
	"mando_izquierda": [JOY_AXIS_LEFT_X, -1.0, JOY_BUTTON_DPAD_LEFT],
	"mando_derecha": [JOY_AXIS_LEFT_X, 1.0, JOY_BUTTON_DPAD_RIGHT],
	"mando_arriba": [JOY_AXIS_LEFT_Y, -1.0, JOY_BUTTON_DPAD_UP],
	"mando_abajo": [JOY_AXIS_LEFT_Y, 1.0, JOY_BUTTON_DPAD_DOWN],
}
## Zona útil de cada frame de 512x512 (el resto es transparente) y punto de los pies.
const RECORTE := Rect2i(128, 96, 256, 208)
const PIES := Vector2(256, 264)
const VELOCIDAD_BASE := 110.0
const RAYO := preload("res://scripts/rayo.gd")
const ONDA := preload("res://scripts/onda.gd")
const AURA := preload("res://shaders/aura.gdshader")
const CUERPO_3D := preload("res://scripts/cuerpo_3d.gd")
## Estatura del abade en píxeles a escala 1 (la misma caja que usa escena.gd).
const ESTATURA := 46.0

@export_group("Modelo 3D")
## Modelo del héroe (.glb). Vacío: usa los sprites de ABADEA.
@export var modelo_3d: PackedScene
## Nombre lógico -> animación del modelo ("" si no la tiene). En reposo, sin
## animación "idle", usa la pose de reposo del esqueleto (o, con pose_reposo >= 0,
## la de caminar congelada en ese segundo).
@export var animaciones_3d := {
	"idle": "", "walk": "Caminar", "run": "Correr", "attack": "Ataque_Espada",
	"cast": "Lanzar_Magia", "hurt": "Recibir_Dano", "die": "Morir",
	"block": "Bloquear", "roll": "Esquivar_Rodando", "item": "Activar_Item",
}
@export var pose_reposo := -1.0
## Píxeles de pantalla por metro del modelo (a escala 1).
@export var px_por_metro := 25.5
## Velocidad de la animación de caminar (para que los pies no patinen).
@export var velocidad_anim_caminar := 1.0

@export_group("Movimiento")
## Velocidad de caminar en píxeles por segundo.
@export var walk_speed := VELOCIDAD_BASE
## Al correr (Mayús), la velocidad se multiplica por esto.
@export var multiplicador_correr := 1.9
## Velocidad de la animación de correr (para que los pies no patinen).
@export var velocidad_anim_correr := 1.0

@export_group("Defensa")
## Fracción del daño que se para bloqueando (1 = todo).
@export_range(0.0, 1.0) var reduccion_bloqueo := 0.8
## Segundo de la animación de bloqueo en el que se queda con la espada en alto.
@export var pose_bloqueo := 0.35
## Velocidad de la voltereta en px/s y si durante ella no recibe daño.
@export var velocidad_voltereta := 120.0
## Multiplicador de la velocidad de la animación de esquiva.
@export var velocidad_anim_esquivar := 1.0
@export var invulnerable_rodando := true

@export_group("Ataque")
## Multiplicador de la velocidad de la animación de ataque de los sprites.
## 1.0 = normal, 2.0 = el doble de rápido, 0.5 = la mitad.
@export_range(0.1, 5.0, 0.05) var attack_speed := 1.0
## Multiplicador de la velocidad de la animación de ataque del modelo 3D.
@export_range(0.1, 5.0, 0.05) var velocidad_anim_ataque := 1.0

@export_group("Combate")
## Radio del bastonazo, en píxeles, y daño que hace a cada enemigo.
## Es cuerpo a cuerpo: hay que acercarse (no usa el alcance de la magia).
@export var alcance_golpe := 70.0
@export var danio_golpe := 25.0
## Momento del impacto dentro del ataque (segundos desde que empieza).
@export var retardo_golpe := 0.16

@export_group("Onda del combo")
## Radio de la onda del tercer golpe como múltiplo del alcance del bastón.
@export var multiplicador_radio_onda := 2.0
## Daño de la onda a cada enemigo dentro de su radio.
@export var danio_onda := 20.0
## Segundos extra que el héroe queda expuesto tras el tercer golpe.
@export var recuperacion_tras_combo := 1.0

@export_group("Rayo")
## Alcance del rayo en estaturas del abade (4.8 base +40 % +10 %).
@export var alcance_rayo := 7.392
## Radio base del imán como fracción del alcance. Se le suma un margen
## proporcional al radio del cuerpo del enemigo.
@export_range(0.0, 1.0) var radio_iman := 0.30
## Margen extra del imán, en fracción del radio del enemigo (0.5 = 50 %).
@export_range(0.0, 2.0) var margen_radio_enemigo := 0.50
## Fracción final del tramo hasta el enemigo que se curva al impactar.
@export_range(0.0, 0.8) var fraccion_curva := 0.42
## Daño del rayo a cada enemigo y cada cuánto lo aplica.
@export var dano_rayo := 18.0
@export var intervalo_dano_rayo := 0.30
## Apertura del cono de daño frontal (se suma al corredor del imán).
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
## Con modelo 3D: segundo de "Lanzar_Magia" en el que salen los rayos, y en el que
## se congela (brazo extendido) mientras se mantiene Z.
@export var retardo_rayo := 0.32
@export var pose_lanzar := 0.55

@export_group("Apariencia")
## Escala visual del héroe (1 = tamaño base).
@export var escala_heroe := 1.0

@export_group("Perspectiva")
## Si está activo, el abade cambia de tamaño según su profundidad en la escena.
@export var usar_perspectiva := false
## Escala del abade en la parte más lejana y en la más cercana del escenario.
## Se interpola según su altura en pantalla para acompañar la profundidad del dibujo.
@export var escala_lejos := 0.72
@export var escala_cerca := 1.05
## Franja del fondo (0 = borde superior, 1 = borde inferior) donde se aplica el cambio.
@export_range(0.0, 1.0) var banda_lejos := 0.30
@export_range(0.0, 1.0) var banda_cerca := 0.95
## Rapidez con la que el tamaño se adapta al moverse.
@export var suavizado := 8.0

var _dir := 4  # mirando al sur
## Ángulo continuo (radianes) de apuntado. La postura usa 8 direcciones, pero
## el movimiento y los rayos no están limitados a ellas.
var _mira := PI
## Acción que bloquea el movimiento hasta que acaba su animación
## ("attack", "cast", "block", "roll", "item", "hurt", "die"); "" = libre.
var _accion := ""
var _muerto := false
## Cronómetro del ataque y si este ya ha repartido su golpe.
var _t_ataque := 0.0
var _golpe_dado := false
## Tiempo que lleva el héroe expuesto al acabar el combo de tres golpes.
var _t_recuperacion := 0.0
## Siguiente ataque encolado: si se vuelve a pulsar "atacar" durante el ataque
## actual, al terminar su golpe se encadena el siguiente sin gastar el reposo.
var _cola_ataque := false
## Golpe del combo en curso (0 = ninguno, 1..3). El cuerpo 3D avisa del
## impacto y del final del golpe; sin modelo, el impacto va por retardo_golpe.
var _ataque_actual := 0
var _impacto_sincronizado := false
var _rayos_fuera := false
## Ángulo con el que se lanzaron los rayos actuales (para renovarlos al girar).
var _rayo_mira := PI
## Lanzando rayos (mientras, el abade puede andar y apuntar).
var _lanzando := false
## Si el lanzamiento usa la animación de andar lanzando (cast_walk).
var _cast_movil := false
var _t_lanzando := 0.0
## Cronómetro para aplicar el daño del rayo por ticks.
var _t_dano_rayo := 0.0
## Rayos que se están alimentando ahora (el principal y los del suelo).
var _rayos: Array[Node2D] = []
## Rayo grande al que se aplica el imán hacia enemigos cercanos.
var _rayo_principal: Node2D = null
var _tw_aura: Tween
var _aura: Node2D
var _aura_mat: ShaderMaterial
var _aura_luz: PointLight2D
## Temblor de cámara del remate (se reutiliza la cámara de la escena o se crea
## una centrada en pantalla si la escena usa la vista fija).
var _tw_camara: Tween
var _cam_sacudida: Camera2D
var _cam_base := Vector2.ZERO
var _chispa_t := 0.0
var _alto_mundo := 576.0
## Escala actual por perspectiva (la usa escena.gd para la caja de oclusión).
var factor_perspectiva := 1.0

@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _visual: Node2D = $Visual
var _cuerpo: Sprite2D   # con modelo 3D


func _ready() -> void:
	if not is_in_group("enemigos"):
		add_to_group("heroe")
	_add_inputs()
	if modelo_3d:
		_crear_cuerpo_3d()
	else:
		_build_frames()
		_sprite.centered = false
		_sprite.offset = Vector2(RECORTE.position) - PIES
		_sprite.animation_finished.connect(func(): _fin_accion(_accion))
	_anim("idle")
	_crear_aura()
	var estado := _estado()
	if estado and estado.has_signal("danado"):
		estado.danado.connect(_al_recibir_dano)
	_alto_mundo = _alto_del_mundo()
	factor_perspectiva = (_escala_para(global_position.y) if usar_perspectiva else 1.0) * escala_heroe
	_visual.scale = Vector2.ONE * factor_perspectiva


func _physics_process(delta: float) -> void:
	if usar_perspectiva:
		_actualizar_perspectiva(delta)
	if _muerto:
		velocity = Vector2.ZERO
		return
	if _lanzando:
		_seguir_lanzando(delta)
		return
	# Pulsaciones extra durante un ataque: se encola el siguiente golpe del
	# combo (hasta 3) y se encadena al terminar el golpe actual.
	if _accion == "attack" and _ataque_actual < 3 and _puede("attack") and Input.is_action_just_pressed("atacar"):
		_cola_ataque = true
	if _accion != "":
		_seguir_accion()
		return
	var input := _leer_movimiento()
	if input != Vector2.ZERO:
		_dir = _dir_de(input)
		_mira = _angulo_de(input)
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
		_empezar_accion("roll")
		return
	if Input.is_action_just_pressed("usar"):
		_empezar_accion("item")
		return

	var corre := Input.is_action_pressed("correr") and _puede("run")
	# Proyección isométrica 2:1: las diagonales siguen las calles del dibujo.
	velocity = Vector2(input.x, input.y * 0.5).normalized() * walk_speed * (multiplicador_correr if corre else 1.0)
	move_and_slide()
	if input == Vector2.ZERO:
		_anim("idle")
	else:
		_anim("run" if corre else "walk")
	if _cuerpo:
		_cuerpo.orientar(_mira)


## Acciones que paran al héroe hasta que acaba su animación.
func _empezar_accion(nombre: String) -> void:
	if nombre == "attack":
		_empezar_ataque(1)
		return
	if not _puede(nombre):
		return
	_accion = nombre
	_t_ataque = 0.0
	_golpe_dado = false
	_anim(nombre)
	if nombre == "block" and _cuerpo:
		_cuerpo.retener(pose_bloqueo)


## Arranca el golpe 1..3 del combo. La acción sigue siendo "attack" (bloquea
## el movimiento); sólo cambia la animación y el momento del impacto.
func _empezar_ataque(indice: int) -> void:
	var nombre := "attack" if indice <= 1 else "attack%d" % indice
	if not _puede(nombre):
		nombre = "attack"
		indice = 1
	_ataque_actual = indice
	_accion = "attack"
	_t_ataque = 0.0
	_golpe_dado = false
	_anim(nombre)


func _seguir_accion() -> void:
	velocity = Vector2.ZERO
	match _accion:
		"attack":
			_t_ataque += get_physics_process_delta_time()
			if not _impacto_sincronizado and not _golpe_dado and _t_ataque >= retardo_golpe:
				_al_golpear()
		"roll":
			var a := _mira
			velocity = Vector2(sin(a), -cos(a) * 0.5).normalized() * velocidad_voltereta
			move_and_slide()
		"block":
			if not Input.is_action_pressed("bloquear") and _cuerpo:
				_cuerpo.liberar()   # baja la espada y acaba
		"recuperacion":
			# Tras el tercer golpe se queda un segundo sin control y expuesto:
			# cualquier golpe entra y le corta la recuperación (pasa a "hurt").
			_t_recuperacion += get_physics_process_delta_time()
			if _t_recuperacion >= recuperacion_tras_combo:
				_accion = ""
				_t_recuperacion = 0.0
				_anim("idle")


## Reparte el bastonazo a los enemigos cercanos y en la dirección de la mirada.
func _golpear() -> void:
	var dir := Vector2(sin(_mira), -cos(_mira))
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	for enemigo in get_tree().get_nodes_in_group("enemigos"):
		if not is_instance_valid(enemigo) or not (enemigo is Node2D):
			continue
		var v: Vector2 = enemigo.global_position - global_position
		var dist := v.length()
		if dist > alcance_golpe:
			continue
		# No golpear a lo que está claramente a la espalda.
		if dist > 1.0 and dir.dot(v / dist) < -0.15:
			continue
		if enemigo.has_method("recibir_golpe"):
			enemigo.recibir_golpe(danio_golpe)


## Onda del tercer golpe: crea el anillo de aire en los pies del abade. El
## propio anillo reparte el daño cuando su frente alcanza a cada enemigo.
func _onda_expansiva() -> void:
	_crear_onda(alcance_golpe * multiplicador_radio_onda)
	_sacudir_camara()


## Anillo de aire a ras de suelo, con el epicentro en los pies del abade.
func _crear_onda(radio: float) -> void:
	var padre := get_parent()
	if padre == null:
		return
	var onda: Node2D = ONDA.new()
	onda.set("radio", radio)
	onda.set("danio", danio_onda)
	onda.position = position
	padre.add_child(onda)
	padre.move_child(onda, 0)


## Mini terremoto: desplaza la cámara unos píxeles con un temblor que se apaga.
## En la plaza y Nardiz no hay Camera2D (vista fija), así que se crea una
## centrada en la pantalla para poder sacudirla sin cambiar el encuadre.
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


func _fin_accion(nombre: String) -> void:
	if nombre == "die":
		return
	var es_ataque := nombre in ["attack", "attack2", "attack3"]
	if not (nombre == _accion or (es_ataque and _accion == "attack")):
		return
	if not es_ataque:
		_accion = ""
		_cola_ataque = false
		_ataque_actual = 0
		return
	# El tercer golpe deja al abade plantado un segundo más: es el precio del
	# remate y la ventana en la que los enemigos pueden devolverle el golpe.
	if nombre == "attack3":
		_accion = "recuperacion"
		_t_recuperacion = 0.0
		_cola_ataque = false
		_ataque_actual = 0
		return
	# El ataque terminó del todo: si hay otro encolado (pulsado durante el
	# reposo), empieza ya; si no, vuelve a la libertad de movimiento.
	if _cola_ataque and _ataque_actual < 3:
		_cola_ataque = false
		_empezar_ataque(_ataque_actual + 1)
		return
	_accion = ""
	_cola_ataque = false
	_ataque_actual = 0


## El cuerpo 3D avisa de que el bastón impacta: reparte el golpe una sola vez.
func _al_golpear() -> void:
	if _golpe_dado:
		return
	_golpe_dado = true
	_golpear()
	if _ataque_actual == 3 and not is_in_group("enemigos"):
		_onda_expansiva()


## El cuerpo 3D avisa de que el golpe terminó. Si ya hay otro pulsado, se
## encadena sin gastar el reposo; el combo sólo se repone al final.
func _fin_golpe_ataque() -> void:
	if _accion != "attack":
		return
	if _cola_ataque and _ataque_actual < 3:
		_cola_ataque = false
		_empezar_ataque(_ataque_actual + 1)


## ¿Hay animación para esto? (con sprites sólo atacar; el resto no se hace)
func _puede(nombre: String) -> bool:
	if _cuerpo:
		return _cuerpo.tiene(nombre)
	return nombre in ["attack", "walk", "idle"]


## Golpe al héroe: lo para el bloqueo (en parte) y la voltereta; el resto va a los PS.
func recibir_golpe(cantidad: float) -> void:
	if _muerto:
		return
	if _accion == "roll" and invulnerable_rodando:
		return
	if _accion == "block":
		cantidad *= 1.0 - reduccion_bloqueo
	var estado := _estado()
	if estado:
		estado.danar(cantidad)


func _al_recibir_dano(_cantidad: float) -> void:
	var estado := _estado()
	if _lanzando:
		_terminar_lanzamiento()
	if estado and estado.ps <= 0.0:
		_muerto = true
		_accion = "die"
		_anim("die")
	elif _accion != "block" and _puede("hurt"):
		_accion = "hurt"
		_anim("hurt")


func _empezar_lanzamiento() -> void:
	var estado := _estado()
	if estado and not estado.gastar_magia(estado.coste_rayo):
		return   # sin magia suficiente: la barra parpadea
	_lanzando = true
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
		_lanzar_rayos()
		_rayos_fuera = true
	# el abade irradia mientras dura
	_aura.visible = true
	if _tw_aura:
		_tw_aura.kill()
	_tw_aura = create_tween()
	_tw_aura.tween_method(_brillo, float(_aura_mat.get_shader_parameter("intensidad")), 1.0, 0.12)


## Mientras se mantiene Z (o hasta la duración mínima): se puede andar y
## apuntar; los rayos de antes se apagan y salen otros hacia donde apunta.
func _seguir_lanzando(delta: float) -> void:
	_t_lanzando += delta
	var input := _leer_movimiento()
	var en_movimiento := input != Vector2.ZERO
	if en_movimiento:
		_mira = _angulo_de(input)
		_dir = _dir_de(input)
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
		if _t_lanzando < retardo_rayo:
			return
		_lanzar_rayos()
		_rayos_fuera = true
		_t_lanzando = 0.0   # desde aquí cuentan la duración mínima y el gasto
		_t_dano_rayo = 0.0
		_dano_rayo()
	elif input != Vector2.ZERO and absf(wrapf(_mira - _rayo_mira, -PI, PI)) > 0.08:
		# El apuntado es continuo: al cambiar de ángulo se renuevan los rayos.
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


## Autoload con PS y magia (scenes/estado.tscn); null si no está cargado.
func _estado() -> Node:
	return get_node_or_null("/root/Estado")


func _terminar_lanzamiento() -> void:
	var estaba_movil := _cast_movil
	_lanzando = false
	_cast_movil = false
	_t_dano_rayo = 0.0
	_soltar_rayos()
	# La pose de invocación quieta solo se remata si no nos estábamos moviendo.
	if not estaba_movil and _puede("cast"):
		_accion = "cast"    # termina la animación (baja el brazo) antes de moverse
		_anim("cast")
		_cuerpo.liberar()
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
		# El más pegado al haz; a igualdad, el más cercano al abade.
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
		# Apunta al centro del cuerpo del enemigo, no a los pies.
		var f_obj := factor_perspectiva
		var fp = objetivo.get("factor_perspectiva")
		if fp != null:
			f_obj = float(fp)
		var centro := objetivo.global_position + Vector2(0.0, -ESTATURA * 0.5 * f_obj)
		rayo.call("apuntar_a", rayo.to_local(centro), fraccion_curva)
	else:
		rayo.call("apuntar_a", Vector2(float(rayo.get("largo")), 0.0), fraccion_curva)


## Aplica el daño del rayo: a los enemigos dentro del cono frontal y a los que
## pasan cerca del haz, dentro del radio del imán.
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


## Rayo hacia donde apunta, sobre el plano del suelo (isométrico 2:1: hacia el
## norte o el sur se ve más corto) y saliendo a la altura del pecho; y unos
## cuantos más finos que corren por el suelo desde los pies.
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
		# radio del halo en píxeles de la textura: el mismo en pantalla que con los sprites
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


func _process(_delta: float) -> void:
	if _aura is AnimatedSprite2D and _aura.visible:
		_aura.animation = _sprite.animation
		_aura.frame = _sprite.frame


## Orienta al abade (0 n ... 7 no) sin moverlo.
func mirar(dir: int) -> void:
	_dir = wrapi(dir, 0, 8)
	_mira = _dir * PI / 4.0
	if _cuerpo or _sprite.sprite_frames:
		_anim("idle", true)


## Pone una animación (nombre lógico) mirando a _dir. Con sprites sólo hay
## "idle", "walk" y "attack".
func _anim(nombre: String, al_instante := false) -> void:
	if _cuerpo:
		_cuerpo.poner(nombre, _dir, al_instante)
	else:
		if not nombre in ANIMS:
			nombre = "walk" if nombre == "run" else "idle"
		_sprite.play(nombre + "_" + DIRS[_dir])


## Cuerpo con el modelo 3D: sustituye al AnimatedSprite2D (que queda oculto) y
## hereda su material (el tono apagado de la noche).
func _crear_cuerpo_3d() -> void:
	_cuerpo = CUERPO_3D.new()
	_cuerpo.name = "Cuerpo3D"
	_cuerpo.modelo = modelo_3d
	_cuerpo.animaciones = animaciones_3d
	_cuerpo.pose_reposo = pose_reposo
	_cuerpo.px_por_metro = px_por_metro
	_cuerpo.velocidades = {
		"walk": velocidad_anim_caminar * walk_speed / VELOCIDAD_BASE,
		"run": velocidad_anim_correr * walk_speed / VELOCIDAD_BASE,
		"cast_walk": velocidad_anim_caminar * walk_speed / VELOCIDAD_BASE,
		"attack": velocidad_anim_ataque,
		"attack2": velocidad_anim_ataque * 0.8,
		"attack3": velocidad_anim_ataque * 0.75,
		"roll": velocidad_anim_esquivar,
	}
	_cuerpo.material = _sprite.material
	_cuerpo.accion_terminada.connect(_fin_accion)
	# Los enemigos conservan su ataque de siempre (sin fases ni combo).
	var con_fases := not is_in_group("enemigos")
	_cuerpo.usar_fases_ataque = con_fases
	if con_fases and _cuerpo.has_signal("golpe_ataque") and _cuerpo.has_signal("fin_golpe_ataque"):
		_cuerpo.golpe_ataque.connect(_al_golpear)
		_cuerpo.fin_golpe_ataque.connect(_fin_golpe_ataque)
		_impacto_sincronizado = true
	_sprite.visible = false
	_visual.add_child(_cuerpo)
	_visual.move_child(_cuerpo, _sprite.get_index())
	_visual.get_node("Sombras").fijar_sprite(_cuerpo)


## Ángulo continuo de una dirección de entrada (sin cuantizar a 8).
func _angulo_de(input: Vector2) -> float:
	return atan2(input.x, -input.y)


func _dir_de(input: Vector2) -> int:
	return wrapi(roundi(_angulo_de(input) / (PI / 4.0)), 0, 8)


## Lee el movimiento con teclas físicas (flechas y WASD) y con el mando (stick
## izquierdo o cruceta). Las teclas físicas evitan que afecten teclas lógicas que
## X11 pueda dejar pulsadas, como el 6 del teclado numérico.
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
	# Con mando, get_vector normaliza y aplica la zona muerta de las acciones.
	v += Input.get_vector("mando_izquierda", "mando_derecha", "mando_arriba", "mando_abajo")
	return v.limit_length(1.0)


## Ajusta el tamaño del abade a la profundidad del punto del suelo donde está.
func _actualizar_perspectiva(delta: float) -> void:
	var objetivo := (_escala_para(global_position.y) if usar_perspectiva else 1.0) * escala_heroe
	factor_perspectiva = lerpf(factor_perspectiva, objetivo, 1.0 - exp(-suavizado * delta))
	_visual.scale = Vector2.ONE * factor_perspectiva


func _escala_para(y: float) -> float:
	var t := clampf(inverse_lerp(banda_lejos, banda_cerca, y / _alto_mundo), 0.0, 1.0)
	return lerpf(escala_lejos, escala_cerca, t)


## Alto del escenario: el del fondo, que ocupa todo el mundo jugable.
func _alto_del_mundo() -> float:
	var raiz := get_tree().current_scene
	if raiz == null:
		raiz = self
		while raiz.get_parent() and raiz.get_parent() != get_tree().root:
			raiz = raiz.get_parent()
	var fondo: Sprite2D = raiz.get_node_or_null("Fondo") as Sprite2D
	if fondo and fondo.texture:
		return fondo.texture.get_height() * absf(fondo.global_scale.y)
	return float(ProjectSettings.get_setting("display/window/size/viewport_height", 756))


func _build_frames() -> void:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim in ANIMS:
		for dir in DIRS:
			var nombre: String = anim + "_" + dir
			var base := RUTA % [anim, anim, dir]
			var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
			var hoja: Image = load(base + ".png").get_image()
			sf.add_animation(nombre)
			sf.set_animation_loop(nombre, ANIMS[anim])
			var fps: float = datos.meta.frameAnimations[0].fps
			if anim == "attack":
				fps *= attack_speed
			elif anim == "walk":
				fps *= walk_speed / VELOCIDAD_BASE
			sf.set_animation_speed(nombre, fps)
			for f in datos.frames:
				var r := Rect2i(int(f.frame.x), int(f.frame.y), int(f.frame.w), int(f.frame.h))
				var zona := Rect2i(r.position + RECORTE.position, RECORTE.size)
				sf.add_frame(nombre, ImageTexture.create_from_image(hoja.get_region(zona)))
	_sprite.sprite_frames = sf


func _add_inputs() -> void:
	# Cursores ya están en ui_*; se añade WASD como alternativa.
	var keys := {"ui_left": KEY_A, "ui_right": KEY_D, "ui_up": KEY_W, "ui_down": KEY_S}
	for action in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
		_agregar_evento(action, ev)

	# Teclado: espacio ataca, Z magia, Mayús corre, C bloquea, X rueda, E usa.
	var acciones := {"atacar": KEY_SPACE, "rayo": KEY_Z, "correr": KEY_SHIFT, "bloquear": KEY_C, "rodar": KEY_X, "usar": KEY_E}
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
