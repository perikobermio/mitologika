class_name PercepcionEnemigo
extends RefCounted
## Percepción del enemigo: vista, oído y medidor de consciencia.
##
## Es una capa de creencias, no de decisiones: dice si ve al héroe y cuánto
## sabe de él. El cerebro decide qué hacer con esa información.
##
## Convenciones del isométrico:
## - Las distancias son píxeles de pantalla, igual que las zonas de golpe.
## - El ángulo se calcula sobre el suelo con `ControladorMovimiento.angulo_hacia`
##   para que el cono no se deforme por `ISO = 0.5`.
## - La línea de visión se traza en el plano 2D de pantalla, la misma simulación
##   que usa `CharacterBody2D`.
##
## El oído es lógico: lee el estado del héroe (correr, atacar, lanzar magia,
## beber) en lugar de escuchar un bus de eventos. En esta fase **no** se bloquea
## con paredes; el héroe solo adquiere objetivo por vista o por daño.

var personaje: Personaje
var definicion: DefinicionPercepcion
## Medidor 0..1 de cuánto sabe el enemigo del héroe.
var consciencia := 0.0
## Objetivo visible en el último chequeo (null si no se ve).
var objetivo: Node2D
## Última posición en la que se vio al objetivo.
var ultima_pos := Vector2.ZERO
## Momento (segundos internos de la percepción) de la última vista.
var ultima_vista := 0.0
## Último estímulo oído y su origen.
var estimulo_pos := Vector2.ZERO
var estimulo_tipo := ""
var estimulo_tiempo := 0.0
## ¿Se ve al objetivo en el estado actual? Es el resultado del último chequeo.
var visto := false
## ¿Ha llegado un estímulo de oído nuevo que el cerebro aún no ha consumido?
var oido_nuevo := false
## Datos del último chequeo de vista, para depuración.
var ultima_distancia := 0.0
var ultimo_angulo := 0.0
## Aporte 0..1 de la vista actual (cuánto sube la consciencia por segundo).
var aporte := 0.0
## Reloj propio de la percepción; no depende del frame de física.
var reloj := 0.0

## Acumuladores del tick escalonado. La visión y el oído van a 10–20 Hz.
var _acum_vision := 0.0
var _acum_oido := 0.0
## Desfase inicial por enemigo para que 30 enemigos no hagan raycasts a la vez.
var _desfase := 0.0
## Tiempo sin ver al objetivo; la consciencia solo baja tras `perdida_gracia`.
var _t_sin_ver := 0.0
## Caché del héroe: el grupo se consulta solo cuando la referencia deja de ser
## válida, nunca cada frame.
var _heroe_cache: Node2D


func configurar(p: Personaje, def_percepcion: DefinicionPercepcion) -> void:
	personaje = p
	definicion = def_percepcion
	consciencia = 0.0
	objetivo = null
	ultima_pos = Vector2.ZERO
	ultima_vista = 0.0
	estimulo_pos = Vector2.ZERO
	estimulo_tipo = ""
	estimulo_tiempo = 0.0
	visto = false
	oido_nuevo = false
	reloj = 0.0
	_t_sin_ver = 0.0
	_heroe_cache = null
	_desfase = _calcular_desfase()
	_acum_vision = _desfase
	_acum_oido = _desfase


## Desfase estable por instancia para que 30 enemigos no hagan raycasts a la
## vez. Con `semilla != 0` es determinista (tests); con 0 se deriva del
## `instance_id`, único aunque todos los nodos se llamen «Enemigo».
func _calcular_desfase() -> float:
	var intervalo := _intervalo_vision()
	if intervalo <= 0.0:
		return 0.0
	var semilla := 0
	if personaje and personaje.definicion and personaje.definicion.ia:
		semilla = personaje.definicion.ia.semilla
	if semilla == 0 and personaje:
		semilla = absi(personaje.get_instance_id())
	return float(absi(semilla) % 7) / 7.0 * intervalo


func _intervalo_vision() -> float:
	return definicion.vision_intervalo if definicion else 0.12


## Actualiza vista, oído y consciencia. No mueve ni ataca.
## Con deltas grandes (tests) fuerza un chequeo en esa misma llamada.
func actualizar(delta: float) -> void:
	if personaje == null or definicion == null:
		return
	if personaje.estados and personaje.estados.muerto:
		return
	reloj += delta

	_acum_vision += delta
	var intervalo := _intervalo_vision()
	if intervalo <= 0.0:
		_acum_vision = 0.0
		_actualizar_vista(_heroe())
	elif _acum_vision >= intervalo:
		# Se descuenta el intervalo en vez de reiniciar a 0: el periodo efectivo
		# se acerca al configurado en lugar de redondear hacia arriba al frame.
		_acum_vision = maxf(_acum_vision - intervalo, 0.0)
		_actualizar_vista(_heroe())

	_acum_oido += delta
	if definicion.oido_intervalo <= 0.0:
		_acum_oido = 0.0
		_actualizar_oido()
	elif _acum_oido >= definicion.oido_intervalo:
		_acum_oido = maxf(_acum_oido - definicion.oido_intervalo, 0.0)
		_actualizar_oido()

	_actualizar_consciencia(delta)


