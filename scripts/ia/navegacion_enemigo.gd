class_name NavegacionEnemigo
extends RefCounted
## Navegación de un enemigo (fase IA 8.2).
##
## Decide **una dirección de suelo** para llegar a un destino; no mueve el
## cuerpo: `Enemigo` se la pasa a `ControladorMovimiento.mover()`. La regla de
## la arquitectura se mantiene: la IA decide, los componentes ejecutan.
##
## - Con `NavigationRegion2D` usa un `NavigationAgent2D` (path following con
##   `get_next_path_position()`, repath con throttle y `path_max_distance`).
## - Sin navmesh cae a steering directo con un rayo de esquiva contra
##   `Capas.MUNDO`. Es un fallback pensado para escenas antiguas y tests; una
##   pared larga puede requerir el navmesh para rodearla sin quedarse pegado.
##
## El atasco se mide con la velocidad real del último frame: si el enemigo
## quiere avanzar y su velocidad cae por debajo de `velocidad_min_atasco`
## durante `umbral_atasco`, se fuerza un repath. Si se repite
## `reintentos_atasco` veces, `atascado()` queda activo y el cerebro decide
## volver a casa.

var personaje: Personaje
var definicion: DefinicionMovimientoIA
var agente: NavigationAgent2D
var region: NavigationRegion2D
var hogar := Vector2.ZERO

var _nav_lista := false
var _destino := Vector2.INF
var _repath := 0.0
var _t_atasco := 0.0
var _reintentos := 0
var _atascado := false
var _rng := RandomNumberGenerator.new()
## Maniobra de escape local activa tras detectar un atasco: dirección y tiempo
## restante. `_escape_frame` deja que `evitar()` no la sobrescriba en el mismo
## frame en que `seguir()`/`revisar_atasco()` la devuelven.
var _escape_dir := Vector2.ZERO
var _escape_t := 0.0
var _escape_frame := false
## Caché breve del desvío local: evita repetir el abanico de pruebas en cada
## frame mientras el cuerpo sigue bordeando el mismo obstáculo.
var _evasion_dir := Vector2.ZERO
var _evasion_t := 0.0
## Lado persistente para rodear un obstáculo con el steering directo. Evita
## que el enemigo cambie de arriba a abajo en cada frame al pasar por el eje.
var _lado_esquiva := 1.0
## Posición y reloj de la ventana de progreso: detecta empuje/oscileo aunque
## `get_real_velocity()` no llegue a cero (el cuerpo puede estar deslizando
## contra una cara sin avanzar hacia el destino).
var _pos_ventana := Vector2.INF
var _t_ventana := 0.0
## Movimiento acumulado y posición anterior de la ventana: distingue avanzar
## (aunque se rodee un obstáculo) de oscilar/empujar en el sitio.
var _pos_anterior := Vector2.INF
var _dist_recorrida := 0.0
## Desplazamiento corto verificado a una posición libre, pendiente de que
## `Enemigo` lo aplique. `Vector2.INF` = ninguno.
var _desatasco := Vector2.INF

## Ángulos de la evasión local. Más finos que los antiguos 30/45/60: una
## esquina de cápsula grande necesita un abanico denso para encontrar el hueco.
const ANGULOS_EVASION: Array[float] = [
	15.0, -15.0, 30.0, -30.0, 45.0, -45.0, 60.0, -60.0, 75.0, -75.0,
	90.0, -90.0, 110.0, -110.0, 130.0, -130.0, 150.0, -150.0, 180.0,
]
## Abanico reducido para los pasos largos: si el paso corto no encontró hueco,
## no hace falta repetir 19 ángulos a 16/24/radio.
const ANGULOS_EVASION_GRUESOS: Array[float] = [
	30.0, -30.0, 45.0, -45.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0,
	150.0, -150.0, 180.0,
]
## Direcciones de la maniobra de escape explícita. Se evita el 0 (la dirección
## que ya sabemos bloqueada) y se prefiere lateral/atrás.
const ANGULOS_ESCAPE: Array[float] = [
	35.0, -35.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0, 180.0,
]


