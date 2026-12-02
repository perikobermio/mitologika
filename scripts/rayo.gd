extends Node2D
## Rayo mágico que lanza el abade: crece hacia delante, chisporrotea mientras
## dura y al soltarlo se retira desde la mano hacia la punta (lo más lejano es
## lo último en apagarse). El dibujo lo hace shaders/rayo.gdshader.

const SHADER := preload("res://shaders/rayo.gdshader")

## Largo del rayo en píxeles de pantalla y ancho del haz.
var largo := 180.0
var ancho := 34.0
## Tiempos: avance hasta el alcance máximo, duración (< 0: hasta soltar()) y retirada.
var t_avance := 0.12
var duracion := -1.0
var t_retirada := 0.45
## Hilos de energía, luz propia y fuerza (los del suelo y las chispas, menos).
var hilos := 3
var con_luz := true
var fuerza := 1.0
## Ramificaciones fractales y cuánto más ancho es el rectángulo que el haz
## (las ramas necesitan sitio a los lados).
var ramas := 0
var margen := 1.0

var _mat: ShaderMaterial
var _luz: PointLight2D
var _energia := 0.0
var _soltado := false


func _ready() -> void:
	var haz := ColorRect.new()
	haz.size = Vector2(largo, ancho * margen)
	haz.position = Vector2(0, -ancho * margen / 2.0)
	haz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("semilla", randf() * 100.0)
	_mat.set_shader_parameter("alcance", 0.0)
	_mat.set_shader_parameter("retirada", 0.0)
	_mat.set_shader_parameter("intensidad", fuerza)
	_mat.set_shader_parameter("hilos", float(hilos))
	_mat.set_shader_parameter("ramas", float(ramas))
	_mat.set_shader_parameter("margen", margen)
	_mat.set_shader_parameter("aspecto", largo / maxf(ancho, 1.0))
	haz.material = _mat
	add_child(haz)

	_luz = PointLight2D.new()
	_luz.texture = _textura_luz()
	_luz.color = Color(0.45, 0.7, 1.0)
	_luz.energy = 0.0
	_luz.texture_scale = largo / 160.0
	_luz.enabled = con_luz
	add_child(_luz)

	var tw := create_tween()
	tw.tween_method(_avance, 0.0, 1.0, t_avance).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if duracion >= 0.0:
		tw.tween_interval(duracion)
		tw.tween_callback(soltar)


func _process(_delta: float) -> void:
	# parpadeo de la luz, como una descarga
	_luz.energy = _energia * randf_range(0.7, 1.15)


## Deja de alimentar el rayo: se apaga desde la mano hacia la punta en
## "tiempo" segundos (por defecto, t_retirada).
func soltar(tiempo := -1.0) -> void:
	if _soltado:
		return
	_soltado = true
	var tw := create_tween()
	tw.tween_method(_retirar, 0.0, 1.0, tiempo if tiempo > 0.0 else t_retirada).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)


func _avance(v: float) -> void:
	_mat.set_shader_parameter("alcance", v)
	_energia = 1.6 * v * fuerza
	_luz.position.x = largo * v * 0.6


func _retirar(v: float) -> void:
	# el frente de apagado recorre el rayo, con margen para que la punta se funda
	_mat.set_shader_parameter("retirada", v * 1.35)
	_energia = 1.6 * (1.0 - v) * fuerza
	_luz.position.x = largo * lerpf(0.6, 1.0, v)


static func _textura_luz() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.5, 0.5, 0.5, 1), Color(0, 0, 0, 1)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t
