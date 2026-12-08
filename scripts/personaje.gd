extends CharacterBody2D
class_name Personaje
## Base común de todos los personajes. Implementa movimiento, cuerpo 3D/sprites,
## máquina de acciones, combo, magia, salud y resolución de hit zones por datos.
##
## Un personaje concreto solo aporta:
## - una DefinicionPersonaje (.tres) con movimiento, cuerpo, stats, ataques y magias;
## - un controlador (Jugador para entrada, Enemigo para IA);
## - sus efectos especiales, si los tiene, sobrescribiendo los hooks virtuales.
##
## Los nombres de métodos y exports se mantienen compatibles con las escenas y
## tests anteriores.

signal vida_cambiada(actual: float, maxima: float)
signal magia_cambiada(actual: float, maxima: float)
signal danado(cantidad: float)
signal murio

const DIRS: Array[String] = ["n", "ne", "e", "se", "s", "so", "o", "no"]
const ANIMS := {"idle": true, "walk": true, "attack": false}
const RECORTE := Rect2i(128, 96, 256, 208)
const PIES := Vector2(256, 264)
const VELOCIDAD_BASE := 110.0
const ONDA := preload("res://scripts/onda.gd")
const CUERPO_3D := preload("res://scripts/cuerpo_3d.gd")
## Estatura del personaje en píxeles a escala 1 (caja de oclusión y efectos).
const ESTATURA := 46.0

@export_group("Definición")
## Ficha del personaje: movimiento, cuerpo, stats, combo y magias.
@export var definicion: DefinicionPersonaje

@export_group("Modelo 3D")
## Modelo del personaje (.glb). Vacío: usa los sprites de `ruta_sprites`.
@export var modelo_3d: PackedScene
## Nombre lógico -> animación del modelo ("" si no la tiene).
@export var animaciones_3d := {
	"idle": "", "walk": "Caminar", "run": "Correr", "attack": "Ataque_Espada",
	"attack2": "Ataque_Mandoble_Subida", "attack3": "Ataque_Mandoble_Bajada",
	"cast": "Lanzar_Magia", "hurt": "Recibir_Dano", "die": "Morir",
	"block": "Bloquear", "roll": "Esquivar_Rodando", "item": "Activar_Item",
}
@export var pose_reposo := -1.0
## Píxeles de pantalla por metro del modelo (a escala 1).
@export var px_por_metro := 25.5
## El viewport del cuerpo 3D se dibuja a esta resolución extra.
@export var resolucion := 3.0
@export var encuadre := 7.0
@export var elevacion := 30.0
@export var giro := 900.0
## Plantilla de sprites 2D: (animación, animación, dirección).
@export var ruta_sprites := "res://assets/characters/ABADEA/%s/ABADEA_%s_%s"

@export_group("Movimiento")
## Velocidad de caminar en píxeles por segundo.
@export var walk_speed := VELOCIDAD_BASE
## Al correr, la velocidad se multiplica por esto.
@export var multiplicador_correr := 1.9
## Multiplicadores de velocidad de las animaciones del modelo.
@export var velocidad_anim_caminar := 1.0
@export var velocidad_anim_correr := 1.0
## Velocidad de la voltereta en px/s y si durante ella no recibe daño.
@export var velocidad_voltereta := 120.0
@export var velocidad_anim_esquivar := 1.0
@export var invulnerable_rodando := true

@export_group("Defensa")
## Fracción del daño que se para bloqueando (1 = todo).
@export_range(0.0, 1.0) var reduccion_bloqueo := 0.8
## Velocidad al andar cubierto, como fracción de la velocidad normal.
@export_range(0.0, 1.0) var multiplicador_bloqueo := 0.45
## Segundo de la animación de bloqueo en el que se queda con la espada en alto.
@export var pose_bloqueo := 0.35
## Segundo de la animación de magia en el que se congela la pose.
@export var pose_lanzar := 0.55
## Duración total de la acción de parry y de la poción.
@export var duracion_parry := 0.45
@export var duracion_pocima := 2.0
## Retroceso al bloquear un golpe.
@export var retroceso_bloqueo := 140.0
@export var duracion_retroceso := 0.18

@export_group("Combate")
## Parámetros de respaldo si el personaje no trae definición.
@export var alcance_golpe := 70.0
@export var danio_golpe := 25.0
@export var retardo_golpe := 0.16
@export var multiplicador_radio_onda := 2.0
@export var danio_onda := 20.0
## Tiempo de recuperación expuesta tras el último golpe del combo.
@export var recuperacion_tras_combo := 1.0
## Multiplicador de la animación de ataque de los sprites.
@export_range(0.1, 5.0, 0.05) var attack_speed := 1.0
## Velocidad de la animación de ataque del modelo si no hay definición.
@export_range(0.1, 5.0, 0.05) var velocidad_anim_ataque := 1.0
## Grupo de nodos a los que dañan los ataques (normalmente "enemigos").
@export var grupo_objetivos := "enemigos"