func configurar(p: Personaje, def_movimiento: DefinicionMovimientoIA) -> void:
	personaje = p
	definicion = def_movimiento if def_movimiento else DefinicionMovimientoIA.new()
	if p != null:
		hogar = p.global_position
	# Reutiliza el agente si el cerebro se reconfigura (p. ej. al revivir); no
	# se duplican hijos en el personaje.
	agente = null
	region = null
	_nav_lista = false
	_destino = Vector2.INF
	_repath = 0.0
	_t_atasco = 0.0
	_reintentos = 0
	_atascado = false
	_escape_dir = Vector2.ZERO
	_escape_t = 0.0
	_escape_frame = false
	_evasion_dir = Vector2.ZERO
	_evasion_t = 0.0
	_desatasco = Vector2.INF
	_pos_ventana = p.global_position if p != null else Vector2.INF
	_t_ventana = 0.0
	_dist_recorrida = 0.0
	var semilla := 0
	if p and p.definicion and p.definicion.ia:
		semilla = p.definicion.ia.semilla
	if semilla == 0 and p:
		semilla = absi(p.get_instance_id())
	_rng.seed = semilla
	_lado_esquiva = -1.0 if _rng.randi() % 2 == 0 else 1.0


## ¿Hay ruta de navegación disponible? La primera llamada intenta crear la
## capa si la escena tiene fondo y muros.
func usar_navegacion() -> bool:
	if not _nav_lista:
		_nav_lista = _asegurar_agente()
	return _nav_lista


func _asegurar_agente() -> bool:
	if personaje == null or not personaje.is_inside_tree():
		return false
	if not definicion.usar_navegacion:
		return false
	# El navmesh debe conocer el tamaño real de los pies: la cápsula de los
	# enemigos grandes (Warrok a escala 3) es mucho más ancha que el radio de
	# agente por defecto. Sin esto, la ruta atraviesa huecos por los que el
	# cuerpo no cabe y el enemigo se queda atascado en la esquina.
	region = CapaNavegacion.asegurar(personaje, definicion, radio_navegacion())
	if region == null:
		return false
	agente = personaje.get_node_or_null("NavegacionAgente") as NavigationAgent2D
	if agente == null:
		agente = NavigationAgent2D.new()
		agente.name = "NavegacionAgente"
		personaje.add_child(agente)
	agente.path_max_distance = maxf(definicion.path_max_distance, 1.0)
	# Los puntos de ruta de la máscara están a 16 px. Con un cuerpo grande, un
	# `path_desired_distance` demasiado pequeño hace que el enemigo frene y
	# oscile en cada esquina (sobre todo al rodear un poste); se le da margen
	# para que avance al siguiente punto antes de frenar.
	var radio_fisico := radio_cuerpo()
	agente.target_desired_distance = maxf(definicion.radio_llegada,
		radio_fisico * 0.5)
	agente.path_desired_distance = maxf(definicion.radio_llegada * 0.5,
		radio_fisico * 0.75)
	agente.avoidance_enabled = definicion.avoidance
	agente.radius = maxf(maxf(definicion.radio_avoidance, radio_cuerpo()), 1.0)
	agente.max_speed = personaje.walk_speed * maxf(personaje.multiplicador_correr, 1.0)
	agente.navigation_layers = 1
	return true


## Semieje horizontal de los pies en pantalla. La cápsula se gira 90° en
## `Personaje._configurar_colisiones()`, así que su ancho físico es
## `radio_pies * escala_heroe`; es lo que hay que exigir al navmesh.
func radio_cuerpo() -> float:
	if personaje == null:
		return 0.0
	return maxf(personaje.radio_pies * personaje.escala_heroe, 1.0)


## Radio que se pide al navmesh. La ficha puede bajarlo para no cerrar huecos
## que el cuerpo real aún puede cruzar; si es 0, manda el radio de los pies.
func radio_navegacion() -> float:
	if definicion != null and definicion.radio_navegacion > 0.0:
		return maxf(definicion.radio_navegacion, 1.0)
	return radio_cuerpo()


## Dirección de suelo para acercarse a `destino`. `delta` es el del frame de
## física. Devuelve `Vector2.ZERO` si ya está suficientemente cerca.
func seguir(destino: Vector2, delta: float) -> Vector2:
	if personaje == null:
		return Vector2.ZERO
	if personaje.global_position.distance_to(destino) <= definicion.radio_llegada:
		_escape_t = 0.0
		_escape_frame = false
		return Vector2.ZERO
	_revisar_atasco(delta, destino)
	if _escape_t > 0.0:
		_escape_frame = true
		_escape_t = maxf(_escape_t - delta, 0.0)
		return _escape_dir
	_escape_frame = false
	var dir := Vector2.ZERO
	if usar_navegacion():
		dir = _dir_ruta(destino, delta)
	if dir == Vector2.ZERO:
		dir = _dir_directa(destino)
	if dir == Vector2.ZERO:
		return Vector2.ZERO
	if _nav_lista and definicion.avoidance:
		dir = _dir_avoidance(dir)
	return dir


