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
const LogoScript := preload("res://scripts/paneles/logo.gd")

@export_group("Comportamiento")
## Si es false, confirmar la salida solo emite la señal y cierra los paneles.
## Lo usan los tests y, más adelante, un menú que quiera decidir el destino.
@export var salir_cierra_aplicacion := true

var _confirmacion: PanelConfirmacion
var _logo: LogoMitologika
var _despausa_pendiente := false
var _despausa_espera := 0
var _despausa_flush := false


func _ready() -> void:
	accion_apertura = ACCION_PAUSA
	titulo = "PAUSA"
	_registrar_accion_pausa()
	opcion_elegida.connect(_al_elegir)
	_crear_logo()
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
	_cancelar_despausa()
	get_tree().paused = true
	_limpiar_buffer_heroe()
	if _logo:
		_logo.visible = true
	if _confirmacion:
		_confirmacion.cerrar_immediato()
	queue_redraw()


func _al_cerrar() -> void:
	if _confirmacion:
		_confirmacion.cerrar_immediato()
	if _logo:
		_logo.visible = true
	_limpiar_buffer_heroe()
	_programar_despausa()


## X/Espacio aceptan en el panel y también son el ataque del héroe. Despausar
## dentro de `_input` haría que `is_action_just_pressed("atacar")` siguiera
## siendo true en ese frame. Se deja pasar un frame completo con el árbol aún
## detenido (el panel es PROCESS_MODE_ALWAYS) y se limpia el buffer antes y
## después de reanudar.
func _programar_despausa() -> void:
	_despausa_pendiente = true
	# Tres ticks de `_process`: da margen a que el evento compartido termine de
	# procesarse antes de quitar la pausa.
	_despausa_espera = 3
	_despausa_flush = false


func _process(_delta: float) -> void:
	if not _despausa_pendiente:
		return
	if not _despausa_flush:
		# Procesa una vez los eventos que quedaran encolados con el árbol
		# detenido. El panel ya está en transición y los ignora.
		Input.flush_buffered_events()
		_despausa_flush = true
		_despausa_espera = 2
		return
	# No reanudar mientras la pulsación compartida siga viva (recién pulsada o
	# mantenida): el héroe la leería como ataque en su primer frame. Se espera a
	# que el botón se libere; un toque normal solo añade unos milisegundos.
	if InputMap.has_action("atacar") \
			and (Input.is_action_just_pressed("atacar")
				or Input.is_action_pressed("atacar")):
		_despausa_espera = 1
		return
	_despausa_espera -= 1
	if _despausa_espera > 0:
		return
	_despausa_pendiente = false
	_despausar_ahora()


func _despausar_ahora() -> void:
	if not is_inside_tree() or _objetivo_alfa > 0.0:
		return
	var arbol := get_tree()
	if arbol == null:
		return
	_limpiar_buffer_heroe()
	arbol.paused = false
	_limpiar_buffer_heroe()


func _cancelar_despausa() -> void:
	_despausa_pendiente = false
	_despausa_espera = 0
	_despausa_flush = false


func despausa_pendiente() -> bool:
	return _despausa_pendiente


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
	if _logo:
		_logo.visible = false
	_confirmacion.abrir()
	queue_redraw()


## Círculo en la modal: vuelve a la pausa con el foco en Salir del juego.
func _al_cancelar_salida() -> void:
	seleccionar("salir")


## La modal terminó de cerrarse: la pausa vuelve a mostrar su marco y logo.
func _al_cerrar_confirmacion() -> void:
	if _logo:
		_logo.visible = true
	queue_redraw()


## X en la modal: emite la intención de salir y despausa antes de cerrar.
func _al_confirmar_salida() -> void:
	salir.emit()
	if _confirmacion:
		_confirmacion.cerrar_immediato()
	if salir_cierra_aplicacion:
		# Salir de la aplicación no tiene frame de gameplay: no hace falta
		# esperar al frame de margen.
		_cancelar_despausa()
		_limpiar_buffer_heroe()
		get_tree().paused = false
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
	_confirmacion.cerrado.connect(_al_cerrar_confirmacion)
	add_child(_confirmacion)
	modal = _confirmacion


## Wordmark propio como cabecera opcional de PanelBase. Comparte los tokens
## del panel y queda por encima del título, sin capturar ratón.
func _crear_logo() -> void:
	_logo = LogoScript.new()
	_logo.name = "Logo"
	_logo.estilo = estilo
	add_child(_logo)
	cabecera = _logo
