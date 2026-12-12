class_name PanelPausa
extends PanelBase
## Panel de pausa del juego: velo, menú mínimo y dueño único de `paused`.
##
## Se abre con Start o Esc y se cierra de la misma forma, con «Reanudar» o con
## ui_cancel. Solo emite intenciones (`reanudar`, `salir`) y pausa/reanuda el
## árbol; no toca combate, HUD, IA ni escenas. La acción de entrada se registra
## aquí en runtime, sin añadir secciones a project.godot.

signal reanudar
signal salir

const ACCION_PAUSA := "pausa"

@export_group("Comportamiento")
## Si es false, «Salir» solo emite la señal y cierra el panel. Lo usan los
## tests y, más adelante, un menú que quiera decidir el destino de la salida.
@export var salir_cierra_aplicacion := true


func _ready() -> void:
	accion_apertura = ACCION_PAUSA
	titulo = "PAUSA"
	_registrar_accion_pausa()
	opcion_elegida.connect(_al_elegir)
	super._ready()


func _opciones() -> Array:
	return [
		{"id": "reanudar", "texto": "Reanudar"},
		{"id": "salir", "texto": "Salir del juego", "destructivo": true},
	]


## Con el héroe muerto la pantalla de muerte manda: no se abre la pausa.
func _puede_abrir() -> bool:
	return not _heroe_muerto()


func _al_abrir() -> void:
	get_tree().paused = true
	_limpiar_buffer_heroe()


func _al_cerrar() -> void:
	_limpiar_buffer_heroe()
	get_tree().paused = false


func _al_elegir(id: String) -> void:
	match id:
		"reanudar":
			reanudar.emit()
			cerrar()
		"salir":
			salir.emit()
			_preparar_salida()


func _preparar_salida() -> void:
	# Al salir de la aplicación nunca se deja el árbol detenido.
	get_tree().paused = false
	_limpiar_buffer_heroe()
	if salir_cierra_aplicacion:
		get_tree().quit()
	else:
		cerrar()


func _heroe_muerto() -> bool:
	var estado := get_node_or_null("/root/Estado")
	if estado == null:
		return false
	return float(estado.get("ps")) <= 0.0


## Las pulsaciones en buffer no deben sobrevivir a la pausa: al volver no se
## dispara un ataque o una voltereta que se hubiera quedado pendiente.
func _limpiar_buffer_heroe() -> void:
	for nodo in get_tree().get_nodes_in_group("heroe"):
		_limpiar_buffer_de(nodo)


func _limpiar_buffer_de(nodo: Node) -> void:
	for propiedad in nodo.get_property_list():
		if propiedad.name != "buffer":
			continue
		var buffer = nodo.get("buffer")
		if buffer != null and buffer.has_method("limpiar"):
			buffer.limpiar()
		return


## Registra Start/Esc como acción de pausa sin duplicar eventos si el héroe u
## otra escena ya la hubieran creado.
func _registrar_accion_pausa() -> void:
	if not InputMap.has_action(ACCION_PAUSA):
		InputMap.add_action(ACCION_PAUSA, 0.2)
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_ESCAPE
	_agregar_evento(ACCION_PAUSA, tecla)
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	_agregar_evento(ACCION_PAUSA, start)


func _agregar_evento(nombre: String, ev: InputEvent) -> void:
	for existente in InputMap.action_get_events(nombre):
		if existente.is_match(ev, true):
			return
	InputMap.action_add_event(nombre, ev)