## Dirección de escape activa este frame (la consume `evitar`).
func en_escape() -> bool:
	return _escape_frame


## Consume el desplazamiento corto a una posición libre. `Enemigo` lo aplica al
## cuerpo; la navegación solo decide el destino seguro.
func consumir_desatasco() -> Vector2:
	var pos := _desatasco
	_desatasco = Vector2.INF
	return pos


## Desvío local cuando el cuerpo no cabe por la dirección pedida. Sirve para
## dos casos que el navmesh no puede resolver solo: una esquina en la que la
## cápsula se clava aunque el punto siguiente esté en zona transitable, y un
## strafe/orbita táctico que apunta a una pared.
##
## Prueba la dirección original y un abanico fino de ángulos a **cuatro
## distancias** (8/16/24 px y 1,25 × radio real). Si alguna deja avanzar,
## devuelve esa. Si todo está bloqueado, devuelve una dirección de
## retroceso/lateral (`_direccion_escape`) para salir del contacto en vez de
## seguir empujando. La prueba usa `test_move` con la cápsula real de los pies,
## no un rayo, y limita la máscara a `Capas.MUNDO` para no confundir aliados con
## paredes.
func evitar(dir: Vector2, paso := -1.0) -> Vector2:
	if personaje == null or dir.length() < 0.01 or not personaje.is_inside_tree():
		return dir
	# La maniobra de escape la decide el detector de atasco; no se re-evalúa
	# aquí o se perdería el movimiento lateral elegido.
	if _escape_frame:
		return _escape_dir
	var pantalla := ControladorMovimiento.suelo_a_pantalla(dir).normalized()
	# Desvío cacheado: mientras siga libre, se reutiliza unos frames. El
	# abanico completo es caro y el obstáculo no cambia de un frame a otro.
	if _evasion_t > 0.0:
		var cache_pantalla := ControladorMovimiento.suelo_a_pantalla(
			_evasion_dir).normalized()
		if not _bloqueado(cache_pantalla, 8.0):
			_evasion_t = maxf(_evasion_t
				- personaje.get_physics_process_delta_time(), 0.0)
			return _evasion_dir
		_evasion_t = 0.0
	var max_paso := paso if paso > 0.0 else maxf(radio_cuerpo() * 1.25, 24.0)
	if not _bloqueado(pantalla, max_paso):
		_evasion_t = 0.0
		return dir
	# Pasos cortos primero (8 px, abanico fino) y luego 16/24/radio con un
	# abanico grueso. Así se sale de una esquina sin repetir 19 ángulos a todas
	# las distancias y sin devolver nunca la dirección bloqueada.
	var pasos: Array[float] = [8.0, 16.0, 24.0, max_paso]
	for i in pasos.size():
		var distancia: float = pasos[i]
		var angulos: Array[float] = ANGULOS_EVASION if i == 0 \
			else ANGULOS_EVASION_GRUESOS
		for grados in angulos:
			var candidata := pantalla.rotated(deg_to_rad(grados))
			if not _bloqueado(candidata, distancia):
				var salida := ControladorMovimiento.pantalla_a_suelo(candidata).normalized()
				_evasion_dir = salida
				_evasion_t = 0.12
				return salida
	var escape := _direccion_escape(pantalla)
	_evasion_dir = escape
	_evasion_t = 0.12
	return escape


## Dirección de salida cuando el abanico normal está bloqueado. Puntúa cada
## candidata por la distancia que deja libre y premia lateral/atrás frente a
## seguir empujando de frente.
func _direccion_escape(pantalla: Vector2) -> Vector2:
	var mejor := -pantalla.normalized()
	var mejor_puntos := -INF
	for grados in ANGULOS_ESCAPE:
		var candidata := pantalla.rotated(deg_to_rad(grados))
		var libre := _distancia_libre(candidata)
		var puntos := libre + (2.0 if absf(grados) >= 60.0 else 1.0)
		if puntos > mejor_puntos:
			mejor_puntos = puntos
			mejor = candidata
	if mejor.length() < 0.01:
		mejor = -pantalla.normalized()
	return ControladorMovimiento.pantalla_a_suelo(mejor.normalized()).normalized()


