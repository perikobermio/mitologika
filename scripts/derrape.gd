extends Node2D
## Derrape que deja el héroe al frenar en seco para la estocada tras rodar:
## un surco oscuro en el suelo y un poco de polvo levantado a los lados.

@export var duracion := 0.60
@export var largo := 46.0
@export var ancho := 16.0
@export var color_surco := Color(0.10, 0.08, 0.06, 0.62)
@export var color_polvo := Color(0.82, 0.78, 0.68, 0.42)

var _t := 0.0


func _ready() -> void:
	# Se dibuja detrás del héroe pero en su misma capa, para quedar sobre el
	# suelo y bajo los pies (z=-1 lo escondería detrás del fondo).
	show_behind_parent = true
	z_index = 0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _t >= duracion:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duracion, 0.0, 1.0)
	var a := 1.0 - k
	var l := largo * (1.0 + 0.45 * k)
	var w := ancho * (1.0 - 0.20 * k)

	var surco := color_surco
	surco.a *= a
	var pts := PackedVector2Array([
		Vector2(0.0, -w * 0.50),
		Vector2(-l * 0.55, -w * 0.36),
		Vector2(-l, -w * 0.10),
		Vector2(-l, w * 0.10),
		Vector2(-l * 0.55, w * 0.36),
		Vector2(0.0, w * 0.50),
	])
	draw_colored_polygon(pts, surco)

	# Polvillo levantado a ambos lados del surco.
	for i in 5:
		var f := (float(i) + 0.5) / 5.0
		var x := -l * f
		var r := (2.0 + 4.5 * f) * (1.0 + 0.7 * k)
		var cp := color_polvo
		cp.a *= a * (0.95 - 0.12 * i)
		draw_circle(Vector2(x, -w * 0.55 - r * 0.35), r, cp)
		draw_circle(Vector2(x, w * 0.55 + r * 0.35), r * 0.85, cp)
