extends "res://scripts/personaje.gd"
class_name Jugador
## Cerebro del héroe: traduce teclado y mando en órdenes para los componentes
## del personaje (Movimiento, Combate, Defensa, Objetivo, Magia, Estadisticas).
## También gestiona lo que es solo del jugador: temblor de cámara, overlay de
## depuración (F3) y la sincronización con el HUD global (autoload Estado).
##
## Controles: X/espacio ataca, L2/C lanza el rayo, círculo/X rueda, cuadrado/Ctrl
## alterna agacharse, cruceta arriba/E bebe poción, L1/Z se cubre, R1/V hace
## parry, R2/Mayús corre, L3/Tab fija objetivo, R3/R pasa al siguiente y un
## flick del stick derecho cambia de objetivo hacia esa dirección. En el
## mando, cuadrado se agacha y L2 lanza la magia.

## Botones del mando, con nombres de PlayStation y su equivalente Xbox:
## X (cruz) ataca, cuadrado alterna agacharse, círculo rueda, triángulo queda
## libre, poción en la cruceta arriba, L1 se cubre, R1 hace parry, L3 fija y R3
## pasa de objetivo. El stick derecho, con un enemigo fijado, elige el de la
## dirección del flick. La voltereta usa la dirección del stick izquierdo.
const MANDO_BOTONES := {
	"atacar": JOY_BUTTON_A,
	"agacharse": JOY_BUTTON_X,
	"rodar": JOY_BUTTON_B,
	"pocima": JOY_BUTTON_DPAD_UP,
	"bloquear": JOY_BUTTON_LEFT_SHOULDER,
	"parry": JOY_BUTTON_RIGHT_SHOULDER,
	"fijar": JOY_BUTTON_LEFT_STICK,
	"fijar_siguiente": JOY_BUTTON_RIGHT_STICK,
}
## Acciones del mando que van en un eje: R2 corre y L2 lanza el rayo.
const MANDO_EJES := {
	"correr": [JOY_AXIS_TRIGGER_RIGHT, 0.5],
	"rayo": [JOY_AXIS_TRIGGER_LEFT, 0.5],
}
## Movimiento del mando: solo el stick izquierdo. La cruceta ya no mueve para
## no duplicar la entrada con la poción (cruceta arriba).
const MANDO_MOVIMIENTO := {
	"mando_izquierda": [JOY_AXIS_LEFT_X, -1.0],
	"mando_derecha": [JOY_AXIS_LEFT_X, 1.0],
	"mando_arriba": [JOY_AXIS_LEFT_Y, -1.0],
	"mando_abajo": [JOY_AXIS_LEFT_Y, 1.0],
}
## Zona muerta de los sticks analógicos.
const ZONA_MUERTA_STICK := 0.2
## Segundos que hay que mantener el tercer click para permitir el tercer golpe
## del combo. Por debajo, el combo termina en el segundo.
const UMBRAL_TERCER_GOLPE := 0.35
## Tiempo acumulado desde la última interacción. Al llegar a
## `espera_idle_inicial` arranca el idle ambiental.
var _t_reposo := 0.0
## Segundos desde la última pulsación de ataque (-1 = no pulsado).
var _t_ataque_pulsado := -1.0
## El stick derecho ya disparó un cambio y espera a volver al centro.
var _stick_objetivo_armado := true
## Enfriamiento entre cambios de objetivo con el stick derecho.
var _t_stick_objetivo := 0.0

@export_group("Objetivo")
## Umbral del stick derecho para cambiar de enemigo fijado. Un flick por encima
## elige el enemigo visible en esa dirección; si no hay, cicla.
@export_range(0.2, 1.0, 0.05) var umbral_stick_objetivo := 0.5
## Tiempo mínimo entre cambios con el stick mientras se mantiene desviado.
@export var espera_stick_objetivo := 0.18

@export_group("Rayo")
## Alcance del rayo en estaturas del artzai.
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
## Un toque de C dura al menos esto; manteniéndola, el lanzamiento sigue.
@export var duracion_min_rayo := 0.45
## Al girarse, lo que tardan en apagarse los rayos de la dirección anterior.
@export var retirada_al_girar := 0.22
## Segundos de rayo que ya paga el coste inicial; a partir de ahí gasta por segundo.
@export var rayo_tiempo_incluido := 0.45
## Con modelo 3D: segundo de "Lanzar_Magia" en el que salen los rayos.
@export var retardo_rayo := 0.32

