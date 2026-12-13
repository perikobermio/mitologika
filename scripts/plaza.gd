extends "res://scripts/escena.gd"
## Exteriores con farolas (plaza de Goiko, Nardiz): además de lo común,
## cada partida una farola al azar falla. La luna va baja para que la noche
## quede en penumbra; las farolas se refuerzan aquí para mandar en su charco.

## Multiplicador de energía de las farolas al entrar en escena. `luz_farola`
## cachea su base en `_ready`, así que se aplica con `reforzar()`.
@export var farola_energia := 1.22
## Multiplicador del radio visible del charco de luz.
@export var farola_radio := 1.15


func _init() -> void:
	intensidad_sombras = 0.45   # farolas: sombra más tenue que la de las velas
	# La calle es la noche de referencia: más oscura y neutra que el interior
	# de Santa Eufemia, para que la luna no lave el contraste y las farolas
	# manden en su charco.
	noche_color = Color(0.18, 0.22, 0.32)
	luna_energia = 0.26


func _ready() -> void:
	super._ready()
	var luces := []
	for n in $Mundo.get_children():
		if n.name.begins_with("Farola") and n.has_node("Luz"):
			var luz = n.get_node("Luz")
			if luz.has_method("reforzar"):
				luz.reforzar(farola_energia, farola_radio)
			luces.append(luz)
	if not luces.is_empty():
		luces.pick_random().set_inestable(true)
