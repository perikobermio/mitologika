class_name MaquinaEstados3D
extends Node
## Coordina locomoción y acciones. La locomoción elige idle/walk/run; la acción
## decide qué compromisos están permitidos (ataque, recuperación, hit, muerte).

signal cambio_locomocion(anterior: int, nuevo: int)
signal cambio_accion(anterior: int, nuevo: int)

enum Locomocion { IDLE, WALK, RUN, FALL, LAND }
enum Accion { NEUTRAL, ATTACK1, ATTACK2, ATTACK3, RECUPERACION, BLOCK, PARRY, DODGE, MAGIC, ITEM, HIT, STUN, DEATH }

var locomocion := Locomocion.IDLE
var accion := Accion.NEUTRAL


func poner_locomocion(nueva: Locomocion) -> void:
	if nueva == locomocion:
		return
	var anterior := locomocion
	locomocion = nueva
	cambio_locomocion.emit(anterior, nueva)


func poner_accion(nueva: Accion) -> void:
	if nueva == accion:
		return
	var anterior := accion
	accion = nueva
	cambio_accion.emit(anterior, nueva)


func puede_moverse() -> bool:
	return accion == Accion.NEUTRAL


func puede_atacar() -> bool:
	return accion == Accion.NEUTRAL


func en_ataque() -> bool:
	return accion in [Accion.ATTACK1, Accion.ATTACK2, Accion.ATTACK3]


func en_recuperacion() -> bool:
	return accion == Accion.RECUPERACION


func puede_combo() -> bool:
	return accion in [Accion.ATTACK1, Accion.ATTACK2]


func puede_esquivar() -> bool:
	return accion == Accion.NEUTRAL


func puede_bloquear() -> bool:
	return accion == Accion.NEUTRAL


func puede_parry() -> bool:
	return accion in [Accion.NEUTRAL, Accion.BLOCK]


func esta_muerto() -> bool:
	return accion == Accion.DEATH


func nombre_accion() -> String:
	return Accion.keys()[accion]


func nombre_locomocion() -> String:
	return Locomocion.keys()[locomocion]
