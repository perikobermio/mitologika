class_name MovimientoTacticoIA
extends RefCounted
## Spacing y reposicionamiento en combate (fase IA 8.2).
##
## Decide un plan de movimiento, no lo ejecuta: `Enemigo` toma `direccion` o
## `destino`, lo pasa por `NavegacionEnemigo` si toca y acaba llamando a
## `ControladorMovimiento.mover()`. La distancia se mide en **píxeles de
## pantalla** (coincide con las zonas de golpe); las direcciones se calculan
## sobre el suelo para que `ISO = 0.5` no deforme el strafe.
##
## La banda muerta y los umbrales de acercarse/retroceder forman una
## histéresis: dentro de la banda el enemigo orbita o se queda quieto, nunca
## alterna acercarse/retroceder en frames consecutivos. La separación de
## aliados usa una caché de 4 Hz para no llamar a `get_nodes_in_group()` cada
## frame.

var personaje: Personaje
var definicion: DefinicionCombateIA

## Plan del último frame.
var modo := "quieto"
var destino := Vector2.ZERO
var direccion := Vector2.ZERO
## Empuje de separación (dirección de suelo) que se suma al movimiento.
var separacion := Vector2.ZERO
var usar_navegacion := true
var correr := false
var moverse := false
var mirar_pos := Vector2.ZERO
## Distancia efectiva tras cruzar `distancia_preferida` con el alcance real de
## ataque (ver `fijar_alcance`). 0 = usar `distancia_preferida` tal cual.
var distancia_objetivo := 0.0

const INTERVALO_ALIADOS := 0.25
var _aliados: Array[Node2D] = []
var _t_aliados := 0.0
var _strafe_sentido := 1.0
var _t_strafe := 0.0
## Escala de velocidad del plan actual (1 = normal; strafe lento < 1).
var rapidez_escala := 1.0
## Ráfagas de strafe intermitente: activo solo durante `strafe_duracion` y
## luego quieto `strafe_pausa` (con ambas a 0 el strafe es continuo).
var _tiene_ciclo_rafaga := false
var _rafaga_activa := false
var _t_rafaga := 0.0
## Retroceso ocasional: alterna pausas quietas con pasos atrás cortos y lentos.
var _tiene_ciclo_retroceso := false
var _retroceso_activo := false
var _t_retroceso := 0.0
var _rng := RandomNumberGenerator.new()


func configurar(p: Personaje, def_combate: DefinicionCombateIA,
		semilla: int) -> void:
	personaje = p
	definicion = def_combate if def_combate else DefinicionCombateIA.new()
	_rng.seed = semilla
	_strafe_sentido = -1.0 if _rng.randi() % 2 == 0 else 1.0
	_t_strafe = _rng.randf_range(0.0, maxf(definicion.strafe_cambio, 0.0))
	distancia_objetivo = definicion.distancia_preferida
	_aliados.clear()
	_t_aliados = 0.0
	rapidez_escala = 1.0
	_reiniciar_rafaga()
	_reiniciar_rafaga_retroceso()


## Ajusta la distancia de parada al alcance real de ataque del enemigo: no
## sirve quedarse en `distancia_preferida` si el golpe empieza más cerca. La
## banda muerta se queda dentro del alcance para que el ataque pueda salir.
func fijar_alcance(alcance: float) -> void:
	if alcance <= 0.0:
		distancia_objetivo = definicion.distancia_preferida
		return
	distancia_objetivo = minf(
		definicion.distancia_preferida,
		maxf(alcance - maxf(definicion.banda_muerta, 0.0), 1.0))


