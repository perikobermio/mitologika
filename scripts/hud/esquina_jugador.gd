class_name EsquinaJugador
extends Control
## Esquina superior izquierda del HUD: marco gótico, avatar y barras de PS,
## magia y stamina.
##
## La ornamentación (piedra oscura, hierro, oro viejo, remaches, puntas y
## calavera) se dibuja de forma procedural. Solo escucha a `Estado` (`cambio` y
## `recurso_insuficiente`) y dibuja; si se borra, el juego sigue funcionando.

const BarraRecursoScript := preload("res://scripts/hud/barra_recurso.gd")
const EstiloBarraScript := preload("res://scripts/hud/estilo_barra.gd")
const ArteHUDScript := preload("res://scripts/hud/arte_hud.gd")

@export var posicion := Vector2(14, 12)
@export var tamano_avatar := 68
@export_group("Barras")
@export var separacion_barras := 8.0
@export var desplazamiento_x := 76.0
@export var margen_panel := 6.0
@export_group("Paleta gótica")
@export var color_piedra := Color("#171310")
@export var color_hierro := Color("#2B2724")
@export var color_hierro_oscuro := Color("#090807")
@export var color_hierro_claro := Color("#6B5E50")
@export var color_oro := Color("#A9833F")
@export var color_oro_brillo := Color("#E1C27A")

var estado: Node
var barra_vida
var barra_magia
var barra_stamina

var _conectado := false
var _indice_barra := 0
var _material_avatar: ShaderMaterial


## Se llama antes de añadir el nodo al árbol.
func configurar(e: Node) -> void:
	estado = e


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = posicion
	_montar()
	_conectar()
	_refrescar()
	resized.connect(queue_redraw)


func _montar() -> void:
	var cara := TextureRect.new()
	cara.name = "Retrato"
	cara.texture = _textura_avatar()
	cara.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cara.position = Vector2(7, 7)
	cara.size = Vector2(tamano_avatar - 14, tamano_avatar - 14)
	cara.material = _crear_material_avatar()
	add_child(cara)

	barra_vida = _crear_barra("PS", "estilo_ps", _color("color_ps", Color("#C41F28")))
	barra_magia = _crear_barra("MAGIA", "estilo_magia",
		_color("color_magia", Color("#7B3FC4")))
	barra_stamina = _crear_barra("STAMINA", "estilo_stamina",
		_color("color_stamina", Color("#8FB53E")))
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
		e.grosor = 20
		e.tamano_texto = 13
		e.mostrar_numeros = true
	var barra := BarraRecursoScript.new()
	barra.name = "Barra" + etiqueta.capitalize()
	barra.etiqueta = etiqueta
	barra.estilo = e
	barra.position = Vector2(desplazamiento_x,
		6.0 + _indice_barra * (float(e.grosor) + separacion_barras))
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
	size = _tamano_panel()
	queue_redraw()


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


func _crear_material_avatar() -> ShaderMaterial:
	if _material_avatar != null:
		return _material_avatar
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5);
	if (dot(p, p) > 0.25) {
		discard;
	}
	COLOR = texture(TEXTURE, UV) * COLOR;
}
"""
	_material_avatar = ShaderMaterial.new()
	_material_avatar.shader = shader
	return _material_avatar


func _tamano_panel() -> Vector2:
	var ancho_barra := 160.0
	if barra_vida != null:
		ancho_barra = float(barra_vida.size.x)
	var alto_barras := 6.0
	if barra_stamina != null:
		alto_barras = barra_stamina.position.y + float(barra_stamina.size.y) + 6.0
	var alto := maxf(tamano_avatar + 4.0, alto_barras)
	return Vector2(desplazamiento_x + ancho_barra + margen_panel * 2.0, alto)


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_dibujar_panel(Rect2(Vector2.ZERO, size))
	_dibujar_marco_avatar(Vector2(tamano_avatar * 0.5, tamano_avatar * 0.5 + 1.0))


func _dibujar_panel(caja: Rect2) -> void:
	var esquina := 5.0
	var poligono := PackedVector2Array([
		Vector2(esquina, 0), Vector2(caja.size.x - esquina, 0),
		Vector2(caja.size.x, esquina), Vector2(caja.size.x, caja.size.y - esquina),
		Vector2(caja.size.x - esquina, caja.size.y), Vector2(esquina, caja.size.y),
		Vector2(0, caja.size.y - esquina), Vector2(0, esquina),
	])
	draw_rect(caja.grow(3), Color(0, 0, 0, 0.5))
	draw_colored_polygon(poligono, color_piedra)
	draw_texture_rect(ArteHUDScript.textura_piedra(), caja, true,
		Color(1, 1, 1, 0.40))
	draw_texture_rect(ArteHUDScript.textura_hierro(), caja, true,
		Color(0.72, 0.64, 0.50, 0.08))
	draw_polyline(poligono, color_hierro_claro, 1.0, true)
	draw_polyline(_poligono_interior(caja, 2.0), color_oro, 1.0, true)
	# Remaches del panel.
	for p in [
		Vector2(5, 5), Vector2(caja.size.x - 5, 5),
		Vector2(5, caja.size.y - 5), Vector2(caja.size.x - 5, caja.size.y - 5),
		Vector2(caja.size.x * 0.5, 4), Vector2(caja.size.x * 0.5, caja.size.y - 4),
	]:
		ArteHUDScript.remache(self, p, 1.6, color_oro, color_oro_brillo)
	# Puntas decorativas en el borde derecho, lejos del centro de la pantalla.
	var x := caja.size.x
	for y in [caja.size.y * 0.28, caja.size.y * 0.72]:
		ArteHUDScript.punta(self, Vector2(x, y), Vector2(1, 0), 4.0, 3.0,
			color_hierro_oscuro)


func _dibujar_marco_avatar(centro: Vector2) -> void:
	var radio := tamano_avatar * 0.5
	draw_circle(centro, radio, color_hierro_oscuro)
	draw_circle(centro, radio - 2.0, color_hierro)
	draw_arc(centro, radio - 2.0, 0.0, TAU, 48, color_hierro_claro, 1.2, true)
	draw_arc(centro, radio - 5.0, 0.0, TAU, 48, color_oro, 1.1, true)
	draw_circle(centro, radio - 7.0, color_hierro_oscuro)
	# Puntas cardinales.
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		ArteHUDScript.punta(self, centro + dir * (radio - 1.0), dir, 6.0, 4.0,
			color_hierro_oscuro)
	# Remaches alrededor del aro.
	for i in 8:
		var a := TAU * float(i) / 8.0
		var p := centro + Vector2(cos(a), sin(a)) * (radio - 3.0)
		ArteHUDScript.remache(self, p, 1.35, color_oro, color_oro_brillo)
	# Pequeña calavera sobre el aro.
	ArteHUDScript.calavera(self, centro + Vector2(0, -radio - 3.0), 0.62,
		Color(0.78, 0.72, 0.58), Color(0.04, 0.03, 0.03),
		Color(0.95, 0.88, 0.68))


func _poligono_interior(caja: Rect2, margen: float) -> PackedVector2Array:
	var e := margen
	var w := caja.size.x
	var h := caja.size.y
	return PackedVector2Array([
		Vector2(e + 4, e), Vector2(w - e - 4, e), Vector2(w - e, e + 4),
		Vector2(w - e, h - e - 4), Vector2(w - e - 4, h - e),
		Vector2(e + 4, h - e), Vector2(e, h - e - 4), Vector2(e, e + 4),
	])
