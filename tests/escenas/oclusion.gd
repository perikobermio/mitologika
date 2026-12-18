extends SceneTree
## Comprueba que la transparencia se aplica al obstáculo entero y que espera un
## margen antes de abrirse: delante o casi pegado a la base no se transparenta.

func _initialize() -> void:
	# Escena mínima equivalente: una columna con sprite opaco en el grupo
	# "ocluye", el Artzai y el script base de escena (sin scenes/arena.tscn).
	var escena := Node2D.new()
	escena.set_script(load("res://scripts/escena.gd"))
	var mundo := Node2D.new()
	mundo.name = "Mundo"
	escena.add_child(mundo)
	var heroe: Node2D = load("res://scenes/artzai.tscn").instantiate()
	heroe.name = "Artzai"
	heroe.position = Vector2(359, 401)
	mundo.add_child(heroe)
	var columna := Node2D.new()
	columna.name = "Columna1"
	columna.add_to_group("ocluye")
	columna.position = Vector2(700, 480)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	var img := Image.create(80, 140, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.centered = false
	columna.add_child(sprite)
	mundo.add_child(columna)
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe.set_physics_process(false)
	for enemigo in get_nodes_in_group("enemigos"):
		enemigo.set_physics_process(false)
	var mat: ShaderMaterial = columna.material
	print("columna con material=", mat != null,
		" hijo usa material del padre=", sprite.use_parent_material)

	var x: float = sprite.global_position.x + 3.0
	for caso in [["delante", 20.0], ["dentro_del_margen", -6.0], ["detras", -40.0]]:
		heroe.global_position = Vector2(x, sprite.global_position.y + float(caso[1]))
		await create_timer(0.35).timeout
		print(caso[0], ": fuerza=",
			snappedf(float(mat.get_shader_parameter("fuerza")), 0.01))
	quit()
