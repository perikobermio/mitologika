class_name ControladorMovimiento
extends ComponentePersonaje
## MovementController del roadmap: desplazamiento y orientación.
##
## Movimiento relativo a cámara (roadmap, fase 1.1). Se usan dos espacios:
##
## - Suelo: el plano de juego visto desde arriba. Aquí viven las entradas de
##   movimiento, `mira` (0 = norte, PI/2 = este) y `dir`. Un paso al "norte"
##   mide lo mismo que uno al "este".
## - Pantalla: las coordenadas 2D del mundo (CharacterBody2D, píxeles). Es
##   donde se mueven los cuerpos y se miden las distancias entre ellos.
##
## La cámara isométrica 2:1 mira al suelo de frente (norte = arriba de la
## pantalla), así que los ejes del suelo coinciden con los de la pantalla y
## la proyección solo aplasta la vertical por `ISO`. Por eso W/arriba del
## mando ya es "norte" sin girar nada: la entrada se lee en ejes de pantalla
## y es directamente una dirección de suelo. Toda conversión entre ambos
## espacios pasa por las funciones de este archivo.
##
## Orientación (roadmap, fase 1.2). Este componente es el único que gira al
## personaje. Cada frame la raíz llama a `decidir_orientacion()` antes de la
## lógica y a `girar()` al final:
##
## - `mira_deseada` es hacia dónde quiere mirar. La fija la regla del estado
##   actual (tabla `ORIENTACION`) o, sin entrada del jugador, el cerebro (IA)
##   con `mirar_hacia()` / `mirar_entrada()`.
## - `mira` es hacia dónde mira de verdad: gira hacia la deseada a `giro`
##   grados por segundo. El golpe, el rayo y el bloqueo usan `mira`, y el
##   modelo 3D la copia tal cual, así lo que se ve y lo que golpea coinciden.
## - Al empezar una acción la mirada se corrige al instante hacia la deseada
##   (`encarar_deseada()`), para que atacar o rodar en otra dirección responda
##   sin esperar al giro.
##
## La orientación es continua (360°): `mira` es el ángulo real y `dir` su
## cuantización a 8 direcciones para los sprites.
##
## Aceleración y frenado (roadmap, fase 1.3). El desplazamiento libre (andar,
## correr, andar cubierto o atacando, andar lanzando) no fija la velocidad de
## golpe: la acerca a la deseada en `tiempo_aceleracion` segundos al arrancar
## y en `tiempo_frenado` al parar, bajar de velocidad o invertir el sentido.
## Las acciones comprometidas (voltereta, retroceso) fijan su velocidad al
## instante. `velocidad` guarda la velocidad real del último frame: si en un
## frame no se desplaza (atacando quieto, aturdido...) vuelve a cero, así al
## recuperar el control siempre se parte de lo que de verdad llevaba.
##
## Quién decide hacia dónde se va (teclado, mando o IA) no vive aquí: lo aporta
## el controlador de la raíz (Jugador/Enemigo) con `_leer_movimiento()`.

## Proporción alto/ancho del rombo isométrico 2:1: un tramo de suelo vertical
## se ve en pantalla a la mitad de su longitud.
const ISO := 0.5

## false: la velocidad es igual en píxeles de pantalla en todas direcciones
## (subir en pantalla cubre el doble de suelo que ir de lado).
## true: la velocidad es igual sobre el suelo (en pantalla, ir al norte o al
## sur se ve a la mitad de velocidad que ir al este o al oeste). El héroe
## (`scenes/artzai.tscn`) usa true para que subir/bajar no se sienta más rápido.
@export var velocidad_uniforme_suelo := false
## La voltereta cubre la misma distancia sobre el suelo en todas las
## direcciones. En pantalla, el movimiento vertical se ve a la mitad por la
## proyección isométrica (ISO), igual que un roll 3D real.
@export var voltereta_uniforme_suelo := true

## Cómo se orienta el personaje según lo que esté haciendo:
## - LIBRE: hacia el objetivo fijado o, sin él, hacia donde se mueve.
## - OBJETIVO: hacia el objetivo fijado; sin él, no gira.
## - QUIETA: no gira (dirección comprometida).
enum Orientacion { LIBRE, OBJETIVO, QUIETA }

