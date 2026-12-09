extends SceneTree
## Sparring estático: el enemigo de la plaza no se mueve (solo se gira hacia el
## héroe) y ataca cada 3 segundos, aunque el héroe se acerque o se aleje.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Abade")
	var enemigo: Node2D = escena.get_node("Mundo/Enemigo")
	print("estatico=", enemigo.get("estatico"), " intervalo=", enemigo.get("intervalo_estatico"))
	heroe.global_position = Vector2(600, 620)   # fuera del alcance del golpe
	var inicio := enemigo.global_position
	var ataques: Array[float] = []
	var reloj := [0.0]   # en un array: las lambdas capturan por valor
	var estados: MaquinaEstados = enemigo.get("estados")
	estados.accion_cambiada.connect(func(_a: String, nueva: String):
		if nueva == "attack":
			ataques.append(snappedf(reloj[0], 0.05)))
	var movido := false
	while reloj[0] < 7.0:
		await physics_frame
		reloj[0] += 1.0 / Engine.physics_ticks_per_second
		if not movido and reloj[0] >= 3.5:
			movido = true
			heroe.global_position = Vector2(780, 520)   # el héroe se mueve
	print("se mueve=", enemigo.global_position.distance_to(inicio) > 0.5, " (esperado false)")
	print("ataques en ", ataques, " (esperado ~[3, 6])")
	var mira: float = enemigo.get("movimiento").mira
	var hacia: float = enemigo.get("movimiento").angulo_hacia(heroe.global_position)
	print("mira al heroe=", absf(wrapf(mira - hacia, -PI, PI)) < 0.1, " (esperado true)")
	quit()