@export_group("Idle ambiental")
## Segundos quieto, sin acción y sin objetivo fijado antes de entrar en el
## `idle_unarmed` en bucle. Cualquier interacción lo corta y reinicia la espera.
@export_range(0.0, 30.0, 0.1) var espera_idle_inicial := 5.0

var _debug_capa: CanvasLayer
var _debug_label: Label
var _debug_fondo: ColorRect
var _debug_visible := false
var _debug_fila := 0
var _debug_original := {}
## Parámetros del héroe que el panel F3 muestra y permite ajustar en vivo.
## `paso` es el incremento normal (Mayús lo multiplica por 10).
const AJUSTES := [
	{"clave": "danio", "nombre": "Daño del golpe", "paso": 1.0, "min": 0.0, "max": 999.0, "dec": 0},
	{"clave": "alcance", "nombre": "Alcance hitbox", "paso": 1.0, "min": 1.0, "max": 400.0, "dec": 0},
	{"clave": "angulo", "nombre": "Semiángulo cono", "paso": 1.0, "min": 1.0, "max": 180.0, "dec": 0, "unidad": "°"},
	{"clave": "anticipacion", "nombre": "Anticipación (startup)", "paso": 0.05, "min": 0.0, "max": 3.0, "dec": 2, "unidad": "s"},
	{"clave": "activo", "nombre": "Activo (ventana daño)", "paso": 0.01, "min": 0.0, "max": 1.0, "dec": 2, "unidad": "s"},
	{"clave": "recuperacion", "nombre": "Recuperación", "paso": 0.05, "min": 0.0, "max": 3.0, "dec": 2, "unidad": "s"},
	{"clave": "golpe_ini", "nombre": "Barrido inicio (clip)", "paso": 0.01, "min": 0.0, "max": 1.0, "dec": 2},
	{"clave": "golpe_fin", "nombre": "Barrido fin (clip)", "paso": 0.01, "min": 0.0, "max": 1.0, "dec": 2},
	{"clave": "andar", "nombre": "Velocidad andar", "paso": 5.0, "min": 10.0, "max": 300.0, "dec": 0},
	{"clave": "giro", "nombre": "Giro", "paso": 30.0, "min": 90.0, "max": 2000.0, "dec": 0, "unidad": "°/s"},
	{"clave": "voltereta", "nombre": "Distancia voltereta", "paso": 5.0, "min": 10.0, "max": 300.0, "dec": 0, "unidad": "px"},
	{"clave": "bloqueo", "nombre": "Reducción bloqueo", "paso": 0.05, "min": 0.0, "max": 1.0, "dec": 2},
	{"clave": "parry_ini", "nombre": "Parry inicio", "paso": 0.01, "min": 0.0, "max": 1.0, "dec": 2, "unidad": "s"},
	{"clave": "parry_fin", "nombre": "Parry fin", "paso": 0.01, "min": 0.0, "max": 1.0, "dec": 2, "unidad": "s"},
]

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
	_reiniciar_reposo()
	if definicion == null:
		definicion = preload("res://definiciones/artzai.tres")
	super._ready()
	_aplicar_magia_def()
	if hechizos is ControladorRayo:
		(hechizos as ControladorRayo).crear_aura()
	_crear_debug()
	estadisticas.usar_estado_global(_estado(), definicion)
	# Cámara estable de la escena (cuando la escena ya está montada).
	Camara.asegurar.call_deferred(self)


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


