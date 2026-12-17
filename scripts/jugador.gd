extends "res://scripts/personaje.gd"
class_name Jugador
## Cerebro del héroe: traduce teclado y mando en órdenes para los componentes
## del personaje.
##
## Rama `new_combat`: el combate del héroe se reconstruye desde cero siguiendo
## `combate souls.pdf`: anda, fija objetivo, ataca (ligero, pesado, cargado y
## en carrera), corre, rueda y se cubre; cada acción volverá a entrar cuando le
## toque su punto (la magia y la poción siguen fuera).
##
## Ataques: cada uno es un .tres de `DefinicionAtaque` en
## `definiciones/ataques/artzai/` (animación, preparación, impacto,
## recuperación, velocidad, daño, bloqueable...). Se meten en
## `artzai.tres → ataques` y se asignan a un botón en `ENTRADAS_ATAQUE`. El
## panel F3 los muestra en tabla y deja ajustar sus fases en vivo.
##
## También gestiona lo que es solo del jugador: el panel de depuración (F3) y
## la sincronización con el HUD global (autoload Estado).
##
## Controles: WASD, flechas o stick izquierdo para andar. X (cruz) o Espacio
## lanza el ataque ligero. Círculo o F: un toque lanza el pesado; mantenido
## más que el `carga_umbral` de su DefinicionAtaque empieza el ataque cargado,
## que golpea al soltar. Cuadrado o X del teclado rueda en la dirección del
## movimiento (o hacia la mirada si no hay dirección). L1/LB o Z mantiene la
## guardia: reduce el daño por el arco frontal, gasta stamina por golpe y deja
## andar despacio; correr con dirección la cancela. Un toque corto del stick
## izquierdo o de los cursores solo lanza el paso rápido con enemigo fijado.
## Tab/L3 fija el objetivo, R/R3 pasa al siguiente y un flick del stick
## derecho cambia de objetivo hacia esa dirección.

## Botones del mando (nombres de PlayStation): X (cruz) ataque ligero, círculo
## ataque pesado, cuadrado rueda, L1/LB bloquea, L3 fija y R3 pasa de objetivo.
const MANDO_BOTONES := {
	"atacar": JOY_BUTTON_A,
	"ataque_pesado": JOY_BUTTON_B,
	"rodar": JOY_BUTTON_X,
	"bloquear": JOY_BUTTON_LEFT_SHOULDER,
	"fijar": JOY_BUTTON_LEFT_STICK,
	"fijar_siguiente": JOY_BUTTON_RIGHT_STICK,
}
## Teclado: Espacio ataque ligero, F ataque pesado, X rueda, Z bloquea, Tab fija
## y R pasa de objetivo.
const TECLAS := {"atacar": KEY_SPACE, "ataque_pesado": KEY_F,
	"rodar": KEY_X, "bloquear": KEY_Z, "correr": KEY_SHIFT, "fijar": KEY_TAB,
	"fijar_siguiente": KEY_R}
## Acciones del mando que van en un eje: R2 corre.
const MANDO_EJES := {
	"correr": [JOY_AXIS_TRIGGER_RIGHT, 0.5],
}
## Qué ataque del repertorio (`DefinicionPersonaje.ataques`, por id) lanza
## cada acción de entrada. Un ataque nuevo se añade con una línea aquí:
## - `toque`: el ataque de una pulsación. Sin `mantener` sale al pulsar.
## - `carrera`: el ataque que sale al pulsar mientras se corre (R2).
## - `tras_esquiva`: el que sale al pulsar durante la esquiva o en su
##   `DefinicionEsquiva.ventana_ataque` tras el dash. Manda sobre los demás.
## - `mantener`: ataque cargado de esa misma entrada. Con él, el `toque` sale
##   al soltar antes de `DefinicionAtaque.carga_umbral` del ataque cargado; si
##   se mantiene más, arranca el cargado (que carga mientras siga pulsado).
const ENTRADAS_ATAQUE := {
	"atacar": {"toque": "ataque_ligero", "carrera": "ataque_carrera",
		"tras_esquiva": "ataque_tras_paso"},
	"ataque_pesado": {"toque": "ataque_pesado", "mantener": "ataque_cargado"},
}
## Umbral de reserva si el ataque cargado no está en el repertorio. Cada ataque
## cargado define el suyo en `DefinicionAtaque.carga_umbral`.
const UMBRAL_CARGA := 0.2
## Esquivas que puede lanzar un toque corto del stick izquierdo o de los
## cursores (ids de `DefinicionPersonaje.esquivas`), en orden de preferencia.
## Solo el paso rápido, y solo con enemigo fijado (`DefinicionEsquiva.aplica`);
## sin fijado el toque no hace nada. El detector del toque usa los ajustes de
## la primera.
const ESQUIVAS_TOQUE := ["paso_rapido"]
## Esquiva que lanza el botón de rodar (cuadrado del mando o X del teclado).
const ESQUIVA_RODAR := "voltereta"
## Movimiento del mando: solo el stick izquierdo.
const MANDO_MOVIMIENTO := {
	"mando_izquierda": [JOY_AXIS_LEFT_X, -1.0],
	"mando_derecha": [JOY_AXIS_LEFT_X, 1.0],
	"mando_arriba": [JOY_AXIS_LEFT_Y, -1.0],
	"mando_abajo": [JOY_AXIS_LEFT_Y, 1.0],
}
## Zona muerta de los sticks analógicos.
const ZONA_MUERTA_STICK := 0.2
## Detectores del toque corto (paso rápido) y toque de este frame.
var _toque_stick := DetectorToque.new()
var _toque_cursores := DetectorToque.new()
var _toque := Vector2.ZERO
## Ataque tras esquiva: la última esquiva (mientras su ventana siga abierta),
## segundos desde que acabó su dash (negativo durante el dash) y la entrada
## pulsada durante ella, guardada hasta poder lanzarla.
var _esquiva_reciente: DefinicionEsquiva
var _t_tras_dash := 0.0
var _entrada_tras_esquiva := ""
## Entrada con ataque cargado pulsada y aún sin decidir (toque o carga), y
## segundos que lleva pulsada. "" = ninguna.
var _entrada_pendiente := ""
var _t_entrada := 0.0
## Entrada que mantiene la carga del ataque en curso.
var _entrada_carga := ""
## Buffer de ataque: una sola pulsación hecha durante la recuperación del
## ataque anterior que se lanzará como ataque suelto al terminar este.
var _ataque_buffer_entrada := ""
var _ataque_buffer_t := 0.0
## Tiempo acumulado desde la última interacción. Al llegar a
## `espera_idle_inicial` arranca el idle ambiental.
var _t_reposo := 0.0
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

