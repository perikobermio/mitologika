extends CanvasLayer
## Overlay del modo debug (F2): muestra el personaje seleccionado, la lista de
## sus ataques y las filas del editor de parámetros. También registra las zonas
## clicables de ataques y filas para que `ModoDebug` las atienda. Solo lee el
## estado del autoload y dibuja; no modifica nada por su cuenta.

const POSICION := Vector2(846, 12)
const TAMANO := Vector2(486, 732)
const MARGEN := Vector2(10, 6)
const FILAS_VISIBLES := 24
const ATAQUES_VISIBLES := 8
const ANCHO_NOMBRE := 34
const FPS_REFERENCIA := 60.0

var _modo: Node
var _fondo: ColorRect
var _label: Label
var _alta_linea := 16.0
var _zonas_ataques: Array[Dictionary] = []
var _zonas_filas: Array[Dictionary] = []


func configurar(m: Node) -> void:
	_modo = m


func _ready() -> void:
	layer = 21
	_fondo = ColorRect.new()
	_fondo.color = Color(0.0, 0.0, 0.0, 0.72)
	_fondo.position = POSICION
	_fondo.size = TAMANO
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fondo)
	_label = Label.new()
	_label.position = POSICION + MARGEN
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "monospace"])
	_label.add_theme_font_override("font", mono)
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_constant_override("line_spacing", 2)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_alta_linea = mono.get_height(12) + 2.0
	if _modo == null:
		_modo = get_parent()
	if _modo != null:
		if _modo.has_signal("estado_cambiado") \
				and not _modo.is_connected("estado_cambiado", _al_cambiar_modo):
			_modo.connect("estado_cambiado", _al_cambiar_modo)
		for senal in ["seleccion_cambiada", "ataque_cambiado",
				"fila_cambiada", "parametro_cambiado"]:
			if _modo.has_signal(senal) and not _modo.is_connected(senal, _al_cambiar):
				_modo.connect(senal, _al_cambiar)
	_al_cambiar_modo(bool(_modo.get("activo")) if _modo != null else false)


func _al_cambiar(_a = null, _b = null) -> void:
	if _label != null and _label.visible:
		_actualizar()


func _al_cambiar_modo(activo: bool) -> void:
	_fondo.visible = activo
	_label.visible = activo
	if activo:
		_actualizar()


func _process(_delta: float) -> void:
	if _label.visible:
		_actualizar()


## ¿El punto de pantalla cae dentro del panel?
func contiene(punto: Vector2) -> bool:
	return _fondo.visible and Rect2(POSICION, _fondo.size).has_point(punto)


## Acción clicable en `punto`: {"tipo": "ataque"|"fila", "indice": i} o {}.
func accion_en(punto: Vector2) -> Dictionary:
	for z in _zonas_ataques:
		if (z.rect as Rect2).has_point(punto):
			return {"tipo": "ataque", "indice": int(z.indice)}
	for z in _zonas_filas:
		if (z.rect as Rect2).has_point(punto):
			return {"tipo": "fila", "indice": int(z.indice)}
	return {}