## Antes de la lógica común: ataque pedido durante la voltereta y fijado de
## objetivo. Hacia dónde mira lo decide Movimiento según el estado.
func _physics_process(delta: float) -> void:
	_grabar_pulsaciones()
	if combate.ataque_rodar_activo and estados.accion != "attack":
		combate.ataque_rodar_activo = false
	if estados.accion == "roll":
		var ataque_rodar := false
		if buffer and buffer.activo():
			ataque_rodar = not buffer.consumir("attack").is_empty()
		else:
			ataque_rodar = Input.is_action_just_pressed("atacar")
		if ataque_rodar:
			combate.ataque_tras_rodar = true
	if not estados.muerto and Input.is_action_just_pressed("fijar"):
		objetivo.alternar()
	if not estados.muerto and Input.is_action_just_pressed("fijar_siguiente"):
		objetivo.siguiente()
	_cambiar_objetivo_con_stick(delta)
	# Agacharse es un toggle persistente: funciona también durante la guardia
	# y se recuerda para cuando se suelte L1.
	if not estados.muerto and Input.is_action_just_pressed("agacharse"):
		_alternar_agachado()
	# Desde la guardia se puede atacar, rodar, beber, lanzar o hacer parry; al
	# terminar, si L1 sigue pulsado, `_actualizar_control` vuelve a `block`.
	if not estados.muerto and estados.accion == "block":
		_leer_acciones_en_guardia()
	objetivo.actualizar()
	# Cualquier acción o la muerte cortan el idle ambiental y reinician el
	# contador con la espera inicial.
	if estados.accion != "" or estados.muerto:
		_reiniciar_reposo()
	super._physics_process(delta)
	# La guardia detiene la recarga de stamina del Estado global.
	var e := _estado()
	if e:
		e.bloqueando = estados.accion == "block" and not estados.muerto


## Cambia de objetivo con el stick derecho cuando hay otro enemigo visible. Un
## flick elige el de esa dirección; si no hay, cicla. Mantener el stick desviado
## repite el cambio cada `espera_stick_objetivo`; volver al centro lo rearma.
func _cambiar_objetivo_con_stick(delta: float) -> void:
	if _t_stick_objetivo > 0.0:
		_t_stick_objetivo = maxf(_t_stick_objetivo - delta, 0.0)
	if not objetivo.fijado or estados.muerto:
		_stick_objetivo_armado = true
		return
	var stick := _leer_stick_derecho()
	var desviado := stick.length() >= umbral_stick_objetivo
	if not _stick_objetivo_armado:
		if not desviado:
			_stick_objetivo_armado = true
			return
		if _t_stick_objetivo <= 0.0 and objetivo.hay_otro():
			_t_stick_objetivo = espera_stick_objetivo
			_aplicar_cambio_stick(stick)
		return
	if _t_stick_objetivo > 0.0 or not desviado:
		return
	if not objetivo.hay_otro():
		return
	_stick_objetivo_armado = false
	_t_stick_objetivo = espera_stick_objetivo
	_aplicar_cambio_stick(stick)


## Elige el enemigo de la dirección del flick o, si no hay, cicla.
func _aplicar_cambio_stick(stick: Vector2) -> void:
	if objetivo.hacia(stick):
		return
	if stick.x < -0.01:
		objetivo.anterior()
	else:
		objetivo.siguiente()


## Stick derecho del mando con más desvío (0 si todos están centrados).
func _leer_stick_derecho() -> Vector2:
	var stick := Vector2.ZERO
	for d in range(8):
		var eje := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y)
		)
		if eje.length() > stick.length():
			stick = eje
	return stick


## Guarda las pulsaciones de este frame. Se hace antes de la lógica común para
## que el buffer siga recibiendo entradas aunque el personaje esté en una acción.
func _grabar_pulsaciones() -> void:
	_actualizar_pulsacion_ataque()
	if buffer == null:
		return
	if estados.muerto:
		buffer.limpiar()
		return
	if not buffer.activo():
		return
	if Input.is_action_just_pressed("parry"):
		buffer.pulsar("parry")
	if Input.is_action_just_pressed("atacar"):
		buffer.pulsar("attack")
	if Input.is_action_just_pressed("rayo"):
		buffer.pulsar("magia")
	if Input.is_action_just_pressed("rodar"):
		var dir := _leer_movimiento()
		if dir.length() <= 0.01:
			# Sin stick, la voltereta guarda la mirada del momento de pulsar.
			dir = ControladorMovimiento.vector_de(movimiento.mira)
		buffer.pulsar("roll", dir)
	if Input.is_action_just_pressed("pocima"):
		buffer.pulsar("pocima")


## Lleva el tiempo desde la última pulsación de ataque. Se reinicia en cada
## `just_pressed` y avanza mientras se mantiene; el tercer golpe del combo
## exige superar `UMBRAL_TERCER_GOLPE`.
func _actualizar_pulsacion_ataque() -> void:
	if estados.muerto:
		_t_ataque_pulsado = -1.0
		return
	if Input.is_action_just_pressed("atacar"):
		_t_ataque_pulsado = 0.0
	elif Input.is_action_pressed("atacar") and _t_ataque_pulsado >= 0.0:
		_t_ataque_pulsado += get_physics_process_delta_time()
	elif not Input.is_action_pressed("atacar"):
		_t_ataque_pulsado = -1.0


