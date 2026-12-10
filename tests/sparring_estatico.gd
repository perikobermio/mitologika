extends SceneTree
## Maniquí de la plaza: no se mueve, se gira hacia el héroe y no ataca. Con
## `atacar = true` vuelve el ritmo estático de cada `intervalo_estatico`.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Abade")
	var enemigo: Node2D = escena.get_node("Mundo/Enemigo")
	_check(enemigo.get("estatico"), "el enemigo es estático")
	_check(not enemigo.get("atacar"), "el enemigo es maniquí (no ataca)")

	heroe.global_position = Vector2(600, 620)
	var inicio := enemigo.global_position
	var ataques: Array[float] = []
	var reloj := [0.0]
	var estados: MaquinaEstados = enemigo.get("estados")
	estados.accion_cambiada.connect(func(_a: String, nueva: String):
		if nueva == "attack":
			ataques.append(snappedf(reloj[0], 0.05)))
	while reloj[0] < 7.0:
		await physics_frame
		reloj[0] += 1.0 / Engine.physics_ticks_per_second
	_check(enemigo.global_position.distance_to(inicio) < 0.5, "no se mueve")
	_check(ataques.is_empty(), "no ataca en 7 s (ataques=%s)" % [ataques])

	var mira: float = enemigo.get("movimiento").mira
	var hacia: float = enemigo.get("movimiento").angulo_hacia(heroe.global_position)
	_check(absf(wrapf(mira - hacia, -PI, PI)) < 0.1, "mira al héroe")

	# Reactivar el ataque demuestra que el maniquí es una opción, no un bug.
	enemigo.set("atacar", true)
	enemigo.set("_t_estatico", 0.0)
	enemigo.call("_control_estatico")
	_check(estados.accion == "attack", "con atacar=true vuelve a golpear")

	print("sparring_estatico: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