@export_group("Ataques (tiempos)")
## Multiplica la velocidad de las animaciones de ataque del personaje.
@export_range(0.5, 3.0, 0.05) var multiplicador_velocidad_ataque := 1.0
## Factores de carga de cada golpe (menor = arranca antes).
@export_range(0.05, 1.0, 0.05) var carga_primer_ataque := 0.5
@export_range(0.05, 1.0, 0.05) var carga_segundo_ataque := 1.0
@export_range(0.05, 1.0, 0.05) var carga_tercer_ataque := 1.0
## Deja una fase de reposo al final del golpe. El héroe se queda quieto en ella.
@export var reposo_primer_ataque := false
@export var reposo_segundo_ataque := false
@export var reposo_tercer_ataque := true
## Duración base de la fase de ataque. La carga recortada del primer golpe
## puede acortarla.
@export var duracion_ataque := 1.0

@export_group("Estadísticas")
@export var vida_max := 100.0
@export var magia_max := 100.0
@export var recarga_magia := 8.0
@export var espera_recarga := 1.2

@export_group("Sparring")
## En sparring nadie muere de forma permanente: al llegar a 0 PS se reproduce
## la animación de muerte y después recupera toda la vida.
@export var sparring := false
## Segundos que permanece caído antes de volver a la vida.
@export var tiempo_revivir := 1.4

@export_group("Apariencia")
## Escala visual del personaje (1 = tamaño base).
@export var escala_heroe := 1.0

@export_group("Perspectiva")
@export var usar_perspectiva := false
@export var escala_lejos := 0.72
@export var escala_cerca := 1.05
@export_range(0.0, 1.0) var banda_lejos := 0.30
@export_range(0.0, 1.0) var banda_cerca := 0.95
@export var suavizado := 8.0

var _dir := 4  # mirando al sur
## Ángulo continuo (radianes) de apuntado.
var _mira := PI
## Acción que bloquea el movimiento ("attack", "cast", "block", "roll", "parry",
## "pocima", "item", "hurt", "die", "recuperacion"); "" = libre.
var _accion := ""
var _muerto := false
## Muerte de sparring en curso: impide repetirla y controla el revivir.
var _reviviendo := false
## Ataque en curso y su definición.
var _ataque_actual := 0
var _ataque_def: DefinicionAtaque
var _t_ataque := 0.0
var _golpe_dado := false
var _cola_ataque := false
var _impacto_sincronizado := false
var _t_recuperacion := 0.0
## Duración concreta de la recuperación en curso.
var _recuperacion := 0.0
## Tiempo de la acción de parry y tiempo que queda aturdido.
var _t_parry := 0.0
var _aturdido := 0.0
## Retroceso activo al bloquear y tiempo de la poción en curso.
var _retroceso := Vector2.ZERO
var _t_retroceso := 0.0
var _t_pocima := 0.0
## Magia genérica activa y su definición.
var _magia_activa := false
var _magia_def: DefinicionMagia
var _t_magia := 0.0
## Salud y magia propias (los enemigos y personajes nuevos las usan; el
## Jugador las sustituye por el Estado global).
var vida := 100.0
var magia := 100.0
var _sin_magia := 0.0
## Hurtbox del cuerpo, configurable por definición.
var zona_cuerpo: DefinicionZona
## Escala actual por perspectiva (la usa escena.gd para la caja de oclusión).
var factor_perspectiva := 1.0
var _alto_mundo := 576.0

@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _visual: Node2D = $Visual
var _cuerpo: Sprite2D   # con modelo 3D
## Escala base del cuerpo (sin el achatado de cubrirse).
var _escala_cuerpo := Vector2.ONE


func _ready() -> void:
	_aplicar_definicion()
	if definicion and definicion.grupo_propio != "":
		add_to_group(definicion.grupo_propio)
	if zona_cuerpo == null:
		zona_cuerpo = DefinicionZona.new()
	vida = vida_max
	magia = magia_max
	danado.connect(_al_recibir_dano)
	_configurar_control()
	if modelo_3d:
		_crear_cuerpo_3d()
	elif ruta_sprites != "":
		_build_frames()
		_sprite.centered = false
		_sprite.offset = Vector2(RECORTE.position) - PIES
		_sprite.animation_finished.connect(func(): _fin_accion(_accion))
	else:
		push_warning("%s no tiene modelo 3D ni ruta de sprites" % name)
	_anim("idle")
	_alto_mundo = _alto_del_mundo()
	factor_perspectiva = (_escala_para(global_position.y) if usar_perspectiva else 1.0) * escala_heroe
	_visual.scale = Vector2.ONE * factor_perspectiva


