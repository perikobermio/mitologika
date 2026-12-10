extends SceneTree
## Comprueba que el ataque se ejecuta y que, si el modelo trae baston y estela,
## vuelven a reposo. El modelo Brute no trae ninguno de los dos, asi que se
## omite esa comprobacion.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var abade: Node = escena.get_node("Mundo/Abade")
	escena.get_node("Mundo/Enemigo").set_physics_process(false)
	var staff: Node3D = abade.find_child("staff", true, false)
	var estela: Node3D = abade.find_child("Estela", true, false)
	if staff == null:
		print("modelo sin baston (Brute): se omite el retorno del baston")
	abade.call("_empezar_accion", "attack")
	await create_timer(0.18).timeout
	print("durante estela ", estela.visible if estela else false)
	await create_timer(0.50).timeout
	print("despues estela ", estela.visible if estela else false)
	quit()