## Regla de orientación de cada acción (MaquinaEstados). "magia" es la
## invocación en curso. El ataque lo decide Combate (`orientacion()`): el
## primer golpe deja girar al andar, los siguientes no.
const ORIENTACION := {
	"": Orientacion.LIBRE,
	"block": Orientacion.LIBRE,
	"magia": Orientacion.LIBRE,
	"recuperacion": Orientacion.OBJETIVO,
	"parry": Orientacion.OBJETIVO,
	"pocima": Orientacion.OBJETIVO,
	"cast": Orientacion.OBJETIVO,
	"roll": Orientacion.QUIETA,
	"aturdido": Orientacion.QUIETA,
	"hurt": Orientacion.QUIETA,
	"die": Orientacion.QUIETA,
}

## Dirección cuantizada 0..7 (n, ne, e, se, s, so, o, no). Empieza mirando al sur.
var dir := 4
## Ángulo continuo (radianes) hacia el que mira: 0 = norte, PI/2 = este.
var mira := PI
## Ángulo hacia el que quiere mirar; `mira` gira hacia él.
var mira_deseada := PI
## Velocidad real (px/s en pantalla) con la que se desplazó el último frame.
var velocidad := Vector2.ZERO
## ¿Se ha desplazado en este frame? (si no, `velocidad` vuelve a cero).
var _desplazado := false
## Retroceso activo (al bloquear un golpe) y tiempo que le queda.
var retroceso := Vector2.ZERO
var t_retroceso := 0.0


# ------------------------------------------------- Proyección de cámara ----

## Suelo → pantalla: proyecta un vector del suelo en la vista isométrica.
static func suelo_a_pantalla(v: Vector2) -> Vector2:
	return Vector2(v.x, v.y * ISO)


## Pantalla → suelo: deshace la proyección (p. ej. el vector entre dos cuerpos).
static func pantalla_a_suelo(v: Vector2) -> Vector2:
	return Vector2(v.x, v.y / ISO)


## Vector unitario del suelo para un ángulo (0 = norte, PI/2 = este).
static func vector_de(angulo: float) -> Vector2:
	return Vector2(sin(angulo), -cos(angulo))


## Dirección en pantalla (sin normalizar, como se ve) de un ángulo del suelo.
static func direccion_pantalla(angulo: float) -> Vector2:
	return suelo_a_pantalla(vector_de(angulo))


## Velocidad en pantalla para avanzar por el suelo en `direccion` a `rapidez`.
func velocidad_suelo(direccion: Vector2, rapidez: float) -> Vector2:
	if direccion == Vector2.ZERO:
		return Vector2.ZERO
	if velocidad_uniforme_suelo:
		return suelo_a_pantalla(direccion.normalized()) * rapidez
	return suelo_a_pantalla(direccion).normalized() * rapidez


# ----------------------------------------------------------- Movimiento ----

## Velocidad por debajo de la cual se considera parado (locomoción idle).
const UMBRAL_PARADO := 5.0


## Inicio del frame (lo llama la raíz).
func empezar_frame() -> void:
	_desplazado = false


## Final del frame (lo llama la raíz): si no se ha desplazado, está parado.
func terminar_frame() -> void:
	if not _desplazado:
		velocidad = Vector2.ZERO


## Mueve el cuerpo con esta velocidad y guarda la que resulta tras chocar.
func desplazar(vel: Vector2) -> void:
	var p = personaje
	p.velocity = vel
	p.move_and_slide()
	velocidad = p.velocity
	_desplazado = true


## Velocidad de este frame camino de `deseada`: acelera en
## `tiempo_aceleracion` y frena (parar, ir más lento o invertir el sentido) en
## `tiempo_frenado`. Con tiempo 0 el cambio es instantáneo.
func acercar_velocidad(deseada: Vector2, delta: float) -> Vector2:
	var p = personaje
	var frena := deseada.length() < velocidad.length() or velocidad.dot(deseada) < 0.0
	var tiempo: float = p.tiempo_frenado if frena else p.tiempo_aceleracion
	if tiempo <= 0.0:
		return deseada
	# Ritmo constante: el salto entre parado y la velocidad deseada (como
	# mínimo la de andar) se cubre en `tiempo`. Frenar desde correr tarda algo
	# más que desde andar: lleva más impulso.
	var ritmo: float = maxf(deseada.length(), p.walk_speed * p.animacion.factor_profundidad) / tiempo
	return velocidad.move_toward(deseada, ritmo * delta)


