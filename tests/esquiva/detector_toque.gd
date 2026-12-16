extends SceneTree
## `DetectorToque` (paso rápido): solo un toque corto del stick, de reposo a
## una dirección y de vuelta al reposo antes de la ventana, cuenta como toque.

var fallos := 0
const DT := 1.0 / 60.0


func _initialize() -> void:
	var d := DetectorToque.new()
	d.configurar(0.25, 0.7, 0.15)

	# Arranque: aunque el stick ya esté desviado, hace falta pasar por reposo.
	_check(_pasar(d, Vector2.RIGHT, 3) == Vector2.ZERO and _pasar(d, Vector2.ZERO, 1) == Vector2.ZERO,
		"al arrancar no hay toque sin pasar antes por el reposo")

	# Toque rápido a la derecha: 3 frames fuera y vuelta al centro.
	_pasar(d, Vector2.ZERO, 2)
	_pasar(d, Vector2.RIGHT, 3)
	var t := _pasar(d, Vector2.ZERO, 1)
	_check(t.is_equal_approx(Vector2.RIGHT), "toque rápido a la derecha → dirección derecha (%s)" % t)

	# Diagonal: la dirección es la del pico.
	_pasar(d, Vector2(0.3, -0.3), 1)
	_pasar(d, Vector2(0.7, -0.7), 2)
	t = _pasar(d, Vector2(0.1, 0.0), 1)
	_check(t.is_equal_approx(Vector2(1, -1).normalized()), "la dirección es la del pico (%s)" % t)

	# Mantener más que la ventana: movimiento normal, sin toque al soltar.
	_pasar(d, Vector2.ZERO, 2)
	_pasar(d, Vector2.LEFT, 15)
	_check(_pasar(d, Vector2.ZERO, 1) == Vector2.ZERO, "mantener 0,25 s no es un toque")

	# Toque flojo (no llega al umbral): nada.
	_pasar(d, Vector2(0.5, 0.0), 3)
	_check(_pasar(d, Vector2.ZERO, 1) == Vector2.ZERO, "un toque flojo (0,5) no cuenta")

	# Rebote al soltar: tras un toque, el stick pasa un poco al lado contrario.
	_pasar(d, Vector2.ZERO, 2)
	_pasar(d, Vector2.UP, 3)
	var primero := _pasar(d, Vector2.ZERO, 1)
	var rebote := _pasar(d, Vector2(0.0, 0.4), 2)
	rebote += _pasar(d, Vector2.ZERO, 1)
	_check(primero != Vector2.ZERO and rebote == Vector2.ZERO,
		"el rebote del stick no dispara un segundo toque")

	# Empujar despacio hasta el fondo y soltar rápido: se pasa de la ventana.
	_pasar(d, Vector2.ZERO, 2)
	for i in 12:
		d.actualizar(Vector2(0.3 + i * 0.06, 0.0), DT)
	_check(_pasar(d, Vector2.ZERO, 1) == Vector2.ZERO, "empujar despacio no es un toque")

	# Teclado (cursores): pulsación digital corta.
	_pasar(d, Vector2.ZERO, 2)
	_pasar(d, Vector2.DOWN, 4)
	_check(_pasar(d, Vector2.ZERO, 1).is_equal_approx(Vector2.DOWN), "pulsación corta de cursor → toque")

	# Ajustes estrictos por defecto de `DefinicionEsquiva` (0,85 / 0,10 s):
	# un gesto suave o demasiado lento no debe disparar la esquiva.
	var estricto := DetectorToque.new()
	estricto.configurar(0.25, 0.85, 0.10)
	_pasar(estricto, Vector2.ZERO, 2)
	_pasar(estricto, Vector2(0.8, 0.0), 3)
	_check(_pasar(estricto, Vector2.ZERO, 1) == Vector2.ZERO,
		"con umbral 0,85 un toque de 0,8 no cuenta")
	_pasar(estricto, Vector2.ZERO, 2)
	_pasar(estricto, Vector2.RIGHT, 7)
	_check(_pasar(estricto, Vector2.ZERO, 1) == Vector2.ZERO,
		"con ventana 0,10 s un toque de 7 frames no cuenta")
	_pasar(estricto, Vector2.ZERO, 2)
	_pasar(estricto, Vector2.RIGHT, 3)
	_check(_pasar(estricto, Vector2.ZERO, 1).is_equal_approx(Vector2.RIGHT),
		"con los ajustes estrictos un toque rápido al tope sí cuenta")
	quit(1 if fallos > 0 else 0)


## Pasa `frames` frames con la misma entrada; devuelve el último toque.
func _pasar(d: DetectorToque, v: Vector2, frames: int) -> Vector2:
	var r := Vector2.ZERO
	for i in frames:
		var t := d.actualizar(v, DT)
		if t != Vector2.ZERO:
			r = t
	return r


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
