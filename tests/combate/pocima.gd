extends SceneTree
## Comprueba que la poción dura 2 s, deja indefenso y restaura todos los PS.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	var estado: Node = root.get_node("Estado")
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	estado.ps = 30.0
	heroe.call("_empezar_pocima")
	await create_timer(0.30).timeout
	enemigo.call("_empezar_ataque", 1)
	enemigo.call("_golpear")
	await create_timer(0.70).timeout
	print("pocima a 1s: ps=", round(estado.ps), " accion=", heroe.get("_accion"),
		" (indefenso pero bebiendo)")
	await create_timer(1.2).timeout
	print("pocima a 2.2s: ps=", round(estado.ps), " max=", round(estado.ps_max),
		" accion=", heroe.get("_accion"))
	quit()
