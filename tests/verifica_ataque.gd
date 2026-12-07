extends SceneTree
## Comprueba que, al acabar el ataque, el baston vuelve a su transformacion
## de reposo y la estela se oculta.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var abade: Node = escena.get_node("Mundo/Abade")
	escena.get_node("Mundo/Enemigo").set_physics_process(false)
	var staff: Node3D = abade.find_child("staff", true, false)
	var estela: Node3D = abade.find_child("Estela", true, false)
	var reposo: Transform3D = staff.transform
	print("reposo ", reposo.origin)
	abade.call("_empezar_accion", "attack")
	await create_timer(0.18).timeout
	print("durante pos ", staff.position, " estela ", estela.visible)
	await create_timer(0.50).timeout
	print("despues pos ", staff.position, " estela ", estela.visible, " igual ", staff.position.is_equal_approx(reposo.origin))
	quit()
