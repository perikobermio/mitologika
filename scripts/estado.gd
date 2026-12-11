extends CanvasLayer
## Estado del abade y su HUD (autoload "Estado", escena scenes/estado.tscn):
## avatar, puntos de salud (rojo), magia (turquesa) y stamina (amarillo-verde).
## La magia se gasta al lanzar rayos; la stamina, al arrancar cada golpe del
## combo. Ambas se rellenan solas poco a poco si no se usan.
##
## Todo se ajusta en el inspector de scenes/estado.tscn. Los máximos crecen con
## el nivel: valor = base * crecimiento ^ (nivel - 1). Las barras se alargan
## con el máximo, para que se note que el abade es más fuerte.

signal cambio
## Al perder PS (el héroe reacciona: golpe o muerte).
signal danado(cantidad: float)

@export_group("Nivel")
## Nivel del abade. Al cambiarlo se recalculan los máximos (sin perder la proporción).
@export_range(1, 99) var nivel := 1:
	set(v):
		var p_ps := ps / ps_max if ps_max > 0.0 else 1.0
		var p_mg := magia / magia_max if magia_max > 0.0 else 1.0
		var p_st := stamina / stamina_max if stamina_max > 0.0 else 1.0
		nivel = maxi(v, 1)
		_recalcular()
		ps = ps_max * p_ps
		magia = magia_max * p_mg
		stamina = stamina_max * p_st
		cambio.emit()
## Multiplicador por nivel de los PS máximos.
@export var crecimiento_ps := 1.15
## Multiplicador por nivel de la magia máxima.
@export var crecimiento_magia := 1.2
## Multiplicador por nivel de la recarga de magia.
@export var crecimiento_recarga := 1.1

@export_group("Salud")
## PS máximos a nivel 1.
@export var ps_base := 100.0

@export_group("Magia")
## Magia máxima a nivel 1.
@export var magia_base := 100.0
## Lo que cuesta empezar a lanzar el rayo.
@export var coste_rayo := 10.0
## Lo que gasta el rayo por cada segundo que se mantiene.
@export var coste_rayo_por_segundo := 25.0
## Magia que se recupera por segundo (a nivel 1).
@export var recarga_magia := 8.0
## Segundos sin usar magia antes de que empiece a recargarse.
@export var espera_recarga := 1.2

@export_group("Stamina")
## Stamina máxima a nivel 1.
@export var stamina_base := 100.0
## Stamina que se recupera por segundo.
@export var recarga_stamina := 25.0
## Segundos sin gastar stamina antes de que empiece a recargarse.
@export var espera_stamina := 0.8
## Multiplicador por nivel de la stamina máxima.
@export var crecimiento_stamina := 1.1

@export_group("HUD")
@export var avatar: Texture2D = preload("res://assets/ui/avatar_abade.png")
@export var color_ps := Color(0.86, 0.16, 0.18)
@export var color_magia := Color(0.15, 0.85, 0.82)
## Amarillo-verde: se distingue de la magia y del rojo de la salud.
@export var color_stamina := Color(0.72, 0.86, 0.18)
## Largo de las barras en píxeles por cada punto de máximo, y su tope.
@export var px_por_punto := 1.6
@export var largo_max_barra := 420.0

var ps_max := 100.0
var magia_max := 100.0
var stamina_max := 100.0
var recarga := 8.0
var ps := 100.0
var magia := 100.0
var stamina := 100.0

var _sin_magia := 0.0      # segundos desde el último gasto
var _sin_stamina := 0.0    # segundos desde el último gasto
var _barra_ps: _Barra
var _barra_magia: _Barra
var _barra_stamina: _Barra


func _ready() -> void:
	layer = 10
	_recalcular()
	ps = ps_max
	magia = magia_max
	stamina = stamina_max
	_montar_hud()


