extends SceneTree
## Herencia por capas de los enemigos: una escena creada a partir de la
## definición de un enemigo hereda solo los valores de la definición (no los
## que arrastra `artzai.tscn` ni los defaults del script). Si una instancia
## escribe un valor a mano, en esa escena manda ese valor y el resto sigue
## saliendo de la definición. El héroe conserva el modo antiguo.

const RUTA_TMP := "user://capas_tmp.tscn"

var fallos := 0


func _initialize() -> void:
	var def: DefinicionPersonaje = load("res://definiciones/warrok.tres")
	var m := def.movimiento

	# Escena base sola: todo de la definición.
	var base: Node = load("res://scenes/warrok.tscn").instantiate()
	root.add_child(base)
	await process_frame
	_check(is_equal_approx(base.walk_speed, m.walk_speed),
		"base: walk_speed de la definición (%.0f)" % base.walk_speed)
	_check(is_equal_approx(base.multiplicador_correr, m.multiplicador_correr),
		"base: multiplicador_correr de la definición")
	_check(is_equal_approx(base.vida_max, def.vida_base), "base: vida de la definición")
	_check(is_equal_approx(base.escala_heroe, def.ia.ajustes.escala),
		"base: escala de la ficha de IA")
	_check(is_equal_approx(base.distancia_ataque, def.ia.ajustes.distancia_ataque),
		"base: distancia de ataque de la ficha de IA")
	_check(base.fases_golpe.get("attack") == def.cuerpo.fases_golpe["attack"],
		"base: tramos de golpe de la definición")
	_check(not base.sobrescrito_en_escena(&"walk_speed"), "base: nada sobrescrito")
	base.queue_free()

	# Escena que instancia a Warrok y le cambia dos valores a mano.
	var escena := Node2D.new()
	escena.name = "EscenaCapas"
	var w: Node = load("res://scenes/warrok.tscn").instantiate()
	escena.add_child(w)
	w.owner = escena
	w.set("walk_speed", 55.0)
	w.set("ps_max", 999.0)
	var empaquetada := PackedScene.new()
	empaquetada.pack(escena)
	ResourceSaver.save(empaquetada, RUTA_TMP)
	escena.free()
	var cargada: Node = (load(RUTA_TMP) as PackedScene).instantiate()
	root.add_child(cargada)
	await process_frame
	var inst: Node = cargada.get_node("Warrok")
	_check(is_equal_approx(inst.walk_speed, 55.0),
		"instancia: walk_speed sobrescrito manda (%.0f)" % inst.walk_speed)
	_check(is_equal_approx(inst.vida_max, 999.0),
		"instancia: ps_max sobrescrito manda (%.0f)" % inst.vida_max)
	_check(is_equal_approx(inst.multiplicador_correr, m.multiplicador_correr),
		"instancia: lo no tocado sigue saliendo de la definición")
	_check(is_equal_approx(inst.escala_heroe, def.ia.ajustes.escala),
		"instancia: la escala sigue saliendo de la ficha de IA")

	# El héroe sigue en modo legado.
	var heroe: Node = load("res://scenes/artzai.tscn").instantiate()
	root.add_child(heroe)
	await process_frame
	_check(not heroe.call("_usa_capas_definicion"), "el héroe conserva el modo legado")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_TMP))
	print("definicion_capas: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
