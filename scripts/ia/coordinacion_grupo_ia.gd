class_name CoordinacionGrupoIA
extends RefCounted
## Coordinación ligera de enemigos que comparten objetivo (fase IA 8.5).
##
## No hay un director central todavía: cada cerebro calcula la misma foto de su
## grupo a partir de una caché de aliados y un reloj común. Así se obtienen dos
## cosas sin estado mutable compartido:
##
## - **Slots angulares**: los miembros se ordenan por `instance_id` y cada uno
##   recibe un ángulo distinto alrededor del objetivo (`slots_grupo`). Los que
##   no tienen token de ataque se colocan en su slot en vez de amontonarse.
## - **Token de ataque**: solo `max_atacantes` miembros pueden iniciar ataque a
##   la vez; el cupo rota cada `tiempo_token` segundos con el reloj del proceso.
##
## La lista de aliados se refresca a 4 Hz y se filtra por objetivo compartido y
## radio local. Con un solo enemigo, el token siempre está disponible y no hay
## slot: el comportamiento es el de siempre. La separación fina entre cuerpos
## sigue viviendo en `MovimientoTacticoIA.separacion_aliados`; los slots evitan
## que dos flanqueadores elijan el mismo punto.

const INTERVALO_ALIADOS := 0.25
## Los aliados más lejanos que `radio_anillo × este factor` no cuentan para el
## grupo: evita coordinar enemigos de encuentros distintos del mapa.
const FACTOR_RADIO := 3.0

var personaje: Personaje
var definicion: DefinicionCombateIA

var _aliados: Array[Node2D] = []
var _miembros: Array[Node2D] = []
var _t_aliados := 0.0
var _objetivo: Node2D
var _indice := 0
var _n := 1
var _tiene_token := true
var _angulo := 0.0
var _t := 0.0
## Reserva explícita del token para un combo en curso. Se comparte entre
## cerebros del mismo grupo/objetivo mediante `_reservas`; así el cupo no rota
## a mitad de combo y los aliados esperan a que se libere.
var _reservado := false
var _clave_reserva := ""
## clave `grupo:id_objetivo` -> Array[int] de instance_id con token reservado.
static var _reservas := {}


func configurar(p: Personaje, def: DefinicionCombateIA) -> void:
	if _reservado:
		liberar_token()
	personaje = p
	definicion = def if def else DefinicionCombateIA.new()
	_aliados.clear()
	_miembros.clear()
	_t_aliados = 0.0
	_objetivo = null
	_indice = 0
	_n = 1
	_tiene_token = true
	_angulo = 0.0
	_t = 0.0
	_reservado = false
	_clave_reserva = ""


## Refresca la foto del grupo. `objetivo` null = sin coordinación: el enemigo
## conserva el token y no tiene slot (no está en combate compartido).
func actualizar(delta: float, objetivo: Node2D) -> void:
	_objetivo = objetivo
	_t += maxf(delta, 0.0)
	_t_aliados -= maxf(delta, 0.0)
	if _t_aliados <= 0.0:
		_t_aliados = INTERVALO_ALIADOS
		_refrescar()
	_recalcular()


func tiene_token() -> bool:
	return _reservado or _tiene_token


## ¿Este miembro retiene una reserva explícita del token (combo en curso)?
func tiene_reserva() -> bool:
	return _reservado


## Reserva el token para mantenerlo durante todo un combo. Solo puede
## reservarlo quien ya tiene token; los aliados lo verán ocupado en su próximo
## `actualizar()` y no podrán iniciar ataque hasta `liberar_token()`.
func reservar_token() -> bool:
	if _reservado:
		return true
	if personaje == null:
		return false
	if not _tiene_token:
		return false
	if not _necesita_cupo():
		_reservado = true
		_clave_reserva = ""
		return true
	var clave := _clave_reserva_actual()
	if clave == "":
		_reservado = true
		_clave_reserva = ""
		return true
	var cupo := clampi(definicion.max_atacantes, 0, maxi(_n, 1))
	var ids := _reservados_validos(clave)
	var mi_id := personaje.get_instance_id()
	if not ids.has(mi_id):
		if ids.size() >= cupo:
			return false
		ids.append(mi_id)
		_reservas[clave] = ids
	_reservado = true
	_clave_reserva = clave
	return true