## Pulsación leída directamente, sin buffer (ventana 0 o buffer ausente).
func _leer_pulsacion_directa() -> Dictionary:
	if Input.is_action_just_pressed("parry"):
		return {"accion": "parry"}
	if Input.is_action_just_pressed("atacar"):
		return {"accion": "attack"}
	if Input.is_action_just_pressed("rayo"):
		return {"accion": "magia"}
	if Input.is_action_just_pressed("rodar"):
		return {"accion": "roll", "direccion": _leer_movimiento()}
	if Input.is_action_just_pressed("pocima"):
		return {"accion": "pocima"}
	return {}


## Intenta arrancar la acción de una pulsación (buffer o directa). Devuelve si
## la acción empezó; si no, quien llama la devuelve al buffer.
func _intentar_pulso(pulso: Dictionary) -> bool:
	var arrancada := false
	match str(pulso.get("accion", "")):
		"parry":
			defensa.empezar_parry()
			arrancada = estados.accion == "parry"
		"attack":
			combate.empezar_ataque(1)
			arrancada = estados.accion == "attack"
		"magia":
			hechizos.empezar()
			arrancada = hechizos.activa
		"roll":
			defensa.empezar_esquiva(pulso.get("direccion", Vector2.ZERO))
			arrancada = estados.accion == "roll"
		"pocima":
			estadisticas.empezar_pocima()
			arrancada = estados.accion == "pocima"
	return arrancada


## Acciones desde la guardia: ataque, voltereta, poción, magia y parry. Se
## consumen en cuanto se pulsan (no se espera a soltar L1) y la guardia sigue
## activa para poder retomarla al terminar.
func _leer_acciones_en_guardia() -> void:
	if estados.accion != "block":
		return
	var pulso := {}
	if buffer and buffer.activo():
		pulso = buffer.consumir()
	else:
		pulso = _leer_pulsacion_directa()
	if pulso.is_empty():
		return
	if not _intentar_pulso(pulso) and buffer and buffer.activo():
		buffer.restaurar(pulso)


## Personaje libre: lee la entrada y decide la siguiente acción.
func _actualizar_control(delta: float) -> void:
	var input := _leer_movimiento()
	var pulso := {}
	if buffer and buffer.activo():
		pulso = buffer.consumir()
	else:
		pulso = _leer_pulsacion_directa()
	if not pulso.is_empty():
		if _intentar_pulso(pulso):
			return
		# No pudo arrancar (sin maná, sin cuerpo 3D...): se devuelve al buffer
		# con el tiempo que le quedaba y se sigue con el movimiento normal.
		if buffer and buffer.activo():
			buffer.restaurar(pulso)
	# El bloqueo es una postura: mientras L1 siga pulsado se vuelve a entrar en
	# guardia al quedar libre (tras ataque, voltereta, poción, magia o parry).
	# Correr sigue cancelando la defensa: con R2 y dirección no se reentra en
	# block hasta que se deje de correr.
	var huyendo := _quiere_correr() and input.length() > 0.1
	if Input.is_action_pressed("bloquear") and not huyendo:
		_empezar_accion("block")
		return
	var corre := _quiere_correr() and animacion.puede("run")
	var multiplicador := multiplicador_agachado if agachado else 1.0
	movimiento.mover(input, corre, multiplicador)
	estados.poner_locomocion(movimiento.locomocion())
	# Idle ambiental: de pie, quieto, sin acción y sin objetivo. `_seguir_idle_ambiental`
	# mantiene `idle_unarmed` y reinicia el contador con cualquier corte.
	var quieto := input.length() < 0.1 and estados.accion == "" \
		and movimiento.locomocion() == "idle" and not objetivo.fijado \
		and not agachado
	_seguir_idle_ambiental(delta, quieto)