## Copia los valores de la definición a los campos del nodo, pero respeta los
## ajustes que la escena haya escrito a mano. Como los exports ya tienen el
## valor de la escena al llegar a _ready, solo aplicamos la definición cuando el
## campo sigue en su valor por defecto. Así el abade de Santa Eufemia conserva
## su walk_speed 150 y la plaza su perspectiva, sin duplicar definiciones.
func _aplicar_definicion() -> void:
	if definicion == null:
		return
	if definicion.movimiento:
		var m := definicion.movimiento
		if is_equal_approx(walk_speed, VELOCIDAD_BASE):
			walk_speed = m.walk_speed
		if is_equal_approx(multiplicador_correr, 1.9):
			multiplicador_correr = m.multiplicador_correr
		if is_equal_approx(velocidad_anim_caminar, 1.0):
			velocidad_anim_caminar = m.velocidad_anim_caminar
		if is_equal_approx(velocidad_anim_correr, 1.0):
			velocidad_anim_correr = m.velocidad_anim_correr
		if is_equal_approx(velocidad_anim_ataque, 1.0):
			velocidad_anim_ataque = m.velocidad_anim_ataque
		if is_equal_approx(velocidad_anim_esquivar, 1.0):
			velocidad_anim_esquivar = m.velocidad_anim_esquivar
		if is_equal_approx(velocidad_voltereta, 120.0):
			velocidad_voltereta = m.velocidad_voltereta
		invulnerable_rodando = m.invulnerable_rodando
		if is_equal_approx(reduccion_bloqueo, 0.8):
			reduccion_bloqueo = m.reduccion_bloqueo
		if is_equal_approx(multiplicador_bloqueo, 0.45):
			multiplicador_bloqueo = m.multiplicador_bloqueo
		if is_equal_approx(pose_bloqueo, 0.35):
			pose_bloqueo = m.pose_bloqueo
		if is_equal_approx(pose_lanzar, 0.55):
			pose_lanzar = m.pose_lanzar
		# Estos dos son específicos del bloqueo; la definición manda.
		retroceso_bloqueo = m.retroceso_bloqueo
		duracion_retroceso = m.duracion_retroceso
		if is_equal_approx(escala_heroe, 1.0):
			escala_heroe = m.escala_heroe
		if not usar_perspectiva:
			usar_perspectiva = m.usar_perspectiva
		if is_equal_approx(escala_lejos, 0.72):
			escala_lejos = m.escala_lejos
		if is_equal_approx(escala_cerca, 1.05):
			escala_cerca = m.escala_cerca
		if is_equal_approx(banda_lejos, 0.30):
			banda_lejos = m.banda_lejos
		if is_equal_approx(banda_cerca, 0.95):
			banda_cerca = m.banda_cerca
		if is_equal_approx(suavizado, 8.0):
			suavizado = m.suavizado
	if definicion.cuerpo:
		# El cuerpo es identidad del personaje: la definición siempre manda, para
		# que una escena derivada no herede el modelo del abade por accidente.
		var c := definicion.cuerpo
		modelo_3d = c.modelo_3d
		animaciones_3d = c.animaciones_3d
		pose_reposo = c.pose_reposo
		px_por_metro = c.px_por_metro
		resolucion = c.resolucion
		encuadre = c.encuadre
		elevacion = c.elevacion
		giro = c.giro
		ruta_sprites = c.ruta_sprites
	zona_cuerpo = definicion.zona_cuerpo
	if is_equal_approx(vida_max, 100.0):
		vida_max = definicion.vida_base
	if is_equal_approx(magia_max, 100.0):
		magia_max = definicion.magia_base
	if is_equal_approx(recarga_magia, 8.0):
		recarga_magia = definicion.recarga_magia
	if is_equal_approx(espera_recarga, 1.2):
		espera_recarga = definicion.espera_recarga
	if grupo_objetivos == "enemigos":
		grupo_objetivos = definicion.grupo_objetivos


## Hook de control: el Jugador añade inputs, el Enemigo se queda vacío.
func _configurar_control() -> void:
	pass


## Hook de control por frame cuando el personaje está libre. Lo implementan
## Jugador (teclado/mando) y Enemigo (IA).
func _actualizar_control(_delta: float) -> void:
	pass


## ¿El jugador quiere encadenar el siguiente golpe del combo?
func _quiere_encadenar_ataque() -> bool:
	return false


