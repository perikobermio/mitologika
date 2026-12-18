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
## En la arena no hay muerte definitiva: todos reviven a los 2 segundos.
const TIEMPO_REVIVIR := 2.0

var _pantalla_muerte_anterior := true


func _ready() -> void:
	super._ready()
	var artzai := $Mundo/Artzai as Node2D
	var warrok := $Mundo/Warrok as Node2D
	_configurar_sin_muerte()
	if artzai != null and warrok is Personaje:
		var personaje := warrok as Personaje
		personaje.movimiento.mirar_hacia(artzai.global_position)
		personaje.movimiento.encarar_deseada()
		warrok.set("_t_pausa_patrulla", PAUSA_INICIAL)


## Todos los personajes de la arena reviven a los 2 s y el HUD no muestra la
## pantalla de muerte mientras tanto.
func _configurar_sin_muerte() -> void:
	for hijo in $Mundo.get_children():
		if hijo is Personaje:
			var p := hijo as Personaje
			# Overrides de la arena: una recarga en vivo de la definición no
			# debe quitar el revive ni acortar su espera.
			p.sobrescribir(&"sparring", true)
			p.sobrescribir(&"tiempo_revivir", TIEMPO_REVIVIR)
	var estado := get_node_or_null("/root/Estado")
	if estado != null and estado.has_method("configurar_pantalla_muerte"):
		_pantalla_muerte_anterior = bool(estado.get("mostrar_pantalla_muerte"))
		estado.call("configurar_pantalla_muerte", false)


func _exit_tree() -> void:
	var estado := get_node_or_null("/root/Estado")
	if estado != null and estado.has_method("configurar_pantalla_muerte"):
		estado.call("configurar_pantalla_muerte", _pantalla_muerte_anterior)
