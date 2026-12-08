class_name Estadisticas3D
extends Node
## Vida y stamina independientes del controlador. La stamina se gasta al atacar
## y se regenera tras un pequeño descanso.

signal vida_cambiada(actual: float, maxima: float)
signal stamina_cambiada(actual: float, maxima: float)
signal danado(cantidad: float)
signal murio

@export var vida_max := 100.0
@export var stamina_max := 100.0
@export var stamina_regen := 30.0
@export var regen_espera := 0.70

var vida := 100.0
var stamina := 100.0
var _sin_gasto := 0.0
var _muerto := false


func configurar(v_max: float, s_max: float, s_regen: float, espera: float) -> void:
	vida_max = v_max
	stamina_max = s_max
	stamina_regen = s_regen
	regen_espera = espera
	vida = vida_max
	stamina = stamina_max
	vida_cambiada.emit(vida, vida_max)
	stamina_cambiada.emit(stamina, stamina_max)


func _physics_process(delta: float) -> void:
	_sin_gasto += delta
	if _sin_gasto >= regen_espera and stamina < stamina_max:
		stamina = minf(stamina + stamina_regen * delta, stamina_max)
		stamina_cambiada.emit(stamina, stamina_max)


func gastar_stamina(coste: float) -> bool:
	if coste <= 0.0:
		return true
	if stamina < coste:
		return false
	stamina -= coste
	_sin_gasto = 0.0
	stamina_cambiada.emit(stamina, stamina_max)
	return true


func recibir_dano(cantidad: float) -> void:
	if _muerto or cantidad <= 0.0:
		return
	vida = maxf(vida - cantidad, 0.0)
	vida_cambiada.emit(vida, vida_max)
	danado.emit(cantidad)
	if vida <= 0.0:
		_muerto = true
		murio.emit()


func curar(cantidad: float) -> void:
	if _muerto:
		return
	vida = minf(vida + cantidad, vida_max)
	vida_cambiada.emit(vida, vida_max)


func revivir() -> void:
	_muerto = false
	vida = vida_max
	stamina = stamina_max
	_sin_gasto = 0.0
	vida_cambiada.emit(vida, vida_max)
	stamina_cambiada.emit(stamina, stamina_max)


func esta_muerto() -> bool:
	return _muerto
