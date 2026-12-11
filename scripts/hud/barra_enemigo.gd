class_name BarraEnemigo
extends Node2D
## Barra de vida flotante sobre un enemigo, en espacio de mundo.
##
## Aparece al recibir daño o al fijarlo, enseña el daño acumulado con el rastro
## retardado y se desvanece cuando deja de ser relevante. No decide nada de
## combate: el enemigo le pasa sus valores.

const BarraRecursoScript := preload("res://scripts/hud/barra_recurso.gd")
const EstiloBarraScript := preload("res://scripts/hud/estilo_barra.gd")

@export var distancia_cabeza := 58.0
## Línea de vida: fina, moderada y sin adornos de panel.
@export var ancho := 52.0
@export var alto := 5
## Segundos que sigue visible después del último daño.
@export var tiempo_visible := 3.0
@export var velocidad_aparicion := 4.0
## Compensa el CanvasModulate nocturno de la escena para que la barra de mundo
## conserve la misma legibilidad que el HUD de pantalla.
@export var compensar_canvas_modulate := true

var objetivo: Node2D
var barra

var _tiempo := 0.0
var _fijado := false


func _ready() -> void:
	z_index = 95
	z_as_relative = false
	var e := EstiloBarraScript.new()
	e.grosor = alto
	e.borde = 1
	e.largo_min = ancho
	e.mostrar_numeros = false
	e.usar_marco_metalico = false
	e.usar_gema = false
	e.color_relleno = Color("#C41F28")
	e.color_rastro = Color(0.68, 0.58, 0.42, 0.38)
	e.color_fondo = Color(0.02, 0.02, 0.025, 0.62)
	e.color_borde = Color(0, 0, 0, 0.45)
	barra = BarraRecursoScript.new()
	barra.name = "Barra"
	barra.estilo = e
	barra.size = Vector2(ancho, alto)
	barra.position = Vector2(-roundf(ancho * 0.5), 0)
	add_child(barra)
	add_to_group("hud_mundo")
	modulate.a = 0.0
	if compensar_canvas_modulate:
		_compensar_canvas_modulate.call_deferred()


## La escena atenúa el canvas del mundo con `CanvasModulate` (noche). Sin esta
## compensación el hierro y los números de la barra se ven casi negros.
func _compensar_canvas_modulate() -> void:
	var raiz := get_tree().current_scene
	if raiz == null:
		raiz = get_tree().root
	var mods := raiz.find_children("*", "CanvasModulate", true, false)
	if mods.is_empty():
		return
	var c: Color = mods[0].color
	self_modulate = Color(
		1.0 / maxf(c.r, 0.05),
		1.0 / maxf(c.g, 0.05),
		1.0 / maxf(c.b, 0.05), 1.0)


## Actualiza la vida. Si baja, la barra aparece sola.
func fijar(actual: float, maxima: float) -> void:
	if barra == null:
		return
	barra.fijar(actual, maxima, ancho)
	if actual < maxima - 0.01 or _fijado:
		mostrar()


## Mantiene la barra visible mientras el objetivo esté fijado.
func fijar_objetivo(activo: bool) -> void:
	_fijado = activo
	if activo:
		mostrar()


func mostrar() -> void:
	_tiempo = tiempo_visible


## El HUD de pantalla oculta las barras de mundo al morir.
func ocultar_por_muerte(oculto: bool) -> void:
	visible = not oculto


func desvanecer() -> void:
	_tiempo = 0.0


func _process(delta: float) -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		queue_free()
		return
	var factor := 1.0
	var fp = objetivo.get("factor_perspectiva")
	if fp != null:
		factor = float(fp)
	global_position = objetivo.global_position + Vector2(0, -distancia_cabeza * factor)
	scale = Vector2(factor, factor)
	_tiempo = maxf(_tiempo - delta, 0.0)
	var destino := 1.0 if (_fijado or _tiempo > 0.0) else 0.0
	modulate.a = move_toward(modulate.a, destino, delta * velocidad_aparicion)
	if modulate.a <= 0.01 and destino == 0.0:
		queue_redraw()
