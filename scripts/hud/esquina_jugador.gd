class_name EsquinaJugador
extends Control
## Esquina superior izquierda del HUD: medallón del avatar y un único bloque
## gótico con las barras de PS, magia y stamina directamente sobre el juego.
##
## Sin placa de piedra ni fondo de barra: hilos dorados, arquería fina y un
## medallón con trenzado celta y un único lauburu superior. La masa es mínima;
## el detalle, gótico. PS es la barra gruesa y lleva la cifra actual/máximo;
## magia y stamina van pegadas debajo, finas y sin números, compartiendo los
## hilos del bloque. La columna de atajos cuelga integrada bajo el medallón,
## unida por un pequeño enganche de oro. Solo escucha a `Estado` (`cambio` y
## `recurso_insuficiente`) y dibuja; si se borra, el juego sigue funcionando.

const BarraRecursoScript := preload("res://scripts/hud/barra_recurso.gd")
const EstiloBarraScript := preload("res://scripts/hud/estilo_barra.gd")
const ArteHUDScript := preload("res://scripts/hud/arte_hud.gd")
const AtajosScript := preload("res://scripts/hud/atajos.gd")

## PS es la barra más gruesa; magia y stamina, dos líneas finas.
const GROSOR_VIDA := 16
const GROSOR_FINO := 8

@export var posicion := Vector2(14, 12)
@export var tamano_avatar := 68
@export_group("Atajos")
## Monta la tira de equipamiento integrada bajo el medallón del avatar.
@export var mostrar_atajos := true
## Hueco entre el borde inferior del medallón y la tira de atajos.
@export var hueco_atajos := 24.0
@export_group("Barras")
## Hueco entre barras. A 0 (por defecto) las tres forman un bloque contiguo.
@export var separacion_barras := 0.0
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
var atajos

var _conectado := false
var _y_barra := 0.0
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
	cara.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cara.position = Vector2(7, 7)
	cara.size = Vector2(tamano_avatar - 14, tamano_avatar - 14)
	cara.material = _crear_material_avatar()
	add_child(cara)

	_y_barra = 0.0
	barra_vida = _crear_barra("PS", "estilo_ps",
		_color("color_ps", Color("#C41F28")), GROSOR_VIDA, true)
	barra_magia = _crear_barra("MAGIA", "estilo_magia",
		_color("color_magia", Color("#7B3FC4")), GROSOR_FINO, false)
	barra_stamina = _crear_barra("STAMINA", "estilo_stamina",
		_color("color_stamina", Color("#8FB53E")), GROSOR_FINO, false)
	# La stamina permanece siempre visible: llena, gastada o agotada.
	barra_stamina.ocultar_llena = false
	_centrar_barras()
	_montar_atajos()


## La columna de atajos es una pieza hija de la esquina: cuelga bajo el
## medallón, comparte el margen izquierdo y se oculta con el bloque al morir.
## El HUD la expone como `hud.atajos` para conservar la API existente.
func _montar_atajos() -> void:
	if not mostrar_atajos:
		return
	atajos = AtajosScript.new()
	atajos.name = "Atajos"
	atajos.configurar(estado)
	atajos.margen = Vector2(0.0, tamano_avatar + hueco_atajos)
	add_child(atajos)


## Crea una barra con el estilo del Inspector si existe; si no, con el color,
## el grosor y el largo configurados. Las barras del jugador no llevan fondo:
## se leen sobre el juego y solo PS escribe sus números a la derecha. Las tres
## apilan sus hilos: PS abre el bloque y cada barra cierra su borde inferior,
## de modo que cada unión comparte una sola línea dorada.
func _crear_barra(etiqueta: String, propiedad_estilo: String, color: Color,
		grosor: int, numeros: bool):
	var exportado = estado.get(propiedad_estilo) if estado else null
	var e = exportado if exportado is Resource else EstiloBarraScript.new()
	if not (exportado is Resource):
		e.color_relleno = color
		e.px_por_punto = _numero("px_por_punto", 1.6)
		e.largo_max = _numero("largo_max_barra", 420.0)
		e.grosor = grosor
		e.tamano_texto = 11
		e.engrosar_texto = 0.5
		e.mostrar_numeros = numeros
		e.numeros_fuera = true
		e.contorno_texto = 2
		e.mostrar_fondo = false
		e.usar_marco_metalico = false
		e.usar_adornos_finos = true
		e.usar_gema = false
		e.borde = 1
		e.color_borde = Color(0, 0, 0, 0)
		# Una sola línea por unión: el bloque se lee como una pieza.
		e.hilo_superior = numeros
		e.hilo_inferior = true
	var barra := BarraRecursoScript.new()
	barra.name = "Barra" + etiqueta.capitalize()
	barra.etiqueta = etiqueta
	barra.estilo = e
	barra.mostrar_numeros = numeros
	barra.position = Vector2(desplazamiento_x, _y_barra)
	_y_barra += float(e.grosor) + separacion_barras
	add_child(barra)
	return barra


