extends SceneTree
## Comprueba que la transparencia se aplica al edificio entero y que espera un
## margen antes de abrirse: delante o casi pegado a la base no se transparenta.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var manzana: Node = escena.get_node("Mundo/Manzana1")
	var tira: Sprite2D = manzana.get_node("T60_0")
	var mat: ShaderMaterial = manzana.material
	print("edificio con material=", mat != null,
		" hijo usa material del padre=", tira.use_parent_material)

	var x: float = tira.global_position.x + 3.0
	for caso in [["delante", 20.0], ["dentro_del_margen", -6.0], ["detras", -40.0]]:
		heroe.global_position = Vector2(x, tira.global_position.y + float(caso[1]))
		await create_timer(0.35).timeout
		print(caso[0], ": fuerza=",
			snappedf(float(mat.get_shader_parameter("fuerza")), 0.01))
	quit()
