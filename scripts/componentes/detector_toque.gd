class_name DetectorToque
extends RefCounted
## Detecta un toque corto de una entrada de dirección (stick o cursores): sale
## del reposo, alcanza `umbral` y vuelve al reposo antes de `ventana` segundos.
## Devuelve la dirección del pico en el frame en que vuelve al reposo.
##
## Mantener la dirección más de `ventana` es movimiento normal: no hay toque
## hasta volver al reposo. El rebote del stick al soltarlo no llega al umbral.

enum { REPOSO, FUERA, ESPERA }

var zona_reposo := 0.25
var umbral := 0.7
var ventana := 0.15

var _estado := ESPERA
var _t := 0.0
var _pico := Vector2.ZERO


func configurar(zona: float, umbral_toque: float, ventana_toque: float) -> void:
	zona_reposo = zona
	umbral = umbral_toque
	ventana = ventana_toque


## Avanza con la entrada de este frame. Devuelve la dirección del toque
## (normalizada) o `Vector2.ZERO` si no hay toque en este frame.
func actualizar(entrada: Vector2, delta: float) -> Vector2:
	var m := entrada.length()
	match _estado:
		REPOSO:
			if m > zona_reposo:
				_estado = FUERA
				_t = 0.0
				_pico = entrada
		FUERA:
			_t += delta
			if m > _pico.length():
				_pico = entrada
			if m <= zona_reposo:
				_estado = REPOSO
				if _t <= ventana and _pico.length() >= umbral:
					return _pico.normalized()
			elif _t > ventana:
				_estado = ESPERA
		ESPERA:
			if m <= zona_reposo:
				_estado = REPOSO
	return Vector2.ZERO


## Olvida el gesto en curso: hasta volver al reposo no habrá toque.
func reiniciar() -> void:
	_estado = ESPERA
	_pico = Vector2.ZERO
