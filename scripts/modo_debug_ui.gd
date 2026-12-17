extends CanvasLayer
## Overlay del modo debug (F2): indica el personaje seleccionado y el radio de
## su hurtbox, con las teclas para ajustarlo en vivo. Solo escucha al autoload
## `ModoDebug` y dibuja; no modifica nada por su cuenta.

var _modo: Node
var _fondo: ColorRect
var _label: Label


func _ready() -> void:
	layer = 21
	_fondo = ColorRect.new()
	_fondo.color = Color(0.0, 0.0, 0.0, 0.66)
	_fondo.position = Vector2(952, 12)
	_fondo.size = Vector2(380, 104)
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fondo)
	_label = Label.new()
	_label.position = Vector2(962, 18)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "monospace"])
	_label.add_theme_font_override("font", mono)
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_modo = get_parent()
	if _modo != null:
		if _modo.has_signal("estado_cambiado"):
			_modo.estado_cambiado.connect(_al_cambiar_modo)
		if _modo.has_signal("seleccion_cambiada"):
			_modo.seleccion_cambiada.connect(_al_cambiar_seleccion)
		if _modo.has_signal("parametro_cambiado"):
			_modo.parametro_cambiado.connect(_al_cambiar_parametro)
	_al_cambiar_modo(bool(_modo.get("activo")) if _modo != null else false)


func _al_cambiar_modo(activo: bool) -> void:
	_fondo.visible = activo
	_label.visible = activo
	if activo:
		_actualizar()


func _al_cambiar_seleccion(_personaje: Node) -> void:
	if _label.visible:
		_actualizar()


func _al_cambiar_parametro(_personaje: Node) -> void:
	if _label.visible:
		_actualizar()


func _process(_delta: float) -> void:
	if _label.visible:
		_actualizar()


func _actualizar() -> void:
	if _modo == null:
		return
	var p: Variant = _modo.get("seleccionado")
	var texto := "MODO DEBUG (F2)\n"
	if p != null and is_instance_valid(p):
		var radio := 0.0
		var h: Variant = p.get("hurtbox")
		if h != null and h.zona != null:
			radio = float(h.zona.radio)
		texto += "Seleccionado: %s\n" % _nombre(p)
		texto += "Radio de hurt: %.1f px\n" % radio
		texto += "Rueda / [ ] / - +: ajustar (Mayús ×5)\n"
		texto += "Clic vacío: deseleccionar"
	else:
		texto += "Clic en un personaje para seleccionarlo"
	_label.text = texto


func _nombre(p: Node) -> String:
	var def: Variant = p.get("definicion")
	if def != null:
		var nombre := String(def.get("nombre"))
		if nombre != "":
			return nombre.capitalize()
	return String(p.name)
