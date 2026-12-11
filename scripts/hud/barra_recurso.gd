class_name BarraRecurso
extends Control
## Barra reutilizable de vida, magia, stamina, enemigos y jefes.
##
## Anatomía del roadmap: fondo, relleno real sin interpolar, rastro claro de
## daño retardado (~0,5 s), recuperación continua y aviso de recurso
## insuficiente. No decide nada de juego: solo representa los valores que le
## pasa quien la usa.
##
## La estética gótica (hierro, oro viejo, remaches, gema y relleno líquido) se
## dibuja de forma procedural con `ArteHUD`; las texturas se cachean una vez.
## Colores, fuente y tiempos salen de `EstiloBarra`, editable en el Inspector.

const EstiloBarraScript := preload("res://scripts/hud/estilo_barra.gd")
const ArteHUDScript := preload("res://scripts/hud/arte_hud.gd")
const FUENTE_CINZEL := preload("res://assets/ui/fonts/Cinzel.ttf")

@export var estilo: Resource
@export var etiqueta := ""
## Números actual/máximo. Se muestran solo si también lo permite el estilo.
@export var mostrar_numeros := true
## Al llenarse, la barra se atenúa hasta desaparecer (stamina).
@export var ocultar_llena := false
## Opacidad reducida fuera del combate.
@export var atenuada := false

## Valores leídos por la HUD y por los tests.
var valor := 0.0
var maximo := 1.0
var largo_actual := 120.0
var rastro := 0.0
var aviso_restante := 0.0
## Stamina a 0: el borde cambia de color, sin parpadeo continuo.
var agotada := false

var _espere_rastro := 0.0
var _alfa := 1.0
var _tiempo := 0.0
var _estilo_interno
var _fuente_base: Font
var _fuente_variacion: FontVariation


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _ready() -> void:
	var e = _estilo()
	_aplicar_grosor(e)
	_actualizar_alfa(0.0)


## Fija el valor actual y el máximo. `largo` es opcional: si no se indica, se
## calcula con `px_por_punto` y `largo_max` del estilo.
func fijar(valor_nuevo: float, maximo_nuevo: float, largo := -1.0) -> void:
	var e = _estilo()
	maximo = maxf(maximo_nuevo, 0.001)
	var anterior := valor
	valor = clampf(valor_nuevo, 0.0, maximo)
	largo_actual = largo if largo > 0.0 else _largo_por_defecto(e)
	size = Vector2(roundf(largo_actual), float(e.grosor))
	# El relleno baja al instante; el rastro se queda para enseñar el golpe.
	if valor < anterior - 0.001:
		rastro = maxf(rastro, anterior)
		_espere_rastro = e.espera_rastro
	elif valor > rastro:
		rastro = valor
	rastro = clampf(rastro, valor, maximo)
	queue_redraw()


## Marca un aviso breve (recurso insuficiente). No es un parpadeo continuo.
func avisar() -> void:
	aviso_restante = _estilo().duracion_aviso
	_actualizar_alfa(0.0)
	queue_redraw()


## Atenúa o devuelve la opacidad normal. La HUD lo usará fuera de combate.
func atenuar(si: bool) -> void:
	atenuada = si
	_actualizar_alfa(0.0)


## Largo que debería tener la barra para un máximo dado.
func largo_para(maximo_nuevo: float) -> float:
	return _largo_para(_estilo(), maximo_nuevo)


## ¿Se deben pintar los números? Los dos flags (barra y estilo) deben permitirlo.
func numeros_visibles() -> bool:
	return mostrar_numeros and bool(_estilo().mostrar_numeros)


## Texto actual/máximo, sin etiqueta: el color de la barra ya identifica el
## recurso y así cabe en barras pequeñas.
func texto_numeros() -> String:
	return "%d/%d" % [roundi(valor), roundi(maximo)]