## Holgura libre (px) de la cápsula en `pantalla`, hasta `max_paso`.
func _distancia_libre(pantalla: Vector2) -> float:
	return _clearance(pantalla, maxf(radio_cuerpo() * 1.25, 24.0))


## Fracción segura del movimiento con la forma real de los pies. Más barato y
## preciso que encadenar `test_move` a 8/16/24/radio: devuelve la distancia
## exacta antes del primer contacto.
func _clearance(pantalla: Vector2, max_paso: float) -> float:
	var consulta := _consulta_forma()
	if consulta == null:
		return 0.0
	consulta.motion = pantalla.normalized() * maxf(max_paso, 0.0)
	var resultado := personaje.get_world_2d().direct_space_state.cast_motion(consulta)
	if resultado.is_empty():
		return maxf(max_paso, 0.0)
	return clampf(resultado[0], 0.0, 1.0) * maxf(max_paso, 0.0)


## Consulta de forma de la cápsula de los pies contra `Capas.MUNDO`.
func _consulta_forma() -> PhysicsShapeQueryParameters2D:
	if personaje == null or not personaje.is_inside_tree():
		return null
	var pies := personaje.get_node_or_null("Pies") as CollisionShape2D
	if pies == null or pies.shape == null:
		return null
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = pies.shape
	consulta.transform = pies.global_transform
	consulta.collision_mask = Capas.MUNDO
	consulta.exclude = [personaje.get_rid()]
	consulta.collide_with_areas = false
	consulta.collide_with_bodies = true
	return consulta


func _bloqueado(pantalla: Vector2, distancia: float) -> bool:
	var mascara := personaje.collision_mask
	personaje.collision_mask = Capas.MUNDO
	var choca := personaje.test_move(personaje.global_transform, pantalla * distancia)
	personaje.collision_mask = mascara
	return choca


## Reset del reloj de atasco cuando el enemigo no quiere moverse. No borra
## `atascado()`: el cerebro lo consume antes de reiniciar la navegación.
func detener(_delta: float) -> void:
	_t_atasco = 0.0
	if personaje != null and personaje.movimiento.velocidad.length() \
			< definicion.velocidad_min_atasco:
		_reintentos = 0
	_atascado = false
	_repath = 0.0
	_escape_dir = Vector2.ZERO
	_escape_t = 0.0
	_escape_frame = false
	_evasion_dir = Vector2.ZERO
	_evasion_t = 0.0
	_pos_ventana = personaje.global_position if personaje != null else Vector2.INF
	_t_ventana = 0.0
	_dist_recorrida = 0.0


## Revisa el atasco aunque el plan sea táctico (strafe/retroceso) y no pida
## ruta. Así un enemigo que se clava orbitando también acaba volviendo a casa.
func revisar_atasco(delta: float) -> void:
	_revisar_atasco(delta)
	_avanzar_escape(delta)


## ¿Se ha quedado atascado tras varios repaths? El cerebro lo usa para VOLVER.
func atascado() -> bool:
	return _atascado


## Reinicia el estado de atasco al llegar a casa o al empezar un combate nuevo.
func reiniciar_atasco() -> void:
	_t_atasco = 0.0
	_reintentos = 0
	_atascado = false
	_escape_dir = Vector2.ZERO
	_escape_t = 0.0
	_escape_frame = false
	_desatasco = Vector2.INF
	_pos_ventana = personaje.global_position if personaje != null else Vector2.INF
	_t_ventana = 0.0
	_dist_recorrida = 0.0
	_repath = 0.0


func distancia_a_hogar() -> float:
	if personaje == null:
		return 0.0
	return personaje.global_position.distance_to(hogar)


## Fija el hogar (spawn) de este enemigo. Lo llama el cerebro en `configurar`.
func fijar_hogar(pos: Vector2) -> void:
	hogar = pos