@export_group("Idle ambiental")
## Segundos quieto antes de entrar en el `idle_unarmed` en bucle. Cualquier
## interacción lo corta y reinicia la espera.
@export_range(0.0, 30.0, 0.1) var espera_idle_inicial := 5.0

var _debug_capa: CanvasLayer
var _debug_label: Label
var _debug_fondo: ColorRect
var _debug_visible := false
var _debug_fila := 0
## Filas editables del panel: los AJUSTES fijos más tres por cada ataque del
## héroe (preparación, impacto y recuperación). Cada fila guarda su valor
## original para que Enter lo restaure.
var _debug_filas: Array[Dictionary] = []
## Parámetros generales del héroe que el panel F3 muestra y permite ajustar en
## vivo. `paso` es el incremento normal (Mayús lo multiplica por 10).
const AJUSTES := [
	{"clave": "walk_speed", "archivo": "res://definiciones/artzai.tres",
		"paso": 5.0, "min": 10.0, "max": 300.0, "dec": 0},
	{"clave": "multiplicador_correr", "archivo": "res://definiciones/artzai.tres",
		"paso": 0.05, "min": 1.0, "max": 4.0, "dec": 2, "unidad": "×"},
	{"clave": "giro", "archivo": "res://definiciones/artzai.tres",
		"paso": 30.0, "min": 90.0, "max": 2000.0, "dec": 0, "unidad": "°/s"},
]
## Paso, límites y decimales de las propiedades de DefinicionAtaque que no
## traen @export_range propio. Las que sí lo traen lo leen de su propiedad.
const REGLAS_ATAQUE := {
	"anticipacion": [0.01, 0.0, 3.0],
	"activo": [0.01, 0.0, 3.0],
	"recuperacion": [0.01, 0.0, 3.0],
	"dano": [1.0, 0.0, 999.0],
	"coste_stamina": [1.0, 0.0, 200.0],
	"onda_dano": [1.0, 0.0, 999.0],
	"onda_radio_mult": [0.05, 0.0, 10.0],
	"onda_duracion": [0.01, 0.0, 5.0],
	"retardo": [0.01, 0.0, 3.0],
	"ventana_golpe": [0.01, 0.0, 3.0],
	"duracion": [0.01, 0.0, 5.0],
	"velocidad_animacion": [0.05, 0.05, 5.0],
	"peso": [0.1, 0.0, 100.0],
	"prioridad": [1.0, 0.0, 99.0],
	"cooldown": [0.05, 0.0, 30.0],
	"giro_seguimiento": [5.0, -1.0, 2000.0],
	"giro_seguimiento_max": [5.0, -1.0, 2000.0],
	"telegrafia_momento": [0.01, 0.0, 3.0],
	"telegrafia_duracion": [0.01, 0.0, 3.0],
	# Campos de DefinicionZona (radio/ángulo de la hitbox de cada ataque).
	"radio": [5.0, 0.0, 600.0],
	"angulo": [0.05, 0.0, 3.1416],
}
## Unidades mostradas en F3 para las propiedades de ataque y clip.
const UNIDADES_ATAQUE := {
	"velocidad": "×", "curva_carga": "×", "carga_umbral": "s",
	"carga_ventana_clip_inicio": "clip", "carga_ventana_escala": "×",
	"carga_ventana_duracion": "s", "carga_dano_max": "×",
	"avance": "px", "avance_inicio": "s", "avance_fin": "s",
	"onda_radio_mult": "×", "onda_duracion": "s",
	"velocidad_animacion": "×", "cooldown": "s",
	"giro_seguimiento": "°/s", "giro_seguimiento_max": "°/s",
	"telegrafia_momento": "s", "telegrafia_duracion": "s",
	"camara_lenta_duracion": "s", "camara_lenta_escala": "×",
	"barrido_inicio": "clip", "contacto": "clip", "barrido_fin": "clip",
	"estela_inicio": "clip", "estela_fin": "clip",
	"radio": "px", "angulo": "rad",
}
## Filas visibles a la vez en el panel F3 (el resto se desplaza con ↑/↓).
const DEBUG_VISIBLES := 20
## Parámetros de cada esquiva que se editan desde el panel.
const FASES_ESQUIVA := [
	{"clave": "habilitado", "paso": 1.0, "min": 0.0, "max": 1.0, "unidad": "", "dec": 0},
	{"clave": "distancia", "paso": 5.0, "min": 0.0, "max": 400.0, "unidad": "px", "dec": 0},
	{"clave": "duracion", "paso": 0.01, "min": 0.03, "max": 1.0, "unidad": "s"},
	{"clave": "recuperacion", "paso": 0.01, "min": 0.0, "max": 1.0, "unidad": "s"},
	{"clave": "invulnerable_inicio", "paso": 0.01, "min": 0.0, "max": 1.0, "unidad": "s"},
	{"clave": "invulnerable_fin", "paso": 0.01, "min": 0.0, "max": 1.0, "unidad": "s"},
	{"clave": "coste_stamina", "paso": 1.0, "min": 0.0, "max": 100.0, "unidad": "", "dec": 0},
	{"clave": "ventana_toque", "paso": 0.01, "min": 0.03, "max": 0.6, "unidad": "s"},
	{"clave": "umbral_toque", "paso": 0.05, "min": 0.1, "max": 1.0, "unidad": ""},
	{"clave": "ventana_ataque", "paso": 0.01, "min": 0.0, "max": 1.0, "unidad": "s"},
]
## Fotogramas por segundo de referencia para la columna de frame data.
const FPS_REFERENCIA := 60.0

