class_name Atajos
extends Control
## Columna superior izquierda con el equipamiento seleccionado: arma, magia y
## objeto rápido, apilados en vertical. Es una capa de presentación: no decide
## selección ni combate.
##
## Vive integrada en `EsquinaJugador`, colgando justo debajo del medallón del
## avatar para leerse como una sola pieza; también puede montarse suelta. Los
## iconos se dibujan de forma procedural con `ArteHUD`; las etiquetas usan
## Cinzel en mayúsculas. La ranura activa se resalta en oro y las demás quedan
## legibles pero atenuadas. Si se borra esta pieza, el juego sigue funcionando.

const ArteHUDScript := preload("res://scripts/hud/arte_hud.gd")
const FUENTE_CINZEL := preload("res://assets/ui/fonts/Cinzel.ttf")

@export_group("Colocación")
## Desplazamiento desde la esquina superior izquierda de su contenedor. El HUD
## lo ajusta para colgarlo bajo el medallón del avatar.
@export var margen := Vector2(18, 18)
## Tamaño de cada ranura antes de aplicar `escala`. La columna es compacta:
## icono, etiqueta y coste caben en este cuadrado.
@export var tamano_ranura := Vector2(46, 46)
@export var separacion := 6.0
@export_range(0.5, 3.0, 0.05) var escala := 1.0
## Ranura resaltada en oro. Las tres están equipadas; solo una es la activa.
@export var indice_activo := 0
@export_range(0.2, 1.0, 0.05) var opacidad_inactiva := 0.72
## Muestra el coste de lanzar la magia si `Estado` lo expone.
@export var mostrar_coste_magia := true

@export_group("Paleta gótica")
## Relleno interior de cada cuadro: negro casi opaco para que icono y etiqueta
## se lean sobre cualquier fondo del juego.
@export var color_relleno := Color(0.02, 0.02, 0.02, 0.92)
@export var color_hierro := Color("#2B2724")
@export var color_hierro_oscuro := Color("#090807")
@export var color_hierro_claro := Color("#6B5E50")
@export var color_oro := Color("#A9833F")
@export var color_oro_brillo := Color("#E1C27A")
@export var color_texto := Color("#F0DEC0")
@export var color_texto_tenue := Color("#CFC3A6")
@export var color_acero := Color("#9AA3AA")
@export var color_acero_brillo := Color("#D7DEE2")
@export var color_mango := Color("#6B4A2F")
@export var color_rayo := Color("#7B3FC4")
@export var color_rayo_brillo := Color("#D0A7FF")
@export var color_vidrio := Color("#33423F")
@export var color_pocion := Color("#A94A3A")
@export var color_corcho := Color("#8A6A3A")

var estado: Node
var ranuras := [
	{"tipo": "hacha", "etiqueta": "HACHA", "equipada": true, "activa": true},
	{"tipo": "rayo", "etiqueta": "RAYO", "equipada": true, "activa": false},
	{"tipo": "pocion", "etiqueta": "POCIÓN", "equipada": true, "activa": false},
]
var coste_magia := 0.0

var _conectado := false
var _fuente: FontVariation


## Se llama antes de añadir el nodo al árbol.
func configurar(e: Node) -> void:
	estado = e
	if is_inside_tree():
		_conectar()
		_leer_coste()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	_actualizar_layout()
	_actualizar_ranuras()
	_conectar()
	_leer_coste()
	queue_redraw()


## Recalcula el ancho/alto de la columna y la ancla a la esquina superior
## izquierda de su contenedor. `margen` decide dónde cuelga (bajo el avatar en
## el HUD).
func _actualizar_layout() -> void:
	var n := maxi(ranuras.size(), 1)
	var ancho := (tamano_ranura.x + 18.0) * escala
	var alto_slots := float(n) * tamano_ranura.y \
		+ float(maxi(n - 1, 0)) * separacion
	var alto := (alto_slots + 8.0) * escala
	offset_left = margen.x
	offset_top = margen.y
	offset_right = margen.x + ancho
	offset_bottom = margen.y + alto


## Rectángulo local de una ranura dentro de la columna. Lo usa el dibujo y lo
## consultan los tests para verificar la disposición vertical.
func rect_ranura(indice: int) -> Rect2:
	var x := 9.0 * escala
	var y := 4.0 * escala \
		+ float(indice) * (tamano_ranura.y + separacion) * escala
	return Rect2(x, y, tamano_ranura.x * escala, tamano_ranura.y * escala)


