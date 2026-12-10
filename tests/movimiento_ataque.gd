extends SceneTree
## Comprueba el nuevo reparto del combo: el primer golpe se hace caminando,
## el segundo y el tercero paran al héroe, y solo el tercero tiene reposo.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)

	# Primer golpe: el héroe sigue avanzando mientras ataca.
	Input.action_press("mando_derecha")
	await create_timer(0.15).timeout
	var x0: float = heroe.global_position.x
	heroe.call("_empezar_ataque", 1)
	await create_timer(0.12).timeout
	print("primer golpe andando: avance=", snappedf(heroe.global_position.x - x0, 0.1),
		"px accion=", heroe.get("_accion"))

	# Encadenar el segundo: al empezar el segundo, el avance se detiene.
	Input.action_press("atacar")
	await process_frame
	Input.action_release("atacar")
	await _esperar_indice(heroe, 2)
	var x1: float = heroe.global_position.x
	var indice: int = heroe.get("_ataque_actual")
	await create_timer(0.20).timeout
	print("encadenado indice=", indice, " avance_en_ataque2=",
		snappedf(heroe.global_position.x - x1, 0.1), "px")
	Input.action_release("mando_derecha")
	await _esperar_libre(heroe)

	# Primer y segundo golpe acaban sin reposo; el tercero deja recuperación.
	heroe.call("_empezar_ataque", 1)
	await create_timer(1.35).timeout
	print("ataque1 a 1.35s accion=", heroe.get("_accion"), " (esperado libre)")
	await _esperar_libre(heroe)
	var cuerpo = heroe.get("_cuerpo")
	heroe.call("_empezar_ataque", 2)
	await create_timer(float(cuerpo.get("_ataque_datos").get("total", 1.0)) + 0.10).timeout
	print("ataque2 terminado: accion=", heroe.get("_accion"), " (esperado libre)")
	await _esperar_libre(heroe)
	heroe.call("_empezar_ataque", 3)
	var datos3: Dictionary = cuerpo.get("_ataque_datos")
	await create_timer(float(datos3.get("total", 1.0)) + 0.05).timeout
	print("ataque3 terminado: accion=", heroe.get("_accion"), " (esperado recuperacion)")
	await _esperar_libre(heroe)
	print("tras recuperacion: accion=", heroe.get("_accion"), " (esperado libre)")
	quit()


func _esperar_libre(heroe: Node) -> void:
	var t := 0.0
	while heroe.get("_accion") != "" and t < 3.0:
		await create_timer(0.05).timeout
		t += 0.05


## Espera a que el combo esté en el golpe `indice` (1, 2...).
func _esperar_indice(heroe: Node, indice: int) -> void:
	var t := 0.0
	while heroe.get("_ataque_actual") != indice and t < 3.0:
		await create_timer(0.03).timeout
		t += 0.03