# ---------------------------------------------- Fachada de compatibilidad ----
var _fijado: bool:
	get: return objetivo.fijado
var _objetivo: Node2D:
	get: return objetivo.objetivo


func _ready() -> void:
	_reiniciar_reposo()
	if definicion == null:
		definicion = preload("res://definiciones/artzai.tres")
	super._ready()
	_crear_debug()
	estadisticas.usar_estado_global(_estado(), definicion)
	# Cámara estable de la escena (cuando la escena ya está montada).
	Camara.asegurar.call_deferred(self)


func _configurar_control() -> void:
	_add_inputs()


func _physics_process(delta: float) -> void:
	_leer_toques(delta)
	_seguir_tras_esquiva(delta)
	_actualizar_buffer_ataque(delta)
	if not estados.muerto and Input.is_action_just_pressed("fijar"):
		objetivo.alternar()
	if not estados.muerto and Input.is_action_just_pressed("fijar_siguiente"):
		objetivo.siguiente()
	_cambiar_objetivo_con_stick(delta)
	objetivo.actualizar()
	# Desde la guardia se puede atacar o rodar sin soltar L1/LB; al terminar,
	# si sigue pulsado, `_actualizar_control` vuelve a `block`.
	if not estados.muerto and estados.accion == "block":
		_leer_acciones_en_guardia(delta)
	# Cualquier acción o la muerte cortan el idle ambiental y reinician el
	# contador. Una entrada a medio decidir se pierde si algo la interrumpe.
	if estados.accion != "" or estados.muerto:
		_reiniciar_reposo()
		if estados.accion != "block":
			_entrada_pendiente = ""
	super._physics_process(delta)
	# La guardia detiene la recarga de stamina del Estado global.
	var e := _estado()
	if e:
		e.bloqueando = estados.accion == "block" and not estados.muerto
	_toque = Vector2.ZERO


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


## Fija un enemigo concreto (API que usan escenas y tests).
func _fijar(enemigo: Node2D) -> void:
	objetivo.fijar(enemigo)


## Personaje libre: lanza el ataque de la entrada pulsada; si no, anda. Durante
## la recuperación de un ataque, la pulsación queda en el buffer de ataque
## (`_actualizar_buffer_ataque`) y sale al terminar el anterior.
func _actualizar_control(delta: float) -> void:
	if _lanzar_tras_esquiva():
		_reiniciar_reposo()
		animacion.detener_reposo()
		return
	if _leer_rodar():
		_reiniciar_reposo()
		animacion.detener_reposo()
		return
	if _toque != Vector2.ZERO \
			and defensa.empezar_paso(_elegir_esquiva(_toque), _toque):
		_reiniciar_reposo()
		animacion.detener_reposo()
		return
	if _leer_ataques(delta):
		_reiniciar_reposo()
		animacion.detener_reposo()
		return
	var input := _leer_movimiento()
	# El bloqueo es una postura: mantener L1/LB (o Z) cubre y deja andar
	# despacio. Correr con dirección lo cancela: el héroe baja el arma.
	var huyendo := _quiere_correr() and input.length() > 0.1
	if _mantiene_bloqueo() and not huyendo:
		_empezar_accion("block")
		if estados.accion == "block":
			_reiniciar_reposo()
			animacion.detener_reposo()
			return
	movimiento.mover(input, _quiere_correr() and animacion.puede("run"), 1.0)
	estados.poner_locomocion(movimiento.locomocion())
	var quieto := input.length() < 0.1 and estados.accion == "" \
		and movimiento.locomocion() == "idle" and not objetivo.fijado
	_seguir_idle_ambiental(delta, quieto)


