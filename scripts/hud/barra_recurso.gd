class_name BarraRecurso
extends Control
## Barra reutilizable de vida, magia, stamina, enemigos y jefes.
##
## Anatomía del roadmap: fondo, relleno real sin interpolar, rastro claro de
## daño retardado (~0,5 s), recuperación continua y aviso de recurso
## insuficiente. No decide nada de juego: solo representa los valores que le
## pasa quien la usa.
##
## Todo se dibuja en píxeles enteros. Los colores y tiempos salen de
## `EstiloBarra`, editable en el Inspector.

const EstiloBarraScript := preload("res://scripts/hud/estilo_barra.gd")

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
var _estilo_interno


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


## Tamaño de fuente efectivo tras reducirlo para que quepa en el ancho y alto.
func tamano_texto_efectivo() -> int:
	var e = _estilo()
	var tamano: int = int(e.tamano_texto)
	var fuente := ThemeDB.fallback_font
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
	var alto := float(e.grosor)
	var caja := Rect2(0, 0, ancho, alto)
	if e.borde > 0:
		var borde := float(e.borde)
		draw_rect(Rect2(-borde, -borde, ancho + borde * 2.0, alto + borde * 2.0),
			e.color_agotado if agotada else e.color_borde)
	draw_rect(caja, e.color_fondo)

	var fraccion := clampf(valor / maximo, 0.0, 1.0)
	var fraccion_rastro := clampf(rastro / maximo, 0.0, 1.0)
	var ancho_relleno := floorf(ancho * fraccion)
	var ancho_rastro := floorf(ancho * fraccion_rastro)
	if ancho_rastro > ancho_relleno:
		draw_rect(Rect2(ancho_relleno, 0, ancho_rastro - ancho_relleno, alto),
			e.color_rastro)
	draw_rect(Rect2(0, 0, ancho_relleno, alto), e.color_relleno)

	# El aviso ilumina el borde y el fondo durante unas décimas, nunca en bucle.
	if aviso_restante > 0.0:
		var fase := fmod(aviso_restante, e.parpadeo_aviso * 2.0)
		if fase > e.parpadeo_aviso:
			draw_rect(caja, Color(1, 1, 1, 0.18))
			if e.borde > 0:
				var b := float(e.borde)
				draw_rect(Rect2(-b, -b, ancho + b * 2.0, alto + b * 2.0),
					e.color_aviso)

	if numeros_visibles():
		var fuente := ThemeDB.fallback_font
		var texto := texto_numeros()
		var tamano := tamano_texto_efectivo()
		var ancho_texto: float = fuente.get_string_size(texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tamano).x
		var ascent: float = fuente.get_ascent(tamano)
		var descent: float = fuente.get_descent(tamano)
		var x := clampf(roundf((ancho - ancho_texto) * 0.5), 2.0,
			maxf(2.0, ancho - ancho_texto - 2.0))
		var y := roundf((alto - (ascent + descent)) * 0.5 + ascent)
		draw_string_outline(fuente, Vector2(x, y), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, 2, e.color_contorno_texto)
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
