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
## La orientación es continua (360°): `mira` es el ángulo real y `dir` su
## cuantización a 8 direcciones para los sprites.
##
## Quién decide hacia dónde se va (teclado, mando o IA) no vive aquí: lo aporta
## el controlador de la raíz (Jugador/Enemigo) con `_leer_movimiento()`.

## Proporción alto/ancho del rombo isométrico 2:1: un tramo de suelo vertical
## se ve en pantalla a la mitad de su longitud.
const ISO := 0.5

## false: la velocidad es igual en píxeles de pantalla en todas direcciones
## (subir en pantalla cubre el doble de suelo que ir de lado).
## true: la velocidad es igual sobre el suelo (en pantalla, ir al norte o al
## sur se ve a la mitad de velocidad que ir al este o al oeste).
@export var velocidad_uniforme_suelo := false

## Dirección cuantizada 0..7 (n, ne, e, se, s, so, o, no). Empieza mirando al sur.
var dir := 4
## Ángulo continuo (radianes) de apuntado: 0 = norte, PI/2 = este.
var mira := PI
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


## Movimiento normal: caminar o correr.
func mover(input: Vector2, correr: bool) -> void:
	var p = personaje
	p.velocity = velocidad_suelo(input, p.walk_speed * (p.multiplicador_correr if correr else 1.0))
	p.move_and_slide()


## Andar durante una acción que lo permite (primer golpe, cubrirse): solo se
## mueve si hay entrada; con objetivo fijado la mirada no cambia.
func andar_comprometido(input: Vector2, rapidez: float) -> void:
	var p = personaje
	if input == Vector2.ZERO:
		p.velocity = Vector2.ZERO
		return
	if not p._mirada_fija():
		mirar_entrada(input)
	p.velocity = velocidad_suelo(input, rapidez)
	p.move_and_slide()
	p.animacion.orientar(mira)


## Voltereta: avanza en la dirección de la mirada a velocidad de voltereta.
func seguir_voltereta() -> void:
	var p = personaje
	p.velocity = velocidad_suelo(vector_de(mira), p.velocidad_voltereta)
	p.move_and_slide()


## Empuja al personaje con una velocidad durante `tiempo` segundos.
func empujar(velocidad: Vector2, tiempo: float) -> void:
	retroceso = velocidad
	t_retroceso = tiempo


## Avanza el retroceso. Devuelve true mientras está activo (anula el control).
func seguir_retroceso(delta: float) -> bool:
	if t_retroceso <= 0.0:
		return false
	var p = personaje
	t_retroceso -= delta
	p.velocity = retroceso
	p.move_and_slide()
	if t_retroceso <= 0.0:
		retroceso = Vector2.ZERO
	return true


## Cancela cualquier retroceso pendiente.
func parar_retroceso() -> void:
	t_retroceso = 0.0
	retroceso = Vector2.ZERO


# ----------------------------------------------------------- Orientación ----

## Orienta la mirada según una dirección del suelo (entrada de movimiento).
func mirar_entrada(input: Vector2) -> void:
	dir = dir_de(input)
	mira = angulo_de(input)


## Orienta la mirada hacia un punto del mundo (coordenadas de pantalla).
func mirar_hacia(pos: Vector2) -> void:
	mira = angulo_hacia(pos)
	dir = dir_de(vector_de(mira))


## Orienta a una de las 8 direcciones (0 n ... 7 no).
func mirar_dir(d: int) -> void:
	dir = wrapi(d, 0, 8)
	mira = dir * PI / 4.0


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
