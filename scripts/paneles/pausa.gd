class_name PanelPausa
extends PanelBase
## Panel de pausa del juego: velo, menú mínimo y dueño único de `paused`.
##
## Se abre con Start o Esc. La cruz/X activa la fila enfocada, el círculo
## cancela y «Reanudar» cierra. «Salir del juego» abre una modal de
## confirmación. Solo emite intenciones (`reanudar`, `salir`) y pausa/reanuda el
## árbol; no toca combate, HUD, IA ni escenas. La acción de pausa se registra
## aquí en runtime, sin añadir secciones a project.godot.

signal reanudar
signal salir

const ACCION_PAUSA := "pausa"
const ConfirmacionScript := preload("res://scripts/paneles/confirmacion.gd")

@export_group("Comportamiento")
## Si es false, confirmar la salida solo emite la señal y cierra los paneles.
## Lo usan los tests y, más adelante, un menú que quiera decidir el destino.
@export var salir_cierra_aplicacion := true

var _confirmacion: PanelConfirmacion


func _ready() -> void:
	accion_apertura = ACCION_PAUSA
	titulo = "PAUSA"
	_registrar_accion_pausa()
	opcion_elegida.connect(_al_elegir)
	super._ready()
	_crear_confirmacion()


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
	if _confirmacion:
		_confirmacion.cerrar_immediato()


func _al_cerrar() -> void:
	if _confirmacion:
		_confirmacion.cerrar_immediato()
	_limpiar_buffer_heroe()
	get_tree().paused = false


func _al_elegir(id: String) -> void:
	match id:
		"reanudar":
			reanudar.emit()
			cerrar()
		"salir":
			_abrir_confirmacion()


## «Salir del juego» no cierra directo: abre la modal y mantiene la pausa.
func _abrir_confirmacion() -> void:
	if _confirmacion == null:
		return
	_confirmacion.abrir()


## Círculo en la modal: vuelve a la pausa con el foco en Salir del juego.
func _al_cancelar_salida() -> void:
	seleccionar("salir")


## X en la modal: emite la intención de salir y despausa antes de cerrar.
func _al_confirmar_salida() -> void:
	salir.emit()
	get_tree().paused = false
	_limpiar_buffer_heroe()
	if _confirmacion:
		_confirmacion.cerrar_immediato()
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
	_preparar_accion(ACCION_PAUSA)
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_ESCAPE
	_agregar_evento(ACCION_PAUSA, tecla)
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	_agregar_evento(ACCION_PAUSA, start)


## La modal vive dentro de la pausa: comparte capa y proceso ALWAYS, y no
## dibuja un segundo velo. La pausa le pasa la entrada mientras esté abierta.
func _crear_confirmacion() -> void:
	_confirmacion = ConfirmacionScript.new()
	_confirmacion.name = "ConfirmacionSalida"
	_confirmacion.confirmado.connect(_al_confirmar_salida)
	_confirmacion.cancelado.connect(_al_cancelar_salida)
	add_child(_confirmacion)
	modal = _confirmacion