## Comprobación completa e instantánea de visión. Es la función que usan el
## tick y los tests; no modifica la consciencia.
func visible(obj: Node2D) -> bool:
	if personaje == null or definicion == null:
		return false
	if obj == null or not is_instance_valid(obj):
		return false
	var muerto = obj.get("_muerto")
	if definicion.ignorar_muerto and muerto != null and bool(muerto):
		return false

	var ojo := personaje.global_position + Vector2(0, -20)
	var dist := personaje.global_position.distance_to(obj.global_position)
	var ang := wrapf(personaje.movimiento.angulo_hacia(obj.global_position) \
		- personaje.movimiento.mira, -PI, PI)
	ultima_distancia = dist
	ultimo_angulo = ang
	aporte = _aporte(dist, ang)

	var medio := deg_to_rad(definicion.vision_angulo) * 0.5
	var en_cono := dist <= definicion.vision_rango \
		and (absf(ang) <= medio or dist <= definicion.vision_rango_cercano)
	if not en_cono:
		return false
	if not definicion.requiere_linea_vision or definicion.ver_a_traves_de_paredes:
		return true
	return _linea_libre(ojo, obj)


## Aporte 0..1 según distancia y ángulo. Cerca y de frente sube más rápido que
## en el borde del cono. Se deja un mínimo para que ver desde lejos también
## acabe alertando, solo que más despacio.
func _aporte(dist: float, ang: float) -> float:
	var factor_dist := clampf(1.0 - dist / maxf(definicion.vision_rango, 1.0), 0.0, 1.0)
	var medio := maxf(deg_to_rad(definicion.vision_angulo) * 0.5, 0.001)
	var factor_ang := clampf(1.0 - absf(ang) / medio, 0.0, 1.0)
	return maxf(0.25, factor_dist * (0.5 + 0.5 * factor_ang))


## Lanza un rayo desde el ojo a cada punto de muestreo del objetivo. Basta con
## que uno esté libre: una pierna tapada por una columna no vuelve ciego al
## enemigo. La máscara es solo `Capas.MUNDO`; los cuerpos de personajes no
## tapan la vista.
func _linea_libre(ojo: Vector2, obj: Node2D) -> bool:
	var espacio: PhysicsDirectSpaceState2D = personaje.get_world_2d().direct_space_state
	for punto in definicion.vision_puntos:
		var q := PhysicsRayQueryParameters2D.create(ojo, obj.global_position + punto)
		q.collision_mask = definicion.mascara_vision
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.exclude = [personaje.get_rid()]
		var hit := espacio.intersect_ray(q)
		if hit.is_empty() or not (hit.get("collider") is StaticBody2D):
			return true
	return false


func _actualizar_vista(heroe: Node2D) -> void:
	var ve := visible(heroe)
	if ve:
		visto = true
		objetivo = heroe
		ultima_pos = heroe.global_position
		ultima_vista = reloj
		_t_sin_ver = 0.0
	else:
		visto = false
		objetivo = null


func _actualizar_consciencia(delta: float) -> void:
	if visto:
		consciencia = minf(consciencia + definicion.velocidad_subida * aporte * delta, 1.0)
		return
	_t_sin_ver += delta
	if _t_sin_ver > definicion.perdida_gracia:
		consciencia = maxf(consciencia - definicion.velocidad_bajada * delta, 0.0)


## Oído lógico por polling del estado del héroe. El tope de consciencia queda
## por debajo de `alerta_umbral`: oír no confirma un objetivo, solo orienta.
func _actualizar_oido() -> void:
	var heroe := _heroe() as Personaje
	if heroe == null or bool(heroe.get("_muerto")):
		return
	# Si ya lo está viendo, el sonido no aporta información nueva.
	if visto:
		return
	var sonido := _sonido_de(heroe)
	if sonido[0] == "":
		return
	var dist := personaje.global_position.distance_to(heroe.global_position)
	if dist > float(sonido[1]):
		return
	estimulo_pos = heroe.global_position
	estimulo_tipo = String(sonido[0])
	estimulo_tiempo = reloj
	oido_nuevo = true
	var tope := minf(definicion.aggro_por_aliado,
		maxf(definicion.sospecha_umbral, definicion.alerta_umbral - 0.001))
	consciencia = maxf(consciencia, tope)


## Tipo y radio del sonido que hace el héroe ahora mismo. Prioriza las acciones
## ruidosas (ataque, magia, poción) sobre el simple movimiento.
func _sonido_de(heroe: Personaje) -> Array:
	var accion: String = heroe.estados.accion if heroe.estados else ""
	if accion == "attack":
		return ["ataque", definicion.oido_radio_ataque]
	if heroe.hechizos and heroe.hechizos.activa:
		return ["magia", definicion.oido_radio_magia]
	if accion == "magia" or accion == "cast":
		return ["magia", definicion.oido_radio_magia]
	if accion == "pocima":
		return ["pocima", definicion.oido_radio * 0.5]
	if heroe.movimiento:
		if heroe.movimiento.locomocion() == "run":
			return ["correr", definicion.oido_radio_correr]
		if heroe.movimiento.velocidad.length() > ControladorMovimiento.UMBRAL_PARADO:
			return ["andar", definicion.oido_radio]
	return ["", 0.0]


## Héroe cacheado del grupo. Se vuelve a buscar solo si la referencia muere o
## sale del árbol; así no hay `get_first_node_in_group` por frame.
func _heroe() -> Node2D:
	if is_instance_valid(_heroe_cache) and not _heroe_cache.is_queued_for_deletion():
		return _heroe_cache
	_heroe_cache = null
	if personaje and personaje.is_inside_tree():
		_heroe_cache = personaje.get_tree().get_first_node_in_group("heroe") as Node2D
	return _heroe_cache
