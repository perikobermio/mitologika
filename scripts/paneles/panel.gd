class_name PanelBase
extends Control
## Base de los paneles del juego: velo, marco gótico, foco y navegación.
##
## Un panel solo escucha y dibuja. Emite `opcion_elegida(id)` y deja que la
## subclase decida qué intención representa (reanudar, salir, opciones...).
## No conoce al héroe, al HUD ni a la IA: como mucho consulta `Estado` para
## saber si puede abrirse.
##
## Entrada: acción de apertura configurable (Start/Esc en la pausa), ui_* para
## navegar y `ui_cancel` para cerrar. El ratón puede posarse y pulsar filas.
## Durante la transición (0,15 s) la entrada queda bloqueada.

signal opcion_elegida(id: String)
## Se emite cuando termina el cierre y el panel queda oculto.
signal cerrado

const ArteHUDScript := preload("res://scripts/hud/arte_hud.gd")

@export_group("Estilo")
@export var estilo: EstiloPanel = EstiloPanel.new()

@export_group("Comportamiento")
## Acción que abre y cierra el panel. Vacía: no se abre por entrada.
@export var accion_apertura := ""
## Cerrar también con ui_cancel (retroceder).
@export var cerrar_con_cancelar := true
## Título en mayúsculas que se dibuja sobre la línea fina.
@export var titulo := "MENÚ"

var _items: Array = []
var _seleccion := 0
var _panel := Rect2()
var _filas: Array[Rect2] = []
var _desplazamiento := 0.0
var _objetivo_alfa := 0.0
var _transicion := false
var _tw: Tween
var _fuente_texto: Font


# ------------------------------------------------------------------ Montaje ----

func _ready() -> void:
	# La pausa tiene que seguir recibiendo Start/Esc con el árbol detenido.
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_items = _opciones()
	visible = false
	modulate.a = 0.0
	_desplazamiento = estilo.desplazamiento
	resized.connect(_recalcular)
	_recalcular()


## Filas del panel. Cada una: {id, texto, destructivo?, deshabilitado?}.
## Las subclases la sobrescriben; la base no inventa opciones.
func _opciones() -> Array:
	return []


## ¿Puede abrirse ahora? La pausa lo usa para no abrirse con el héroe muerto.
func _puede_abrir() -> bool:
	return true


## Gancho al abrir, antes de la animación. La pausa detiene aquí el árbol.
func _al_abrir() -> void:
	pass


## Gancho al cerrar, antes de la animación. La pausa reanuda aquí el árbol.
func _al_cerrar() -> void:
	pass


# ------------------------------------------------------------- Abrir/cerrar ----

func abrir() -> void:
	if visible or _transicion:
		return
	if not _puede_abrir():
		return
	_items = _opciones()
	if _items.is_empty():
		return
	visible = true
	_seleccion = 0
	modulate.a = 0.0
	_desplazamiento = estilo.desplazamiento
	_recalcular()
	_al_abrir()
	_animar(1.0, 0.0)


func cerrar() -> void:
	if not visible or _transicion:
		return
	_al_cerrar()
	_animar(0.0, estilo.desplazamiento)


func esta_abierto() -> bool:
	return visible


func en_transicion() -> bool:
	return _transicion


func _animar(alfa: float, desplazamiento: float) -> void:
	_objetivo_alfa = alfa
	_transicion = true
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.set_parallel(true)
	var fundido := _tw.tween_property(self, "modulate:a", alfa,
		estilo.duracion_transicion)
	fundido.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var desliz := _tw.tween_property(self, "_desplazamiento", desplazamiento,
		estilo.duracion_transicion)
	desliz.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tw.chain().tween_callback(_fin_transicion)


func _fin_transicion() -> void:
	_transicion = false
	if _objetivo_alfa <= 0.0:
		visible = false
		_desplazamiento = estilo.desplazamiento
		cerrado.emit()
	queue_redraw()


# --------------------------------------------------------------- Navegación ----

## Mueve el foco de forma cíclica. `paso` negativo sube; positivo baja.
func mover_foco(paso: int) -> void:
	if _items.is_empty():
		return
	_seleccion = wrapi(_seleccion + paso, 0, _items.size())
	queue_redraw()


func indice_seleccionado() -> int:
	return _seleccion


func id_seleccionado() -> String:
	if _seleccion < 0 or _seleccion >= _items.size():
		return ""
	return str(_items[_seleccion].get("id", ""))


