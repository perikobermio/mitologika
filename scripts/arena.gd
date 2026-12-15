extends "res://scripts/escena.gd"
## Arena de práctica isométrica: recinto de losas con muro perimetral bajo,
## cuatro columnas renderizadas en Blender y dos protagonistas enfrentados.
## Además de lo
## común de `escena.gd` (colocar al Artzai, difuminar el grupo "ocluye"),
## Warrok arranca mirando al Artzai aunque estén en extremos opuestos. Se le da
## una pausa inicial de patrulla para que la mirada se vea antes de que la IA
## empiece a moverse; después patrulla y combate con normalidad.

## Segundos de pausa inicial de la patrulla de Warrok.
const PAUSA_INICIAL := 1.2


func _ready() -> void:
	super._ready()
	var artzai := $Mundo/Artzai as Node2D
	var warrok := $Mundo/Warrok as Node2D
	if artzai != null and warrok is Personaje:
		var personaje := warrok as Personaje
		personaje.movimiento.mirar_hacia(artzai.global_position)
		personaje.movimiento.encarar_deseada()
		warrok.set("_t_pausa_patrulla", PAUSA_INICIAL)