## Aplica los valores base de una definición de personaje conservando la
## proporción actual de PS/magia/stamina (para no curar al cambiar de escena).
func configurar(def) -> void:
	if def == null:
		return
	var p_ps := ps / ps_max if ps_max > 0.0 else 1.0
	var p_mg := magia / magia_max if magia_max > 0.0 else 1.0
	var p_st := stamina / stamina_max if stamina_max > 0.0 else 1.0
	ps_base = def.vida_base
	magia_base = def.magia_base
	recarga_magia = def.recarga_magia
	espera_recarga = def.espera_recarga
	crecimiento_ps = def.crecimiento_vida
	crecimiento_magia = def.crecimiento_magia
	crecimiento_recarga = def.crecimiento_recarga
	stamina_base = def.stamina_base
	recarga_stamina = def.recarga_stamina
	espera_stamina = def.espera_stamina
	crecimiento_stamina = def.crecimiento_stamina
	if def.magias.size() > 0:
		var m = def.magias[0]
		coste_rayo = m.coste
		coste_rayo_por_segundo = m.coste_por_segundo
	_recalcular()
	ps = ps_max * p_ps
	magia = magia_max * p_mg
	stamina = stamina_max * p_st
	cambio.emit()


func _process(delta: float) -> void:
	_sin_magia += delta
	if _sin_magia >= espera_recarga and magia < magia_max:
		magia = minf(magia + recarga * delta, magia_max)
		cambio.emit()
	_sin_stamina += delta
	if _sin_stamina >= espera_stamina and stamina < stamina_max:
		stamina = minf(stamina + recarga_stamina * delta, stamina_max)
		cambio.emit()
	_barra_ps.fijar(ps, ps_max, _largo(ps_max))
	_barra_magia.fijar(magia, magia_max, _largo(magia_max))
	_barra_stamina.fijar(stamina, stamina_max, _largo(stamina_max))


## Comprueba si hay magia suficiente sin gastarla. Si no, avisa en la barra.
func tiene_magia(cantidad: float) -> bool:
	if magia < cantidad:
		_barra_magia.avisar()
		return false
	return true


## Gasta "cantidad" de golpe si la hay. Devuelve false (sin gastar) si no llega.
func gastar_magia(cantidad: float) -> bool:
	if magia < cantidad:
		_barra_magia.avisar()
		return false
	magia -= cantidad
	_sin_magia = 0.0
	cambio.emit()
	return true


## Gasto continuo (p. ej. coste_rayo_por_segundo * delta). Devuelve false al agotarse.
func consumir_magia(cantidad: float) -> bool:
	magia = maxf(magia - cantidad, 0.0)
	_sin_magia = 0.0
	cambio.emit()
	return magia > 0.0


## Comprueba si hay stamina suficiente sin gastarla. Si no, avisa en la barra.
func tiene_stamina(cantidad: float) -> bool:
	if stamina < cantidad:
		if _barra_stamina:
			_barra_stamina.avisar()
		return false
	return true


## Gasta "cantidad" de stamina de golpe si la hay. Devuelve false (sin gastar)
## si no llega, y entonces la barra parpadea.
func gastar_stamina(cantidad: float) -> bool:
	if cantidad > 0.0 and stamina < cantidad:
		if _barra_stamina:
			_barra_stamina.avisar()
		return false
	stamina = maxf(stamina - cantidad, 0.0)
	_sin_stamina = 0.0
	cambio.emit()
	return true


## Gasto continuo de stamina (reservado para defensa/esquiva, fases 5/6).
func consumir_stamina(cantidad: float) -> bool:
	stamina = maxf(stamina - cantidad, 0.0)
	_sin_stamina = 0.0
	cambio.emit()
	return stamina > 0.0


func danar(cantidad: float) -> void:
	if cantidad <= 0.0 or ps <= 0.0:
		return
	ps = maxf(ps - cantidad, 0.0)
	cambio.emit()
	danado.emit(cantidad)


func curar(cantidad: float) -> void:
	ps = minf(ps + cantidad, ps_max)
	cambio.emit()


## Sube de nivel y rellena salud, magia y stamina.
func subir_nivel() -> void:
	nivel += 1
	ps = ps_max
	magia = magia_max
	stamina = stamina_max
	cambio.emit()


