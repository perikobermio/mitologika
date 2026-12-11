class_name AvisoMuerteHUD
extends Control
## Pantalla de muerte gótica: oscurece el juego y deja un panel de hierro con
## una calavera y el mensaje. No decide la muerte ni bloquea el control.

const TEXTO := "HAS MUERTO"
const SUBTITULO := "LA MUERTE TE RECLAMA"
const FUENTE_CINZEL := preload("res://assets/ui/fonts/Cinzel.ttf")
const ArteHUDScript := preload("res://scripts/hud/arte_hud.gd")

var _texto: Label
var _subtitulo: Label
var _visible := false
var _tw: Tween
var _panel := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	_texto = Label.new()
	_texto.name = "Texto"
	_texto.text = TEXTO
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto.add_theme_font_override("font", FUENTE_CINZEL)
	_texto.add_theme_font_size_override("font_size", 42)
	_texto.add_theme_color_override("font_color", Color(0.91, 0.82, 0.57))
	_texto.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.01))
	_texto.add_theme_constant_override("outline_size", 5)
	add_child(_texto)

	_subtitulo = Label.new()
	_subtitulo.name = "Subtitulo"
	_subtitulo.text = SUBTITULO
	_subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitulo.add_theme_font_override("font", FUENTE_CINZEL)
	_subtitulo.add_theme_font_size_override("font_size", 13)
	_subtitulo.add_theme_color_override("font_color", Color(0.65, 0.53, 0.34))
	_subtitulo.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.01))
	_subtitulo.add_theme_constant_override("outline_size", 3)
	add_child(_subtitulo)

	resized.connect(_recolocar)
	_recolocar()


func mostrar(si: bool) -> void:
	if si == _visible:
		return
	_visible = si
	if _tw and _tw.is_valid():
		_tw.kill()
	if si:
		visible = true
		modulate.a = 0.0
		_recolocar()
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 1.0, 0.55)
	else:
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 0.0, 0.20)
		_tw.tween_callback(func(): visible = false)


func esta_visible() -> bool:
	return _visible


func _recolocar() -> void:
	var vp := get_viewport_rect().size
	var ancho := clampf(vp.x * 0.43, 360.0, 640.0)
	var alto := 190.0
	_panel = Rect2((vp.x - ancho) * 0.5, (vp.y - alto) * 0.5, ancho, alto)
	_texto.position = Vector2(_panel.position.x, _panel.position.y + 47.0)
	_texto.size = Vector2(ancho, 64.0)
	_subtitulo.position = Vector2(_panel.position.x, _panel.position.y + 116.0)
	_subtitulo.size = Vector2(ancho, 28.0)
	queue_redraw()


func _draw() -> void:
	if _panel.size.x <= 0.0:
		return
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.012, 0.010, 0.010, 0.78))
	draw_rect(_panel.grow(5), Color(0, 0, 0, 0.55))
	var poligono := _poligono(_panel, 10.0)
	draw_colored_polygon(poligono, Color("#161210"))
	draw_texture_rect(ArteHUDScript.textura_piedra(), _panel, true,
		Color(1, 1, 1, 0.55))
	draw_texture_rect(ArteHUDScript.textura_hierro(), _panel, true,
		Color(0.65, 0.55, 0.38, 0.16))
	draw_polyline(poligono, Color("#6B5E50"), 1.4, true)
	draw_polyline(_poligono(_panel.grow(-4), 7.0), Color("#A9833F"), 1.0, true)
	for p in [
		_panel.position + Vector2(8, 8),
		_panel.position + Vector2(_panel.size.x - 8, 8),
		_panel.position + Vector2(8, _panel.size.y - 8),
		_panel.position + Vector2(_panel.size.x - 8, _panel.size.y - 8),
		_panel.position + Vector2(_panel.size.x * 0.5, 7),
		_panel.position + Vector2(_panel.size.x * 0.5, _panel.size.y - 7),
	]:
		ArteHUDScript.remache(self, p, 2.0, Color("#A9833F"), Color("#E1C27A"))
	# Puntas laterales y calavera central.
	ArteHUDScript.punta(self, _panel.position + Vector2(0, _panel.size.y * 0.5),
		Vector2(-1, 0), 8.0, 6.0, Color("#090807"))
	ArteHUDScript.punta(self,
		_panel.position + Vector2(_panel.size.x, _panel.size.y * 0.5),
		Vector2(1, 0), 8.0, 6.0, Color("#090807"))
	ArteHUDScript.calavera(self,
		_panel.position + Vector2(_panel.size.x * 0.5, 33.0), 1.95,
		Color(0.78, 0.72, 0.58), Color(0.03, 0.02, 0.02),
		Color(0.96, 0.88, 0.67))


func _poligono(caja: Rect2, esquina: float) -> PackedVector2Array:
	var x := caja.position.x
	var y := caja.position.y
	var w := caja.size.x
	var h := caja.size.y
	return PackedVector2Array([
		Vector2(x + esquina, y), Vector2(x + w - esquina, y),
		Vector2(x + w, y + esquina), Vector2(x + w, y + h - esquina),
		Vector2(x + w - esquina, y + h), Vector2(x + esquina, y + h),
		Vector2(x, y + h - esquina), Vector2(x, y + esquina),
	])