func texto_opcion(indice: int) -> String:
	if indice < 0 or indice >= _items.size():
		return ""
	return str(_items[indice].get("texto", ""))


func rect_fila(indice: int) -> Rect2:
	if indice < 0 or indice >= _filas.size():
		return Rect2()
	return _filas[indice]


func activar_seleccion() -> void:
	_activar(_seleccion)


func _activar(indice: int) -> void:
	if _transicion or not visible:
		return
	if indice < 0 or indice >= _items.size():
		return
	var opcion: Dictionary = _items[indice]
	if bool(opcion.get("deshabilitado", false)):
		return
	opcion_elegida.emit(str(opcion.get("id", "")))


# --------------------------------------------------------------- Entrada ----

func _input(event: InputEvent) -> void:
	# Start/Esc abre y cierra. Se marca como manejado para que la acción no
	# vuelva a ejecutarse al reanudar ni llegue al héroe.
	if accion_apertura != "" and event.is_action_pressed(accion_apertura):
		get_viewport().set_input_as_handled()
		if _transicion:
			return
		if visible:
			cerrar()
		else:
			abrir()
		return

	if not visible or _transicion:
		return

	if cerrar_con_cancelar and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrar()
		return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		mover_foco(1)
		return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		mover_foco(-1)
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		activar_seleccion()


func _gui_input(event: InputEvent) -> void:
	if not visible or _transicion:
		return
	if event is InputEventMouseMotion:
		var indice := _fila_en(event.position)
		if indice >= 0 and indice != _seleccion:
			_seleccion = indice
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var indice := _fila_en(event.position)
		if indice >= 0:
			_seleccion = indice
			queue_redraw()
			activar_seleccion()
	accept_event()


func _fila_en(pos: Vector2) -> int:
	for i in _filas.size():
		if _filas[i].has_point(pos):
			return i
	return -1


# ------------------------------------------------------------------ Dibujo ----

func _recalcular() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var n := _items.size()
	var ancho := clampf(estilo.ancho_panel, 420.0, minf(640.0, vp.x - 64.0))
	var alto_titulo := _alto_linea(estilo.tamano_titulo)
	var hueco_filas := estilo.separacion_filas * maxf(n - 1, 0)
	var filas := estilo.alto_fila * n
	var alto := (estilo.padding * 2.0 + alto_titulo + estilo.espacio_separador
		+ estilo.separacion_titulo + hueco_filas + filas)
	_panel = Rect2((vp.x - ancho) * 0.5, (vp.y - alto) * 0.5, ancho, alto)

	var y := (_panel.position.y + estilo.padding + alto_titulo
		+ estilo.espacio_separador + estilo.separacion_titulo)
	_filas.clear()
	for i in n:
		_filas.append(Rect2(_panel.position.x + estilo.padding, y,
			ancho - estilo.padding * 2.0, estilo.alto_fila))
		y += estilo.alto_fila + estilo.separacion_filas
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), estilo.color_velo)
	if _panel.size.x <= 0.0 or _panel.size.y <= 0.0:
		return

	var p := Rect2(_panel.position + Vector2(0.0, _desplazamiento), _panel.size)
	draw_rect(p, estilo.color_fondo)
	draw_rect(p, estilo.color_filo, false, 1.0)
	_corchetes(p)
	_remaches(p)
	# Único adorno de la pantalla: una punta pequeña sobre el marco.
	ArteHUDScript.punta(self,
		Vector2(p.position.x + p.size.x * 0.5, p.position.y - 1.0),
		Vector2(0, -1), 7.0, 4.5, estilo.color_oro)

	var titulo_rect := Rect2(p.position.x + estilo.padding,
		p.position.y + estilo.padding, p.size.x - estilo.padding * 2.0,
		_alto_linea(estilo.tamano_titulo))
	_texto(titulo_rect, titulo.to_upper(), estilo.tamano_titulo,
		estilo.color_texto, HORIZONTAL_ALIGNMENT_CENTER)

	var sep_y := titulo_rect.end.y + estilo.espacio_separador
	draw_line(Vector2(p.position.x + estilo.padding, sep_y),
		Vector2(p.end.x - estilo.padding, sep_y),
		estilo.color_oro.darkened(0.10), 1.0, true)

	for i in _items.size():
		_dibujar_fila(i)


