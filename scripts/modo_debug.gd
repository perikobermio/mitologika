extends Node
## Modo debug global (autoload `ModoDebug`, se alterna con F2).
##
## Es el interruptor compartido para las ayudas visuales de depuración: guarda
## si el modo está activo, alterna con F2 y avisa por `estado_cambiado`. Cada
## ayuda se suscribe a la señal, lee `activo` al crearse y se muestra u oculta
## sin tocar la lógica de combate, movimiento ni IA.
##
## Con el modo activo se selecciona un personaje con clic izquierdo (o clic en
## vacío para deseleccionar), se elige uno de sus ataques con clic en la lista
## del panel o con Q/E, y se editan en vivo sus parámetros (radio de hit,
## tiempos, daño, zona, clip, ajustes generales, esquivas...). Al elegir un
## ataque queda fijado (`ataque_fijado`): su zona se ve siempre como vista
## previa y un sparring estático ejecuta siempre ese ataque. ↑/↓ recorre las
## filas, ←/→ ajusta el valor (Mayús ×10), Enter lo restaura y la rueda,
## `[`/`]` o `-`/`+` ajustan la fila elegida (Mayús ×5). Sustituye al antiguo
## panel F3.

signal estado_cambiado(activo: bool)
signal seleccion_cambiada(personaje: Node)
signal ataque_cambiado(ataque: DefinicionAtaque)
signal fila_cambiada(indice: int)
signal parametro_cambiado(personaje: Node, clave: String)

const PANEL := preload("res://scripts/modo_debug_ui.gd")
const EDITOR := preload("res://scripts/editor_debug.gd")
## Caja de clic alrededor del cuerpo, relativa a los pies y a escala 1.
const ANCHO_CLIC := 36.0
const MARGEN_ARRIBA := 4.0
const MARGEN_ABAJO := 8.0
## Multiplicadores de Mayús para los dos modos de ajuste.
const FACTOR_RAPIDO_FLECHA := 10.0
const FACTOR_RAPIDO_RUEDA := 5.0

## ¿Está activo el modo debug?
var activo := false
## Personaje seleccionado con el ratón (null = ninguno). Puede ser un
## personaje 2D (`Personaje`) o uno 3D (`HeroeValle`/`Objetivo3D`).
var seleccionado: Node
## ¿El jugador eligió explícitamente un ataque del personaje seleccionado?
## Se activa al pulsar/clicar un ataque (no al elegir solo el personaje). Con
## él, la zona del ataque queda siempre visible y el sparring estático ejecuta
## siempre ese ataque.
var ataque_fijado := false
## Fila elegida dentro de las filas editables del personaje.
var fila_actual := 0
var _editor
var _ui


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_editor = EDITOR.new()
	_editor.configurar(null)
	_ui = PANEL.new()
	_ui.name = "DebugUI"
	_ui.configurar(self)
	add_child(_ui)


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
			if _ui != null and _ui.contiene(event.position):
				var accion: Dictionary = _ui.accion_en(event.position)
				match String(accion.get("tipo", "")):
					"ataque":
						seleccionar_ataque_indice(int(accion.get("indice", 0)))
					"fila":
						seleccionar_fila(int(accion.get("indice", 0)))
				get_viewport().set_input_as_handled()
				return
			seleccionar(_personaje_bajo_pantalla(event.position))
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_WHEEL_UP:
			var mult := FACTOR_RAPIDO_RUEDA if event.shift_pressed else 1.0
			if cambiar_valor_actual(1.0, mult):
				get_viewport().set_input_as_handled()
		MOUSE_BUTTON_WHEEL_DOWN:
			var mult := FACTOR_RAPIDO_RUEDA if event.shift_pressed else 1.0
			if cambiar_valor_actual(-1.0, mult):
				get_viewport().set_input_as_handled()


func _atender_tecla(event: InputEventKey) -> void:
	if seleccionado == null or not is_instance_valid(seleccionado):
		return
	var paso := FACTOR_RAPIDO_FLECHA if event.shift_pressed else 1.0
	var paso_rueda := FACTOR_RAPIDO_RUEDA if event.shift_pressed else 1.0
	var consumida := true
	match _tecla(event):
		KEY_UP:
			mover_fila(-1)
		KEY_DOWN:
			mover_fila(1)
		KEY_LEFT:
			cambiar_valor_actual(-1.0, paso)
		KEY_RIGHT:
			cambiar_valor_actual(1.0, paso)
		KEY_ENTER, KEY_KP_ENTER:
			restaurar_fila_actual()
		KEY_Q, KEY_PAGEUP:
			cambiar_ataque(-1)
		KEY_E, KEY_PAGEDOWN:
			cambiar_ataque(1)
		KEY_MINUS, KEY_KP_SUBTRACT, KEY_BRACKETLEFT:
			cambiar_valor_actual(-1.0, paso_rueda)
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_BRACKETRIGHT:
			cambiar_valor_actual(1.0, paso_rueda)
		_:
			consumida = false
	if consumida:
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


## Selecciona un personaje (o ninguno con null) y monta sus parámetros.
func seleccionar(p: Node) -> void:
	if p != null and (not is_instance_valid(p) or not (p is Node2D or p is Node3D) \
			or not p.is_inside_tree()):
		p = null
	if p == seleccionado:
		return
	seleccionado = p
	ataque_fijado = false
	if _editor != null:
		_editor.configurar(seleccionado)
	fila_actual = 0
	seleccion_cambiada.emit(seleccionado)
	ataque_cambiado.emit(ataque_actual())
	fila_cambiada.emit(fila_actual)


## Ataques del personaje seleccionado.
func ataques_personaje() -> Array:
	return _editor.ataques if _editor != null else []