## ¿Se puede mover durante este golpe? El jugador permite el primero.
func _permite_movimiento_ataque(_indice: int) -> bool:
	return false


## Movimiento común isométrico (la Y se reduce a la mitad).
func _mover(input: Vector2, correr: bool) -> void:
	velocity = Vector2(input.x, input.y * 0.5).normalized() * walk_speed * (multiplicador_correr if correr else 1.0)
	move_and_slide()


func _physics_process(delta: float) -> void:
	if usar_perspectiva:
		_actualizar_perspectiva(delta)
	if _muerto:
		velocity = Vector2.ZERO
		return
	# Aturdido por un parry: no se mueve, no ataca y no lanza magia.
	if _aturdido > 0.0:
		_aturdido = maxf(_aturdido - delta, 0.0)
		velocity = Vector2.ZERO
		if _aturdido == 0.0:
			_anim("idle")
		return
	# Retroceso de un golpe bloqueado.
	if _t_retroceso > 0.0:
		_t_retroceso -= delta
		velocity = _retroceso
		move_and_slide()
		if _t_retroceso <= 0.0:
			_retroceso = Vector2.ZERO
		return
	if _magia_activa:
		_seguir_magia(delta)
		return
	# Pulsaciones extra durante un ataque: se encola el siguiente golpe.
	if _accion == "attack" and _ataque_actual < _total_combo() and _quiere_encadenar_ataque():
		_cola_ataque = true
	if _accion != "":
		_seguir_accion()
		# Si la acción acaba justo en este frame (p. ej. soltar cubrirse),
		# se procesa el control inmediatamente para poder atacar sin esperar.
		if _accion != "":
			return
	_actualizar_control(delta)


## Total de golpes del combo configurado.
func _total_combo() -> int:
	if definicion and definicion.total_combo() > 0:
		return definicion.total_combo()
	return 3


## Definición de ataque 1..n, con respaldo si el personaje no trae recurso.
func _ataque_por_indice(indice: int) -> DefinicionAtaque:
	if definicion:
		var d := definicion.ataque(indice)
		if d:
			return d
	var z := DefinicionZona.new()
	z.forma = DefinicionZona.Forma.CONO
	z.radio = alcance_golpe
	z.angulo = acos(-0.15)
	var f := DefinicionAtaque.new()
	f.id = "attack" if indice <= 1 else "attack%d" % indice
	f.animacion = f.id
	f.dano = danio_golpe
	f.zona = z
	f.retardo = retardo_golpe
	f.recuperacion = recuperacion_tras_combo if indice >= _total_combo() else 0.0
	return f


## Definición de magia 0..n-1 (null si no existe).
func _magia_por_indice(indice: int) -> DefinicionMagia:
	if definicion:
		return definicion.magia(indice)
	return null


## Acciones que paran al personaje hasta que acaba su animación.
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
		_aplicar_agachado(true)


## Arranca el golpe 1..n del combo. La acción sigue siendo "attack".
## `forzar_reposo` deja la fase de reposo aunque el golpe no la tenga por
## defecto. `animacion` permite usar otra animación del modelo (la estocada
## tras la voltereta) manteniendo daño y zona del golpe.
func _empezar_ataque(indice: int, forzar_reposo := false, animacion := "") -> void:
	var def := _ataque_por_indice(indice)
	if def == null:
		return
	if not _puede(def.animacion):
		def = _ataque_por_indice(1)
		indice = 1
	_ataque_actual = indice
	_ataque_def = def
	_accion = "attack"
	_t_ataque = 0.0
	_golpe_dado = false
	if _cuerpo:
		_cuerpo.reposo_forzado = def.animacion if forzar_reposo else ""
		_cuerpo.animacion_forzada = animacion
	_anim(def.animacion)


