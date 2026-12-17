extends Node
## Modo debug global (autoload `ModoDebug`, se alterna con F2).
##
## Es el interruptor compartido para las ayudas visuales de depuración: guarda
## si el modo está activo, alterna con F2 y avisa por `estado_cambiado`. Cada
## ayuda se suscribe a la señal, lee `activo` al crearse y se muestra u oculta
## sin tocar la lógica de combate, movimiento ni IA.
##
## Con el modo activo también permite seleccionar un personaje con clic
## izquierdo y ajustar en vivo el radio de su hurtbox (rueda del ratón,
## `[`/`]` o `-`/`+`; Mayús ×5). El cambio es solo de esa instancia: al editar
## se duplica su `DefinicionZona` para no pisar el `.tres` compartido.

signal estado_cambiado(activo: bool)
signal seleccion_cambiada(personaje: Node)
signal parametro_cambiado(personaje: Node)

const PANEL := preload("res://scripts/modo_debug_ui.gd")
## Caja de clic alrededor del cuerpo, relativa a los pies y a escala 1.
const ANCHO_CLIC := 36.0
const MARGEN_ARRIBA := 4.0
const MARGEN_ABAJO := 8.0
## Mismo achatamiento que el plano del suelo y las marcas de hurtbox.
const ISO_SUELO := 0.5
const RADIO_MIN := 0.0
const RADIO_MAX := 500.0
const PASO_RADIO := 1.0
const PASO_RADIO_RAPIDO := 5.0

## ¿Está activo el modo debug?
var activo := false
## Personaje seleccionado con el ratón (null = ninguno).
var seleccionado: Node2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := PANEL.new()
	panel.name = "DebugUI"
	add_child(panel)


func _process(_delta: float) -> void:
	if seleccionado != null and (not is_instance_valid(seleccionado) \
			or not seleccionado.is_inside_tree() or seleccionado.is_queued_for_deletion()):
		seleccionar(null)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _tecla(event) != KEY_F2:
		return
	alternar()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not activo:
		return
	if event is InputEventMouseButton:
		_atender_raton(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		_atender_tecla(event)


func _atender_raton(event: InputEventMouseButton) -> void:
	if not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			var punto := get_viewport().get_canvas_transform().affine_inverse() * event.position
			seleccionar(personaje_en(punto))
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_WHEEL_UP:
			if ajustar_radio_hurt(PASO_RADIO_RAPIDO if event.shift_pressed else PASO_RADIO):
				get_viewport().set_input_as_handled()
		MOUSE_BUTTON_WHEEL_DOWN:
			if ajustar_radio_hurt(-(PASO_RADIO_RAPIDO if event.shift_pressed else PASO_RADIO)):
				get_viewport().set_input_as_handled()


func _atender_tecla(event: InputEventKey) -> void:
	if seleccionado == null or not is_instance_valid(seleccionado):
		return
	var paso := PASO_RADIO_RAPIDO if event.shift_pressed else PASO_RADIO
	match _tecla(event):
		KEY_MINUS, KEY_KP_SUBTRACT, KEY_BRACKETLEFT:
			if ajustar_radio_hurt(-paso):
				get_viewport().set_input_as_handled()
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_BRACKETRIGHT:
			if ajustar_radio_hurt(paso):
				get_viewport().set_input_as_handled()


func _tecla(event: InputEventKey) -> Key:
	return event.keycode if event.keycode != KEY_NONE else event.physical_keycode


## Entra o sale del modo debug.
func alternar() -> void:
	activar(not activo)


## Fija el estado del modo debug y avisa a las ayudas visuales.
func activar(valor: bool) -> void:
	if valor == activo:
		return
	activo = valor
	estado_cambiado.emit(activo)
	if not activo:
		seleccionar(null)


## Selecciona un personaje (o ninguno con null) y avisa a las ayudas visuales.
func seleccionar(p: Node) -> void:
	if p != null and (not is_instance_valid(p) or not (p is Node2D) or not p.is_inside_tree()):
		p = null
	if p == seleccionado:
		return
	seleccionado = p
	seleccion_cambiada.emit(seleccionado)


## Personaje cuyo cuerpo o anillo de hurt contiene el punto de mundo `punto`.
func personaje_en(punto: Vector2) -> Node2D:
	var mejor: Node2D = null
	var mejor_dist := INF
	for nodo in get_tree().get_nodes_in_group("personajes"):
		if not (nodo is Node2D) or not is_instance_valid(nodo) or nodo.is_queued_for_deletion():
			continue
		if not nodo.is_inside_tree() or nodo.get("hurtbox") == null:
			continue
		if not _alcanzado_por_clic(nodo as Node2D, punto):
			continue
		var centro: Vector2 = nodo.global_position
		var dist := punto.distance_to(centro)
		if dist < mejor_dist:
			mejor_dist = dist
			mejor = nodo
	return mejor


func _alcanzado_por_clic(p: Node2D, punto: Vector2) -> bool:
	var f := _factor(p)
	var origen: Vector2 = p.global_position
	var caja := Rect2(
		origen + Vector2(-ANCHO_CLIC * 0.5, -Personaje.ESTATURA - MARGEN_ARRIBA) * f,
		Vector2(ANCHO_CLIC, Personaje.ESTATURA + MARGEN_ARRIBA + MARGEN_ABAJO) * f)
	if caja.has_point(punto):
		return true
	var h: Variant = p.get("hurtbox")
	if h == null or h.zona == null or h.zona.forma != DefinicionZona.Forma.CIRCULO:
		return false
	var centro := origen + Vector2(h.zona.desplazamiento.x * f,
		h.zona.desplazamiento.y * f * ISO_SUELO)
	var rx := maxf(h.zona.radio * f, 0.001)
	var ry := maxf(rx * ISO_SUELO, 0.001)
	var d := punto - centro
	return (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) <= 1.0


func _factor(p: Node) -> float:
	var fp: Variant = p.get("factor_perspectiva")
	if fp == null:
		return 1.0
	return maxf(float(fp), 0.05)


## Sube o baja el radio de hurt del personaje seleccionado en vivo.
func ajustar_radio_hurt(cantidad: float) -> bool:
	if seleccionado == null or not is_instance_valid(seleccionado):
		return false
	var h: Variant = seleccionado.get("hurtbox")
	if h == null or h.zona == null:
		return false
	var zona: DefinicionZona = h.zona
	if _zona_compartida(seleccionado, zona):
		zona = zona.duplicate()
		if zona == null:
			return false
		h.zona = zona
	var nuevo := clampf(zona.radio + cantidad, RADIO_MIN, RADIO_MAX)
	if is_equal_approx(nuevo, zona.radio):
		return false
	zona.radio = nuevo
	parametro_cambiado.emit(seleccionado)
	return true


## ¿La zona viene de la definición compartida (o de un .tres)? Entonces el
## primer cambio la duplica para que el ajuste sea solo del personaje elegido.
func _zona_compartida(p: Node, zona: DefinicionZona) -> bool:
	if zona.resource_path != "":
		return true
	var def: Variant = p.get("definicion")
	if def is DefinicionPersonaje and def.zona_cuerpo == zona:
		return true
	return false
