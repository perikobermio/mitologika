class_name ControladorMovimiento
extends ComponentePersonaje
## MovementController del roadmap: desplazamiento y orientación.
##
## El mundo es 2D isométrico 2:1 (CharacterBody2D): la componente vertical de
## la pantalla se reduce a la mitad para moverse sobre el plano del suelo. La
## orientación es continua (360°): `mira` es el ángulo real y `dir` su
## cuantización a 8 direcciones para los sprites.
##
## Quién decide hacia dónde se va (teclado, mando o IA) no vive aquí: lo aporta
## el controlador de la raíz (Jugador/Enemigo) con `_leer_movimiento()`.

## Dirección cuantizada 0..7 (n, ne, e, se, s, so, o, no). Empieza mirando al sur.
var dir := 4
## Ángulo continuo (radianes) de apuntado: 0 = norte, PI/2 = este.
var mira := PI
## Retroceso activo (al bloquear un golpe) y tiempo que le queda.
var retroceso := Vector2.ZERO
var t_retroceso := 0.0


## Velocidad sobre el suelo para una entrada de pantalla.
static func velocidad_suelo(input: Vector2, rapidez: float) -> Vector2:
	return Vector2(input.x, input.y * 0.5).normalized() * rapidez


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
	p.velocity = Vector2(sin(mira), -cos(mira) * 0.5).normalized() * p.velocidad_voltereta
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


## Orienta la mirada según una entrada de pantalla.
func mirar_entrada(input: Vector2) -> void:
	dir = dir_de(input)
	mira = angulo_de(input)


## Orienta la mirada hacia un punto del mundo.
func mirar_hacia(pos: Vector2) -> void:
	mira = angulo_hacia(pos)
	dir = dir_de(Vector2(sin(mira), -cos(mira)))


## Orienta a una de las 8 direcciones (0 n ... 7 no).
func mirar_dir(d: int) -> void:
	dir = wrapi(d, 0, 8)
	mira = dir * PI / 4.0


## Ángulo continuo (0 = norte, PI/2 = este) hacia un punto.
func angulo_hacia(pos: Vector2) -> float:
	var v: Vector2 = pos - personaje.global_position
	return atan2(v.x, -v.y)


## Ángulo continuo de una dirección de entrada (sin cuantizar a 8).
static func angulo_de(input: Vector2) -> float:
	return atan2(input.x, -input.y)


static func dir_de(input: Vector2) -> int:
	return wrapi(roundi(angulo_de(input) / (PI / 4.0)), 0, 8)
