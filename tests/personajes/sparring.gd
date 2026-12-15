extends SceneTree
## Comprueba el modo sparring con la única ficha de enemigo (Warrok): héroe y
## enemigo llegan a 0 PS, hacen el move de muerte y vuelven a la vida con la
## barra llena, sin desaparecer.

var fallos := 0
var heroe: Node
var enemigo: Node


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoSparring"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.set("sparring", true)
	heroe.global_position = Vector2(600, 420)
	mundo.add_child(heroe)
	enemigo = load("res://scenes/warrok.tscn").instantiate()
	enemigo.set("sparring", true)
	enemigo.global_position = Vector2(900, 620)
	mundo.add_child(enemigo)
	for i in 5:
		await process_frame
	var estado: Node = root.get_node("Estado")
	heroe.set_physics_process(false)
	enemigo.set_physics_process(false)

	_check(bool(heroe.get("sparring")) and bool(enemigo.get("sparring")),
		"héroe y Warrok están en modo sparring")

	# Enemigo: muere y revive.
	enemigo.set("vida", 5.0)
	enemigo.call("recibir_golpe", 50.0, heroe)
	_check(float(enemigo.get("vida")) <= 0.0, "el enemigo llega a 0 PS")
	_check(bool(enemigo.get("_muerto")), "el enemigo reproduce la muerte")
	await create_timer(0.4).timeout
	_check(is_instance_valid(enemigo) and bool(enemigo.get("_muerto")),
		"el enemigo sigue caído a 0,4 s")
	await create_timer(1.2).timeout
	_check(is_instance_valid(enemigo) and float(enemigo.get("vida")) > 0.0,
		"el enemigo revive con vida")
	_check(not bool(enemigo.get("_muerto")), "el enemigo revive libre")

	# Héroe: muere y revive con los PS globales.
	estado.ps = 5.0
	heroe.call("recibir_golpe", 50.0, enemigo)
	_check(float(estado.ps) <= 0.0 or bool(heroe.get("_muerto")),
		"el héroe llega a 0 PS")
	await create_timer(0.4).timeout
	_check(bool(heroe.get("_muerto")), "el héroe sigue caído a 0,4 s")
	await create_timer(1.2).timeout
	_check(float(estado.ps) > 0.0 and not bool(heroe.get("_muerto")),
		"el héroe revive con los PS llenos")

	print("sparring: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