## Ruta con `NavigationAgent2D`: pide una nueva posición cada
## `repath_intervalo` o cuando el destino se mueve de verdad. Si el agente aún
## no tiene ruta válida, devuelve ZERO para que `seguir()` use el steering
## directo.
func _dir_ruta(destino: Vector2, delta: float) -> Vector2:
	if agente == null:
		return Vector2.ZERO
	_repath -= delta
	var movido := _destino == Vector2.INF \
		or _destino.distance_to(destino) > maxf(definicion.radio_llegada, 8.0)
	if _repath <= 0.0 or movido:
		agente.target_position = destino
		_destino = destino
		_repath = maxf(definicion.repath_intervalo, 0.0)
	var siguiente := agente.get_next_path_position()
	if siguiente.distance_to(personaje.global_position) < 0.5:
		return Vector2.ZERO
	var dir := personaje.movimiento.direccion_hacia(siguiente)
	if dir.length() < 0.01:
		return Vector2.ZERO
	return dir.normalized()


## Steering directo con esquiva local. El rayo va en pantalla (el mundo 2D) y
## la dirección devuelta vuelve a suelo para que `movimiento.mover()` aplique
## la proyección de forma coherente.
func _dir_directa(destino: Vector2) -> Vector2:
	var dir := personaje.movimiento.direccion_hacia(destino)
	if dir.length() < 0.01:
		return Vector2.ZERO
	dir = dir.normalized()
	if not personaje.is_inside_tree():
		return dir
	var pantalla := ControladorMovimiento.suelo_a_pantalla(dir).normalized()
	var espacio: PhysicsDirectSpaceState2D = personaje.get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(
		personaje.global_position,
		personaje.global_position + pantalla * maxf(definicion.rayo_esquiva, 1.0))
	q.collision_mask = Capas.MUNDO
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.exclude = [personaje.get_rid()]
	var golpe := espacio.intersect_ray(q)
	if golpe.is_empty():
		return dir
	var normal: Vector2 = golpe.get("normal", Vector2.ZERO)
	if normal == Vector2.ZERO:
		return Vector2.ZERO
	# Tangente en pantalla. Se mantiene un lado persistente hasta que el cuerpo
	# rodea el obstáculo: elegir el lado que «más acerca al destino» en cada
	# frame hace que un cuerpo grande oscile arriba/abajo en la misma cara.
	var tangente := Vector2(-normal.y, normal.x)
	var tangente_suelo := ControladorMovimiento.pantalla_a_suelo(tangente).normalized()
	if _lado_esquiva < 0.0:
		tangente_suelo = -tangente_suelo
	return tangente_suelo


## Avoidance RVO opcional. El agente devuelve la velocidad segura del último
## frame; mientras no haya una, se conserva la dirección de la ruta.
func _dir_avoidance(dir: Vector2) -> Vector2:
	if agente == null:
		return dir
	var rapidez := personaje.walk_speed * maxf(personaje.multiplicador_correr, 1.0)
	var vel := ControladorMovimiento.suelo_a_pantalla(dir).normalized() * rapidez
	agente.velocity = vel
	var segura := agente.get_velocity()
	if segura.length() < 1.0:
		return dir
	return ControladorMovimiento.pantalla_a_suelo(segura).normalized()