## Lleva el idle ambiental: a los `espera_idle_inicial` segundos quieto entra
## en `idle_unarmed` y lo mantiene hasta que haya interacción. Cualquier corte
## (`quieto == false`) lo detiene y reinicia la espera.
func _seguir_idle_ambiental(delta: float, quieto: bool) -> void:
	if not quieto:
		animacion.detener_reposo()
		_reiniciar_reposo()
		return
	# El idle ambiental es un bucle sin fin: mientras siga activo no se vuelve
	# a contar, solo se espera al corte.
	if animacion.reposo_ambiental():
		_t_reposo = 0.0
		return
	_t_reposo += delta
	if _t_reposo < espera_idle_inicial:
		return
	_t_reposo = 0.0
	# Si el modelo no trae `idle_unarmed`, `empezar_reposo_ambiental()` devuelve
	# false y se queda en `idle` normal sin errores.
	animacion.empezar_reposo_ambiental()


## Vuelve a la espera inicial del idle ambiental.
func _reiniciar_reposo() -> void:
	_t_reposo = 0.0


func _quiere_encadenar_ataque() -> bool:
	if buffer == null or not buffer.activo():
		return Input.is_action_just_pressed("atacar")
	return not buffer.consumir("attack").is_empty()


## El tercer golpe solo se permite si el tercer click sigue pulsado y lleva
## mantenido al menos `UMBRAL_TERCER_GOLPE` segundos. La IA/sparring no pasa
## por aquí (su base devuelve true).
func _permite_tercer_golpe() -> bool:
	return Input.is_action_pressed("atacar") \
		and _t_ataque_pulsado >= UMBRAL_TERCER_GOLPE


## El tercer simple entra en cuanto el tercer click ya se ha soltado (click
## corto). Si se mantiene, no se adelanta: se espera al remate mantenido.
func _tercer_golpe_corto() -> bool:
	return not Input.is_action_pressed("atacar")


## El ataque compromete al personaje: no se desplaza mientras dura (se puede
## volver a permitir por golpe devolviendo true para algún índice).
func _permite_movimiento_ataque(_indice: int) -> bool:
	return false


func _quiere_parry() -> bool:
	return buffer != null and not buffer.consumir("parry").is_empty()


func _quiere_correr() -> bool:
	return Input.is_action_pressed("correr") and not agachado


## Alterna agachado. Agachado no corre: al activarlo se deja de correr aunque
## R2 siga pulsado, y con la guardia activa se recuerda para al soltarla.
func _alternar_agachado() -> void:
	agachado = not agachado
	# Si se activa en reposo, el cambio de clip se ve en este mismo frame; si
	# hay una acción en curso, la locomoción lo recogerá al terminar.
	if agachado and estados.accion == "" and movimiento.locomocion() == "idle":
		animacion.poner("idle")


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
	# Un golpe corta el idle ambiental y reinicia su espera aunque esté en
	# guardia o bebiendo (esos casos no cambian de animación).
	animacion.detener_reposo()
	_reiniciar_reposo()
	if hechizos.activa:
		hechizos.reiniciar()
	if estadisticas.sin_vida():
		animacion.agachar(false)
		if sparring:
			_morir_sparring()
		else:
			estados.morir()
			animacion.poner(_clip_muerte())
	elif estados.accion == "pocima":
		# Bebiendo: sigue indefenso y bebiendo aunque reciba daño. Si muere,
		# no llega a curarse.
		pass
	elif estados.accion == "block" or _resiste_golpe:
		pass
	else:
		_reaccion_hurt(_hurt_direccion)


## Al revivir en sparring, restaura los PS globales y limpia el rayo/aura.
func _al_revivir() -> void:
	if estadisticas.estado:
		estadisticas.curar_todo(true)
	hechizos.reiniciar()
	combate.ataque_tras_rodar = false
	combate.ataque_rodar_activo = false
	_t_ataque_pulsado = -1.0
	if buffer:
		buffer.limpiar()


## Autoload con PS, magia y stamina (scenes/estado.tscn); null si no está cargado.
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

## Mini terremoto: lo hace la cámara (Camara.sacudir), en píxeles enteros y
## volviendo exactamente a su sitio.
func _sacudir_camara(fuerza := 9.0, duracion := 0.32) -> void:
	Camara.sacudir_en(self, fuerza, duracion)


# ------------------------------------------------------------ Depuración ----