func _actualizar() -> void:
	if _modo == null:
		return
	_zonas_ataques.clear()
	_zonas_filas.clear()
	var lineas: Array[String] = ["MODO DEBUG (F2)"]
	var p: Variant = _modo.get("seleccionado")
	if p == null or not is_instance_valid(p):
		lineas.append("Clic en un personaje para seleccionarlo")
		_poner_texto(lineas)
		return
	if p is Node3D:
		lineas.append("Personaje: %s · Radio de hurt: %s" % [
			_nombre(p), _texto_radio(_radio_hurt(p), true)])
	else:
		lineas.append("Personaje: %s · Radio de hurt: %s" % [
			_nombre(p), _texto_radio(_radio_hurt(p), false)])
	var ataques: Array = _modo.call("ataques_personaje")
	if not ataques.is_empty():
		var sel_a := int(_modo.call("indice_ataque"))
		lineas.append("Ataques (Q/E o clic):")
		var ini_a := clampi(sel_a - ATAQUES_VISIBLES / 2, 0,
			maxi(ataques.size() - ATAQUES_VISIBLES, 0))
		var fin_a := mini(ataques.size(), ini_a + ATAQUES_VISIBLES)
		if ataques.size() > ATAQUES_VISIBLES:
			lineas.append("  Ataques %d-%d de %d" % [ini_a + 1, fin_a, ataques.size()])
		for i in range(ini_a, fin_a):
			var a = ataques[i]
			var marca := ">" if i == sel_a else " "
			var idx := lineas.size()
			lineas.append("%s [%d] %s" % [marca, i + 1, _nombre_ataque(a)])
			_zonas_ataques.append({"indice": i, "rect": _rect_linea(idx)})
	else:
		lineas.append("Sin ataques definidos")
	var filas: Array = _modo.call("filas_parametros")
	if not filas.is_empty():
		var sel_f := clampi(int(_modo.get("fila_actual")), 0, filas.size() - 1)
		var ini_f := clampi(sel_f - FILAS_VISIBLES / 2, 0,
			maxi(filas.size() - FILAS_VISIBLES, 0))
		var fin_f := mini(filas.size(), ini_f + FILAS_VISIBLES)
		lineas.append("Parámetros: filas %d-%d de %d" % [ini_f + 1, fin_f, filas.size()])
		lineas.append("↑↓ fila · ←→ valor (Mayús ×10) · Enter reinicia")
		lineas.append("Rueda/[ ]/- +: valor (Mayús ×5) · clic: elegir")
		for i in range(ini_f, fin_f):
			var fila: Dictionary = filas[i]
			var marca := ">" if i == sel_f else " "
			var clave := _recortar(String(fila.get("clave", "")), ANCHO_NOMBRE)
			var valor := String(_modo.call("texto_fila", fila))
			var extra := "solo lectura" if bool(fila.get("solo_lectura", false)) \
				else String(fila.get("unidad", ""))
			var idx := lineas.size()
			lineas.append("%s %-34s %10s %s" % [marca, clave, valor, extra])
			_zonas_filas.append({"indice": i, "rect": _rect_linea(idx)})
	_tabla_ataques(lineas)
	_poner_texto(lineas)


## Resumen de tiempos del ataque elegido (segundos y fotogramas a 60 fps).
func _tabla_ataques(lineas: Array[String]) -> void:
	var ataques: Array = _modo.call("ataques_personaje")
	var sel_a := int(_modo.call("indice_ataque"))
	if sel_a < 0 or sel_a >= ataques.size():
		return
	var a: DefinicionAtaque = ataques[sel_a]
	var prep := a.anticipacion_efectiva()
	var imp := a.activo_efectivo()
	var rec := a.recuperacion_efectiva()
	lineas.append("Ataque: %s · %.2f/%.2f/%.2f s (%.0f/%.0f/%.0f f)" % [
		a.id, prep, imp, rec, roundf(prep * FPS_REFERENCIA),
		roundf(imp * FPS_REFERENCIA), roundf(rec * FPS_REFERENCIA)])


func _poner_texto(lineas: Array[String]) -> void:
	_label.text = "\n".join(lineas)
	_fondo.size = Vector2(TAMANO.x,
		maxf(52.0, float(lineas.size()) * _alta_linea + MARGEN.y * 2.0))


func _rect_linea(indice: int) -> Rect2:
	return Rect2(POSICION.x + MARGEN.x,
		POSICION.y + MARGEN.y + float(indice) * _alta_linea,
		TAMANO.x - MARGEN.x * 2.0, _alta_linea)


func _recortar(texto: String, ancho: int) -> String:
	if texto.length() <= ancho:
		return texto
	return texto.left(ancho - 1) + "…"


func _texto_radio(radio: float, es_3d: bool) -> String:
	return ("%.2f m" % radio) if es_3d else ("%.1f px" % radio)


func _radio_hurt(p: Node) -> float:
	var h: Variant = p.get("hurtbox")
	if h != null and h.zona != null:
		return float(h.zona.radio)
	var r: Variant = p.get("radio_hurtbox")
	if r != null:
		return float(r)
	return 0.0


func _nombre_ataque(a: Variant) -> String:
	if a is DefinicionAtaque and (a as DefinicionAtaque).id != "":
		return (a as DefinicionAtaque).id
	return String(a)


func _nombre(p: Node) -> String:
	var def: Variant = p.get("definicion")
	if def != null:
		var nombre := String(def.get("nombre"))
		if nombre != "":
			return nombre.capitalize()
	return String(p.name)