## Guarda una pulsación de ataque hecha durante la recuperación del ataque en
## curso (solo una: la última sobrescribe). Si el ataque se interrumpe, se
## descarta. No se bufferiza durante la preparación ni el impacto.
func _actualizar_buffer_ataque(delta: float) -> void:
	if _ataque_buffer_entrada != "":
		if estados.muerto or not (estados.accion == "attack" \
				or estados.accion == "recuperacion"):
			_limpiar_ataque_buffer()
		elif Input.is_action_pressed(_ataque_buffer_entrada):
			_ataque_buffer_t += delta
	if estados.muerto:
		return
	var en_recuperacion := estados.accion == "recuperacion" \
		or (estados.accion == "attack" and combate.en_recuperacion())
	if not en_recuperacion:
		return
	for entrada in ENTRADAS_ATAQUE:
		if Input.is_action_just_pressed(entrada):
			_ataque_buffer_entrada = entrada
			_ataque_buffer_t = 0.0


## Ataque suelto guardado durante la recuperación del anterior. Devuelve su id
## o "" si no hay; consume la pulsación. Si es un ataque con carga y el botón
## sigue pulsado, pasa la decisión toque/carga al flujo normal.
func _ataque_buffer_pendiente() -> String:
	if _ataque_buffer_entrada == "":
		return ""
	var entrada := _ataque_buffer_entrada
	var mantenido := _ataque_buffer_t
	var pulsada := Input.is_action_pressed(entrada)
	_limpiar_ataque_buffer()
	var datos: Dictionary = ENTRADAS_ATAQUE.get(entrada, {})
	if datos.is_empty() or definicion == null:
		return ""
	if _variante(datos, "mantener") != "" and pulsada:
		_entrada_pendiente = entrada
		_t_entrada = mantenido
		return ""
	return _variante(datos, "toque")


## Olvida la pulsación de ataque guardada en el buffer.
func _limpiar_ataque_buffer() -> void:
	_ataque_buffer_entrada = ""
	_ataque_buffer_t = 0.0


## Decide el ataque de este frame según `ENTRADAS_ATAQUE`. Devuelve true si
## arrancó alguno.
func _leer_ataques(delta: float) -> bool:
	# Entrada con carga pendiente: al soltar pronto, el toque; si se mantiene
	# hasta el umbral, el ataque cargado.
	if _entrada_pendiente != "":
		var datos: Dictionary = ENTRADAS_ATAQUE[_entrada_pendiente]
		var entrada := _entrada_pendiente
		if _variante(datos, "mantener") == "":
			# El cargado se desactivó mientras se decidía: sale el toque.
			_entrada_pendiente = ""
			return combate.empezar_ataque_id(_variante(datos, "toque"))
		if not Input.is_action_pressed(entrada):
			_entrada_pendiente = ""
			return combate.empezar_ataque_id(datos.get("toque", ""))
		_t_entrada += delta
		if _t_entrada < _umbral_carga(datos):
			return false
		_entrada_pendiente = ""
		_entrada_carga = entrada
		return combate.empezar_ataque_id(datos.get("mantener", ""))
	for entrada in ENTRADAS_ATAQUE:
		if not Input.is_action_just_pressed(entrada):
			continue
		var datos: Dictionary = ENTRADAS_ATAQUE[entrada]
		if _variante(datos, "tras_esquiva") != "" and _en_ventana_tras_esquiva():
			_esquiva_reciente = null
			if combate.empezar_ataque_id(datos.tras_esquiva):
				return true
		if _variante(datos, "carrera") != "" and _en_carrera():
			if combate.empezar_ataque_id(datos.carrera):
				return true
		if _variante(datos, "mantener") != "":
			_entrada_pendiente = entrada
			_t_entrada = 0.0
			return false
		if combate.empezar_ataque_id(_variante(datos, "toque")):
			return true
	return false


## Segundos que hay que mantener una entrada antes de lanzar su ataque cargado:
## `carga_umbral` del ataque `mantener` de esa entrada (`DefinicionAtaque`,
## `ataque_cargado`), con el ataque de toque y `UMBRAL_CARGA` como reserva.
func _umbral_carga(datos: Dictionary) -> float:
	for clave in ["mantener", "toque"]:
		var id: String = datos.get(clave, "")
		if definicion != null and id != "":
			var a := definicion.ataque_por_id(id)
			if a != null:
				return maxf(a.carga_umbral, 0.0)
	return UMBRAL_CARGA


## Id del ataque de `clave` (toque, mantener, carrera, tras_esquiva) de una
## entrada, o "" si no tiene, no existe o está desactivado (`habilitado`).
func _variante(datos: Dictionary, clave: String) -> String:
	var id: String = datos.get(clave, "")
	if id == "" or definicion == null:
		return ""
	var a := definicion.ataque_por_id(id)
	return id if a != null and a.habilitado else ""


## Ventana del ataque tras esquiva. Durante la esquiva guarda la entrada
## pulsada; al acabar el dash, si la ficha lo permite, corta la recuperación
## y lanza el ataque. Tras la esquiva cuenta el tiempo hasta cerrar la ventana.
func _seguir_tras_esquiva(delta: float) -> void:
	if estados.accion == "paso" and defensa.paso_def != null:
		_esquiva_reciente = defensa.paso_def
		_t_tras_dash = defensa.t_paso - defensa.paso_def.duracion
		for entrada in ENTRADAS_ATAQUE:
			if _variante(ENTRADAS_ATAQUE[entrada], "tras_esquiva") != "" \
					and Input.is_action_just_pressed(entrada):
				_entrada_tras_esquiva = entrada
		if _entrada_tras_esquiva != "" and _t_tras_dash >= 0.0 \
				and _esquiva_reciente.ataque_cancela_recuperacion:
			defensa.cancelar_paso()
			estados.accion = ""
			_lanzar_tras_esquiva()
		return
	if _esquiva_reciente == null:
		_entrada_tras_esquiva = ""
		return
	_t_tras_dash += delta
	if not _en_ventana_tras_esquiva():
		_esquiva_reciente = null
		_entrada_tras_esquiva = ""