## Rellena el plan del frame. `objetivo` puede ser null si no se ve; en ese
## caso `pos_conocida` es la última posición de la memoria y el enemigo se
## acerca a ella sin strafe ni ataques.
func planear(delta: float, objetivo: Node2D, ve: bool, pos_conocida: Vector2) -> void:
	modo = "quieto"
	moverse = false
	correr = false
	usar_navegacion = true
	direccion = Vector2.ZERO
	rapidez_escala = 1.0
	separacion = _separacion(delta)
	if personaje == null:
		return
	if ve and is_instance_valid(objetivo):
		mirar_pos = objetivo.global_position
	else:
		mirar_pos = Vector2.ZERO

	var dist := personaje.global_position.distance_to(pos_conocida)
	if not ve:
		# Persecución ciega: siempre a la última posición conocida, nunca a la
		# posición real del héroe.
		destino = pos_conocida
		moverse = dist > definicion.banda_muerta
		correr = definicion.correr_persecucion and personaje.animacion.puede("run")
		rapidez_escala = clampf(definicion.acecho_rapidez, 0.05, 1.0)
		_reiniciar_rafaga()
		_reiniciar_rafaga_retroceso()
		return

	var preferida := distancia_objetivo if distancia_objetivo > 0.0 \
		else definicion.distancia_preferida
	var banda := maxf(definicion.banda_muerta, 0.0)
	if dist > preferida + banda:
		modo = "acercarse"
		destino = pos_conocida
		moverse = true
		correr = definicion.correr_persecucion and personaje.animacion.puede("run")
		rapidez_escala = clampf(definicion.acecho_rapidez, 0.05, 1.0)
		_reiniciar_rafaga()
		_reiniciar_rafaga_retroceso()
		return
	var en_retroceso := definicion.retroceder_si_cerca and (
		dist < definicion.distancia_retroceso or dist < preferida - banda)
	if en_retroceso:
		if not _rafaga_retroceso_activa(delta):
			modo = "quieto"
			moverse = false
			_reiniciar_rafaga()
			return
		modo = "retroceder"
		usar_navegacion = false
		moverse = true
		direccion = _direccion_alejarse(pos_conocida)
		rapidez_escala = clampf(definicion.retroceso_rapidez, 0.05, 1.0)
		_reiniciar_rafaga()
		return
	_reiniciar_rafaga_retroceso()

	# Dentro de la banda: orbitar si el arquetipo tiene strafe; si no, quieto.
	modo = "orbitar"
	if not definicion.strafe:
		modo = "quieto"
		_reiniciar_rafaga()
		return
	if not _rafaga_strafe_activa(delta):
		modo = "quieto"
		moverse = false
		return
	_t_strafe -= maxf(delta, 0.0)
	if _t_strafe <= 0.0:
		_t_strafe = maxf(definicion.strafe_cambio, 0.01)
		_strafe_sentido *= -1.0
	usar_navegacion = false
	moverse = true
	direccion = _direccion_orbitar(pos_conocida, dist)
	rapidez_escala = clampf(definicion.strafe_rapidez, 0.05, 1.0)


## Reinicia el ciclo de ráfagas (lo llama el ejecutor al lanzar un ataque para
## que tras cada mordisco empiece una nueva ráfaga lenta de strafe).
func reiniciar_strafe() -> void:
	_reiniciar_rafaga()


## Dirección lenta de flanqueo para rodear al objetivo hasta el slot sin
## cruzar por encima de él: tangente alrededor del objetivo + corrección radial.
## Con `strafe_rapidez` baja, el flanqueador tarda en llegar a la espalda.
func direccion_flanqueo(centro: Vector2, slot: Vector2) -> Vector2:
	if personaje == null:
		return Vector2.ZERO
	var actual := ControladorMovimiento.pantalla_a_suelo(
		personaje.global_position - centro)
	var objetivo := ControladorMovimiento.pantalla_a_suelo(slot - centro)
	if objetivo.length() < 0.01:
		return Vector2.ZERO
	if actual.length() < 0.01:
		actual = ControladorMovimiento.vector_de(PI * 0.5)
	var ang_actual := ControladorMovimiento.angulo_de(actual)
	var ang_objetivo := ControladorMovimiento.angulo_de(objetivo)
	var dif := wrapf(ang_objetivo - ang_actual, -PI, PI)
	var radial := actual.normalized()
	var tangente := ControladorMovimiento.vector_de(ang_actual + PI * 0.5)
	if dif < 0.0:
		tangente = -tangente
	var peso_tan := clampf(absf(dif) / 0.55, 0.0, 1.0)
	var error := actual.length() - objetivo.length()
	# La corrección radial se limita a un cuarto del peso tangencial: el
	# flanqueador rodea en strafe y solo corrige el radio poco a poco.
	var correccion := clampf(-error / maxf(definicion.banda_muerta * 4.0, 12.0),
		-0.25, 0.25)
	var dir := tangente * peso_tan + radial * correccion
	if dir.length() < 0.01:
		return Vector2.ZERO
	return dir.normalized()


## Empuje de separación de aliados para modos que no pasan por `planear`.
func empuje_separacion(delta: float) -> Vector2:
	return _separacion(delta)


func _reiniciar_rafaga_retroceso() -> void:
	if definicion != null and (definicion.retroceso_duracion > 0.0 \
			or definicion.retroceso_pausa > 0.0):
		_tiene_ciclo_retroceso = true
		_retroceso_activo = false
		_t_retroceso = maxf(definicion.retroceso_pausa, 0.001)
	else:
		_tiene_ciclo_retroceso = false
		_retroceso_activo = true
		_t_retroceso = 0.0


func _rafaga_retroceso_activa(delta: float) -> bool:
	if not _tiene_ciclo_retroceso:
		return true
	var dt := maxf(delta, 0.0)
	if not _retroceso_activo:
		_t_retroceso -= dt
		if _t_retroceso > 0.0:
			return false
		_retroceso_activo = true
		_t_retroceso = maxf(definicion.retroceso_duracion, 0.0)
		if _t_retroceso <= 0.0:
			_retroceso_activo = false
			_t_retroceso = maxf(definicion.retroceso_pausa, 0.001)
			return false
	_t_retroceso -= dt
	if _t_retroceso <= 0.0:
		_retroceso_activo = false
		_t_retroceso = maxf(definicion.retroceso_pausa, 0.001)
		return false
	return true