## Suelta la reserva del token (fin de combo, corte, muerte o interrupción).
func liberar_token() -> void:
	_reservado = false
	if _clave_reserva != "" and _reservas.has(_clave_reserva) and personaje != null:
		var ids: Array = _reservas[_clave_reserva]
		ids.erase(personaje.get_instance_id())
		if ids.is_empty():
			_reservas.erase(_clave_reserva)
		else:
			_reservas[_clave_reserva] = ids
	_clave_reserva = ""


## Limpia las reservas compartidas (tests o cambio de escena).
static func limpiar_reservas() -> void:
	_reservas.clear()


## Número de claves de objetivo con alguna reserva activa (depuración/tests).
static func reservas_activas() -> int:
	return _reservas.size()


func numero_grupo() -> int:
	return _n


func angulo_slot() -> float:
	return _angulo


## Punto de pantalla del slot de este miembro alrededor de `centro`. El radio
## está en píxeles de pantalla (como el resto de distancias de combate), así que
## el anillo se ve uniforme; el ángulo de reparto se calcula sobre el suelo.
func posicion_slot(centro: Vector2) -> Vector2:
	if not definicion.grupo_activo or _n <= 1 or _objetivo == null:
		return centro
	var suelo := ControladorMovimiento.vector_de(_angulo)
	var pantalla := ControladorMovimiento.suelo_a_pantalla(suelo).normalized()
	return centro + pantalla * definicion.radio_anillo


func miembros() -> Array[Node2D]:
	return _miembros


func _refrescar() -> void:
	_aliados.clear()
	if personaje == null or not personaje.is_inside_tree() or _objetivo == null:
		return
	var grupo := "enemigos"
	if personaje.definicion and personaje.definicion.grupo_propio != "":
		grupo = personaje.definicion.grupo_propio
	var radio := maxf(definicion.radio_anillo * FACTOR_RADIO, 200.0)
	for nodo in personaje.get_tree().get_nodes_in_group(grupo):
		if nodo == personaje or not (nodo is Node2D):
			continue
		var otro := nodo as Node2D
		if otro.is_queued_for_deletion():
			continue
		var cerebro = otro.get("cerebro")
		if cerebro == null or cerebro.memoria == null:
			continue
		# Un muerto no ocupa slot ni token: el grupo se recompone solo.
		var estados = otro.get("estados")
		if estados == null or estados.muerto:
			continue
		if cerebro.memoria.objetivo != _objetivo:
			continue
		if personaje.global_position.distance_to(otro.global_position) > radio:
			continue
		_aliados.append(otro)


## Ordena el grupo y resuelve slot y token. La ordenación por `instance_id`
## hace que todos los cerebros vean el mismo orden aunque `get_nodes_in_group`
## devuelva otro distinto, y evita repartir dos veces el mismo ángulo.
func _recalcular() -> void:
	_miembros.clear()
	for a in _aliados:
		# La caché puede tener hasta 0,25 s de antigüedad: se descartan los
		# aliados que murieron o se liberaron desde el último refresco.
		if not is_instance_valid(a) or a.is_queued_for_deletion() or _esta_muerto(a):
			continue
		_miembros.append(a)
	if personaje and not _esta_muerto(personaje):
		_miembros.append(personaje)
	_miembros.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return absi(a.get_instance_id()) < absi(b.get_instance_id()))
	_n = _miembros.size()
	_indice = _miembros.find(personaje)

	if personaje == null or not definicion.grupo_activo or _objetivo == null or _n <= 1:
		_tiene_token = true
		_angulo = 0.0
		return

	if definicion.flanquear_por_detras:
		_angulo = _angulo_slot_trasero()
	else:
		var slots := maxi(definicion.slots_grupo, _n)
		_angulo = wrapf(float(maxi(_indice, 0)) * TAU / float(slots), -PI, PI)
	var cupo := clampi(definicion.max_atacantes, 0, _n)
	if cupo <= 0 or cupo >= _n:
		# Sin límite declarado no se bloquea a nadie; con cupo >= grupo, todos
		# pueden atacar (la cobertura angular sigue activa).
		_tiene_token = true
		return
	# Aturdido o huyendo no puede atacar: no ocupa turno y el cupo pasa a otro.
	if not _disponible(personaje):
		_tiene_token = false
		return
	var clave := _clave_reserva_actual()
	var reservados: Array = _reservados_validos(clave) if clave != "" else []
	var mi_id := personaje.get_instance_id() if personaje else 0
	if _reservado or reservados.has(mi_id):
		_tiene_token = true
		return
	var libres := cupo - reservados.size()
	if libres <= 0:
		_tiene_token = false
		return
	# La rotación normal se reparte solo entre los miembros sin reserva: una
	# reserva ocupa un hueco fijo del cupo hasta que se libera.
	var candidatos: Array[Node2D] = []
	for miembro in _miembros:
		if miembro == null or not is_instance_valid(miembro):
			continue
		if reservados.has(miembro.get_instance_id()):
			continue
		if not _disponible(miembro):
			continue
		candidatos.append(miembro)
	var n_libres := candidatos.size()
	if n_libres <= 0:
		_tiene_token = false
		return
	var turno := 0
	if definicion.tiempo_token > 0.0:
		var ahora := float(Time.get_ticks_msec()) / 1000.0
		turno = int(floor(ahora / definicion.tiempo_token)) % n_libres
	_tiene_token = false
	for i in libres:
		if candidatos[(turno + i) % n_libres] == personaje:
			_tiene_token = true
			return


