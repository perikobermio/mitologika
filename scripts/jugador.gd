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
## modo debug (F2, autoload `ModoDebug`) permite seleccionarlos y ajustar sus
## parámetros en vivo.
##
## También gestiona lo que es solo del jugador: la sincronización con el HUD
## global (autoload Estado).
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
## Flanco de subida de `bloquear`: solo una pulsación nueva (no mantenerlo ni
## retomar la guardia con el botón todavía pulsado) abre la ventana perfecta.
var _bloqueo_estaba_pulsado := false
var _bloqueo_nuevo := false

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
	estadisticas.usar_estado_global(_estado(), definicion)
	# Cámara estable de la escena (cuando la escena ya está montada).
	Camara.asegurar.call_deferred(self)


func _configurar_control() -> void:
	_add_inputs()


func _physics_process(delta: float) -> void:
	var bloqueo_pulsado := Input.is_action_pressed("bloquear")
	_bloqueo_nuevo = bloqueo_pulsado and not _bloqueo_estaba_pulsado
	_bloqueo_estaba_pulsado = bloqueo_pulsado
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


## ¿El modo debug (F2) está editando un personaje? Entonces las flechas
## ajustan sus filas y no mueven al héroe; WASD sigue disponible.
func _editando_debug() -> bool:
	var modo := get_node_or_null("/root/ModoDebug")
	return modo != null and bool(modo.get("activo")) and modo.get("seleccionado") != null


## Cursores del teclado (no cuentan mientras el modo debug edita valores).
func _leer_cursores() -> Vector2:
	if _editando_debug():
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


## El mismo botón de guardia hace bloqueo perfecto: su flanco de subida abre la
## ventana de timing del ataque; mantenerlo un rato solo deja bloqueo normal.
func _usa_bloqueo_perfecto() -> bool:
	return true


## Solo la pulsación nueva de L1/LB/Z abre la ventana perfecta; mantenerlo o
## retomar la guardia tras atacar/rodar no la renueva.
func _bloqueo_recien_pulsado() -> bool:
	return _bloqueo_nuevo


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
	# Mientras el modo debug edita valores, las flechas no mueven.
	if not _editando_debug():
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
