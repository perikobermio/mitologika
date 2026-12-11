extends SceneTree
## La onda del sparring golpea al grupo contrario al lanzador: al héroe, no a
## los enemigos. Este test lanza el tercer golpe del maniquí con la física del
## enemigo activa, coloca al héroe dentro del radio de la onda (280) pero fuera
## del cono directo (140) y comprueba el daño y el contrato de la onda.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	var estado: Node = root.get_node("Estado")
	# El héroe se queda quieto; el enemigo conserva su física para que el
	# Cuerpo3D emita el contacto real del hacha y cree la onda.
	heroe.set_physics_process(false)
	# Zona abierta lejos de la plaza construida: el perfil de daño de la onda
	# no debe confundirse con un muro entre medias.
	enemigo.global_position = Vector2(3000, 3000)
	heroe.global_position = Vector2(3200, 3000)
	estado.ps = estado.ps_max
	var vida_enemigo: float = enemigo.get("vida")
	await process_frame

	# A 200 px queda fuera del cono de 140, pero dentro de la onda de 280.
	var _ok: bool = enemigo.combate.empezar_ataque(3)
	_check(_ok, "el sparring arranca el tercer golpe")
	await create_timer(0.6).timeout
	var onda := _onda(escena)
	_check(onda != null, "el tercer golpe crea la onda")
	if onda:
		_check(onda.get("grupo_objetivos") == "heroe",
			"la onda del sparring busca al grupo heroe")
		_check(onda.get("lanzador") == enemigo,
			"la onda recuerda al sparring como lanzador")
	await create_timer(0.7).timeout
	_check(estado.ps < estado.ps_max,
		"la onda del sparring daña al héroe (PS %.0f)" % estado.ps)
	_check(is_equal_approx(enemigo.get("vida"), vida_enemigo),
		"la onda no daña a los enemigos (vida %.0f)" % enemigo.get("vida"))

	print("sparring_onda: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _onda(escena: Node) -> Node2D:
	for hijo in escena.get_node("Mundo").get_children():
		if hijo.get_script() == load("res://scripts/efectos/onda_expansiva.gd"):
			return hijo
	return null


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