## ¿La coordinación limita de verdad el cupo? Con un solo miembro, grupo
## inactivo o cupo >= grupo todos tienen token y no hace falta reserva compartida.
func _necesita_cupo() -> bool:
	if personaje == null or definicion == null or not definicion.grupo_activo \
			or _objetivo == null or _n <= 1:
		return false
	var cupo := clampi(definicion.max_atacantes, 0, _n)
	return cupo > 0 and cupo < _n


func _clave_reserva_actual() -> String:
	if _objetivo == null or personaje == null:
		return ""
	var grupo := "enemigos"
	if personaje.definicion and personaje.definicion.grupo_propio != "":
		grupo = personaje.definicion.grupo_propio
	return "%s:%d" % [grupo, _objetivo.get_instance_id()]


## Devuelve los ids válidos de la reserva y poda los que murieron/desaparecieron.
static func _reservados_validos(clave: String) -> Array:
	if clave == "" or not _reservas.has(clave):
		return []
	var validos: Array = []
	for id in _reservas[clave]:
		var nodo = instance_from_id(int(id))
		if nodo == null or not is_instance_valid(nodo):
			continue
		if nodo is Node and (nodo as Node).is_queued_for_deletion():
			continue
		var estados = nodo.get("estados")
		if estados != null and estados.muerto:
			continue
		if not validos.has(id):
			validos.append(id)
	if validos.is_empty():
		_reservas.erase(clave)
	else:
		_reservas[clave] = validos
	return validos


## ¿Puede optar al turno de ataque? Vivo, sin aturdir y sin huir.
## Slots de manada: reparte a los miembros en el arco trasero del objetivo,
## centrado en la dirección opuesta a su mirada. Así los que esperan turno se
## colocan por detrás y, al recibir el token, intentan morder desde la espalda.
func _angulo_slot_trasero() -> float:
	var base := 0.0
	if _objetivo != null:
		var mov = _objetivo.get("movimiento")
		if mov != null:
			base = float(mov.mira)
	var arco := clampf(definicion.arco_flanqueo, 0.2, TAU)
	var n := maxi(_n, 1)
	var paso := arco / float(n)
	var offset := (float(maxi(_indice, 0)) + 0.5 - float(n) * 0.5) * paso
	return wrapf(base + PI + offset, -PI, PI)


func _disponible(nodo: Node) -> bool:
	if _esta_muerto(nodo):
		return false
	var estados = nodo.get("estados")
	if estados != null and estados.aturdido > 0.0:
		return false
	var cerebro = nodo.get("cerebro")
	if cerebro != null and cerebro.modos != null \
			and cerebro.modos.modo == MaquinaModosIA.HUIR:
		return false
	return true


func _esta_muerto(nodo: Node) -> bool:
	if nodo == null:
		return true
	var estados = nodo.get("estados")
	return estados != null and estados.muerto