## Relee el personaje seleccionado y sus ataques tras recargar una definición.
func refrescar_definicion() -> void:
	if _editor == null:
		return
	_editor.recargar()
	ataque_cambiado.emit(ataque_actual())
	fila_cambiada.emit(fila_actual)


## Ataque elegido del personaje seleccionado (null si no tiene).
func ataque_actual() -> DefinicionAtaque:
	return _editor.ataque_actual() if _editor != null else null


## Índice del ataque elegido (-1 si no hay).
func indice_ataque() -> int:
	return _editor.indice_ataque if _editor != null else -1


## Filas editables actuales.
func filas_parametros() -> Array:
	return _editor.filas if _editor != null else []


## Texto visible del valor de una fila.
func texto_fila(fila: Dictionary) -> String:
	return _editor.texto_valor_fila(fila) if _editor != null else ""


## Cambia el ataque elegido por índice modular; enfoca su `zona.radio` y lo fija
## como ataque explícito del personaje seleccionado.
func seleccionar_ataque_indice(indice: int) -> void:
	if _editor == null or _editor.ataques.is_empty():
		return
	var cambio: bool = _editor.seleccionar_ataque_indice(indice)
	ataque_fijado = true
	fila_actual = _editor.indice_clave("zona.radio")
	if fila_actual < 0:
		fila_actual = 0
	if cambio:
		ataque_cambiado.emit(ataque_actual())
	fila_cambiada.emit(fila_actual)


## Pasa al ataque anterior o siguiente del personaje seleccionado.
func cambiar_ataque(delta: int) -> void:
	if _editor == null or _editor.ataques.is_empty():
		return
	var total: int = _editor.ataques.size()
	seleccionar_ataque_indice(wrapi(_editor.indice_ataque + delta, 0, total))


## Recorre las filas editables en ciclo.
func mover_fila(delta: int) -> void:
	if _editor == null or _editor.filas.is_empty():
		return
	fila_actual = wrapi(fila_actual + delta, 0, _editor.filas.size())
	fila_cambiada.emit(fila_actual)


## Elige una fila por su índice (la usa el clic en el panel).
func seleccionar_fila(indice: int) -> void:
	if _editor == null or _editor.filas.is_empty():
		return
	fila_actual = clampi(indice, 0, _editor.filas.size() - 1)
	fila_cambiada.emit(fila_actual)


## Ajusta la fila elegida: `direccion` ±1 por `multiplicador` de su paso.
func cambiar_valor_actual(direccion: float, multiplicador := 1.0) -> bool:
	if _editor == null or _editor.filas.is_empty():
		return false
	fila_actual = clampi(fila_actual, 0, _editor.filas.size() - 1)
	var fila: Dictionary = _editor.filas[fila_actual]
	if not _editor.cambiar_fila(fila_actual, direccion * multiplicador):
		return false
	parametro_cambiado.emit(seleccionado, String(fila.get("clave", "")))
	return true


## Devuelve la fila elegida a su valor original.
func restaurar_fila_actual() -> bool:
	if _editor == null or _editor.filas.is_empty():
		return false
	fila_actual = clampi(fila_actual, 0, _editor.filas.size() - 1)
	var fila: Dictionary = _editor.filas[fila_actual]
	if not _editor.restaurar_fila(fila_actual):
		return false
	parametro_cambiado.emit(seleccionado, String(fila.get("clave", "")))
	return true


## Compatibilidad: ajusta el radio de hurt de la instancia seleccionada.
func ajustar_radio_hurt(cantidad: float) -> bool:
	if _editor == null:
		return false
	var i: int = _editor.indice_clave("hurt.radio")
	if i < 0 or not _editor.cambiar_fila(i, cantidad):
		return false
	parametro_cambiado.emit(seleccionado, "hurt.radio")
	return true


## Personaje bajo un punto de pantalla: raycast 3D si la escena tiene cámara
## 3D y personajes 3D; en las escenas 2D mantiene la selección por mundo 2D.
func _personaje_bajo_pantalla(pos: Vector2) -> Node:
	var cam3 := get_viewport().get_camera_3d()
	if cam3 != null and (not get_tree().get_nodes_in_group("heroe_3d").is_empty() \
			or not get_tree().get_nodes_in_group("enemigos_3d").is_empty()):
		return personaje_3d_en(pos)
	var punto := get_viewport().get_canvas_transform().affine_inverse() * pos
	return personaje_en(punto)


## Personaje 3D bajo un punto de pantalla, mediante rayo de la cámara.
func personaje_3d_en(pos: Vector2) -> Node:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var origen := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var consulta := PhysicsRayQueryParameters3D.create(
		origen, origen + dir * 500.0, 6)
	consulta.collide_with_areas = false
	var espacio := get_viewport().world_3d.direct_space_state
	if espacio == null:
		return null
	var golpe := espacio.intersect_ray(consulta)
	if golpe.is_empty():
		return null
	var actual := golpe.get("collider") as Node
	while actual != null:
		if actual is Node3D and actual.is_inside_tree() \
				and (actual.is_in_group("heroe_3d") or actual.is_in_group("enemigos_3d")) \
				and (actual as Node3D).visible:
			return actual
		actual = actual.get_parent()
	return null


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
	var centro: Vector2 = origen + ControladorMovimiento.suelo_a_pantalla(
		h.zona.desplazamiento * f)
	var rx: float = maxf(float(h.zona.radio) * f, 0.001)
	var ry: float = maxf(rx * ControladorMovimiento.ISO, 0.001)
	var d := punto - centro
	return (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) <= 1.0


func _factor(p: Node) -> float:
	var fp: Variant = p.get("factor_perspectiva")
	if fp == null:
		return 1.0
	return maxf(float(fp), 0.05) * Personaje.factor_escala_nodo(p)