## Centra el bloque de tres barras contra el medallón del avatar. La vida, más
## gruesa, manda; magia y stamina se apilan finas y pegadas debajo.
func _centrar_barras() -> void:
	var total := _y_barra - separacion_barras if barra_stamina != null else 0.0
	var y := maxf(2.0, roundf((tamano_avatar - total) * 0.5))
	for barra in [barra_vida, barra_magia, barra_stamina]:
		if barra == null:
			continue
		barra.position = Vector2(desplazamiento_x, y)
		y += float(barra.estilo.grosor) + separacion_barras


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
	# Un solo largo para las tres: el borde derecho queda alineado y el bloque
	# se lee como una pieza, aunque cada recurso crezca a distinto ritmo.
	var largo := maxf(barra_vida.largo_para(ps_max),
		maxf(barra_magia.largo_para(magia_max),
			barra_stamina.largo_para(stamina_max)))
	barra_vida.fijar(float(estado.get("ps")), ps_max, largo)
	barra_magia.fijar(float(estado.get("magia")), magia_max, largo)
	barra_stamina.fijar(float(estado.get("stamina")), stamina_max, largo)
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
	return preload("res://assets/ui/avatar_brute.png")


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
	for barra in [barra_vida, barra_magia, barra_stamina]:
		if barra != null:
			ancho_barra = maxf(ancho_barra,
				float(barra.size.x) + barra.ancho_extra_numeros())
	var alto_barras := 6.0
	if barra_stamina != null:
		alto_barras = barra_stamina.position.y + float(barra_stamina.size.y) + 4.0
	var alto := maxf(tamano_avatar + 14.0, alto_barras)
	# La columna de atajos alarga el panel por abajo; el avatar y las barras no
	# cambian de sitio. Se mide hasta el último cuadro, sin contar el relleno
	# transparente del Control.
	if atajos != null and atajos.ranuras.size() > 0:
		var ultima: Rect2 = atajos.rect_ranura(atajos.ranuras.size() - 1)
		alto = maxf(alto, float(atajos.position.y) + float(ultima.end.y) + 2.0)
	return Vector2(desplazamiento_x + ancho_barra + margen_panel * 2.0, alto)


## Largo común del bloque (las tres barras comparten borde derecho).
func _ancho_bloque() -> float:
	var ancho := 0.0
	for barra in [barra_vida, barra_magia, barra_stamina]:
		if barra != null:
			ancho = maxf(ancho, float(barra.size.x))
	return ancho


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var centro := Vector2(tamano_avatar * 0.5, tamano_avatar * 0.5 + 1.0)
	_dibujar_sombra_avatar(centro)
	_dibujar_marco_avatar(centro)
	_dibujar_bloque_gotico()
	_dibujar_enganche_atajos()


## Cadena corta del lauburu al borde superior del primer cuadro: sin la placa
## contenedora, el avatar y la columna se siguen leyendo como un colgante.
func _dibujar_enganche_atajos() -> void:
	if atajos == null or not atajos.visible or atajos.ranuras.size() <= 0:
		return
	var primera: Rect2 = atajos.rect_ranura(0)
	var x: float = float(atajos.position.x) + float(primera.position.x) \
		+ float(primera.size.x) * 0.5
	# Borde inferior del lauburu: centro + radio exterior + asiento + radio.
	var lauburu_y := float(tamano_avatar) + 18.0
	var y_fin: float = float(atajos.position.y) + float(primera.position.y)
	if y_fin <= lauburu_y:
		return
	draw_line(Vector2(x, lauburu_y), Vector2(x, y_fin),
		color_hierro_oscuro, 2.0, true)
	draw_line(Vector2(x, lauburu_y), Vector2(x, y_fin), color_oro, 1.0, true)
	ArteHUDScript.diamante(self, Vector2(x, y_fin - 1.0), 1.6,
		color_oro.darkened(0.35), color_oro_brillo)