## ¿Atacar ahora lanzaría la variante tras esquiva?
func _en_ventana_tras_esquiva() -> bool:
	return _esquiva_reciente != null and _t_tras_dash <= _esquiva_reciente.ventana_ataque


## Lanza el ataque tras esquiva guardado (pulsado durante la esquiva).
func _lanzar_tras_esquiva() -> bool:
	if _entrada_tras_esquiva == "" or not estados.libre():
		return false
	var id: String = ENTRADAS_ATAQUE[_entrada_tras_esquiva].get("tras_esquiva", "")
	_entrada_tras_esquiva = ""
	_esquiva_reciente = null
	return combate.empezar_ataque_id(id)


## Toques cortos del stick izquierdo y de los cursores (paso rápido con
## enemigo fijado). Se leen todos los frames, también durante otras acciones,
## para que un gesto hecho a medias no dispare la esquiva después; solo se usa
## estando libre.
func _leer_toques(delta: float) -> void:
	var def: DefinicionEsquiva = null
	if definicion:
		for id in ESQUIVAS_TOQUE:
			def = definicion.esquiva_por_id(id)
			if def != null:
				break
	if def == null:
		return
	for d in [_toque_stick, _toque_cursores]:
		d.configurar(def.zona_reposo, def.umbral_toque, def.ventana_toque)
	var stick := _toque_stick.actualizar(_leer_stick_izquierdo(), delta)
	var cursores := _toque_cursores.actualizar(_leer_cursores(), delta)
	_toque = stick if stick != Vector2.ZERO else cursores


## Acciones desde la guardia: atacar o rodar sin soltar el botón de cubrirse.
## La guardia sigue activa para retomarla al terminar la acción.
func _leer_acciones_en_guardia(delta: float) -> void:
	if estados.accion != "block":
		return
	if _leer_rodar():
		return
	_leer_ataques(delta)


## Botón de rodar (cuadrado o X del teclado): voltereta en la dirección del
## movimiento o, si no hay, hacia la mirada actual. Devuelve true si arrancó.
func _leer_rodar() -> bool:
	if not Input.is_action_just_pressed("rodar") or definicion == null:
		return false
	var def := definicion.esquiva_por_id(ESQUIVA_RODAR)
	if def == null or not def.habilitado:
		return false
	var dir := _leer_movimiento()
	if dir.length() <= 0.01:
		dir = ControladorMovimiento.vector_de(movimiento.mira)
	return defensa.empezar_paso(def, dir)


## Esquiva para un toque en `direccion`: solo el paso rápido y solo con enemigo
## fijado (`DefinicionEsquiva.aplica`). Sin fijado devuelve null.
func _elegir_esquiva(direccion: Vector2) -> DefinicionEsquiva:
	if definicion == null or not objetivo.fijado or objetivo.objetivo == null:
		return null
	var rel := ControladorMovimiento.angulo_de(direccion) \
		- movimiento.angulo_hacia(objetivo.objetivo.global_position)
	for id in ESQUIVAS_TOQUE:
		var e := definicion.esquiva_por_id(id)
		if e != null and e.aplica(true, rel):
			return e
	return null


## Stick izquierdo crudo (el mando más desviado).
func _leer_stick_izquierdo() -> Vector2:
	var mando := Vector2.ZERO
	for d in range(8):
		var eje := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		)
		if eje.length() > mando.length():
			mando = eje
	return mando


## Cursores del teclado (no cuentan con el panel F3 abierto: ajustan valores).
func _leer_cursores() -> Vector2:
	if _debug_visible:
		return Vector2.ZERO
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.limit_length(1.0)


## Durante el paso rápido la marcha del cuerpo sigue su dirección.
func _movimiento_para_animacion() -> Vector2:
	if estados.accion == "paso":
		return defensa.paso_direccion
	return super._movimiento_para_animacion()


## Corriendo de verdad (por velocidad, no solo por tener R2 pulsado).
func _en_carrera() -> bool:
	return movimiento.locomocion() == "run"


## Corriendo encara la dirección de avance con los clips normales de carrera
## aunque tenga objetivo fijado; al dejar de correr vuelve a mirar al enemigo.
func _corre_mirando_al_movimiento() -> bool:
	return true


## R2 (o Mayús) mantenido: corre mientras haya dirección.
func _quiere_correr() -> bool:
	return Input.is_action_pressed("correr")


## L1/LB (o Z) mantenido: la guardia es una postura.
func _mantiene_bloqueo() -> bool:
	return Input.is_action_pressed("bloquear")


## El ataque cargado sigue cargando mientras se mantenga su entrada.
func _mantiene_carga() -> bool:
	return _entrada_carga != "" and Input.is_action_pressed(_entrada_carga)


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
	# Si el modelo no trae `idle_unarmed`, se queda en `idle` sin errores.
	animacion.empezar_reposo_ambiental()


## Vuelve a la espera inicial del idle ambiental.
func _reiniciar_reposo() -> void:
	_t_reposo = 0.0