func _seguir_accion() -> void:
	velocity = Vector2.ZERO
	match _accion:
		"attack":
			_t_ataque += get_physics_process_delta_time()
			var retardo := _ataque_def.retardo if _ataque_def else retardo_golpe
			if not _impacto_sincronizado and not _golpe_dado and _t_ataque >= retardo:
				_al_golpear()
			# El primer golpe no frena al héroe: se puede atacar caminando.
			if _permite_movimiento_ataque(_ataque_actual):
				var input := _leer_movimiento()
				if input != Vector2.ZERO:
					if not _mirada_fija():
						_dir = _dir_de(input)
						_mira = _angulo_de(input)
					_mover(input, false)
					if _cuerpo:
						_cuerpo.orientar(_mira)
				else:
					velocity = Vector2.ZERO
		"roll":
			var a := _mira
			velocity = Vector2(sin(a), -cos(a) * 0.5).normalized() * velocidad_voltereta
			move_and_slide()
		"block":
			# Solo se está cubierto mientras se mantiene el botón. Al soltarlo
			# se sale al instante, sin esperar a que acabe la animación.
			if not _mantiene_bloqueo():
				_salir_bloqueo()
				return
			var input := _leer_movimiento()
			if input != Vector2.ZERO:
				if not _mirada_fija():
					_dir = _dir_de(input)
					_mira = _angulo_de(input)
				velocity = Vector2(input.x, input.y * 0.5).normalized() * walk_speed * multiplicador_bloqueo
				move_and_slide()
				if _cuerpo:
					_cuerpo.orientar(_mira)
			else:
				velocity = Vector2.ZERO
		"recuperacion":
			_t_recuperacion += get_physics_process_delta_time()
			if _t_recuperacion >= _recuperacion:
				_accion = ""
				_t_recuperacion = 0.0
				_anim("idle")
		"parry":
			_t_parry += get_physics_process_delta_time()
			if _t_parry >= duracion_parry:
				_accion = ""
				_t_parry = 0.0
				if _cuerpo:
					_cuerpo.liberar()
				_anim("idle")
		"pocima":
			_t_pocima += get_physics_process_delta_time()
			if _t_pocima >= duracion_pocima:
				_accion = ""
				_t_pocima = 0.0
				if _cuerpo:
					_cuerpo.liberar()
				_anim("idle")
				_al_terminar_pocima()


## ¿Sigue manteniendo el bloqueo? El Jugador mira la tecla; la IA no bloquea.
func _mantiene_bloqueo() -> bool:
	return false


## ¿La mirada está fijada a un objetivo? El Jugador lo sobrescribe.
func _mirada_fija() -> bool:
	return false


## Reparte el ataque actual a los objetivos del grupo configurado.
func _golpear() -> void:
	var def := _ataque_def
	if def == null:
		return
	var zona := def.zona
	if zona == null:
		zona = DefinicionZona.new()
		zona.forma = DefinicionZona.Forma.CONO
		zona.radio = alcance_golpe
		zona.angulo = acos(-0.15)
	var dir := Vector2(sin(_mira), -cos(_mira))
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	for objetivo in get_tree().get_nodes_in_group(grupo_objetivos):
		if not is_instance_valid(objetivo) or not (objetivo is Node2D):
			continue
		if objetivo.get("_muerto"):
			continue
		if _zona_alcanza(zona, objetivo as Node2D, dir):
			if objetivo.has_method("recibir_golpe"):
				objetivo.recibir_golpe(def.dano, self)


## ¿La hitbox del ataque alcanza el hurtbox del objetivo?
func _zona_alcanza(zona: DefinicionZona, objetivo: Node2D, dir: Vector2) -> bool:
	var centro := objetivo.global_position
	var radio_obj := 0.0
	var z = objetivo.get("zona_cuerpo")
	if z is DefinicionZona:
		var f := factor_perspectiva
		var fp = objetivo.get("factor_perspectiva")
		if fp != null:
			f = float(fp)
		centro += z.desplazamiento * f
		if z.forma == DefinicionZona.Forma.CIRCULO:
			radio_obj = z.radio * f
		elif z.forma == DefinicionZona.Forma.RECTANGULO:
			# Aproximación por el círculo que envuelve el rectángulo.
			radio_obj = z.tamano.length() * 0.5 * f
	var v := centro - global_position
	var dist := v.length()
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			return dist <= zona.radio + radio_obj
		DefinicionZona.Forma.CONO:
			if dist > zona.radio + radio_obj:
				return false
			if dist <= 1.0:
				return true
			return dir.dot(v / dist) >= cos(zona.angulo)
		DefinicionZona.Forma.RECTANGULO:
			var local := v.rotated(-dir.angle())
			return absf(local.x) <= zona.tamano.x * 0.5 + radio_obj \
				and absf(local.y) <= zona.tamano.y * 0.5 + radio_obj
	return false


## Onda expansiva configurada en el ataque.
func _onda_expansiva(def: DefinicionAtaque) -> void:
	var base := def.zona.radio if def.zona else alcance_golpe
	_crear_onda(base * def.onda_radio_mult, def.onda_dano, def.onda_duracion)
	_al_onda()


## Hook para efectos del lanzador (p. ej. temblor de cámara del jugador).
func _al_onda() -> void:
	pass


## Anillo de aire a ras de suelo, con el epicentro en los pies.
func _crear_onda(radio: float, danio: float, duracion: float) -> void:
	var padre := get_parent()
	if padre == null:
		return
	var onda: Node2D = ONDA.new()
	onda.set("radio", radio)
	onda.set("danio", danio)
	onda.set("duracion", duracion)
	onda.position = position
	padre.add_child(onda)
	padre.move_child(onda, 0)


