class_name BarraEnemigo
extends Node2D
## Barra de vida flotante sobre un enemigo, en espacio de mundo.
##
## Aparece al recibir daño o al fijarlo, enseña el daño acumulado con el rastro
## retardado y se desvanece cuando deja de ser relevante. No decide nada de
## combate: el enemigo le pasa sus valores.

const BarraRecursoScript := preload("res://scripts/hud/barra_recurso.gd")
const EstiloBarraScript := preload("res://scripts/hud/estilo_barra.gd")

@export var distancia_cabeza := 52.0
@export var ancho := 84.0
@export var alto := 12
## Segundos que sigue visible después del último daño.
@export var tiempo_visible := 3.0
@export var velocidad_aparicion := 4.0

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
	e.tamano_texto = 10
	e.mostrar_numeros = true
	e.color_relleno = Color("#DB292E")
	e.color_rastro = Color("#E8D9A8")
	barra = BarraRecursoScript.new()
	barra.name = "Barra"
	barra.estilo = e
	barra.size = Vector2(ancho, alto)
	barra.position = Vector2(-roundf(ancho * 0.5), 0)
	add_child(barra)
	modulate.a = 0.0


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