## Daño recibido (lo avisa el Estado global): reacción o muerte.
func _al_recibir_dano(_cantidad: float) -> void:
	animacion.detener_reposo()
	_reiniciar_reposo()
	if estadisticas.sin_vida():
		if sparring:
			_morir_sparring()
		else:
			estados.morir()
			animacion.poner(_clip_muerte())
	elif estados.accion != "block" and not _resiste_golpe:
		_reaccion_hurt(_hurt_direccion)


## Al revivir en sparring, restaura los PS globales.
func _al_revivir() -> void:
	if estadisticas.estado:
		estadisticas.curar_todo(true)


## Autoload con PS, magia y stamina (scenes/estado.tscn); null si no está cargado.
func _estado() -> Node:
	return get_node_or_null("/root/Estado")


func _process(delta: float) -> void:
	super._process(delta)
	_actualizar_debug()


# ------------------------------------------------------------ Depuración ----

## Panel de depuración (F3): ajustes del héroe editables en vivo, la tabla de
## ataques (preparación, impacto y recuperación de cada uno) y el estado.
func _crear_debug() -> void:
	_debug_capa = CanvasLayer.new()
	_debug_capa.layer = 20
	add_child(_debug_capa)
	_debug_fondo = ColorRect.new()
	_debug_fondo.color = Color(0.0, 0.0, 0.0, 0.66)
	_debug_fondo.position = Vector2(8, 84)
	_debug_fondo.size = Vector2(960, 660)
	_debug_fondo.visible = false
	_debug_capa.add_child(_debug_fondo)
	_debug_label = Label.new()
	_debug_label.position = Vector2(16, 90)
	# Letra de ancho fijo para que las columnas de la tabla cuadren.
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "monospace"])
	_debug_label.add_theme_font_override("font", mono)
	_debug_label.add_theme_font_size_override("font_size", 12)
	_debug_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.55))
	_debug_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_debug_label.add_theme_constant_override("outline_size", 3)
	_debug_label.visible = false
	_debug_capa.add_child(_debug_label)
	_montar_filas_debug()


## Ataques del repertorio del héroe, en su orden.
func _ataques_heroe() -> Array[DefinicionAtaque]:
	var lista: Array[DefinicionAtaque] = []
	if definicion == null:
		return lista
	for a in definicion.ataques:
		if a != null and not lista.has(a):
			lista.append(a)
	return lista


## Filas editables: ajustes generales, todos los parámetros de cada ataque
## (y de su clip y su zona) y los de cada esquiva. Se descubren de la
## definición para que un campo nuevo aparezca en F3 sin tocar el panel.
func _montar_filas_debug() -> void:
	_debug_filas.clear()
	for fila in AJUSTES:
		_debug_filas.append((fila as Dictionary).duplicate())
	for a in _ataques_heroe():
		_agregar_filas_propiedades(a, "", a.resource_path, a)
		if a.clip != null:
			_agregar_filas_propiedades(a.clip, "clip.", a.clip.resource_path, a)
		if a.zona != null:
			_agregar_filas_propiedades(a.zona, "zona.", a.resource_path, a)
	if definicion:
		for e in definicion.esquivas:
			if e == null:
				continue
			for fase in FASES_ESQUIVA:
				_debug_filas.append({
					"clave": fase.clave, "ataque": e, "archivo": e.resource_path,
					"nombre": "%s · %s" % [e.id, fase.clave],
					"paso": fase.paso, "min": fase.min, "max": fase.max,
					"dec": int(fase.get("dec", 2)), "unidad": fase.unidad,
				})
	for fila in _debug_filas:
		fila["original"] = _valor_fila(fila)