## El ataque impacta: reparte daño, onda y efecto visual una sola vez.
func _al_golpear() -> void:
	if _golpe_dado:
		return
	_golpe_dado = true
	_golpear()
	if _ataque_def:
		if _ataque_def.onda:
			_onda_expansiva(_ataque_def)
		if _ataque_def.efecto:
			var e := _ataque_def.efecto.instantiate()
			add_child(e)
			if e.has_method("ejecutar"):
				e.call("ejecutar", self, _ataque_def)


## El cuerpo 3D avisa del final de la fase de golpe: encadena si hay cola.
func _fin_golpe_ataque() -> void:
	if _accion != "attack":
		return
	if _cola_ataque and _ataque_actual < _total_combo():
		_cola_ataque = false
		_empezar_ataque(_ataque_actual + 1)


func _fin_accion(nombre: String) -> void:
	if nombre == "die":
		return
	# Una señal antigua de la animación de bloqueo no debe cortar la acción
	# actual (por ejemplo, un ataque que empieza justo al soltar cubrirse).
	if nombre == "block" and _accion != "block":
		return
	var es_ataque := _ataque_actual > 0 and _ataque_def != null
	if not (nombre == _accion or (es_ataque and _accion == "attack" and _ataque_def != null and nombre == _ataque_def.animacion)):
		return
	if not es_ataque:
		_accion = ""
		_cola_ataque = false
		_ataque_actual = 0
		_aplicar_agachado(false)
		return
	var rec := _ataque_def.recuperacion
	if _ataque_actual >= _total_combo() and _total_combo() > 1:
		rec = recuperacion_tras_combo
	if rec > 0.0:
		_recuperacion = rec
		_accion = "recuperacion"
		_t_recuperacion = 0.0
		_cola_ataque = false
		_ataque_actual = 0
		return
	if _cola_ataque and _ataque_actual < _total_combo():
		_cola_ataque = false
		_empezar_ataque(_ataque_actual + 1)
		return
	_accion = ""
	_cola_ataque = false
	_ataque_actual = 0


## ¿Hay animación para esto? (con sprites sólo atacar, andar y reposo)
func _puede(nombre: String) -> bool:
	if _cuerpo:
		return _cuerpo.tiene(nombre)
	return nombre in ["attack", "walk", "idle"]


## Golpe recibido: bloqueo y voltereta lo modifican; el resto baja la vida.
func recibir_golpe(cantidad: float, atacante: Node = null) -> void:
	if _muerto:
		return
	if _accion == "roll" and invulnerable_rodando:
		return
	# El primer golpe que impacta corta el ataque que el rival tuviera en curso:
	# así no puede devolvernos un golpe lanzado antes de recibir el nuestro.
	_interrumpir_ataque()
	if _accion == "block":
		cantidad *= 1.0 - reduccion_bloqueo
		_aplicar_retroceso(atacante)
	vida = maxf(vida - cantidad, 0.0)
	vida_cambiada.emit(vida, vida_max)
	danado.emit(cantidad)


## Cancela el ataque en curso al recibir un impacto y deja la reacción de daño.
func _interrumpir_ataque() -> void:
	if _accion != "attack":
		return
	_ataque_actual = 0
	_golpe_dado = false
	_cola_ataque = false
	if _puede("hurt"):
		_accion = "hurt"
		_anim("hurt")
	else:
		_accion = ""
		_anim("idle")


## Aplica un pequeño retroceso en dirección contraria al atacante.
func _aplicar_retroceso(atacante: Node) -> void:
	var dir := -Vector2(sin(_mira), -cos(_mira) * 0.5)
	if atacante is Node2D and is_instance_valid(atacante):
		var v: Vector2 = global_position - (atacante as Node2D).global_position
		if v.length() > 0.01:
			dir = Vector2(v.x, v.y * 0.5)
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	_retroceso = dir.normalized() * retroceso_bloqueo
	_t_retroceso = duracion_retroceso


## Sale del bloqueo al soltar el botón: estado normal inmediato.
func _salir_bloqueo() -> void:
	_accion = ""
	_aplicar_agachado(false)
	_anim("idle")


## Achata un poco el cuerpo mientras se cubre, como si fuera agachado.
func _aplicar_agachado(activo: bool) -> void:
	if _cuerpo == null:
		return
	_cuerpo.scale = Vector2(_escala_cuerpo.x, _escala_cuerpo.y * (0.88 if activo else 1.0))