func _recalcular() -> void:
	var n := nivel - 1
	ps_max = ps_base * pow(crecimiento_ps, n)
	magia_max = magia_base * pow(crecimiento_magia, n)
	stamina_max = stamina_base * pow(crecimiento_stamina, n)
	recarga = recarga_magia * pow(crecimiento_recarga, n)


func _largo(maximo: float) -> float:
	return minf(maximo * px_por_punto, largo_max_barra)


func _montar_hud() -> void:
	var raiz := Control.new()
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.position = Vector2(14, 12)
	add_child(raiz)

	# marco del avatar
	var marco := Panel.new()
	marco.size = Vector2(68, 68)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.06, 0.07, 0.1, 0.85)
	caja.border_color = Color(0.72, 0.66, 0.52)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(6)
	marco.add_theme_stylebox_override("panel", caja)
	raiz.add_child(marco)
	var cara := TextureRect.new()
	cara.texture = avatar
	cara.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cara.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cara.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cara.position = Vector2(4, 4)
	cara.size = Vector2(60, 60)
	marco.add_child(cara)

	_barra_ps = _Barra.new()
	_barra_ps.color = color_ps
	_barra_ps.etiqueta = "PS"
	_barra_ps.position = Vector2(76, 8)
	raiz.add_child(_barra_ps)
	_barra_magia = _Barra.new()
	_barra_magia.color = color_magia
	_barra_magia.etiqueta = "MAGIA"
	_barra_magia.position = Vector2(76, 38)
	raiz.add_child(_barra_magia)
	_barra_stamina = _Barra.new()
	_barra_stamina.color = color_stamina
	_barra_stamina.etiqueta = "STAMINA"
	_barra_stamina.position = Vector2(76, 68)
	raiz.add_child(_barra_stamina)


## Barra con fondo, relleno que se mueve suave, una estela clara de lo que se
## acaba de perder y el texto "valor/máximo".
class _Barra extends Control:
	const ALTO := 16.0
	var color := Color.RED
	var etiqueta := ""
	var _valor := 0.0
	var _visto := -1.0
	var _estela := 0.0
	var _maximo := 1.0
	var _largo := 160.0
	var _aviso := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func fijar(valor: float, maximo: float, largo: float) -> void:
		_valor = valor
		_maximo = maxf(maximo, 0.001)
		_largo = largo
		size = Vector2(largo, ALTO)

	func avisar() -> void:
		_aviso = 0.5

	func _process(delta: float) -> void:
		if _visto < 0.0:
			_visto = _valor
			_estela = _valor
		_visto = lerpf(_visto, _valor, 1.0 - exp(-14.0 * delta))
		# la estela espera un poco y luego baja; si sube, la sigue de inmediato
		_estela = maxf(_visto, _estela - _maximo * 0.6 * delta) if _estela > _visto else _visto
		_aviso = maxf(_aviso - delta, 0.0)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, Vector2(_largo, ALTO))
		draw_rect(r.grow(2), Color(0.72, 0.66, 0.52, 0.9))
		draw_rect(r, Color(0.05, 0.05, 0.08, 0.9))
		var w_estela := _largo * clampf(_estela / _maximo, 0.0, 1.0)
		var w := _largo * clampf(_visto / _maximo, 0.0, 1.0)
		draw_rect(Rect2(0, 0, w_estela, ALTO), color.lerp(Color.WHITE, 0.55) * Color(1, 1, 1, 0.8))
		draw_rect(Rect2(0, 0, w, ALTO), color)
		draw_rect(Rect2(0, 0, w, ALTO * 0.35), color.lerp(Color.WHITE, 0.35))   # brillo
		if _aviso > 0.0 and fmod(_aviso, 0.2) > 0.1:   # parpadeo: no llega
			draw_rect(r, Color(1, 1, 1, 0.35))
		var fuente := ThemeDB.fallback_font
		var txt := "%s  %d/%d" % [etiqueta, roundi(_valor), roundi(_maximo)]
		var pos := Vector2(6, ALTO - 3)
		draw_string_outline(fuente, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.9))
		draw_string(fuente, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