## Añade una fila por cada variable exportada del recurso (DefinicionAtaque,
## DefinicionClip o DefinicionZona). Las numéricas, bool y enum se editan;
## textos y recursos se muestran solo lectura.
func _agregar_filas_propiedades(objeto: Resource, prefijo: String, archivo: String,
		ataque: DefinicionAtaque) -> void:
	# La lista del script conserva las propiedades ocultas por _validate_property
	# (p. ej. las de carga en un ataque no cargable): F3 debe mostrar todas.
	var propiedades: Array = objeto.get_property_list()
	if objeto.get_script() != null:
		propiedades = objeto.get_script().get_script_property_list()
	for p in propiedades:
		if not (int(p.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var prop := String(p.get("name", ""))
		if prop == "":
			continue
		var clave := prefijo + prop
		var fila := {
			"clave": clave, "propiedad": prop, "objeto": objeto, "ataque": ataque,
			"archivo": archivo, "nombre": "%s · %s" % [ataque.id, clave],
			"paso": 1.0, "min": 0.0, "max": 1.0, "dec": 0, "unidad": "",
			"original": 0.0,
		}
		var tipo := int(p.get("type", TYPE_NIL))
		var hint := int(p.get("hint", 0))
		if tipo == TYPE_BOOL:
			fila["tipo"] = "bool"
		elif hint == PROPERTY_HINT_ENUM:
			var ops: Array = Array(String(p.get("hint_string", "")).split(","))
			fila["tipo"] = "enum"
			fila["opciones"] = ops
			fila["max"] = float(maxi(ops.size() - 1, 0))
		elif tipo == TYPE_INT:
			fila["tipo"] = "entero"
			_aplicar_rango_ataque(fila, p, prop)
			fila["dec"] = 0
		elif tipo == TYPE_FLOAT:
			fila["tipo"] = "numero"
			_aplicar_rango_ataque(fila, p, prop)
			fila["dec"] = _decimales_paso(float(fila["paso"]))
		else:
			fila["tipo"] = "recurso" if tipo == TYPE_OBJECT else "texto"
			fila["solo_lectura"] = true
		_debug_filas.append(fila)


func _aplicar_rango_ataque(fila: Dictionary, p: Dictionary, prop: String) -> void:
	var res := {"paso": 0.01, "min": 0.0, "max": 1000.0}
	if int(p.get("hint", 0)) == PROPERTY_HINT_RANGE:
		var partes := String(p.get("hint_string", "")).split(",")
		if partes.size() >= 2:
			res["min"] = float(partes[0])
			res["max"] = float(partes[1])
		if partes.size() >= 3:
			res["paso"] = float(partes[2])
	if REGLAS_ATAQUE.has(prop):
		var r: Array = REGLAS_ATAQUE[prop]
		res["paso"] = float(r[0])
		res["min"] = float(r[1])
		res["max"] = float(r[2])
	fila["paso"] = float(res["paso"])
	fila["min"] = float(res["min"])
	fila["max"] = float(res["max"])
	fila["unidad"] = String(UNIDADES_ATAQUE.get(prop, ""))


func _decimales_paso(paso: float) -> int:
	if paso >= 1.0:
		return 0
	if paso >= 0.1:
		return 1
	if paso >= 0.01:
		return 2
	return 3


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F3:
		_debug_visible = not _debug_visible
		_debug_label.visible = _debug_visible
		_debug_fondo.visible = _debug_visible
		get_viewport().set_input_as_handled()
		return
	if not _debug_visible or _debug_filas.is_empty():
		return
	var paso := 10.0 if event.shift_pressed else 1.0
	match event.keycode:
		KEY_UP:
			_debug_fila = wrapi(_debug_fila - 1, 0, _debug_filas.size())
		KEY_DOWN:
			_debug_fila = wrapi(_debug_fila + 1, 0, _debug_filas.size())
		KEY_LEFT:
			_cambiar_ajuste(-paso)
		KEY_RIGHT:
			_cambiar_ajuste(paso)
		KEY_ENTER, KEY_KP_ENTER:
			_restaurar_ajuste()
		_:
			return
	get_viewport().set_input_as_handled()


## Cambia la fila seleccionada y la aplica al instante. Los cambios de un
## ataque valen desde su siguiente golpe y no se guardan en el .tres.
func _cambiar_ajuste(direccion: float) -> void:
	var fila: Dictionary = _debug_filas[_debug_fila]
	if bool(fila.get("solo_lectura", false)):
		return
	var valor: float = _valor_fila(fila) + direccion * float(fila.paso)
	valor = clampf(valor, float(fila.get("min", -1e9)), float(fila.get("max", 1e9)))
	_poner_fila(fila, valor)


func _restaurar_ajuste() -> void:
	var fila: Dictionary = _debug_filas[_debug_fila]
	if bool(fila.get("solo_lectura", false)):
		return
	_poner_fila(fila, float(fila.get("original", 0.0)))


func _valor_fila(fila: Dictionary) -> float:
	var obj = fila.get("objeto", fila.get("ataque"))
	if obj is Resource:
		var prop := String(fila.get("propiedad", fila.clave))
		var valor = obj.get(prop)
		match String(fila.get("tipo", "")):
			"enum":
				var ops: Array = fila.get("opciones", [])
				if typeof(valor) == TYPE_INT or typeof(valor) == TYPE_FLOAT:
					return float(int(round(float(valor))))
				return float(ops.find(str(valor)))
			"bool":
				return 1.0 if bool(valor) else 0.0
			"entero", "numero":
				return float(valor)
			"texto", "recurso":
				return 0.0
			_:
				if typeof(valor) == TYPE_BOOL:
					return 1.0 if bool(valor) else 0.0
				if typeof(valor) == TYPE_INT or typeof(valor) == TYPE_FLOAT:
					return float(valor)
				return 0.0
	match fila.clave:
		"walk_speed":
			return walk_speed
		"multiplicador_correr":
			return multiplicador_correr
		"giro":
			return giro
	return 0.0


func _poner_fila(fila: Dictionary, valor: float) -> void:
	var obj = fila.get("objeto", fila.get("ataque"))
	if obj is Resource:
		var prop := String(fila.get("propiedad", fila.clave))
		match String(fila.get("tipo", "")):
			"bool":
				obj.set(prop, valor >= 0.5)
				return
			"entero":
				obj.set(prop, int(round(valor)))
				return
			"enum":
				var ops: Array = fila.get("opciones", [])
				if ops.is_empty():
					return
				var idx := clampi(int(round(valor)), 0, ops.size() - 1)
				var actual = obj.get(prop)
				if typeof(actual) == TYPE_INT or typeof(actual) == TYPE_FLOAT:
					obj.set(prop, idx)
				else:
					obj.set(prop, String(ops[idx]))
				return
			"numero":
				obj.set(prop, valor)
				return
			"texto", "recurso":
				return
		# Filas antiguas sin tipo (esquivas): se conserva el tipo del valor actual.
		var actual = obj.get(prop)
		if typeof(actual) == TYPE_BOOL:
			obj.set(prop, valor >= 0.5)
		elif typeof(actual) == TYPE_INT:
			obj.set(prop, int(round(valor)))
		else:
			obj.set(prop, valor)
		return
	match fila.clave:
		"walk_speed":
			walk_speed = valor
		"multiplicador_correr":
			multiplicador_correr = valor
		"giro":
			giro = valor


## Texto que se muestra para el valor de una fila (enum con su nombre,
## recursos con su ruta y textos tal cual).
func _texto_valor_fila(fila: Dictionary) -> String:
	match String(fila.get("tipo", "")):
		"bool":
			return "1" if _valor_fila(fila) >= 0.5 else "0"
		"enum":
			var ops: Array = fila.get("opciones", [])
			if ops.is_empty():
				return "-"
			var idx := clampi(int(round(_valor_fila(fila))), 0, ops.size() - 1)
			return String(ops[idx])
		"texto", "recurso":
			var obj = fila.get("objeto", fila.get("ataque"))
			if not (obj is Resource):
				return "-"
			var valor = obj.get(String(fila.get("propiedad", fila.clave)))
			if valor is Resource:
				var ruta := String((valor as Resource).resource_path)
				return ruta if ruta != "" else "(subrecurso)"
			if valor == null:
				return "—"
			return str(valor)
	return String.num(_valor_fila(fila), int(fila.get("dec", 2)))


## Tabla de ataques: animación y fases en segundos y en fotogramas a 60 fps.
func _tabla_ataques() -> String:
	var t := "ATAQUES          animación     prep.    impacto  recup.   total\n"
	for a in _ataques_heroe():
		var prep := a.anticipacion_efectiva()
		var imp := a.activo_efectivo()
		var rec := a.recuperacion_efectiva()
		t += "%-16s %-12s %5.2f s  %5.2f s  %5.2f s  %5.2f s\n" % [
			a.id if a.habilitado else a.id + " (off)", a.animacion, prep, imp, rec, prep + imp + rec]
		t += "%-16s %-12s %5d f  %5d f  %5d f  %5d f\n" % [
			"", "", roundi(prep * FPS_REFERENCIA), roundi(imp * FPS_REFERENCIA),
			roundi(rec * FPS_REFERENCIA), roundi((prep + imp + rec) * FPS_REFERENCIA)]
	return t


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
	var texto := "F3 · DEBUG DE ATAQUES\n"
	var total := _debug_filas.size()
	var inicio := 0
	if total > 0:
		_debug_fila = clampi(_debug_fila, 0, total - 1)
		var actual: Dictionary = _debug_filas[_debug_fila]
		inicio = clampi(_debug_fila - DEBUG_VISIBLES / 2, 0, maxi(total - DEBUG_VISIBLES, 0))
		var fin := mini(total, inicio + DEBUG_VISIBLES)
		texto += "Filas %d-%d de %d · Archivo: %s\n" % [
			inicio + 1, fin, total, actual.get("archivo", "")]
	texto += "↑↓ fila · ←→ valor · Mayús x10 · Enter reinicia\n\n"
	var fin_visible := mini(total, inicio + DEBUG_VISIBLES)
	for i in range(inicio, fin_visible):
		var fila: Dictionary = _debug_filas[i]
		var marca := ">" if i == _debug_fila else " "
		var valor := _texto_valor_fila(fila)
		var extra := "solo lectura" if bool(fila.get("solo_lectura", false)) \
			else String(fila.get("unidad", ""))
		texto += "%s %-46s %8s %s\n" % [marca, fila.get("nombre", fila.clave), valor, extra]
	texto += "\n" + _tabla_ataques()
	var fase := "-"
	if estados.accion == "attack" and combate.ataque_def:
		var d := combate.ataque_def
		var tt := combate.t_ataque
		if tt < d.anticipacion_efectiva():
			fase = "preparación"
		elif tt < d.anticipacion_efectiva() + d.activo_efectivo():
			fase = "impacto"
		else:
			fase = "recuperación"
		if combate.cargando or combate.t_carga > 0.0:
			var etiqueta := "ventana" if combate.en_ventana_carga() else "precarga"
			fase += " · %s %.2f/%.2f s (×%.2f)" % [etiqueta, combate.t_carga,
				d.duracion_ventana_carga(), d.multiplicador_carga(combate.t_carga)]
		fase = "%s · %s %.2f / %.2f s" % [d.id, fase, tt, d.duracion_total()]
	texto += "\nataque=%s\naccion=%s  loco=%s  mira=%.2f  vel=%s\nrechazos=%d %s\nraw=%s  input=%s" % [
		fase, estados.accion, estados.locomocion, movimiento.mira, velocity,
		estados.rechazos, estados.ultimo_rechazo, raw, _leer_movimiento()]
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
	var mando := _leer_stick_izquierdo()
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
	for nombre in TECLAS:
		_preparar_accion(nombre, 0.2)
		var tecla := InputEventKey.new()
		tecla.physical_keycode = TECLAS[nombre]
		_agregar_evento(nombre, tecla)
	for nombre in MANDO_BOTONES:
		_preparar_accion(nombre, 0.2)
		var boton := InputEventJoypadButton.new()
		boton.button_index = MANDO_BOTONES[nombre]
		_agregar_evento(nombre, boton)
	for nombre in MANDO_EJES:
		_preparar_accion(nombre, 0.2)
		var datos_eje: Array = MANDO_EJES[nombre]
		var gatillo := InputEventJoypadMotion.new()
		gatillo.axis = datos_eje[0]
		gatillo.axis_value = datos_eje[1]
		_agregar_evento(nombre, gatillo)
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
