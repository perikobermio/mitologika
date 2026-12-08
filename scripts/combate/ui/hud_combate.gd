extends CanvasLayer
## HUD de combate: vida y stamina del jugador, vida del enemigo y ayudas de
## control. Se conecta a los componentes Estadisticas de ambos combatientes.

@export var jugador_path: NodePath = NodePath("../Jugador")
@export var enemigo_path: NodePath = NodePath("../Enemigo")

var _pj: Node
var _en: Node
var _vida_jugador: ProgressBar
var _stamina_jugador: ProgressBar
var _vida_enemigo: ProgressBar
var _texto_jugador: Label
var _texto_stamina: Label
var _texto_enemigo: Label


func _ready() -> void:
	_construir()
	_pj = get_node_or_null(jugador_path)
	_en = get_node_or_null(enemigo_path)
	if _pj:
		var st: Estadisticas3D = _pj.get_node("Estadisticas")
		st.vida_cambiada.connect(_al_cambiar_vida_jugador)
		st.stamina_cambiada.connect(_al_cambiar_stamina)
		_al_cambiar_vida_jugador(st.vida, st.vida_max)
		_al_cambiar_stamina(st.stamina, st.stamina_max)
		if _pj.has_signal("fallo_stamina"):
			_pj.fallo_stamina.connect(_parpadear_stamina)
	if _en:
		var se: Estadisticas3D = _en.get_node("Estadisticas")
		se.vida_cambiada.connect(_al_cambiar_vida_enemigo)
		_al_cambiar_vida_enemigo(se.vida, se.vida_max)


func _construir() -> void:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)

	var avatar := TextureRect.new()
	avatar.texture = load("res://assets/ui/avatar_abade.png")
	avatar.position = Vector2(16, 14)
	avatar.size = Vector2(58, 58)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	raiz.add_child(avatar)

	_vida_jugador = _crear_barra(raiz, Vector2(86, 18), Vector2(280, 20), Color(0.82, 0.16, 0.18))
	_texto_jugador = _crear_texto(raiz, Vector2(86, 0), "PS")
	_stamina_jugador = _crear_barra(raiz, Vector2(86, 42), Vector2(240, 12), Color(0.16, 0.78, 0.74))
	_texto_stamina = _crear_texto(raiz, Vector2(86, 56), "STAMINA")

	var panel := Panel.new()
	panel.position = Vector2(462, 12)
	panel.size = Vector2(420, 64)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.05, 0.06, 0.09, 0.82)
	caja.border_color = Color(0.62, 0.55, 0.42, 0.9)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", caja)
	raiz.add_child(panel)

	_texto_enemigo = Label.new()
	_texto_enemigo.text = "ENEMIGO"
	_texto_enemigo.position = Vector2(12, 6)
	_texto_enemigo.add_theme_font_size_override("font_size", 16)
	_texto_enemigo.add_theme_color_override("font_color", Color(0.95, 0.82, 0.6))
	panel.add_child(_texto_enemigo)

	_vida_enemigo = ProgressBar.new()
	_vida_enemigo.position = Vector2(12, 34)
	_vida_enemigo.size = Vector2(396, 20)
	_vida_enemigo.show_percentage = false
	_vida_enemigo.max_value = 100
	_vida_enemigo.value = 100
	_vida_enemigo.add_theme_stylebox_override("background", _caja_barra(Color(0.04, 0.04, 0.06, 0.95)))
	_vida_enemigo.add_theme_stylebox_override("fill", _caja_barra(Color(0.82, 0.16, 0.18)))
	panel.add_child(_vida_enemigo)

	var ayuda := Label.new()
	ayuda.text = "WASD / stick izquierdo: mover   ·   Shift / R2: correr   ·   Espacio / X: atacar"
	ayuda.position = Vector2(18, 712)
	ayuda.add_theme_font_size_override("font_size", 15)
	ayuda.add_theme_color_override("font_color", Color(0.78, 0.8, 0.86, 0.8))
	raiz.add_child(ayuda)


func _crear_barra(padre: Control, pos: Vector2, tam: Vector2, color: Color) -> ProgressBar:
	var barra := ProgressBar.new()
	barra.position = pos
	barra.size = tam
	barra.show_percentage = false
	barra.max_value = 100
	barra.value = 100
	barra.add_theme_stylebox_override("background", _caja_barra(Color(0.04, 0.04, 0.06, 0.95)))
	barra.add_theme_stylebox_override("fill", _caja_barra(color))
	padre.add_child(barra)
	return barra


func _crear_texto(padre: Control, pos: Vector2, texto: String) -> Label:
	var l := Label.new()
	l.text = texto
	l.position = pos
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.92, 0.9, 0.84))
	padre.add_child(l)
	return l


func _caja_barra(color: Color) -> StyleBoxFlat:
	var caja := StyleBoxFlat.new()
	caja.bg_color = color
	caja.set_corner_radius_all(3)
	caja.set_border_width_all(1)
	caja.border_color = Color(0.65, 0.58, 0.45, 0.7)
	return caja


func _al_cambiar_vida_jugador(actual: float, maxima: float) -> void:
	_vida_jugador.max_value = maxima
	_vida_jugador.value = actual
	_texto_jugador.text = "PS %d/%d" % [roundi(actual), roundi(maxima)]


func _al_cambiar_stamina(actual: float, maxima: float) -> void:
	_stamina_jugador.max_value = maxima
	_stamina_jugador.value = actual
	_texto_stamina.text = "STAMINA %d" % roundi(actual)


func _al_cambiar_vida_enemigo(actual: float, maxima: float) -> void:
	_vida_enemigo.max_value = maxima
	_vida_enemigo.value = actual
	_texto_enemigo.text = "ENEMIGO   %d/%d" % [roundi(actual), roundi(maxima)]


func _parpadear_stamina() -> void:
	var tw := create_tween()
	tw.tween_property(_stamina_jugador, "modulate", Color(1.6, 1.6, 1.6, 1.0), 0.06)
	tw.tween_property(_stamina_jugador, "modulate", Color.WHITE, 0.20)