## Fuente usada para los números. Por defecto, Cinzel.
func fuente_numeros() -> Font:
	var e = _estilo()
	var base: Font = e.fuente if e.fuente is Font else FUENTE_CINZEL
	if _fuente_variacion == null or _fuente_base != base \
			or not is_equal_approx(_fuente_variacion.variation_embolden,
				float(e.engrosar_texto)):
		_fuente_variacion = FontVariation.new()
		_fuente_variacion.base_font = base
		_fuente_variacion.variation_embolden = float(e.engrosar_texto)
		_fuente_base = base
	return _fuente_variacion


## Tamaño de fuente efectivo tras reducirlo para que quepa en el ancho y alto.
func tamano_texto_efectivo() -> int:
	var e = _estilo()
	var tamano: int = int(e.tamano_texto)
	var fuente := fuente_numeros()
	var texto := texto_numeros()
	var ancho := maxf(size.x, 1.0)
	var alto := maxf(size.y, float(e.grosor))
	var disponible := maxf(ancho - 4.0, 1.0)
	while tamano > 6:
		var ancho_texto: float = fuente.get_string_size(texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tamano).x
		var alto_texto: float = fuente.get_ascent(tamano) + fuente.get_descent(tamano)
		if ancho_texto <= disponible and alto_texto <= alto - 1.0:
			break
		tamano -= 1
	return tamano


func _process(delta: float) -> void:
	var e = _estilo()
	_tiempo += delta
	if _espere_rastro > 0.0:
		_espere_rastro = maxf(_espere_rastro - delta, 0.0)
	elif rastro > valor:
		rastro = maxf(valor, rastro - maximo * e.velocidad_rastro * delta)
	aviso_restante = maxf(aviso_restante - delta, 0.0)
	_actualizar_alfa(delta)
	queue_redraw()


func _draw() -> void:
	var e = _estilo()
	var ancho := roundf(size.x)
	var alto := roundf(size.y if size.y > 0.0 else float(e.grosor))
	var caja := Rect2(0, 0, ancho, alto)
	if e.usar_marco_metalico:
		_dibujar_marco_metalico(e, ancho, alto)
		# Receso interior: casi negro, con una textura de hierro muy tenue.
		draw_rect(caja, e.color_fondo)
		draw_texture_rect(ArteHUDScript.textura_hierro(), caja, true,
			Color(0.72, 0.65, 0.52, 0.10))
	else:
		_dibujar_marco_plano(e, caja)

	var fraccion := clampf(valor / maximo, 0.0, 1.0)
	var fraccion_rastro := clampf(rastro / maximo, 0.0, 1.0)
	var ancho_relleno := floorf(ancho * fraccion)
	var ancho_rastro := floorf(ancho * fraccion_rastro)

	# Rastro de daño: se pinta antes y el relleno lo tapa.
	if e.usar_rastro and ancho_rastro > ancho_relleno:
		draw_rect(Rect2(ancho_relleno, 1, ancho_rastro - ancho_relleno, alto - 2),
			e.color_rastro)

	if ancho_relleno > 0.0:
		_dibujar_liquido(e, ancho_relleno, alto)

	if e.usar_marco_metalico:
		_dibujar_brillo_marco(e, ancho, alto)

	if aviso_restante > 0.0:
		var fase := fmod(aviso_restante, e.parpadeo_aviso * 2.0)
		if fase > e.parpadeo_aviso:
			draw_rect(caja, Color(1, 1, 1, 0.10))
			draw_rect(caja.grow(1), e.color_aviso, false, 1.5)

	if e.usar_marco_metalico:
		_dibujar_remaches(e, ancho, alto)
		if e.usar_gema:
			_dibujar_gema(e, alto)

	if numeros_visibles():
		_dibujar_numeros(e, ancho, alto)


