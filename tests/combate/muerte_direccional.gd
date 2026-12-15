extends SceneTree
## Muertes direccionales del héroe:
##  - `die_forward` y `die_back` están mapeados y existen en el GLB;
##  - un golpe de frente hace caer hacia atrás (`die_back`);
##  - un golpe por la espalda hace caer hacia delante (`die_forward`);
##  - de lado o sin atacante válido se usa la muerte base (`die`).

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var cuerpo = heroe.get("_cuerpo")
	var anims: Dictionary = heroe.get("animaciones_3d")

	for clave in ["die", "die_forward", "die_back"]:
		_check(anims.get(clave, "") == clave, "%s está mapeado" % clave)
		_check(cuerpo.call("tiene", clave), "existe el clip %s" % clave)

	heroe.set("_golpe_con_direccion", true)
	heroe.set("_hurt_direccion", 0.0)
	_check(heroe.call("_clip_muerte") == "die_back",
		"golpe de frente: cae hacia atrás")
	heroe.set("_hurt_direccion", PI)
	_check(heroe.call("_clip_muerte") == "die_forward",
		"golpe por la espalda: cae hacia delante")
	heroe.set("_hurt_direccion", PI / 2.0)
	_check(heroe.call("_clip_muerte") == "die",
		"golpe de lado: muerte base")
	heroe.set("_golpe_con_direccion", false)
	_check(heroe.call("_clip_muerte") == "die",
		"sin atacante válido: muerte base")

	print("muerte_direccional: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