## Desplazamiento libre con inercia en la dirección del suelo `input` a
## `rapidez`. Sin entrada, frena hasta pararse.
func andar(input: Vector2, rapidez: float) -> void:
	var deseada := velocidad_suelo(input, rapidez * personaje.animacion.factor_profundidad)
	var vel := acercar_velocidad(deseada, personaje.get_physics_process_delta_time())
	if vel == Vector2.ZERO and velocidad == Vector2.ZERO:
		personaje.velocity = Vector2.ZERO
		return
	desplazar(vel)


## Movimiento normal: caminar o correr. `multiplicador` deja escalar la
## velocidad (agachado o cualquier otra marcha lenta) sin tocar `walk_speed`.
func mover(input: Vector2, correr: bool, multiplicador := 1.0) -> void:
	var p = personaje
	andar(input, p.walk_speed * multiplicador * (
		p.multiplicador_correr if correr else 1.0))


## Andar durante una acción que lo permite (primer golpe, cubrirse). La mirada
## la decide la regla de orientación.
func andar_comprometido(input: Vector2, rapidez: float) -> void:
	andar(input, rapidez)


## Correr empieza por encima de esta fracción de `walk_speed` y se deja por
## debajo de la segunda: el margen evita que parpadee entre walk y run.
const UMBRAL_CORRER := 1.35
const UMBRAL_DEJAR_CORRER := 1.15


## Locomoción según la velocidad real (no según la tecla): al soltar sigue
## andando mientras frena y, desde la carrera, pasa por walk antes de idle.
## Con velocidad uniforme sobre el suelo el ritmo se mide en suelo (el eje
## vertical de la pantalla va a la mitad); si no, en píxeles de pantalla.
func locomocion() -> String:
	var p = personaje
	var v := velocidad.length()
	if velocidad_uniforme_suelo:
		v = pantalla_a_suelo(velocidad).length()
	if v < UMBRAL_PARADO:
		return "idle"
	if not p.animacion.puede("run"):
		return "walk"
	var umbral := UMBRAL_DEJAR_CORRER if p.estados.locomocion == "run" else UMBRAL_CORRER
	return "run" if v > p.walk_speed * umbral * p.animacion.factor_profundidad else "walk"


## Voltereta: avanza en la dirección de la mirada a velocidad de voltereta
## (sin inercia: es una acción comprometida). Por defecto la distancia es
## uniforme sobre el suelo, no en pantalla: hacia arriba/abajo se ve la mitad.
func seguir_voltereta() -> void:
	var dir := vector_de(mira).normalized()
	var vel: Vector2
	if voltereta_uniforme_suelo:
		vel = suelo_a_pantalla(dir) * personaje.velocidad_voltereta
	else:
		vel = velocidad_suelo(dir, personaje.velocidad_voltereta)
	desplazar(vel)


## Empuja al personaje con una velocidad durante `tiempo` segundos.
func empujar(velocidad: Vector2, tiempo: float) -> void:
	retroceso = velocidad * personaje.animacion.factor_profundidad
	t_retroceso = tiempo


## Avanza el retroceso. Devuelve true mientras está activo (anula el control).
func seguir_retroceso(delta: float) -> bool:
	if t_retroceso <= 0.0:
		return false
	t_retroceso -= delta
	desplazar(retroceso)
	if t_retroceso <= 0.0:
		retroceso = Vector2.ZERO
	return true


## Cancela cualquier retroceso pendiente.
func parar_retroceso() -> void:
	t_retroceso = 0.0
	retroceso = Vector2.ZERO


# ----------------------------------------------------------- Orientación ----

