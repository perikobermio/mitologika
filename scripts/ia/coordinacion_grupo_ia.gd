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


func configurar(p: Personaje, def: DefinicionCombateIA) -> void:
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


## Refresca la foto del grupo. `objetivo` null = sin coordinación: el enemigo
## conserva el token y no tiene slot (no está en combate compartido).
func actualizar(delta: float, objetivo: Node2D) -> void:
	_t += maxf(delta, 0.0)
	_objetivo = objetivo
	_t_aliados -= maxf(delta, 0.0)
	if _t_aliados <= 0.0:
		_t_aliados = INTERVALO_ALIADOS
		_refrescar()
	_recalcular()


func tiene_token() -> bool:
	return _tiene_token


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

	var slots := maxi(definicion.slots_grupo, _n)
	_angulo = wrapf(float(maxi(_indice, 0)) * TAU / float(slots), -PI, PI)
	var cupo := clampi(definicion.max_atacantes, 0, _n)
	if cupo <= 0 or cupo >= _n:
		# Sin límite declarado no se bloquea a nadie; con cupo >= grupo, todos
		# pueden atacar (la cobertura angular sigue activa).
		_tiene_token = true
		return
	var turno := 0
	if definicion.tiempo_token > 0.0:
		var ahora := float(Time.get_ticks_msec()) / 1000.0
		turno = int(floor(ahora / definicion.tiempo_token)) % _n
	_tiene_token = false
	for i in cupo:
		if _miembros[(turno + i) % _n] == personaje:
			_tiene_token = true
			return


func _esta_muerto(nodo: Node) -> bool:
	if nodo == null:
		return true
	var estados = nodo.get("estados")
	return estados != null and estados.muerto