## Sombra muy tenue solo bajo el retrato: las barras no llevan fondo.
func _dibujar_sombra_avatar(centro: Vector2) -> void:
	var radio := tamano_avatar * 0.5
	draw_circle(centro + Vector2(0, 1.5), radio + 3.0,
		Color(0.02, 0.02, 0.03, 0.30))
	draw_circle(centro, radio, Color(0.02, 0.02, 0.03, 0.35))


## Raíl y cresta que convierten las tres barras en una sola pieza gótica:
## un espinazo de hierro/oro en el arranque, gemas en las uniones y un pequeño
## gablete apuntado sobre PS. Masa mínima, fuera del centro de la pantalla.
func _dibujar_bloque_gotico() -> void:
	if barra_vida == null:
		return
	var raiz := desplazamiento_x - 4.0
	var arriba: float = barra_vida.position.y
	var abajo: float = arriba + float(barra_vida.size.y)
	if barra_stamina != null:
		abajo = barra_stamina.position.y + float(barra_stamina.size.y)
	# Espinazo: hierro oscuro con un hilo de oro, como una varilla forjada.
	draw_line(Vector2(raiz, arriba), Vector2(raiz, abajo),
		color_hierro_oscuro, 2.0, true)
	draw_line(Vector2(raiz + 1.0, arriba + 1.0),
		Vector2(raiz + 1.0, abajo - 1.0), color_oro, 1.0, true)
	# Gema en cada unión de barras: marca los tramos del bloque.
	if barra_magia != null:
		var y_union: float = barra_vida.position.y + float(barra_vida.size.y)
		ArteHUDScript.diamante(self, Vector2(raiz + 1.0, y_union), 1.7,
			color_oro.darkened(0.35), color_oro_brillo)
	if barra_stamina != null and barra_magia != null:
		var y_union: float = barra_magia.position.y + float(barra_magia.size.y)
		ArteHUDScript.diamante(self, Vector2(raiz + 1.0, y_union), 1.7,
			color_oro.darkened(0.35), color_oro_brillo)
	# Gablete sobre PS: dos vertientes y una gema en la cumbre.
	var centro_x := desplazamiento_x + roundf(_ancho_bloque() * 0.5)
	var cumbre := Vector2(centro_x, arriba - 6.0)
	draw_polyline(PackedVector2Array([
		Vector2(centro_x - 6.0, arriba - 1.0),
		cumbre,
		Vector2(centro_x + 6.0, arriba - 1.0),
	]), color_oro, 1.0, true)
	ArteHUDScript.diamante(self, cumbre + Vector2(0, -1.5), 2.0,
		color_oro.darkened(0.35), color_oro_brillo)


func _dibujar_marco_avatar(centro: Vector2) -> void:
	var radio := tamano_avatar * 0.5
	var exterior := radio + 3.0
	# Medallón mínimo: hierro base y corona de trenzado celta alrededor del
	# retrato. El tramado vive fuera de la máscara circular del retrato.
	draw_circle(centro, exterior, color_hierro_oscuro)
	draw_circle(centro, exterior - 1.5, color_hierro)
	ArteHUDScript.trenza_circular(self, centro, (exterior + radio - 6.0) * 0.5,
		2.1, 12, 96, color_hierro_oscuro, color_oro, color_oro_brillo, 1.15)
	# Filos exterior e interior que contienen el entramado.
	draw_arc(centro, exterior - 0.5, 0.0, TAU, 72, color_oro, 1.0, true)
	draw_arc(centro, radio - 5.5, 0.0, TAU, 72,
		Color(color_oro.r, color_oro.g, color_oro.b, 0.65), 1.0, true)
	# Receso interior: el retrato queda limpio dentro de su máscara circular.
	draw_circle(centro, radio - 6.0, color_hierro_oscuro)
	# Único lauburu: centro inferior del medallón, sin más florituras.
	ArteHUDScript.lauburu(self, centro + Vector2(0, exterior + 1.0), 13.0,
		color_hierro_oscuro, color_oro, color_oro_brillo)