## Detección de atasco con la velocidad real del frame anterior. Solo cuenta
## cuando el enemigo está pidiendo moverse; `detener()` lo limpia al pararse.
## `ControladorMovimiento.velocidad` conserva la velocidad deseada cuando el
## cuerpo se clava en una esquina (Godot no la anula del todo), así que no sirve
## como señal de atasco: se usa la velocidad real de `move_and_slide()`.
##
## Al detectar atasco se activa una maniobra de escape de `duracion_escape`
## segundos (lateral/atrás) y se fuerza repath. Si persiste tras los reintentos,
## se busca una posición libre cercana y se deja pendiente para que `Enemigo`
## desplace el cuerpo unos píxeles; solo si tampoco hay hueco se marca
## `atascado()` y el cerebro vuelve a casa.
func _revisar_atasco(delta: float, destino := Vector2.INF) -> void:
	if personaje == null:
		return
	var pos_actual := personaje.global_position
	# Progreso real de la ventana: se compara el desplazamiento neto con el
	# recorrido acumulado. Así se detecta el empuje/la oscilación sin penalizar
	# rodear un obstáculo, que sí avanza aunque la distancia al destino suba.
	if _t_ventana <= 0.0:
		_pos_ventana = pos_actual
		_pos_anterior = pos_actual
		_dist_recorrida = 0.0
	else:
		if _pos_anterior != Vector2.INF:
			_dist_recorrida += pos_actual.distance_to(_pos_anterior)
		_pos_anterior = pos_actual
	_t_ventana += maxf(delta, 0.0)
	var sin_avance := false
	if _t_ventana >= definicion.umbral_atasco:
		var minimo := maxf(
			definicion.velocidad_min_atasco * _t_ventana * 0.5, 2.0)
		var neto := pos_actual.distance_to(_pos_ventana)
		# Avanzar recto o rodear una esquina deja un desplazamiento neto
		# apreciable; empujar/oscilar acumula camino pero vuelve al mismo sitio.
		sin_avance = _dist_recorrida < minimo \
			or neto < maxf(minimo, _dist_recorrida * 0.25)
		_t_ventana = 0.0
		_dist_recorrida = 0.0
		_pos_ventana = pos_actual
		_pos_anterior = pos_actual
	var velocidad := 0.0
	if personaje.has_method("get_real_velocity"):
		velocidad = (personaje.get_real_velocity() as Vector2).length()
	else:
		velocidad = personaje.movimiento.velocidad.length()
	if velocidad >= definicion.velocidad_min_atasco and not sin_avance:
		_t_atasco = 0.0
		_reintentos = 0
		_atascado = false
		if _escape_t <= 0.0:
			_escape_dir = Vector2.ZERO
		return
	if sin_avance:
		_t_atasco = maxf(_t_atasco, definicion.umbral_atasco)
	_t_atasco += maxf(delta, 0.0)
	if _t_atasco < definicion.umbral_atasco:
		return
	_t_atasco = 0.0
	_reintentos += 1
	_repath = 0.0
	# Maniobra explícita: salir del contacto antes de volver a pedir ruta.
	var referencia := destino
	if not referencia.is_finite():
		referencia = _destino
	if not referencia.is_finite():
		referencia = personaje.global_position \
			+ personaje.movimiento.velocidad.normalized() * 64.0
	_escape_dir = _calcular_escape(referencia)
	_escape_t = maxf(definicion.duracion_escape, 0.1)
	_forzar_repath()
	if _reintentos > definicion.reintentos_atasco:
		# Último recurso: un desplazamiento corto verificado a una posición
		# libre. Solo se intenta si el cuerpo está realmente en contacto; así
		# un enemigo con `walk_speed = 0` sin obstáculos sigue detectándose
		# como atascado para el test y para el modo VOLVER.
		if _intentar_desatasco():
			_reintentos = 0
			_t_atasco = 0.0
			_atascado = false
			return
		_atascado = definicion.atasco_volver
	else:
		_atascado = false


## Dirección de la maniobra de escape a partir de la dirección deseada. Si el
## frente está bloqueado, prioriza lateral/atrás con el abanico de `evitar`.
func _calcular_escape(destino: Vector2) -> Vector2:
	# Si hay contacto, el mejor escape es alejarse de la normal del choque:
	# retroceder y luego rodear. Sin normal (p. ej. atasco por velocidad 0),
	# se usa el abanico lateral/atrás.
	var normal := _normal_contacto()
	if normal.length() > 0.01:
		var salida := _escape_desde_normal(normal)
		if salida.length() > 0.01:
			return salida
	# Mantener el mismo lado entre maniobras encadenadas: si el cuerpo aún no
	# ha recorrido la cara del obstáculo, cambiar de dirección lo devuelve al
	# punto de partida.
	if _escape_dir.length() > 0.01:
		var previa := ControladorMovimiento.suelo_a_pantalla(_escape_dir).normalized()
		if _distancia_libre(previa) >= 8.0:
			return _escape_dir
	var hacia := Vector2.ZERO
	if personaje != null:
		hacia = personaje.movimiento.direccion_hacia(destino)
	if hacia.length() < 0.01 and personaje != null:
		hacia = personaje.movimiento.velocidad
	if hacia.length() < 0.01 and personaje != null:
		hacia = ControladorMovimiento.direccion_pantalla(personaje.movimiento.mira)
	if hacia.length() < 0.01:
		hacia = Vector2.DOWN
	var pantalla := ControladorMovimiento.suelo_a_pantalla(hacia).normalized()
	# Alinear la salida con el lado persistente del steering directo: así la
	# maniobra y el tangente posterior empujan hacia el mismo lado de la caja.
	var lateral := pantalla.rotated(deg_to_rad(-90.0 * _lado_esquiva))
	if _distancia_libre(lateral) >= 8.0:
		return ControladorMovimiento.pantalla_a_suelo(lateral).normalized()
	return _direccion_escape(pantalla)