func _dibujar_fila(indice: int) -> void:
	if indice < 0 or indice >= _filas.size():
		return
	var r := Rect2(_filas[indice].position + Vector2(0.0, _desplazamiento),
		_filas[indice].size)
	var opcion: Dictionary = _items[indice]
	var seleccionada := indice == _seleccion
	var color := estilo.color_texto_secundario
	if seleccionada:
		color = estilo.color_texto
	if bool(opcion.get("deshabilitado", false)):
		color = estilo.color_deshabilitado

	if seleccionada:
		# Foco: hilo dorado de 1 px y diamante pequeño. Nunca relleno completo.
		var hilo_x := r.position.x - 11.0
		draw_line(Vector2(hilo_x, r.position.y + 5.0),
			Vector2(hilo_x, r.end.y - 5.0), estilo.color_oro, 1.0, true)
		ArteHUDScript.diamante(self, Vector2(hilo_x, r.get_center().y), 3.0,
			estilo.color_oro, estilo.color_oro_brillo)

	_texto(Rect2(r.position.x + 3.0, r.position.y, r.size.x - 3.0, r.size.y),
		str(opcion.get("texto", "")), estilo.tamano_cuerpo, color,
		HORIZONTAL_ALIGNMENT_LEFT)

	# Acción destructiva: un diamante de sangre mínimo a la derecha. Se usa el
	# rojo solo aquí; el acento de foco sigue siendo dorado.
	if bool(opcion.get("destructivo", false)):
		ArteHUDScript.diamante(self,
			Vector2(r.end.x - 5.0, r.get_center().y), 2.5,
			estilo.color_sangre, estilo.color_sangre.lightened(0.25))


func _texto(caja: Rect2, texto: String, tamano: int, color: Color,
		alineacion: int) -> void:
	var fuente := _fuente()
	var pos := Vector2(caja.position.x,
		caja.position.y + (caja.size.y + fuente.get_ascent(tamano)
			- fuente.get_descent(tamano)) * 0.5)
	if estilo.contorno > 0:
		draw_string_outline(fuente, pos, texto, alineacion,
			caja.size.x, tamano, estilo.contorno, estilo.color_contorno)
	draw_string(fuente, pos, texto, alineacion, caja.size.x, tamano, color)


## Cinzel con un engrosado sintético pequeño, cacheado. Evita negritas falsas
## grandes y mantiene la lectura a 15-26 px.
func _fuente() -> Font:
	if _fuente_texto != null:
		return _fuente_texto
	if estilo.engrosar_texto <= 0.0:
		_fuente_texto = estilo.fuente
	else:
		var variacion := FontVariation.new()
		variacion.base_font = estilo.fuente
		variacion.variation_embolden = estilo.engrosar_texto
		_fuente_texto = variacion
	return _fuente_texto


func _alto_linea(tamano: int) -> float:
	var fuente := _fuente()
	return fuente.get_ascent(tamano) + fuente.get_descent(tamano)


func _corchetes(caja: Rect2) -> void:
	var largo := 9.0
	var color := estilo.color_filo
	var x0 := caja.position.x
	var y0 := caja.position.y
	var x1 := caja.end.x
	var y1 := caja.end.y
	draw_line(Vector2(x0, y0 + largo), Vector2(x0, y0), color, 1.0, true)
	draw_line(Vector2(x0, y0), Vector2(x0 + largo, y0), color, 1.0, true)
	draw_line(Vector2(x1 - largo, y0), Vector2(x1, y0), color, 1.0, true)
	draw_line(Vector2(x1, y0), Vector2(x1, y0 + largo), color, 1.0, true)
	draw_line(Vector2(x0, y1 - largo), Vector2(x0, y1), color, 1.0, true)
	draw_line(Vector2(x0, y1), Vector2(x0 + largo, y1), color, 1.0, true)
	draw_line(Vector2(x1 - largo, y1), Vector2(x1, y1), color, 1.0, true)
	draw_line(Vector2(x1, y1), Vector2(x1, y1 - largo), color, 1.0, true)


func _remaches(caja: Rect2) -> void:
	# Tres remaches pequeños: dos arriba y uno abajo. Más sería disfraz.
	ArteHUDScript.remache(self, caja.position + Vector2(10, 10), 1.6,
		estilo.color_filo, estilo.color_oro_brillo)
	ArteHUDScript.remache(self,
		caja.position + Vector2(caja.size.x - 10, 10), 1.6,
		estilo.color_filo, estilo.color_oro_brillo)
	ArteHUDScript.remache(self,
		caja.position + Vector2(caja.size.x * 0.5, caja.size.y - 9), 1.6,
		estilo.color_filo, estilo.color_oro_brillo)
