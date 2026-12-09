extends "res://scripts/personaje.gd"
class_name Jugador
## Cerebro del héroe: traduce teclado y mando en órdenes para los componentes
## del personaje (Movimiento, Combate, Defensa, Objetivo, Magia, Estadisticas).
## También gestiona lo que es solo del jugador: temblor de cámara, overlay de
## depuración (F3) y la sincronización con el HUD global (autoload Estado).
##
## Controles: X/espacio ataca, L1/Z lanza el rayo, círculo/X rueda,
## triángulo/E bebe poción, cuadrado/C se cubre, R1/V hace parry, R2/Mayús
## corre, L3/Tab fija objetivo y R3/R pasa al siguiente.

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

var _tw_camara: Tween
var _cam_sacudida: Camera2D
var _cam_base := Vector2.ZERO
var _debug_capa: CanvasLayer
var _debug_label: Label
var _debug_visible := false

# ---------------------------------------------- Fachada de compatibilidad ----
var _fijado: bool:
	get: return objetivo.fijado
var _objetivo: Node2D:
	get: return objetivo.objetivo
var _rayos: Array[Node2D]:
	get: return (hechizos as ControladorRayo).rayos
var _rayo_principal: Node2D:
	get: return (hechizos as ControladorRayo).rayo_principal


func _ready() -> void:
	if definicion == null:
		definicion = preload("res://definiciones/abade.tres")
	super._ready()
	_aplicar_magia_def()
	if hechizos is ControladorRayo:
		(hechizos as ControladorRayo).crear_aura()
	_crear_debug()
	estadisticas.usar_estado_global(_estado(), definicion)


## El héroe lanza el rayo como magia.
func _clase_magia():
	return ControladorRayo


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


## Antes de la lógica común: ataque pedido durante la voltereta, fijado de
## objetivo y, con objetivo vivo, mirada hacia él cada frame (también mientras
## ataca o lanza magia).
func _physics_process(delta: float) -> void:
	if combate.ataque_rodar_activo and estados.accion != "attack":
		combate.ataque_rodar_activo = false
	if estados.accion == "roll" and Input.is_action_just_pressed("atacar"):
		combate.ataque_tras_rodar = true
	if not estados.muerto and Input.is_action_just_pressed("fijar"):
		objetivo.alternar()
	if not estados.muerto and Input.is_action_just_pressed("fijar_siguiente"):
		objetivo.siguiente()
	# Durante la voltereta manda el stick izquierdo y, en el ataque encadenado,
	# se conserva la dirección de la rodada: no se vuelve a mirar al objetivo
	# hasta que termina.
	objetivo.actualizar(estados.accion != "roll" and not combate.ataque_rodar_activo)
	super._physics_process(delta)


## Personaje libre: lee la entrada y decide la siguiente acción.
func _actualizar_control(_delta: float) -> void:
	var input := _leer_movimiento()
	if objetivo.activo():
		movimiento.mirar_hacia(objetivo.objetivo.global_position)
	elif input != Vector2.ZERO:
		movimiento.mirar_entrada(input)
	if Input.is_action_just_pressed("parry"):
		defensa.empezar_parry()
		return
	if Input.is_action_just_pressed("atacar"):
		combate.empezar_ataque(1)
		return
	if Input.is_action_just_pressed("rayo"):
		hechizos.empezar()
		return
	if Input.is_action_just_pressed("bloquear"):
		_empezar_accion("block")
		return
	if Input.is_action_just_pressed("rodar"):
		defensa.empezar_esquiva()
		return
	if Input.is_action_just_pressed("pocima"):
		estadisticas.empezar_pocima()
		return
	var corre := Input.is_action_pressed("correr") and animacion.puede("run")
	movimiento.mover(input, corre)
	if input == Vector2.ZERO:
		estados.poner_locomocion("idle")
	else:
		estados.poner_locomocion("run" if corre else "walk")
	animacion.orientar(movimiento.mira)


