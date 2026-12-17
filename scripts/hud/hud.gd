class_name HUDJuego
extends Control
## Raíz del HUD de gameplay en espacio de pantalla.
##
## Cuelga del autoload `Estado` (CanvasLayer), pero no comparte su lógica: solo
## escucha señales y dibuja. Aquí se irán añadiendo las piezas del roadmap
## (jefe, avisos, diálogo y atenuador); la base es la esquina del jugador con
## la columna de atajos integrada bajo el avatar, la viñeta de daño y la
## pantalla de muerte.

const EsquinaJugadorScript := preload("res://scripts/hud/esquina_jugador.gd")
const AtenuadorScript := preload("res://scripts/hud/atenuador.gd")
const AvisoMuerteScript := preload("res://scripts/hud/aviso_muerte.gd")

var estado: Node
var esquina
var atajos
var atenuador
var aviso_muerte


## Se llama antes de añadir el nodo al árbol.
func configurar(e: Node) -> void:
	estado = e


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if estado == null:
		estado = get_parent()

	# La viñeta va detrás del HUD para no teñir las barras.
	atenuador = AtenuadorScript.new()
	atenuador.name = "Atenuador"
	add_child(atenuador)

	esquina = EsquinaJugadorScript.new()
	esquina.name = "EsquinaJugador"
	esquina.configurar(estado)
	add_child(esquina)
	# La tira vive dentro de la esquina, colgada del avatar. Se conserva la
	# referencia directa para que el resto del HUD y los tests no cambien.
	atajos = esquina.atajos

	aviso_muerte = AvisoMuerteScript.new()
	aviso_muerte.name = "AvisoMuerte"
	add_child(aviso_muerte)

	_conectar()
	_refrescar_estado()


func _conectar() -> void:
	if estado == null:
		return
	if estado.has_signal("cambio"):
		estado.cambio.connect(_refrescar_estado)
	if estado.has_signal("danado"):
		estado.danado.connect(_al_danado)


func _refrescar_estado() -> void:
	if estado == null or esquina == null:
		return
	var ps := float(estado.get("ps"))
	var ps_max := float(estado.get("ps_max"))
	var muerto := ps <= 0.0
	var pantalla: Variant = estado.get("mostrar_pantalla_muerte")
	var con_pantalla := true if pantalla == null else bool(pantalla)
	var muerte_visible := muerto and con_pantalla
	esquina.visible = not muerte_visible
	if atajos:
		atajos.visible = not muerte_visible
	aviso_muerte.mostrar(muerte_visible)
	atenuador.poner_vida_baja(not muerto and ps <= ps_max * 0.25)
	# Al morir se apaga también lo que vive en el espacio de mundo.
	get_tree().call_group("hud_mundo", "ocultar_por_muerte", muerte_visible)


func _al_danado(_cantidad: float) -> void:
	if atenuador:
		atenuador.pulso_dano()
