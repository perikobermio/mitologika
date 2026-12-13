class_name LogoMitologika
extends Control
## Wordmark procedural de Mitologika, reutilizable en pausa y menú principal.
##
## Dibuja «MITOLOGIKA» en Cinzel con un lauburu pequeño y un único acento
## dorado: un diamante bajo la línea del wordmark. No usa imágenes, fuentes
## externas ni captura el ratón.

const ArteHUDScript := preload("res://scripts/hud/arte_hud.gd")

@export_group("Contenido")
@export var texto := "MITOLOGIKA"
@export var estilo: EstiloPanel = EstiloPanel.new()
@export_range(18, 48) var tamano_texto := 30
@export var con_lauburu := true
@export var con_diamante := true

@export_group("Disposición")
## Multiplicador de todos los tamaños del logo.
@export_range(0.5, 2.0) var escala := 1.0
## Centrado por defecto. También admite izquierda o derecha.
@export var alineacion := HORIZONTAL_ALIGNMENT_CENTER

var _fuente_texto: Font


func _ready() -> void:
	# El logo es decorativo: nunca debe interceptar ratón ni foco.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func _get_minimum_size() -> Vector2:
	var s := _escala()
	var tam := _tamano()
	var ancho := _ancho_texto(tam)
	var alto := _alto_logo(tam, s)
	return Vector2(ancho, alto)


func _draw() -> void:
	var s := _escala()
	var tam := _tamano()
	var ancho_texto := _ancho_texto(tam)
	var alto_texto := _alto_texto(tam)
	var radio := 9.0 * s
	var hueco := 4.0 * s
	var alto_emblema := radio * 2.0 + hueco if con_lauburu else 0.0
	var alto_linea := 7.0 * s if con_diamante else 0.0
	var alto_total := alto_emblema + alto_texto + alto_linea
	var x_texto := _x_texto(ancho_texto)
	var y := (size.y - alto_total) * 0.5

	if con_lauburu:
		# Emblema en hueso/hierro: el oro queda reservado al diamante.
		ArteHUDScript.lauburu(self,
			Vector2(x_texto + ancho_texto * 0.5, y + radio), radio,
			estilo.color_hierro, estilo.color_texto,
			estilo.color_texto_secundario)
		y += alto_emblema

	var fuente := _fuente()
	var pos := Vector2(x_texto, y + fuente.get_ascent(tam))
	if estilo.contorno > 0:
		draw_string_outline(fuente, pos, texto, HORIZONTAL_ALIGNMENT_LEFT,
			-1, tam, estilo.contorno, estilo.color_contorno)
	draw_string(fuente, pos, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam,
		estilo.color_texto)
	y += alto_texto

	if con_diamante:
		var linea_y := y + 3.5 * s
		var medio := ancho_texto * 0.34
		var centro_x := x_texto + ancho_texto * 0.5
		draw_line(Vector2(centro_x - medio, linea_y),
			Vector2(centro_x + medio, linea_y),
			estilo.color_texto_secundario, 1.0, true)
		ArteHUDScript.diamante(self, Vector2(centro_x, linea_y),
			2.5 * s, estilo.color_oro, estilo.color_oro_brillo)


func _alto_logo(tam: int, s: float) -> float:
	var radio := 9.0 * s
	var hueco := 4.0 * s
	var alto_emblema := radio * 2.0 + hueco if con_lauburu else 0.0
	var alto_linea := 7.0 * s if con_diamante else 0.0
	return alto_emblema + _alto_texto(tam) + alto_linea


func _x_texto(ancho_texto: float) -> float:
	match alineacion:
		HORIZONTAL_ALIGNMENT_LEFT:
			return 0.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			return maxf(size.x - ancho_texto, 0.0)
		_:
			return (size.x - ancho_texto) * 0.5


func _ancho_texto(tam: int) -> float:
	return _fuente().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1,
		tam).x


func _alto_texto(tam: int) -> float:
	return _fuente().get_ascent(tam) + _fuente().get_descent(tam)


func _tamano() -> int:
	return maxi(roundi(tamano_texto * _escala()), 8)


func _escala() -> float:
	return maxf(escala, 0.1)


## Mismo engrosado sintético que el resto de paneles, cacheado por instancia.
func _fuente() -> Font:
	if _fuente_texto != null:
		return _fuente_texto
	if estilo.engrosar_texto <= 0.0:
		_fuente_texto = estilo.fuente
	else:
		var variacion := FontVariation.new()
		variacion.base_font = estilo.fuente
		variacion.variation_embolden = estilo.engrosar_texto
		_fuente_texto = variacion
	return _fuente_texto