func _dibujar_marco_metalico(e, ancho: float, alto: float) -> void:
	var ext := 4.0
	var silueta := PackedVector2Array([
		Vector2(-ext, alto * 0.5),
		Vector2(0, -ext * 0.55),
		Vector2(ancho, -ext * 0.55),
		Vector2(ancho + ext, alto * 0.5),
		Vector2(ancho, alto + ext * 0.55),
		Vector2(0, alto + ext * 0.55),
	])
	draw_colored_polygon(silueta, e.color_hierro_oscuro)
	var interior := PackedVector2Array([
		Vector2(-ext * 0.45, alto * 0.5),
		Vector2(1, 0),
		Vector2(ancho - 1, 0),
		Vector2(ancho + ext * 0.45, alto * 0.5),
		Vector2(ancho - 1, alto),
		Vector2(1, alto),
	])
	draw_colored_polygon(interior, e.color_hierro)
	draw_texture_rect(ArteHUDScript.textura_raspones(),
		Rect2(-ext, -ext, ancho + ext * 2, alto + ext * 2), true,
		Color(1, 1, 1, 0.55))
	# Puntas en los extremos.
	ArteHUDScript.punta(self, Vector2(-ext * 0.3, alto * 0.5),
		Vector2(-1, 0), 4.0, alto * 0.22, e.color_hierro_oscuro)
	ArteHUDScript.punta(self, Vector2(ancho + ext * 0.3, alto * 0.5),
		Vector2(1, 0), 4.0, alto * 0.22, e.color_hierro_oscuro)


## Bisel y filo dorado se pintan después del relleno para que no los tape.
func _dibujar_brillo_marco(e, ancho: float, alto: float) -> void:
	draw_line(Vector2(2, 0), Vector2(ancho - 2, 0), e.color_hierro_claro, 1.0)
	draw_line(Vector2(2, alto - 1), Vector2(ancho - 2, alto - 1),
		e.color_hierro_oscuro, 1.0)
	draw_line(Vector2(0, 2), Vector2(0, alto - 2), e.color_hierro_claro, 1.0)
	draw_line(Vector2(ancho, 2), Vector2(ancho, alto - 2),
		e.color_hierro_oscuro, 1.0)
	var trim = e.color_agotado if agotada else e.color_oro
	draw_rect(Rect2(1, 1, ancho - 2, alto - 2), trim, false, 1.0)


func _dibujar_marco_plano(e, caja: Rect2) -> void:
	var ext := float(e.borde)
	if ext > 0.0:
		draw_rect(caja.grow(ext), e.color_borde)
	draw_rect(caja, e.color_fondo)


func _dibujar_liquido(e, ancho: float, alto: float) -> void:
	if alto <= 5.0:
		# Línea de vida: tres píxeles de alto como máximo, sin bandas que la
		# ensucien. Una luz superior y una sombra inferior bastan.
		var base = e.color_relleno
		draw_rect(Rect2(0, 0, ancho, alto), base.darkened(0.10))
		draw_rect(Rect2(0, 0, ancho, 1), base.lightened(0.34))
		if alto >= 3.0:
			draw_rect(Rect2(0, alto - 1, ancho, 1), base.darkened(0.32))
		if ancho < size.x - 1.0:
			draw_rect(Rect2(maxf(ancho - 1.0, 0.0), 0, 1, alto),
				base.lightened(0.46))
		return
	# Base oscura, cuerpo principal y bandas de luz/sombra: lectura de líquido.
	draw_rect(Rect2(0, 1, ancho, alto - 2), e.color_relleno.darkened(0.32))
	draw_rect(Rect2(0, 2, ancho, alto * 0.34), e.color_relleno.lightened(0.16))
	draw_rect(Rect2(0, alto * 0.60, ancho, alto * 0.24), e.color_relleno.darkened(0.18))
	draw_rect(Rect2(0, 1, ancho, 1), e.color_relleno.lightened(0.45))
	# Menisco: borde derecho del líquido.
	if ancho < size.x - 1.0:
		draw_rect(Rect2(maxf(ancho - 2.0, 0.0), 1, 2, alto - 2),
			e.color_relleno.lightened(0.48))
	# Brillo lento que recorre el relleno, sin parpadear.
	var x := fmod(_tiempo * 14.0, maxf(ancho, 1.0) + 24.0) - 12.0
	if x < ancho:
		var x0 := maxf(x, 0.0)
		var x1 := minf(x + 6.0, ancho)
		if x1 > x0:
			draw_rect(Rect2(x0, 2, x1 - x0, alto - 4), Color(1, 1, 1, 0.045))