func _actualizar_ranuras() -> void:
	var maximo := maxi(ranuras.size() - 1, 0)
	var activo := clampi(indice_activo, 0, maximo)
	for i in ranuras.size():
		ranuras[i]["activa"] = i == activo


func _conectar() -> void:
	if _conectado or estado == null:
		return
	if estado.has_signal("cambio"):
		estado.cambio.connect(_al_cambio)
	_conectado = true


func _al_cambio() -> void:
	_leer_coste()


## Lee el coste del rayo sin tocar la lógica: si no hay `Estado`, queda a 0 y
## la ranura simplemente no muestra cifra.
func _leer_coste() -> void:
	var nuevo := 0.0
	if estado != null:
		var valor = estado.get("coste_rayo")
		if valor != null:
			nuevo = float(valor)
	if not is_equal_approx(nuevo, coste_magia):
		coste_magia = nuevo
		queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	# Sin placa contenedora: cada ranura es solo su cuadro con relleno propio.
	for i in ranuras.size():
		_dibujar_ranura(rect_ranura(i), ranuras[i], i)


## La pieza no pinta placa ni marco exterior detrás de la columna.
func usa_placa_contenedora() -> bool:
	return false


## Cada ranura lleva su propio relleno negro, pero la columna no tiene placa.
func rellena_ranuras() -> bool:
	return true


func rellena_ranura(indice: int) -> bool:
	return indice >= 0 and indice < ranuras.size()


## El selector dorado solo señala la ranura marcada por `indice_activo`.
func tiene_indicador(indice: int) -> bool:
	return indice == indice_activo


## Zona local que ocupa el selector de una ranura. Lo usa el dibujo y lo
## consultan los tests para comprobar que cabe en el Control.
func rect_indicador(indice: int) -> Rect2:
	var ranura := rect_ranura(indice)
	var ancho := 7.0 * escala
	var alto := 13.0 * escala
	return Rect2(ranura.position.x - 1.0 * escala - ancho,
		ranura.position.y + (ranura.size.y - alto) * 0.5, ancho, alto)


func _dibujar_ranura(rect: Rect2, ranura: Dictionary, indice: int) -> void:
	var activa := bool(ranura.get("activa", false))
	var alfa := 1.0 if activa else opacidad_inactiva
	var pol := _poligono_chaflan(rect, 4.0 * escala)
	draw_colored_polygon(pol, color_relleno)
	var cerrado := pol.duplicate()
	cerrado.append(pol[0])
	var borde := color_oro if activa else _con_alfa(color_hierro_claro, 0.80)
	draw_polyline(cerrado, borde, 1.2 if activa else 1.0, true)
	if activa:
		# Marca lateral de la ranura activa, dentro del cuadro.
		draw_rect(Rect2(rect.position.x + 1.0 * escala,
			rect.position.y + 6.0 * escala, 2.0 * escala,
			rect.size.y - 12.0 * escala), color_oro)
	if tiene_indicador(indice):
		_dibujar_selector(indice)

	var tipo := String(ranura.get("tipo", ""))
	var lado := minf(24.0 * escala,
		minf(rect.size.x, rect.size.y) * 0.42)
	var centro_icono := Vector2(rect.position.x + rect.size.x * 0.5,
		rect.position.y + rect.size.y * 0.40)
	_dibujar_icono(tipo, centro_icono, lado, alfa)

	var tam := _tamano_letra()
	var color_etiqueta := color_oro_brillo if activa else color_texto_tenue
	_dibujar_texto_espaciado(String(ranura.get("etiqueta", "")),
		rect.position.x + rect.size.x * 0.5,
		rect.position.y + rect.size.y - 6.0 * escala, tam,
		_con_alfa(color_etiqueta, alfa))

	if tipo == "rayo" and mostrar_coste_magia and coste_magia > 0.0:
		var texto := "%d" % roundi(coste_magia)
		var tam_coste := maxi(int(round(7.0 * escala)), 6)
		var ancho := _fuente_cinzel().get_string_size(texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tam_coste).x
		_dibujar_texto_simple(texto,
			Vector2(rect.end.x - 4.0 * escala - ancho,
				rect.position.y + 10.0 * escala),
			tam_coste, _con_alfa(color_rayo_brillo, alfa))