## Hook al terminar la poción (el Jugador recupera PS aquí).
func _al_terminar_pocima() -> void:
	pass


## Deja al personaje aturdido y sin control durante `tiempo` segundos.
func aturdir(tiempo: float) -> void:
	_aturdido = maxf(_aturdido, tiempo)
	_accion = ""
	_ataque_actual = 0
	_golpe_dado = false
	_cola_ataque = false
	_t_parry = 0.0
	if _cuerpo:
		_cuerpo.liberar()
	if _puede("hurt"):
		_anim("hurt")
	else:
		_anim("idle")


## Reacción común a perder vida. El Jugador la sobrescribe con el Estado global.
func _al_recibir_dano(_cantidad: float) -> void:
	if vida <= 0.0:
		_aplicar_agachado(false)
		if sparring:
			_morir_sparring()
		else:
			_morir()
	elif _accion != "block" and _puede("hurt"):
		_aplicar_agachado(false)
		_accion = "hurt"
		_anim("hurt")


func _morir() -> void:
	if _muerto:
		return
	_muerto = true
	_accion = "die"
	_anim("die")
	var pies := get_node_or_null("Pies")
	if pies:
		pies.set_deferred("disabled", true)
	velocity = Vector2.ZERO
	murio.emit()
	await get_tree().create_timer(1.15).timeout
	if is_instance_valid(self):
		queue_free()


## Muerte de sparring: reproduce la animación de muerte y, al cabo de
## `tiempo_revivir`, devuelve al personaje con toda la vida. No libera el nodo.
func _morir_sparring() -> void:
	if _muerto or _reviviendo:
		return
	_muerto = true
	_reviviendo = true
	_accion = "die"
	_ataque_actual = 0
	_golpe_dado = false
	_cola_ataque = false
	_aturdido = 0.0
	if _cuerpo:
		_cuerpo.liberar()
	_anim("die")
	var pies := get_node_or_null("Pies")
	if pies:
		pies.set_deferred("disabled", true)
	velocity = Vector2.ZERO
	await get_tree().create_timer(tiempo_revivir).timeout
	if not is_instance_valid(self) or not _reviviendo:
		return
	_revivir()


## Vuelve a la vida en el sitio con la vida llena y el control libre.
func _revivir() -> void:
	_reviviendo = false
	_muerto = false
	_accion = ""
	_ataque_actual = 0
	_golpe_dado = false
	_cola_ataque = false
	_aturdido = 0.0
	_t_retroceso = 0.0
	_retroceso = Vector2.ZERO
	vida = vida_max
	vida_cambiada.emit(vida, vida_max)
	var pies := get_node_or_null("Pies")
	if pies:
		pies.set_deferred("disabled", false)
	if _visual:
		_visual.modulate = Color.WHITE
	_anim("idle")
	_al_revivir()


## Hook para que el controlador restaure su propia salud (el Jugador usa Estado).
func _al_revivir() -> void:
	pass


## Gasta magia de golpe. Devuelve false (sin gastar) si no llega.
func gastar_magia(cantidad: float) -> bool:
	if magia < cantidad:
		return false
	magia -= cantidad
	_sin_magia = 0.0
	magia_cambiada.emit(magia, magia_max)
	return true


## Gasto continuo de magia. Devuelve false al agotarse.
func consumir_magia(cantidad: float) -> bool:
	magia = maxf(magia - cantidad, 0.0)
	_sin_magia = 0.0
	magia_cambiada.emit(magia, magia_max)
	return magia > 0.0


func _process(delta: float) -> void:
	_sin_magia += delta
	if _sin_magia >= espera_recarga and magia < magia_max:
		magia = minf(magia + recarga_magia * delta, magia_max)
		magia_cambiada.emit(magia, magia_max)


## Lanza la magia 0..n-1. El controlador puede sobrescribir para efectos propios
## (el rayo del abade lo hace en Jugador).
func _empezar_magia(indice: int) -> void:
	var def := _magia_por_indice(indice)
	if def == null:
		return
	if not gastar_magia(def.coste):
		return
	_magia_activa = true
	_magia_def = def
	_t_magia = 0.0
	if _puede(def.animacion):
		_anim(def.animacion)
	if def.efecto:
		var e := def.efecto.instantiate()
		add_child(e)
		if e.has_method("ejecutar"):
			e.call("ejecutar", self, def)


## Seguimiento por defecto de una magia sin efecto propio: dura un instante.
func _seguir_magia(delta: float) -> void:
	_t_magia += delta
	var minima := _magia_def.duracion_min if _magia_def else 0.4
	if _t_magia >= maxf(minima, 0.4):
		_magia_activa = false
		_accion = ""
		_anim("idle")


