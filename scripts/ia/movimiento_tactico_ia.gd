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
## Nivel de IA (1..20): por debajo de ciertos umbrales se desactivan strafe,
## retroceso táctico y separación de aliados sin mutar la ficha.
var nivel := NivelIA.MAX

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
var _rng := RandomNumberGenerator.new()


func configurar(p: Personaje, def_combate: DefinicionCombateIA, semilla: int,
		nivel_ia := NivelIA.MAX) -> void:
	personaje = p
	definicion = def_combate if def_combate else DefinicionCombateIA.new()
	nivel = NivelIA.normalizar(nivel_ia)
	_rng.seed = semilla
	_strafe_sentido = -1.0 if _rng.randi() % 2 == 0 else 1.0
	_t_strafe = _rng.randf_range(0.0, maxf(definicion.strafe_cambio, 0.0))
	distancia_objetivo = definicion.distancia_preferida
	_aliados.clear()
	_t_aliados = 0.0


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
		return

	var preferida := distancia_objetivo if distancia_objetivo > 0.0 \
		else definicion.distancia_preferida
	var banda := maxf(definicion.banda_muerta, 0.0)
	if dist > preferida + banda:
		modo = "acercarse"
		destino = pos_conocida
		moverse = true
		correr = definicion.correr_persecucion and personaje.animacion.puede("run")
		return
	if definicion.retroceder_si_cerca and dist < definicion.distancia_retroceso \
			and NivelIA.permite(nivel, NivelIA.RETROCESO):
		modo = "retroceder"
		usar_navegacion = false
		moverse = true
		direccion = _direccion_alejarse(pos_conocida)
		return
	if dist < preferida - banda and NivelIA.permite(nivel, NivelIA.RETROCESO):
		modo = "retroceder"
		usar_navegacion = false
		moverse = true
		direccion = _direccion_alejarse(pos_conocida)
		return

	# Dentro de la banda: orbitar. Si el arquetipo no tiene strafe o el nivel de
	# IA no lo ha desbloqueado, se queda quieto en la distancia preferida.
	modo = "orbitar"
	if not definicion.strafe or not NivelIA.permite(nivel, NivelIA.ESTRAFE):
		modo = "quieto"
		return
	_t_strafe -= maxf(delta, 0.0)
	if _t_strafe <= 0.0:
		_t_strafe = maxf(definicion.strafe_cambio, 0.01)
		_strafe_sentido *= -1.0
	usar_navegacion = false
	moverse = true
	direccion = _direccion_orbitar(pos_conocida, dist)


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
	var dir := tangente * definicion.strafe_velocidad + radial * correccion
	if dir.length() < 0.01:
		return tangente.normalized()
	return dir.normalized()


## Repulsión de aliados dentro de `separacion_aliados`. La lista se refresca a
## 4 Hz; si dos enemigos comparten posición exacta, el desempate usa el
## `instance_id` para que no se queden pegados ni tiemblen.
func _separacion(delta: float) -> Vector2:
	if personaje == null or definicion.separacion_aliados <= 0.0 \
			or not NivelIA.permite(nivel, NivelIA.SEPARACION):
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