func _dibujar_remaches(e, ancho: float, alto: float) -> void:
	ArteHUDScript.remache(self, Vector2(3, 3), 1.5, e.color_oro, e.color_oro_brillo)
	ArteHUDScript.remache(self, Vector2(ancho - 3, 3), 1.5,
		e.color_oro, e.color_oro_brillo)
	ArteHUDScript.remache(self, Vector2(3, alto - 3), 1.5,
		e.color_oro, e.color_oro_brillo)
	ArteHUDScript.remache(self, Vector2(ancho - 3, alto - 3), 1.5,
		e.color_oro, e.color_oro_brillo)


func _dibujar_gema(e, alto: float) -> void:
	var centro := Vector2(alto * 0.5, alto * 0.5)
	var radio := maxf(alto * 0.31, 3.0)
	var color = e.color_gema if e.color_gema.a > 0.0 else e.color_relleno
	draw_circle(centro, radio + 5.0, Color(color.r, color.g, color.b, 0.10))
	draw_circle(centro, radio + 2.0, e.color_hierro_oscuro)
	draw_circle(centro, radio + 1.0, e.color_oro)
	draw_circle(centro + Vector2(0, 0.5), radio, color.darkened(0.20))
	draw_circle(centro + Vector2(-radio * 0.22, -radio * 0.22), radio * 0.48,
		color.lightened(0.30))
	draw_circle(centro + Vector2(-radio * 0.34, -radio * 0.34), radio * 0.18,
		Color(1, 1, 1, 0.55))


func _dibujar_numeros(e, ancho: float, alto: float) -> void:
	var fuente := fuente_numeros()
	var texto := texto_numeros()
	var tamano := tamano_texto_efectivo()
	var ancho_texto: float = fuente.get_string_size(texto,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tamano).x
	var ascent: float = fuente.get_ascent(tamano)
	var descent: float = fuente.get_descent(tamano)
	var x := clampf(roundf((ancho - ancho_texto) * 0.5), 2.0,
		maxf(2.0, ancho - ancho_texto - 2.0))
	var y := roundf((alto - (ascent + descent)) * 0.5 + ascent)
	draw_string(fuente, Vector2(x + 1, y + 1), texto,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, Color(0, 0, 0, 0.72))
	draw_string_outline(fuente, Vector2(x, y), texto,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, 1, e.color_contorno_texto)
	draw_string(fuente, Vector2(x, y), texto,
		HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, e.color_texto)


func _estilo():
	if estilo != null:
		return estilo
	if _estilo_interno == null:
		_estilo_interno = EstiloBarraScript.new()
	return _estilo_interno


func _largo_por_defecto(e) -> float:
	return clampf(maximo * e.px_por_punto, e.largo_min, e.largo_max)


func _largo_para(e, maximo_nuevo: float) -> float:
	return clampf(maxf(maximo_nuevo, 0.0) * e.px_por_punto, e.largo_min, e.largo_max)


func _aplicar_grosor(e) -> void:
	size = Vector2(roundf(largo_actual), float(e.grosor))


func _actualizar_alfa(delta: float) -> void:
	var destino := 1.0
	if ocultar_llena and valor >= maximo - 0.01 and aviso_restante <= 0.0:
		destino = 0.0
	elif atenuada:
		destino = _estilo().alfa_atenuado
	if delta <= 0.0:
		_alfa = destino
	else:
		_alfa = move_toward(_alfa, destino, delta * 5.0)
	modulate.a = _alfa