## Orienta al personaje (0 n ... 7 no) sin moverlo.
func mirar(dir: int) -> void:
	_dir = wrapi(dir, 0, 8)
	_mira = _dir * PI / 4.0
	if _cuerpo or _sprite.sprite_frames:
		_anim("idle", true)


## Pone una animación (nombre lógico) mirando a _dir.
func _anim(nombre: String, al_instante := false) -> void:
	if _cuerpo:
		_cuerpo.poner(nombre, _dir, al_instante)
		# El modelo 3D no está limitado a 8 direcciones: tras elegir la
		# animación se orienta al ángulo continuo de la mirada.
		_cuerpo.orientar(_mira)
	else:
		if not nombre in ANIMS:
			nombre = "walk" if nombre == "run" else "idle"
		_sprite.play(nombre + "_" + DIRS[_dir])


## Cuerpo con el modelo 3D: sustituye al AnimatedSprite2D (que queda oculto).
func _crear_cuerpo_3d() -> void:
	_cuerpo = CUERPO_3D.new()
	_cuerpo.name = "Cuerpo3D"
	_cuerpo.modelo = modelo_3d
	_cuerpo.animaciones = animaciones_3d
	_cuerpo.pose_reposo = pose_reposo
	_cuerpo.px_por_metro = px_por_metro
	_cuerpo.resolucion = resolucion
	_cuerpo.encuadre = encuadre
	_cuerpo.elevacion = elevacion
	_cuerpo.giro = giro
	_cuerpo.duracion_ataque = duracion_ataque
	_cuerpo.carga_ataque = {
		"attack": carga_primer_ataque,
		"attack2": carga_segundo_ataque,
		"attack3": carga_tercer_ataque,
	}
	_cuerpo.reposo_ataque = {
		"attack": reposo_primer_ataque,
		"attack2": reposo_segundo_ataque,
		"attack3": reposo_tercer_ataque,
	}
	_cuerpo.velocidades = {
		"walk": velocidad_anim_caminar * walk_speed / VELOCIDAD_BASE,
		"run": velocidad_anim_correr * walk_speed / VELOCIDAD_BASE,
		"cast_walk": velocidad_anim_caminar * walk_speed / VELOCIDAD_BASE,
		"roll": velocidad_anim_esquivar,
	}
	if definicion:
		for i in definicion.total_combo():
			var a := definicion.ataque(i + 1)
			if a:
				_cuerpo.velocidades[a.animacion] = a.velocidad_animacion * multiplicador_velocidad_ataque
	else:
		_cuerpo.velocidades["attack"] = velocidad_anim_ataque * multiplicador_velocidad_ataque
		_cuerpo.velocidades["attack2"] = velocidad_anim_ataque * 0.8 * multiplicador_velocidad_ataque
		_cuerpo.velocidades["attack3"] = velocidad_anim_ataque * 0.75 * multiplicador_velocidad_ataque
	_cuerpo.material = _sprite.material
	_cuerpo.accion_terminada.connect(_fin_accion)	# Los enemigos conservan su ataque de siempre: animación natural y golpe por
	# retardo, sin fases de combo. El abade usa las fases sincronizadas.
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
	_escala_cuerpo = _cuerpo.scale


## Ángulo continuo de una dirección de entrada (sin cuantizar a 8).
func _angulo_de(input: Vector2) -> float:
	return atan2(input.x, -input.y)


func _dir_de(input: Vector2) -> int:
	return wrapi(roundi(_angulo_de(input) / (PI / 4.0)), 0, 8)


## Lee el movimiento. La base no tiene control; el Jugador la sobrescribe.
func _leer_movimiento() -> Vector2:
	return Vector2.ZERO


## Ajusta el tamaño del personaje a la profundidad del punto del suelo.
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
			var base := ruta_sprites % [anim, anim, dir]
			var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
			var hoja: Image = load(base + ".png").get_image()
			sf.add_animation(nombre)
			sf.set_animation_loop(nombre, ANIMS[anim])
			var fps: float = datos.meta.frameAnimations[0].fps
			if anim == "attack":
				fps *= attack_speed * multiplicador_velocidad_ataque
			elif anim == "walk":
				fps *= walk_speed / VELOCIDAD_BASE
			sf.set_animation_speed(nombre, fps)
			for f in datos.frames:
				var r := Rect2i(int(f.frame.x), int(f.frame.y), int(f.frame.w), int(f.frame.h))
				var zona := Rect2i(r.position + RECORTE.position, RECORTE.size)
				sf.add_frame(nombre, ImageTexture.create_from_image(hoja.get_region(zona)))
	_sprite.sprite_frames = sf
