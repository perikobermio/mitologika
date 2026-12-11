class_name AtenuadorHUD
extends Control
## Viñeta de daño y aviso de vida baja, en pantalla.
##
## Es solo presentación: `Estado.danado` dispara un pulso rojo en los bordes y
## la vida baja mantiene una respiración lenta. No bloquea la entrada.

const COLOR_VINETA := Color(0.78, 0.05, 0.08)
const ALFA_PULSO := 0.45
const ALFA_VIDA_BAJA := 0.12

## La vida está por debajo del umbral (la fija HUDJuego al refrescar).
var vida_baja := false
## Intensidad restante del último golpe (0..1).
var pulso := 0.0

var _textura: TextureRect
var _tiempo := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_textura = TextureRect.new()
	_textura.name = "Vineta"
	_textura.texture = _crear_vineta()
	_textura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_textura.stretch_mode = TextureRect.STRETCH_SCALE
	_textura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_textura.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_textura.modulate.a = 0.0
	add_child(_textura)


## Un golpe recibido: pulso breve en los bordes.
func pulso_dano() -> void:
	pulso = 1.0


func poner_vida_baja(si: bool) -> void:
	vida_baja = si


func _process(delta: float) -> void:
	_tiempo += delta
	pulso = move_toward(pulso, 0.0, delta * 2.4)
	var alfa := pulso * ALFA_PULSO
	if vida_baja:
		# Alarma real de vida baja: única respiración permitida.
		alfa = maxf(alfa, ALFA_VIDA_BAJA
			+ 0.06 * (0.5 + 0.5 * sin(_tiempo * 3.2)))
	if _textura:
		_textura.modulate.a = move_toward(_textura.modulate.a, alfa, delta * 2.5)


func _crear_vineta() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	g.colors = PackedColorArray([
		Color(COLOR_VINETA.r, COLOR_VINETA.g, COLOR_VINETA.b, 0.0),
		Color(COLOR_VINETA.r, COLOR_VINETA.g, COLOR_VINETA.b, 0.0),
		Color(COLOR_VINETA.r, COLOR_VINETA.g, COLOR_VINETA.b, 0.92),
	])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t