## Overlay de depuración (F3): ajustes del héroe editables en vivo, más los
## ejes crudos, entrada, velocidad y orientación.
func _crear_debug() -> void:
	_debug_capa = CanvasLayer.new()
	_debug_capa.layer = 20
	add_child(_debug_capa)
	_debug_fondo = ColorRect.new()
	_debug_fondo.color = Color(0.0, 0.0, 0.0, 0.66)
	_debug_fondo.position = Vector2(8, 84)
	_debug_fondo.size = Vector2(620, 520)
	_debug_fondo.visible = false
	_debug_capa.add_child(_debug_fondo)
	_debug_label = Label.new()
	_debug_label.position = Vector2(16, 90)
	_debug_label.add_theme_font_size_override("font_size", 13)
	_debug_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.55))
	_debug_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_debug_label.add_theme_constant_override("outline_size", 3)
	_debug_label.visible = false
	_debug_capa.add_child(_debug_label)
	for fila in AJUSTES:
		_debug_original[fila.clave] = _valor_ajuste(fila.clave)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F3:
		_debug_visible = not _debug_visible
		_debug_label.visible = _debug_visible
		_debug_fondo.visible = _debug_visible
		get_viewport().set_input_as_handled()
		return
	if not _debug_visible:
		return
	var paso := 10.0 if event.shift_pressed else 1.0
	match event.keycode:
		KEY_UP:
			_debug_fila = wrapi(_debug_fila - 1, 0, AJUSTES.size())
		KEY_DOWN:
			_debug_fila = wrapi(_debug_fila + 1, 0, AJUSTES.size())
		KEY_LEFT:
			_cambiar_ajuste(-paso)
		KEY_RIGHT:
			_cambiar_ajuste(paso)
		KEY_ENTER, KEY_KP_ENTER:
			_restaurar_ajuste()
		_:
			return
	get_viewport().set_input_as_handled()


## Cambia el ajuste seleccionado y lo aplica al instante.
func _cambiar_ajuste(direccion: float) -> void:
	var fila: Dictionary = AJUSTES[_debug_fila]
	var valor: float = _valor_ajuste(fila.clave) + direccion * float(fila.paso)
	valor = clampf(valor, float(fila.get("min", -1e9)), float(fila.get("max", 1e9)))
	_poner_ajuste(fila.clave, valor)


func _restaurar_ajuste() -> void:
	var fila: Dictionary = AJUSTES[_debug_fila]
	_poner_ajuste(fila.clave, float(_debug_original.get(fila.clave, 0.0)))


func _valor_ajuste(clave: String) -> float:
	var def := combate.ataque_por_indice(1)
	match clave:
		"danio":
			return def.dano if def else danio_golpe
		"alcance":
			return def.zona.radio if def and def.zona else alcance_golpe
		"angulo":
			return rad_to_deg(def.zona.angulo) if def and def.zona else 90.0
		"anticipacion":
			if def:
				var a := def.anticipacion_efectiva()
				if a > 0.0:
					return a
			return _impacto_auto()
		"activo":
			if def:
				var act := def.activo_efectivo()
				if act > 0.0:
					return act
			return ventana_golpe
		"golpe_ini":
			return float(fases_golpe.get("attack", [0.0, 1.0])[0])
		"golpe_fin":
			return float(fases_golpe.get("attack", [0.0, 1.0])[1])
		"recuperacion":
			return def.recuperacion if def else 0.0
		"andar":
			return walk_speed
		"giro":
			return giro
		"voltereta":
			return distancia_voltereta
		"bloqueo":
			return reduccion_bloqueo
		"parry_ini":
			return parry_ventana_inicio
		"parry_fin":
			return parry_ventana_fin
	return 0.0


## Impacto calculado por la animación (segundos), sin ventanas ni override.
func _impacto_auto() -> float:
	if animacion.cuerpo:
		var c = animacion.cuerpo
		var prev_ventanas = c.usar_ventanas
		var prev_retardo = c.retardo_impacto
		c.usar_ventanas = false
		c.retardo_impacto = 0.0
		var d = c.call("_datos_de_ataque", "attack")
		c.usar_ventanas = prev_ventanas
		c.retardo_impacto = prev_retardo
		if d is Dictionary and not d.is_empty():
			return float(d.get("impacto", 0.0))
	return retardo_golpe


