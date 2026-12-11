class_name EsquinaJugador
extends Control
## Esquina superior izquierda del HUD: avatar y barras de PS, magia y stamina.
##
## Solo escucha a `Estado` (`cambio` y `recurso_insuficiente`) y dibuja. Si se
## borra esta escena, el juego sigue funcionando.

const BarraRecursoScript := preload("res://scripts/hud/barra_recurso.gd")
const EstiloBarraScript := preload("res://scripts/hud/estilo_barra.gd")

@export var posicion := Vector2(14, 12)
@export var tamano_avatar := 68
@export_group("Barras")
@export var separacion_barras := 8.0
@export var desplazamiento_x := 76.0

var estado: Node
var barra_vida
var barra_magia
var barra_stamina

var _conectado := false
var _indice_barra := 0


## Se llama antes de añadir el nodo al árbol.
func configurar(e: Node) -> void:
	estado = e


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = posicion
	_montar()
	_conectar()
	_refrescar()


func _montar() -> void:
	var marco := Panel.new()
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.size = Vector2(tamano_avatar, tamano_avatar)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.06, 0.07, 0.1, 0.85)
	caja.border_color = Color(0.72, 0.66, 0.52)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(6)
	marco.add_theme_stylebox_override("panel", caja)
	add_child(marco)

	var cara := TextureRect.new()
	cara.texture = _textura_avatar()
	cara.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cara.position = Vector2(4, 4)
	cara.size = Vector2(tamano_avatar - 8, tamano_avatar - 8)
	marco.add_child(cara)

	barra_vida = _crear_barra("PS", "estilo_ps", _color("color_ps", Color("#DB292E")))
	barra_magia = _crear_barra("MAGIA", "estilo_magia",
		_color("color_magia", Color("#26D9D1")))
	barra_stamina = _crear_barra("STAMINA", "estilo_stamina",
		_color("color_stamina", Color("#B8DB2E")))
	barra_stamina.ocultar_llena = true


## Crea una barra con el estilo del Inspector si existe; si no, con el color
## y el largo configurados en Estado.
func _crear_barra(etiqueta: String, propiedad_estilo: String, color: Color):
	var exportado = estado.get(propiedad_estilo) if estado else null
	var e = exportado if exportado is Resource else EstiloBarraScript.new()
	if not (exportado is Resource):
		e.color_relleno = color
		e.px_por_punto = _numero("px_por_punto", 1.6)
		e.largo_max = _numero("largo_max_barra", 420.0)
		# Con números activos hace falta un poco más de alto para el texto.
		e.grosor = 14
		e.tamano_texto = 11
		e.mostrar_numeros = true
	var barra := BarraRecursoScript.new()
	barra.name = "Barra" + etiqueta.capitalize()
	barra.etiqueta = etiqueta
	barra.estilo = e
	barra.position = Vector2(desplazamiento_x,
		4.0 + _indice_barra * (float(e.grosor) + separacion_barras))
	_indice_barra += 1
	add_child(barra)
	return barra


func _conectar() -> void:
	if _conectado or estado == null:
		return
	if estado.has_signal("cambio"):
		estado.cambio.connect(_refrescar)
	if estado.has_signal("recurso_insuficiente"):
		estado.recurso_insuficiente.connect(_al_recurso_insuficiente)
	_conectado = true


func _refrescar() -> void:
	if estado == null or barra_vida == null:
		return
	var ps_max: float = float(estado.get("ps_max"))
	var magia_max: float = float(estado.get("magia_max"))
	var stamina_max: float = float(estado.get("stamina_max"))
	barra_vida.fijar(float(estado.get("ps")), ps_max, barra_vida.largo_para(ps_max))
	barra_magia.fijar(float(estado.get("magia")), magia_max,
		barra_magia.largo_para(magia_max))
	barra_stamina.fijar(float(estado.get("stamina")), stamina_max,
		barra_stamina.largo_para(stamina_max))
	barra_stamina.agotada = float(estado.get("stamina")) <= 0.01


func _al_recurso_insuficiente(tipo: String) -> void:
	if tipo == "magia" and barra_magia:
		barra_magia.avisar()
	elif tipo == "stamina" and barra_stamina:
		barra_stamina.avisar()


func _textura_avatar() -> Texture2D:
	var textura = estado.get("avatar") if estado else null
	if textura is Texture2D:
		return textura
	return preload("res://assets/ui/avatar_abade.png")


func _color(propiedad: String, respaldo: Color) -> Color:
	var valor = estado.get(propiedad) if estado else null
	return valor if valor is Color else respaldo


func _numero(propiedad: String, respaldo: float) -> float:
	var valor = estado.get(propiedad) if estado else null
	return float(valor) if valor != null else respaldo