## Normal media de los contactos del último `move_and_slide()`, en pantalla.
## Apunta desde el obstáculo hacia el cuerpo: es la dirección de salida.
func _normal_contacto() -> Vector2:
	if personaje == null or not personaje.has_method("get_slide_collision_count"):
		return Vector2.ZERO
	var normal := Vector2.ZERO
	for i in personaje.get_slide_collision_count():
		var choque := personaje.get_slide_collision(i)
		if choque != null:
			normal += choque.get_normal()
	if normal.length() < 0.01:
		return Vector2.ZERO
	return normal.normalized()


## Mejor dirección alrededor de la normal de contacto. Prioriza la normal
## pura (retroceso) y luego abre ±30/±60/±90° si el cuerpo no cabe de frente.
func _escape_desde_normal(normal: Vector2) -> Vector2:
	var mejor := Vector2.ZERO
	var mejor_puntos := -INF
	for grados in [0.0, -30.0, 30.0, -60.0, 60.0, -90.0, 90.0]:
		var candidata := normal.rotated(deg_to_rad(grados))
		if _bloqueado(candidata, 8.0):
			continue
		var libre := _distancia_libre(candidata)
		var puntos := libre + (3.0 if is_zero_approx(grados) else 1.0)
		if puntos > mejor_puntos:
			mejor_puntos = puntos
			mejor = candidata
	if mejor.length() < 0.01:
		return Vector2.ZERO
	return ControladorMovimiento.pantalla_a_suelo(mejor.normalized()).normalized()


## Fuerza que el agente pida una ruta nueva en el siguiente frame.
func _forzar_repath() -> void:
	_repath = 0.0
	if agente != null and _destino != Vector2.INF:
		agente.target_position = _destino + Vector2(
			_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))


## Busca una posición libre muy cercana (hasta 2 × radio) con la forma real de
## los pies. Exige que el trayecto desde la posición actual no cruce `MUNDO`.
## Devuelve true y deja `_desatasco` pendiente si encuentra hueco.
func _intentar_desatasco() -> bool:
	if personaje == null or not personaje.is_inside_tree():
		return false
	# Solo si hay contacto reciente; si no, el enemigo está quieto por otra
	# razón (p. ej. `walk_speed = 0`) y no hay que teletransportarlo.
	if personaje.has_method("get_slide_collision_count") \
			and personaje.get_slide_collision_count() <= 0:
		return false
	if not _en_contacto():
		return false
	var radio := radio_cuerpo()
	var distancias := [radio * 1.2, radio * 1.6, radio * 2.0]
	for distancia in distancias:
		for i in 12:
			var angulo := TAU * float(i) / 12.0
			var pantalla := Vector2(cos(angulo), sin(angulo))
			if _bloqueado(pantalla, distancia):
				continue
			var desplazamiento: Vector2 = pantalla * distancia
			if not _forma_libre(desplazamiento):
				continue
			_desatasco = personaje.global_position + desplazamiento
			return true
	return false


## ¿Hay alguna dirección corta bloqueada? Distingue «clavado contra algo» de
## «quieto porque su velocidad es 0».
func _en_contacto() -> bool:
	for i in 8:
		var pantalla := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
		if _bloqueado(pantalla, maxf(radio_cuerpo() * 0.25, 6.0)):
			return true
	return false


## ¿La cápsula real cabe en `desplazamiento` sin solaparse con `MUNDO`?
func _forma_libre(desplazamiento: Vector2) -> bool:
	var consulta := _consulta_forma()
	if consulta == null:
		return false
	var trans := consulta.transform
	trans.origin += desplazamiento
	consulta.transform = trans
	var espacio := personaje.get_world_2d().direct_space_state
	return espacio.intersect_shape(consulta, 1).is_empty()


## Avanza el reloj de la maniobra de escape. Devuelve true si sigue activa.
func _avanzar_escape(delta: float) -> bool:
	if _escape_t > 0.0:
		_escape_frame = true
		_escape_t = maxf(_escape_t - delta, 0.0)
		return true
	_escape_frame = false
	return false
