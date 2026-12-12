class_name PanelConfirmacion
extends PanelBase
## Modal de confirmación reutilizable, en el mismo estilo que la pausa.
##
## No decide qué hacer al confirmar: solo emite `confirmado` o `cancelado` y se
## cierra. El dueño (la pausa, un menú...) ejecuta la acción. Se abre encima de
## otro panel, así que no dibuja un segundo velo a pantalla completa.

signal confirmado
signal cancelado

@export_group("Textos")
## Texto de la opción destructiva. Lleva la marca de sangre.
@export var texto_confirmar := "Salir"
## Texto de la opción que vuelve atrás.
@export var texto_cancelar := "Cancelar"


func _init() -> void:
	titulo = "SALIR DEL JUEGO"
	mensaje = "Se cerrará la partida. ¿Seguro?"


func _ready() -> void:
	usar_velo = false
	refuerzo_fondo = 0.82
	opcion_elegida.connect(_al_elegir)
	super._ready()


func _opciones() -> Array:
	return [
		{"id": "salir", "texto": texto_confirmar, "destructivo": true},
		{"id": "cancelar", "texto": texto_cancelar},
	]


## Start no es un botón de la modal: se traga para que no llegue a la pausa de
## debajo. Esc sí pasa, porque también es `panel_cancelar` y debe cancelar.
func _input(event: InputEvent) -> void:
	if visible and InputMap.has_action("pausa") \
			and event.is_action_pressed("pausa") \
			and not event.is_action_pressed(ACCION_CANCELAR):
		get_viewport().set_input_as_handled()
		return
	super._input(event)


func _al_elegir(id: String) -> void:
	match id:
		"salir":
			confirmado.emit()
			cerrar()
		"cancelar":
			cancelado.emit()
			cerrar()


## Círculo/Esc/Retroceso vuelven atrás sin confirmar. La base llama aquí desde
## `panel_cancelar`; la señal se emite antes de cerrar.
func _cancelar() -> void:
	if not visible or en_transicion():
		return
	cancelado.emit()
	cerrar()
