extends SceneTree
## Remate del combo: la onda del tercer golpe daña a distancia (2x alcance) y
## el ataque se compromete hasta el final de su recuperación estándar.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	var cerebro: CerebroIA = enemigo.get("cerebro")
	enemigo.set("sparring", false)
	# El maniquí de la plaza no gasta IA al recibir daño (es estático). Para
	# medir el aggro de la onda se usa como un sparring vivo, con la física
	# apagada para que no se mueva.
	enemigo.set("estatico", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.global_position = Vector2(600, 420)
	heroe.call("mirar", 2)   # al este
	await process_frame

	# 100 px: fuera del bastón (70) pero dentro de la onda (140).
	enemigo.global_position = Vector2(700, 420)
	enemigo.set("_ps", 100.0)
	heroe.call("_empezar_ataque", 3)
	await create_timer(0.6).timeout
	_check(_contar_ondas(escena) >= 1, "la onda del remate se crea")
	await create_timer(0.7).timeout
	_check(is_equal_approx(enemigo.get("_ps"), 80.0),
		"100 px: solo la onda daña (ps %.0f)" % enemigo.get("_ps"))
	# La onda pasa al lanzador como atacante: el cerebro lo fija y entra en
	# COMBATE aunque la física del enemigo esté apagada.
	_check(cerebro.memoria.objetivo == heroe,
		"la onda fija al héroe como objetivo")
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"la onda despierta el COMBATE del enemigo")
	await _esperar_libre(heroe)
	await _esperar_sin_ondas(escena)

	# 200 px: fuera de la onda.
	enemigo.global_position = Vector2(800, 420)
	enemigo.set("_ps", 100.0)
	heroe.call("_empezar_ataque", 3)
	await create_timer(1.3).timeout
	_check(is_equal_approx(enemigo.get("_ps"), 100.0),
		"200 px: fuera de alcance (ps %.0f)" % enemigo.get("_ps"))
	await _esperar_libre(heroe)
	await _esperar_sin_ondas(escena)

	# 50 px: golpe (36, ya con la escala 1,2) + onda (20) = 56.
	enemigo.global_position = Vector2(650, 420)
	enemigo.set("_ps", 100.0)
	heroe.call("_empezar_ataque", 3)
	await create_timer(1.3).timeout
	_check(is_equal_approx(enemigo.get("_ps"), 44.0),
		"50 px: bastón + onda (ps %.0f)" % enemigo.get("_ps"))
	await _esperar_libre(heroe)
	await _esperar_sin_ondas(escena)

	print("onda_combo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _contar_ondas(escena: Node) -> int:
	var n := 0
	for hijo in escena.get_node("Mundo").get_children():
		if hijo.get_script() == load("res://scripts/efectos/onda_expansiva.gd"):
			n += 1
	return n


func _esperar_libre(heroe: Node) -> void:
	var t := 0.0
	while heroe.get("_accion") != "" and t < 4.0:
		await create_timer(0.1).timeout
		t += 0.1


## Espera a que la onda anterior desaparezca: si no, al mover al enemigo para
## el siguiente caso puede recibir el golpe de la onda que aún queda viva.
func _esperar_sin_ondas(escena: Node) -> void:
	var t := 0.0
	while _contar_ondas(escena) > 0 and t < 3.0:
		await create_timer(0.1).timeout
		t += 0.1


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
