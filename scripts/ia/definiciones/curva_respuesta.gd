class_name CurvaRespuesta
extends Resource
## Curva de respuesta 0..1 para puntuar consideraciones de utilidad.
##
## La entrada `x` y la salida se normalizan a 0..1: así todas las
## consideraciones se pueden multiplicar sin que una domine a las demás.
## Parámetros:
## - `m`: pendiente / fuerza.
## - `k`: exponente / altura.
## - `b`: desplazamiento Y.
## - `c`: centro / desplazamiento X.
##
## Las curvas de distancia y ángulo se evalúan con `x` = cercanía (1 en el
## mejor punto, 0 en el borde), de modo que la lineal por defecto hace caer el
## peso al alejarse o al abrirse el ángulo.

enum Tipo { LINEAL, CUADRATICA, LOGISTICA, LOGIT, NORMAL, SENO, ESCALON }

@export var tipo := Tipo.LINEAL
@export var m := 1.0
@export var k := 1.0
@export var b := 0.0
@export var c := 0.5

const EPS := 0.0001


## Curva constante (siempre devuelve `valor`). Se usa como valor por defecto de
## las curvas de salud: sin datos de salud, el peso no cambia.
static func constante(valor := 1.0) -> CurvaRespuesta:
	var curva := CurvaRespuesta.new()
	curva.tipo = Tipo.LINEAL
	curva.m = 0.0
	curva.b = clampf(valor, 0.0, 1.0)
	return curva


## Evalúa la curva para una entrada normalizada 0..1. Devuelve siempre 0..1.
func evaluar(x: float) -> float:
	var entrada := clampf(x, 0.0, 1.0)
	var y := 0.0
	match tipo:
		Tipo.LINEAL:
			y = b + m * entrada
		Tipo.CUADRATICA:
			y = b + m * k * entrada * entrada
		Tipo.LOGISTICA:
			y = b + k / (1.0 + exp(-m * (entrada - c)))
		Tipo.LOGIT:
			# Logit acotado: crece desde 0.5 en el centro (`c`) y se satura a
			# 0..1 al alejarse de los bordes.
			var u := clampf(entrada, EPS, 1.0 - EPS)
			var logit := log(u / (1.0 - u))
			y = b + c + m * k * logit
		Tipo.NORMAL:
			var ancho := maxf(absf(m), EPS)
			y = b + k * exp(-pow((entrada - c) / ancho, 2.0) * 0.5)
		Tipo.SENO:
			y = b + k * (0.5 + 0.5 * sin(m * PI * entrada + (c - 0.5) * PI))
		Tipo.ESCALON:
			y = (b + k) if entrada >= c else b
	if is_nan(y) or is_inf(y):
		return 0.0
	return clampf(y, 0.0, 1.0)
