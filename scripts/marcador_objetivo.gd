extends Node2D
## Marcador del enemigo fijado: un anillo con una flecha que gira sobre su
## cabeza. Lo crea y destruye Jugador al fijar/soltar el objetivo.

var objetivo: Node2D
const ESTATURA := 46.0


func _ready() -> void:
	z_index = 100
	z_as_relative = false


func _process(delta: float) -> void:
	if not is_instance_valid(objetivo):
		queue_free()
		return
	var f := 1.0
	var fp = objetivo.get("factor_perspectiva")
	if fp != null:
		f = float(fp)
	global_position = objetivo.global_position + Vector2(0, -ESTATURA * f)
	rotation += delta * 2.2
	queue_redraw()


func _draw() -> void:
	var color := Color(0.72, 0.92, 1.0, 0.95)
	draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 18, color, 1.6, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -13), Vector2(-4, -8), Vector2(4, -8),
	]), color)
