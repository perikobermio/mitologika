extends CanvasLayer
## Estado del artzai (autoload "Estado", script scripts/estado.gd): PS, magia,
## stamina y nivel. La magia se gasta al lanzar rayos; la stamina, al arrancar
## cada golpe del combo. Ambas se rellenan solas poco a poco si no se usan.
##
## El HUD vive en un nodo aparte (`HUDJuego`) colgado de esta capa: escucha
## `cambio` y `recurso_insuficiente` y dibuja. Este script no conoce ni toca
## las barras; si se borra el HUD, el juego sigue funcionando.
##
## Los paneles (pausa) viven en otra `CanvasLayer` (`Paneles`, layer 20) con
## `PROCESS_MODE_ALWAYS`, para seguir leyendo Start/Esc con el árbol detenido.
##
## Todo se ajusta con las variables exportadas de este script. Los máximos
## crecen con el nivel: valor = base * crecimiento ^ (nivel - 1). Las barras se alargan
## con el máximo, para que se note que el artzai es más fuerte.

const HUDJuegoScript := preload("res://scripts/hud/hud.gd")
const PausaScript := preload("res://scripts/paneles/pausa.gd")

signal cambio
## Al perder PS (el héroe reacciona: golpe o muerte).
signal danado(cantidad: float)
## Un recurso no llega para la acción pedida: "magia" o "stamina".
signal recurso_insuficiente(tipo: String)

@export_group("Nivel")
## Nivel del artzai. Al cambiarlo se recalculan los máximos (sin perder la proporción).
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
## Si es false, llegar a 0 PS no muestra la pantalla «HAS MUERTO» ni oculta el
## HUD de combate (la arena revive a los 2 s sin cartel de muerte).
@export var mostrar_pantalla_muerte := true
@export var avatar: Texture2D = preload("res://assets/ui/avatar_brute.png")
@export var color_ps := Color("#C41F28")
@export var color_magia := Color("#7B3FC4")
## Verde enfermizo: se distingue del violeta de la magia y del rojo de la vida.
@export var color_stamina := Color("#8FB53E")
## Largo de las barras en píxeles por cada punto de máximo, y su tope.
@export var px_por_punto := 1.6
@export var largo_max_barra := 420.0
## Estilos completos opcionales (EstiloBarra). Si se asignan, mandan sobre los
## colores y el largo de arriba. Se asignan en el Inspector del autoload Estado.
## Para el bloque del jugador: `mostrar_fondo = false`,
## `usar_adornos_finos = true` y `numeros_fuera = true` (PS 16 px con números;
## magia y stamina 8 px sin números, pegadas debajo con `hilo_superior` apagado
## y `hilo_inferior` activo para compartir las líneas del bloque).
@export var estilo_ps: Resource
@export var estilo_magia: Resource
@export var estilo_stamina: Resource

var ps_max := 100.0
var magia_max := 100.0
var stamina_max := 100.0
var recarga := 8.0
var ps := 100.0
var magia := 100.0
var stamina := 100.0
## El héroe está cubierto: la stamina no se recarga mientras dure. Lo sincroniza
## `Jugador` cada frame (el Estado es solo del héroe).
var bloqueando := false

var _sin_magia := 0.0      # segundos desde el último gasto
var _sin_stamina := 0.0    # segundos desde el último gasto


func _ready() -> void:
	layer = 10
	_recalcular()
	ps = ps_max
	magia = magia_max
	stamina = stamina_max
	_montar_hud()
	_montar_paneles()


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
	if not bloqueando and _sin_stamina >= espera_stamina and stamina < stamina_max:
		stamina = minf(stamina + recarga_stamina * delta, stamina_max)
		cambio.emit()


## Comprueba si hay magia suficiente sin gastarla. Si no, lo avisa al HUD.
func tiene_magia(cantidad: float) -> bool:
	if magia < cantidad:
		recurso_insuficiente.emit("magia")
		return false
	return true


## Gasta "cantidad" de golpe si la hay. Devuelve false (sin gastar) si no llega.
func gastar_magia(cantidad: float) -> bool:
	if magia < cantidad:
		recurso_insuficiente.emit("magia")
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


## Comprueba si hay stamina suficiente sin gastarla. Si no, lo avisa al HUD.
func tiene_stamina(cantidad: float) -> bool:
	if stamina < cantidad:
		recurso_insuficiente.emit("stamina")
		return false
	return true


## Gasta "cantidad" de stamina de golpe si la hay. Devuelve false (sin gastar)
## si no llega, y entonces el HUD muestra el aviso.
func gastar_stamina(cantidad: float) -> bool:
	if cantidad > 0.0 and stamina < cantidad:
		recurso_insuficiente.emit("stamina")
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


## Activa o desactiva la pantalla de muerte (la usa la arena para no mostrarla).
func configurar_pantalla_muerte(mostrar: bool) -> void:
	if mostrar == mostrar_pantalla_muerte:
		return
	mostrar_pantalla_muerte = mostrar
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


func _montar_hud() -> void:
	var hud := HUDJuegoScript.new()
	hud.name = "HUD"
	hud.configurar(self)
	add_child(hud)


## Los paneles viven en su propia capa por encima del HUD y siguen procesando
## con el árbol detenido: la pausa necesita leer Start/Esc mientras pausa.
func _montar_paneles() -> void:
	var capa := CanvasLayer.new()
	capa.name = "Paneles"
	capa.layer = 20
	capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(capa)
	var pausa := PausaScript.new()
	pausa.name = "Pausa"
	capa.add_child(pausa)