func _poner_ajuste(clave: String, valor: float) -> void:
	var def := combate.ataque_por_indice(1)
	match clave:
		"danio":
			if def:
				def.dano = valor
		"alcance":
			if def and def.zona:
				def.zona.radio = valor
		"angulo":
			if def and def.zona:
				def.zona.angulo = deg_to_rad(valor)
		"anticipacion":
			if def:
				def.anticipacion = valor
				def.retardo = 0.0
			if animacion.cuerpo:
				animacion.cuerpo.anticipacion = valor
				animacion.cuerpo.usar_ventanas = def != null and def.usa_ventanas()
		"activo":
			if def:
				def.activo = valor
				def.ventana_golpe = 0.0
			if animacion.cuerpo:
				animacion.cuerpo.activo = valor
				animacion.cuerpo.usar_ventanas = def != null and def.usa_ventanas()
		"recuperacion":
			if def:
				def.recuperacion = valor
			if animacion.cuerpo:
				animacion.cuerpo.recuperacion = valor
		"golpe_ini", "golpe_fin":
			var tramo: Array = (fases_golpe.get("attack", [0.0, 1.0]) as Array).duplicate()
			if clave == "golpe_ini":
				tramo[0] = minf(valor, float(tramo[1]))
			else:
				tramo[1] = maxf(valor, float(tramo[0]))
			fases_golpe["attack"] = tramo
			if animacion.cuerpo:
				animacion.cuerpo.fases_golpe = fases_golpe
		"andar":
			walk_speed = valor
		"giro":
			giro = valor
		"voltereta":
			distancia_voltereta = valor
		"bloqueo":
			reduccion_bloqueo = valor
		"parry_ini":
			parry_ventana_inicio = valor
		"parry_fin":
			parry_ventana_fin = valor


func _actualizar_debug() -> void:
	if not _debug_visible or _debug_label == null:
		return
	var raw := Vector2.ZERO
	for d in range(8):
		var eje := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		)
		if eje.length() > raw.length():
			raw = eje
	var texto := "F3 · AJUSTES DEL HÉROE\n"
	texto += "↑↓ fila · ←→ valor · Mayús x10 · Enter reinicia\n\n"
	for i in AJUSTES.size():
		var fila: Dictionary = AJUSTES[i]
		var marca := ">" if i == _debug_fila else " "
		var valor := String.num(_valor_ajuste(fila.clave), int(fila.get("dec", 2)))
		texto += "%s %-20s %8s %s\n" % [marca, fila.nombre, valor, fila.get("unidad", "")]
	# Coste del siguiente golpe: el que toca dentro del combo o el primero de
	# uno nuevo si no hay golpe en curso.
	var siguiente := 1
	if combate.en_combo() and combate.ataque_actual < combate.total_combo():
		siguiente = combate.ataque_actual + 1
	var def_sig := combate.ataque_por_indice(siguiente)
	var coste_sig := def_sig.coste_stamina if def_sig else 0.0
	texto += "\nstamina=%.0f/%.0f  coste_sig=%.0f\naccion=%s  loco=%s  mira=%.2f  vel=%s\nrechazos=%d %s\nbuffer=%s t=%.2f\nraw=%s  input=%s" % [
		estadisticas.stamina, stamina_max, coste_sig,
		estados.accion, estados.locomocion, movimiento.mira, velocity,
		estados.rechazos, estados.ultimo_rechazo,
		buffer.accion if buffer and buffer.hay() else "-", buffer.t if buffer else 0.0,
		raw, _leer_movimiento()]
	_debug_label.text = texto


# --------------------------------------------------------------- Entrada ----

## Lee el movimiento con teclas físicas (flechas y WASD) y con el mando.
func _leer_movimiento() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		v.y += 1.0
	# Con el panel F3 abierto, las flechas ajustan valores y no mueven.
	if not _debug_visible:
		if Input.is_physical_key_pressed(KEY_LEFT):
			v.x -= 1.0
		if Input.is_physical_key_pressed(KEY_RIGHT):
			v.x += 1.0
		if Input.is_physical_key_pressed(KEY_UP):
			v.y -= 1.0
		if Input.is_physical_key_pressed(KEY_DOWN):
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

	# Teclado: espacio ataca, C rayo, Mayús corre, Z cubre, X rueda, E poción,
	# V parry y Ctrl agacharse.
	var acciones := {"atacar": KEY_SPACE, "rayo": KEY_C, "correr": KEY_SHIFT, "bloquear": KEY_Z, "agacharse": KEY_CTRL, "rodar": KEY_X, "pocima": KEY_E, "parry": KEY_V, "fijar": KEY_TAB, "fijar_siguiente": KEY_R}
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