## Regla de orientación del estado actual.
func modo_orientacion() -> Orientacion:
	var p = personaje
	if p.estados.muerto or p.estados.aturdido > 0.0:
		return Orientacion.QUIETA
	if p.hechizos.activa:
		return ORIENTACION["magia"]
	if p.estados.accion == "attack":
		return p.combate.orientacion()
	if p.estados.accion == "paso":
		# El paso rápido mantiene la mirada (con fijado, en el enemigo); la
		# voltereta, que tiene clip propio, mira hacia donde rueda.
		if p.defensa != null and p.defensa.paso_orienta_direccion():
			return Orientacion.QUIETA
		return Orientacion.OBJETIVO
	return ORIENTACION.get(p.estados.accion, Orientacion.OBJETIVO)


## Inicio del frame: fija `mira_deseada` según la regla del estado actual.
## Sin objetivo ni entrada se conserva la que hubiera (p. ej. la de la IA).
func decidir_orientacion() -> void:
	var p = personaje
	var modo := modo_orientacion()
	if modo == Orientacion.QUIETA:
		return
	if p._mirada_fija():
		# El héroe, mientras corre, encara la dirección de avance y usa la
		# carrera normal en cualquier dirección; al dejar de correr vuelve a
		# mirar al enemigo. El resto (IA, sparring) mantiene la mirada fija.
		if p._corre_mirando_al_movimiento() and p.estados.accion == "" \
				and locomocion() == "run":
			var input: Vector2 = p._leer_movimiento()
			if input != Vector2.ZERO:
				mira_deseada = angulo_de(input)
				return
		mira_deseada = angulo_hacia(p.objetivo.objetivo.global_position)
		return
	if modo == Orientacion.LIBRE:
		var input: Vector2 = p._leer_movimiento()
		if input != Vector2.ZERO:
			mira_deseada = angulo_de(input)


## Final del frame: gira `mira` hacia `mira_deseada` a `giro` grados por
## segundo y el modelo copia el resultado.
func girar(delta: float) -> void:
	var dif := wrapf(mira_deseada - mira, -PI, PI)
	var grados: float = personaje.giro
	# Golpe comprometido: corrige la puntería más despacio (fase IA 8.3).
	if personaje.estados.accion == "attack":
		var g: float = personaje.combate.giro_ataque()
		if g >= 0.0:
			grados = g
	var paso := deg_to_rad(grados) * delta
	if absf(dif) <= paso:
		mira = mira_deseada
	else:
		mira = wrapf(mira + signf(dif) * paso, -PI, PI)
	dir = dir_de(vector_de(mira))
	personaje.animacion.orientar(mira)


## Gira al instante hacia un ángulo (voltereta, fijar objetivo, colocar).
func encarar(angulo: float) -> void:
	mira_deseada = angulo
	encarar_deseada()


## Completa el giro en curso al instante (al empezar una acción).
func encarar_deseada() -> void:
	mira = mira_deseada
	dir = dir_de(vector_de(mira))
	personaje.animacion.orientar(mira)


## Quiere mirar según una dirección del suelo (la IA al moverse).
func mirar_entrada(input: Vector2) -> void:
	if input != Vector2.ZERO:
		mira_deseada = angulo_de(input)


## Quiere mirar hacia un punto del mundo (coordenadas de pantalla).
func mirar_hacia(pos: Vector2) -> void:
	mira_deseada = angulo_hacia(pos)


## Mira al instante a una de las 8 direcciones (0 n ... 7 no).
func mirar_dir(d: int) -> void:
	encarar(wrapi(d, 0, 8) * PI / 4.0)


## Ángulo del suelo (0 = norte, PI/2 = este) hacia un punto del mundo: el
## vector en pantalla se lleva al suelo para que la mirada, proyectada de
## nuevo, apunte exactamente a ese punto.
func angulo_hacia(pos: Vector2) -> float:
	return angulo_de(pantalla_a_suelo(pos - personaje.global_position))


## Dirección del suelo hacia un punto del mundo (sin normalizar).
func direccion_hacia(pos: Vector2) -> Vector2:
	return pantalla_a_suelo(pos - personaje.global_position)


## Ángulo continuo de una dirección del suelo (sin cuantizar a 8).
static func angulo_de(input: Vector2) -> float:
	return atan2(input.x, -input.y)


static func dir_de(input: Vector2) -> int:
	return wrapi(roundi(angulo_de(input) / (PI / 4.0)), 0, 8)