func _quiere_encadenar_ataque() -> bool:
	return Input.is_action_just_pressed("atacar")


## El primer golpe se puede hacer sin dejar de moverse; el segundo y el
## tercero paran al héroe para atacar. El ataque encadenado tras la voltereta
## también lo deja quieto.
func _permite_movimiento_ataque(indice: int) -> bool:
	return indice <= 1 and not combate.ataque_rodar_activo


func _mantiene_bloqueo() -> bool:
	return Input.is_action_pressed("bloquear")


func _mantiene_magia() -> bool:
	return Input.is_action_pressed("rayo")


## Al acabar la voltereta: si se pidió ataque, arranca un golpe en la misma
## dirección de la rodada y con fase de reposo al final.
func _fin_accion(nombre: String) -> void:
	if nombre == "roll" and combate.ataque_tras_rodar:
		combate.atacar_tras_rodar()
		return
	var era_rodar := combate.ataque_rodar_activo
	super._fin_accion(nombre)
	if era_rodar and estados.accion != "attack":
		combate.ataque_rodar_activo = false


func _al_onda() -> void:
	_sacudir_camara()


func _al_parry() -> void:
	_sacudir_camara(5.0, 0.16)


## Poción terminada: toda la vida y un destello verde.
func _al_terminar_pocima() -> void:
	super._al_terminar_pocima()
	animacion.destello(Color(0.65, 1.0, 0.65, 1.0), 0.25)


func _al_recibir_dano(_cantidad: float) -> void:
	if hechizos.activa:
		hechizos.terminar()
	if estadisticas.sin_vida():
		animacion.agachar(false)
		if sparring:
			_morir_sparring()
		else:
			estados.muerto = true
			estados.accion = "die"
			animacion.poner("die")
	elif estados.accion == "pocima":
		# Bebiendo: sigue indefenso y bebiendo aunque reciba daño. Si muere,
		# no llega a curarse.
		pass
	elif estados.accion != "block" and animacion.puede("hurt"):
		animacion.agachar(false)
		estados.accion = "hurt"
		animacion.poner("hurt")


## Al revivir en sparring, restaura los PS globales y limpia el rayo/aura.
func _al_revivir() -> void:
	if estadisticas.estado:
		estadisticas.curar_todo(true)
	hechizos.reiniciar()
	combate.ataque_tras_rodar = false
	combate.ataque_rodar_activo = false


## Autoload con PS y magia (scenes/estado.tscn); null si no está cargado.
func _estado() -> Node:
	return get_node_or_null("/root/Estado")


func _process(delta: float) -> void:
	super._process(delta)
	if hechizos is ControladorRayo:
		(hechizos as ControladorRayo).actualizar_aura()
	_actualizar_debug()


# ------------------------------------------- Órdenes (API compatible) ----

func _empezar_parry() -> void:
	defensa.empezar_parry()


func _empezar_pocima() -> void:
	estadisticas.empezar_pocima()


func _empezar_rodar(direccion := Vector2.ZERO) -> void:
	defensa.empezar_esquiva(direccion)


func _empezar_lanzamiento() -> void:
	hechizos.empezar()


func _fijar(enemigo: Node2D) -> void:
	objetivo.fijar(enemigo)


# ------------------------------------------------------------- Cámara ----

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


# ------------------------------------------------------------ Depuración ----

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
	if animacion.cuerpo:
		yaw = float(animacion.cuerpo.get("_yaw_obj"))
	_debug_label.text = "F3  pads=%s\nraw=%s\n%sinput=%s\nvel=%s\nmira=%.2f dir=%d yaw=%.2f\naccion=%s loco=%s" % [
		str(Input.get_connected_joypads()), raw, lineas, entrada, velocity,
		movimiento.mira, movimiento.dir, yaw, estados.accion, estados.locomocion]


# --------------------------------------------------------------- Entrada ----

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
