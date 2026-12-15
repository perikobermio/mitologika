extends SceneTree
## Fase 2.2 (máquina de estados): comprueba la tabla de transiciones.
##  - Desde neutral se puede atacar, bloquear, hacer parry, rodar, beber y
##    lanzar magia.
##  - Las transiciones prohibidas se rechazan y cuentan (rechazos).
##  - Las interrupciones (golpeado, aturdido, muerte) entran desde cualquier
##    acción; de la muerte solo se sale con revivir.
##  - Desde el bloqueo se puede pasar a parry, ataque, voltereta, poción y
##    magia; al terminar, si L1 sigue pulsado se vuelve a `block`.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Artzai")
	var enemigo: Node2D = EscenaPrueba.warrok_movil(escena)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(2000, 420)
	var est: MaquinaEstados = heroe.get("estados")
	# Las comprobaciones de tabla se hacen sin que corra el frame del héroe.
	heroe.set_physics_process(false)

	var desde_neutral := []
	for a in ["attack", "block", "parry", "roll", "pocima", "magia"]:
		desde_neutral.append(est.puede(a))
	print("desde neutral: ", desde_neutral, " (esperado todo true)")

	var prohibidas := [
		["roll", "block"], ["roll", "attack"], ["recuperacion", "attack"],
		["attack", "block"], ["attack", "roll"], ["parry", "attack"],
		["pocima", "attack"], ["aturdido", "attack"], ["cast", "attack"],
		["hurt", "roll"],
	]
	var rechazadas := 0
	for par in prohibidas:
		est.forzar(par[0])
		if not est.cambiar(par[1]) and est.accion == par[0]:
			rechazadas += 1
	print("prohibidas rechazadas: ", rechazadas, "/", prohibidas.size(),
		" rechazos=", est.rechazos, " (esperado ", prohibidas.size(), "/", prohibidas.size(), ")")

	var permitidas := [
		["attack", "recuperacion"], ["attack", "attack"], ["recuperacion", ""],
		["block", "parry"], ["block", "attack"], ["block", "roll"],
		["block", "pocima"], ["block", "magia"], ["block", ""],
		["magia", "cast"], ["roll", ""],
	]
	var aceptadas := 0
	for par in permitidas:
		est.forzar(par[0])
		if est.cambiar(par[1]):
			aceptadas += 1
	print("permitidas aceptadas: ", aceptadas, "/", permitidas.size(), " (esperado todas)")

	var interrupciones := 0
	for desde in ["attack", "block", "roll", "pocima", "magia", "parry"]:
		est.forzar(desde)
		if est.cambiar("hurt"):
			interrupciones += 1
	print("interrupciones: ", interrupciones, "/6 (esperado 6)")

	est.forzar("")
	est.morir()
	var sale_muerte := est.cambiar("")
	est.revivir()
	print("muerte: sale_sola=", sale_muerte, " tras_revivir=", est.accion == "" and not est.muerto,
		" (esperado false, true)")

	# Bloqueo -> parry en el juego: mantener C y pulsar V.
	heroe.set_physics_process(true)
	est.forzar("")
	Input.action_press("bloquear")
	await create_timer(0.2).timeout
	var bloqueando: bool = est.accion == "block"
	Input.action_press("parry")
	await physics_frame
	await physics_frame
	Input.action_release("parry")
	print("bloqueo->parry: bloqueando=", bloqueando, " ahora=", est.accion,
		" (esperado true, parry)")
	Input.action_release("bloquear")
	quit()
