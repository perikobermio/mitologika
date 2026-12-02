extends CharacterBody2D
## El héroe: camina en 8 direcciones con los cursores (Mayús: corre), ataca con
## espacio, lanza rayos mágicos con Z (scripts/rayo.gd), bloquea con C, rueda
## con X y usa objetos con E. recibir_golpe() le quita PS (scripts/estado.gd).
## El origen del nodo son sus pies (para el Y Sort) y la colisión es una pequeña
## forma en los pies.
##
## Cuerpo: un modelo 3D (`modelo_3d`, dibujado por scripts/cuerpo_3d.gd) o, si
## no hay modelo, los sprites de res://assets/characters/ABADEA/<anim>/
## ABADEA_<anim>_<dir>.png con su .json (PixelOver) de frames y fps.

const DIRS: Array[String] = ["n", "ne", "e", "se", "s", "so", "o", "no"]  # sentido horario
const RUTA := "res://assets/characters/ABADEA/%s/ABADEA_%s_%s"
const ANIMS := {"idle": true, "walk": true, "attack": false}  # nombre -> en bucle
## Zona útil de cada frame de 512x512 (el resto es transparente) y punto de los pies.
const RECORTE := Rect2i(128, 96, 256, 208)
const PIES := Vector2(256, 264)
const VELOCIDAD_BASE := 110.0
const RAYO := preload("res://scripts/rayo.gd")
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
@export var invulnerable_rodando := true

@export_group("Ataque")
## Multiplicador de la velocidad de la animación de ataque.
## 1.0 = normal, 2.0 = el doble de rápido, 0.5 = la mitad.
@export_range(0.1, 5.0, 0.05) var attack_speed := 1.0

@export_group("Rayo")
## Alcance del rayo en estaturas del abade.
@export var alcance_rayo := 4.8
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
## Acción que bloquea el movimiento hasta que acaba su animación
## ("attack", "cast", "block", "roll", "item", "hurt", "die"); "" = libre.
var _accion := ""
var _muerto := false
var _rayos_fuera := false
## Lanzando rayos (mientras, el abade no anda, pero puede girarse).
var _lanzando := false
var _t_lanzando := 0.0
## Rayos que se están alimentando ahora (el principal y los del suelo).
var _rayos: Array[Node2D] = []
var _tw_aura: Tween
var _aura: Node2D
var _aura_mat: ShaderMaterial
var _aura_luz: PointLight2D
var _chispa_t := 0.0
var _alto_mundo := 576.0
## Escala actual por perspectiva (la usa escena.gd para la caja de oclusión).
var factor_perspectiva := 1.0

@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _visual: Node2D = $Visual
var _cuerpo: Sprite2D   # con modelo 3D


func _ready() -> void:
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
	if _accion != "":
		_seguir_accion()
		return
	var input := _leer_movimiento()
	if input != Vector2.ZERO:
		_dir = _dir_de(input)
	if Input.is_action_just_pressed("atacar"):
		_empezar_accion("attack")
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


## Acciones que paran al héroe hasta que acaba su animación.
func _empezar_accion(nombre: String) -> void:
	if not _puede(nombre):
		return
	_accion = nombre
	_anim(nombre)
	if nombre == "block" and _cuerpo:
		_cuerpo.retener(pose_bloqueo)


func _seguir_accion() -> void:
	velocity = Vector2.ZERO
	match _accion:
		"roll":
			var a := _dir * PI / 4.0
			velocity = Vector2(sin(a), -cos(a) * 0.5).normalized() * velocidad_voltereta
			move_and_slide()
		"block":
			if not Input.is_action_pressed("bloquear") and _cuerpo:
				_cuerpo.liberar()   # baja la espada y acaba


func _fin_accion(nombre: String) -> void:
	if nombre == _accion and nombre != "die":
		_accion = ""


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
	if _puede("cast"):
		_anim("cast")
		_cuerpo.retener(pose_lanzar)   # brazo extendido mientras se mantenga Z
		_rayos_fuera = false
	else:
		_anim("idle")
		_lanzar_rayos()
		_rayos_fuera = true
	# el abade irradia mientras dura
	_aura.visible = true
	if _tw_aura:
		_tw_aura.kill()
	_tw_aura = create_tween()
	_tw_aura.tween_method(_brillo, float(_aura_mat.get_shader_parameter("intensidad")), 1.0, 0.12)


## Mientras se mantiene Z (o hasta la duración mínima): no anda, pero con los
## cursores se gira; los rayos de antes se apagan y salen otros hacia donde mira.
func _seguir_lanzando(delta: float) -> void:
	velocity = Vector2.ZERO
	_t_lanzando += delta
	if not _rayos_fuera:
		if _t_lanzando < retardo_rayo:
			return
		_lanzar_rayos()
		_rayos_fuera = true
		_t_lanzando = 0.0   # desde aquí cuentan la duración mínima y el gasto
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
		return
	var input := _leer_movimiento()
	if input != Vector2.ZERO and _dir_de(input) != _dir:
		_dir = _dir_de(input)
		_anim("cast" if _puede("cast") else "idle")
		_soltar_rayos(retirada_al_girar)
		_lanzar_rayos()


## Autoload con PS y magia (scenes/estado.tscn); null si no está cargado.
func _estado() -> Node:
	return get_node_or_null("/root/Estado")


func _terminar_lanzamiento() -> void:
	_lanzando = false
	_soltar_rayos()
	if _puede("cast"):
		_accion = "cast"    # termina la animación (baja el brazo) antes de moverse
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


## Rayo hacia donde mira, sobre el plano del suelo (isométrico 2:1: hacia el
## norte o el sur se ve más corto) y saliendo a la altura del pecho; y unos
## cuantos más finos que corren por el suelo desde los pies.
func _lanzar_rayos() -> void:
	var a := _dir * PI / 4.0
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
		"attack": attack_speed,
	}
	_cuerpo.material = _sprite.material
	_cuerpo.accion_terminada.connect(_fin_accion)
	_sprite.visible = false
	_visual.add_child(_cuerpo)
	_visual.move_child(_cuerpo, _sprite.get_index())
	_visual.get_node("Sombras").fijar_sprite(_cuerpo)


func _dir_de(input: Vector2) -> int:
	return wrapi(roundi(atan2(input.x, -input.y) / (PI / 4.0)), 0, 8)


## Lee el movimiento con teclas físicas (flechas y WASD). Así no le afectan
## teclas lógicas que X11 pueda dejar pulsadas, como el 6 del teclado numérico.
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
	return v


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
		InputMap.action_add_event(action, ev)
	if not InputMap.has_action("atacar"):
		InputMap.add_action("atacar")
		var esp := InputEventKey.new()
		esp.physical_keycode = KEY_SPACE
		InputMap.action_add_event("atacar", esp)
	var acciones := {"rayo": KEY_Z, "correr": KEY_SHIFT, "bloquear": KEY_C, "rodar": KEY_X, "usar": KEY_E}
	for nombre in acciones:
		if not InputMap.has_action(nombre):
			InputMap.add_action(nombre)
			var ev := InputEventKey.new()
			ev.physical_keycode = acciones[nombre]
			InputMap.action_add_event(nombre, ev)