func _reiniciar_rafaga() -> void:
	if definicion != null and (definicion.strafe_duracion > 0.0 \
			or definicion.strafe_pausa > 0.0):
		var dur := maxf(definicion.strafe_duracion, 0.0)
		_tiene_ciclo_rafaga = true
		_rafaga_activa = dur > 0.0
		_t_rafaga = dur if dur > 0.0 else maxf(definicion.strafe_pausa, 0.001)
	else:
		_tiene_ciclo_rafaga = false
		_rafaga_activa = true
		_t_rafaga = 0.0


## Avanza el ciclo de interfaz de strafe y devuelve si toca moverse ahora.
func _rafaga_strafe_activa(delta: float) -> bool:
	if not _tiene_ciclo_rafaga:
		return true
	var dt := maxf(delta, 0.0)
	if not _rafaga_activa:
		_t_rafaga -= dt
		if _t_rafaga > 0.0:
			return false
		_rafaga_activa = true
		_t_rafaga = maxf(definicion.strafe_duracion, 0.0)
		if _t_rafaga <= 0.0:
			_rafaga_activa = false
			_t_rafaga = maxf(definicion.strafe_pausa, 0.001)
			return false
	_t_rafaga -= dt
	if _t_rafaga <= 0.0:
		_rafaga_activa = false
		_t_rafaga = maxf(definicion.strafe_pausa, 0.001)
		return false
	return true


## Dirección de suelo para alejarse del objetivo en línea recta.
func _direccion_alejarse(pos: Vector2) -> Vector2:
	var v := ControladorMovimiento.pantalla_a_suelo(
		personaje.global_position - pos)
	if v.length() < 0.01:
		# Justo encima: usa el sentido del strafe para no quedarse bloqueado.
		v = ControladorMovimiento.vector_de(_strafe_sentido * PI * 0.5)
	return v.normalized()


## Tangente + corrección radial. La tangente hace orbitar; la corrección
## devuelve al enemigo a `distancia_preferida` si la separación o el empuje lo
## han sacado de la banda. La corrección se satura para no convertir el strafe
## en una persecución recta.
func _direccion_orbitar(pos: Vector2, dist: float) -> Vector2:
	var v := ControladorMovimiento.pantalla_a_suelo(pos - personaje.global_position)
	if v.length() < 0.01:
		return ControladorMovimiento.vector_de(_strafe_sentido * PI * 0.5)
	var radial := v.normalized()
	var tangente := Vector2(-radial.y, radial.x) * _strafe_sentido
	var radio := definicion.strafe_radio if definicion.strafe_radio > 0.0 \
		else (distancia_objetivo if distancia_objetivo > 0.0 \
			else definicion.distancia_preferida)
	var error := dist - radio
	var correccion := clampf(error / maxf(definicion.banda_muerta, 1.0), -1.0, 1.0)
	# Sin retroceso táctico la corrección radial nunca aleja del objetivo:
	# como mucho orbita en tangente, nunca se retira.
	if not definicion.retroceder_si_cerca and correccion < 0.0:
		correccion = 0.0
	var dir := tangente * definicion.strafe_velocidad + radial * correccion
	if dir.length() < 0.01:
		return tangente.normalized()
	return dir.normalized()


## Repulsión de aliados dentro de `separacion_aliados`. La lista se refresca a
## 4 Hz; si dos enemigos comparten posición exacta, el desempate usa el
## `instance_id` para que no se queden pegados ni tiemblen.
func _separacion(delta: float) -> Vector2:
	if personaje == null or definicion.separacion_aliados <= 0.0:
		return Vector2.ZERO
	_t_aliados -= maxf(delta, 0.0)
	if _t_aliados <= 0.0:
		_t_aliados = INTERVALO_ALIADOS
		_aliados.clear()
		if personaje.is_inside_tree():
			for nodo in personaje.get_tree().get_nodes_in_group("enemigos"):
				if nodo != personaje and nodo is Node2D:
					_aliados.append(nodo as Node2D)
	var radio := definicion.separacion_aliados
	var empuje := Vector2.ZERO
	for aliado in _aliados:
		if not is_instance_valid(aliado) or aliado.is_queued_for_deletion():
			continue
		var v := personaje.global_position - aliado.global_position
		var d := v.length()
		if d < 0.01:
			# Desempate determinista y bien repartido: el ángulo áureo evita que
			# enemigos con instance_id consecutivos se apilen en la misma recta.
			var ang := fposmod(
				float(absi(personaje.get_instance_id())) * 2.399963229728653, TAU)
			v = Vector2(cos(ang), sin(ang))
			d = 1.0
		if d < radio:
			empuje += v.normalized() * (1.0 - d / radio)
	if empuje.length() < 0.01:
		return Vector2.ZERO
	var suelo := ControladorMovimiento.pantalla_a_suelo(empuje)
	if suelo.length() < 0.01:
		return Vector2.ZERO
	return suelo.normalized() * minf(empuje.length(), 1.0) * definicion.separacion_peso


## Dirección final para el ejecutor: plan + separación, normalizada como mucho.
func direccion_final() -> Vector2:
	var dir := direccion + separacion
	if dir.length() > 1.0:
		dir = dir.normalized()
	return dir
