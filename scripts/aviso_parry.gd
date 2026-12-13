extends Node2D
## Aviso de la ventana de parry de un ataque enemigo.
##
## Anillo fino de oro que se cierra sobre el pecho del atacante desde que
## empieza la ventana hasta que el golpe conecta, con un diamante en el punto
## más alto. Lo crea y destruye ControladorCombate: solo dibuja. Lee del
## atacante su `factor_perspectiva` para no desentonar con el isométrico.

var atacante: Node2D
## Segundos que dura el aviso: la ventana de parry declarada por el ataque.
var duracion := 0.25

const COLOR := Color("#E1C27A")
const ALTO := 28.0
const RADIO_INICIO := 15.0
const RADIO_FIN := 5.0

var _t := 0.0


func _ready() -> void:
	z_index = 100
	z_as_relative = false


func _process(delta: float) -> void:
	if not is_instance_valid(atacante):
		queue_free()
		return
	_t += delta
	# El dueño lo libera al impactar o al cancelar; esto es solo una red de
	# seguridad por si el golpe nunca llega.
	if _t > duracion + 0.15:
		queue_free()
		return
	global_position = atacante.global_position + Vector2(0, -ALTO * _escala())
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(atacante):
		return
	var k := clampf(_t / maxf(duracion, 0.001), 0.0, 1.0)
	var f := _escala()
	var r := lerpf(RADIO_INICIO, RADIO_FIN, k) * f
	var alfa := (1.0 - k) * 0.9
	var c := Color(COLOR.r, COLOR.g, COLOR.b, alfa)
	draw_arc(Vector2.ZERO, r, -PI * 0.78, PI * 0.78, 22, c, maxf(f, 1.0), true)
	# Diamante en el punto más alto: marca el instante exacto de la ventana.
	var d := maxf(2.4 * f, 1.5)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -r - d),
		Vector2(d * 0.7, -r),
		Vector2(0, -r + d),
		Vector2(-d * 0.7, -r),
	]), Color(COLOR.r, COLOR.g, COLOR.b, alfa * 0.85))


func _escala() -> float:
	var f := 1.0
	var fp = atacante.get("factor_perspectiva")
	if fp != null:
		f = float(fp)
	return f
