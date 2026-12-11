class_name AvisoMuerteHUD
extends Control
## Pantalla de muerte mínima: oscurece el juego y deja solo el mensaje.
##
## No decide la muerte ni bloquea el control: `HUDJuego` lo muestra cuando
## `Estado.ps` llega a 0 y lo retira al revivir.

const TEXTO := "HAS MUERTO"

var _fondo: ColorRect
var _texto: Label
var _visible := false
var _tw: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	_fondo = ColorRect.new()
	_fondo.color = Color(0.02, 0.02, 0.03, 0.62)
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fondo)

	_texto = Label.new()
	_texto.text = TEXTO
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_texto.add_theme_font_size_override("font_size", 34)
	_texto.add_theme_color_override("font_color", Color(0.91, 0.85, 0.66))
	_texto.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.03))
	_texto.add_theme_constant_override("outline_size", 4)
	add_child(_texto)


func mostrar(si: bool) -> void:
	if si == _visible:
		return
	_visible = si
	if _tw and _tw.is_valid():
		_tw.kill()
	if si:
		visible = true
		modulate.a = 0.0
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 1.0, 0.55)
	else:
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 0.0, 0.20)
		_tw.tween_callback(func(): visible = false)


func esta_visible() -> bool:
	return _visible
