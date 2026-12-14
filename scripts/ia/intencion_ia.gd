class_name IntencionIA
extends RefCounted
## Intención de alto nivel para la pila de la IA (roadmap 4.5).
##
## No sustituye a la máquina de estados de acciones: pide acciones al
## personaje y espera a que terminen. Solo la intención de arriba se actualiza;
## `EXITO`/`FALLO` la desapilan y un `interrumpir` sube por la pila hasta que
## una intención consume el evento.

enum Resultado { CONTINUAR, EXITO, FALLO }

var id := ""
var datos := {}
var al_activar := Callable()
var al_actualizar := Callable()
var al_interrumpir := Callable()


func _init(id_inicial := "", datos_iniciales := {}) -> void:
	id = id_inicial
	if datos_iniciales is Dictionary:
		datos = datos_iniciales