## Flecha dorada en el margen izquierdo: señala sin ambigüedad la ranura
## seleccionada y no se dibuja en las inactivas.
func _dibujar_selector(indice: int) -> void:
	var zona := rect_indicador(indice)
	var puntos := PackedVector2Array([
		Vector2(zona.position.x, zona.position.y),
		Vector2(zona.end.x, zona.position.y + zona.size.y * 0.5),
		Vector2(zona.position.x, zona.end.y),
	])
	draw_colored_polygon(puntos, color_oro_brillo)
	var cerrado := puntos.duplicate()
	cerrado.append(puntos[0])
	draw_polyline(cerrado, color_hierro_oscuro, 1.0, true)


func _dibujar_icono(tipo: String, centro: Vector2, lado: float,
		alfa: float) -> void:
	match tipo:
		"hacha":
			ArteHUDScript.icono_hacha(self, centro, lado,
				_con_alfa(color_acero, alfa),
				_con_alfa(color_hierro_oscuro, alfa),
				_con_alfa(color_acero_brillo, alfa),
				_con_alfa(color_mango, alfa))
		"rayo":
			ArteHUDScript.icono_rayo(self, centro, lado,
				_con_alfa(color_rayo, alfa),
				_con_alfa(color_rayo_brillo, alfa),
				_con_alfa(color_hierro_oscuro, alfa))
		"pocion":
			ArteHUDScript.icono_pocion(self, centro, lado,
				_con_alfa(color_vidrio, alfa),
				_con_alfa(color_pocion, alfa),
				_con_alfa(color_corcho, alfa),
				_con_alfa(color_oro_brillo, alfa),
				_con_alfa(color_hierro_oscuro, alfa))


## Ancho de una etiqueta con el tamaño y espaciado actuales. Se usa al dibujar
## y permite comprobar que la etiqueta más larga cabe en la ranura.
func ancho_etiqueta(texto: String) -> float:
	return _ancho_texto_espaciado(texto, _tamano_letra(),
		_espaciado_texto())


func _ancho_texto_espaciado(texto: String, tamano: int, esp: float) -> float:
	var fuente := _fuente_cinzel()
	var ancho := esp * float(maxi(texto.length() - 1, 0))
	for i in texto.length():
		ancho += fuente.get_string_size(texto.substr(i, 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, tamano).x
	return ancho


func _dibujar_texto_espaciado(texto: String, centro_x: float, y: float,
		tamano: int, color: Color) -> void:
	if texto.is_empty():
		return
	var fuente := _fuente_cinzel()
	var esp := _espaciado_texto()
	var ancho := _ancho_texto_espaciado(texto, tamano, esp)
	var x := centro_x - ancho * 0.5
	for i in texto.length():
		var ch := texto.substr(i, 1)
		var w := fuente.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT,
			-1, tamano).x
		draw_string_outline(fuente, Vector2(x, y), ch,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, 2,
			Color(0.02, 0.02, 0.02, 0.96))
		draw_string(fuente, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT,
			-1, tamano, color)
		x += w + esp


func _dibujar_texto_simple(texto: String, pos: Vector2, tamano: int,
		color: Color) -> void:
	var fuente := _fuente_cinzel()
	draw_string_outline(fuente, pos, texto, HORIZONTAL_ALIGNMENT_LEFT,
		-1, tamano, 2, Color(0.02, 0.02, 0.02, 0.96))
	draw_string(fuente, pos, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano,
		color)


func _tamano_letra() -> int:
	return maxi(int(round(8.0 * escala)), 6)


func _espaciado_texto() -> float:
	return maxf(0.8 * escala, 0.5)


func _fuente_cinzel() -> FontVariation:
	if _fuente == null:
		_fuente = FontVariation.new()
		_fuente.base_font = FUENTE_CINZEL
		_fuente.variation_embolden = 0.35
	return _fuente


func _poligono_chaflan(rect: Rect2, corte: float) -> PackedVector2Array:
	var c := minf(corte, minf(rect.size.x, rect.size.y) * 0.30)
	return PackedVector2Array([
		rect.position + Vector2(c, 0),
		Vector2(rect.end.x - c, rect.position.y),
		Vector2(rect.end.x, rect.position.y + c),
		Vector2(rect.end.x, rect.end.y - c),
		Vector2(rect.end.x - c, rect.end.y),
		Vector2(rect.position.x + c, rect.end.y),
		Vector2(rect.position.x, rect.end.y - c),
		Vector2(rect.position.x, rect.position.y + c),
	])


func _con_alfa(color: Color, alfa: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alfa)
