extends SceneTree
## Fase 4.1: ataque doble y triple. El siguiente golpe espera a que el actual
## termine (incluida su recuperación); reinicio, interrupción y daño por golpe.

var fallos := 0
var enemigo: Node
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	# El sparring estático es el maniquí de daño: no se mueve y, al no ser
	# `estatico = false`, no gana la invulnerabilidad post-golpe que impediría
	# encadenar los tres golpes del combo.
	enemigo = escena.get_node("Mundo/Warrok")
	# La plaza ya no trae un maniquí estático: se fuerza para medir daño.
	enemigo.set("estatico", true)
	estado = root.get_node("Estado")
	var movil: Node = EscenaPrueba.warrok_movil(escena)
	movil.set_physics_process(false)
	movil.global_position = Vector2(3000, 3000)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(600, 350)
	heroe.movimiento.encarar(0.0)
	await process_frame

	_check(heroe.combate.total_combo() == 3, "el héroe tiene un combo de 3 golpes")
	await _probar_combo_completo(heroe)
	await _probar_sin_pulsar(heroe)
	await _probar_pulsacion_tardia(heroe)
	await _probar_interrupcion(heroe)

	print("combo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## 1 → 2 → 3 corto: el tercer click corto arranca `attack3_simple`.
func _probar_combo_completo(heroe: Node) -> void:
	_reiniciar(heroe)
	heroe.call("_empezar_ataque", 1)
	await _pulsar_ataque()
	_check(await _esperar_indice(heroe, 2, 2.0), "ataca el segundo golpe")
	await _pulsar_ataque()   # tercer click corto: attack3_simple
	_check(await _esperar_indice(heroe, 3, 2.0),
		"el tercer click corto arranca attack3_simple")
	_check(heroe.combate.ataque_def != null
		and heroe.combate.ataque_def.id == "attack3_simple",
		"el tercer golpe corto es attack3_simple")
	_check(await _esperar_libre(heroe, 3.0), "el combo termina tras el tercer simple")
	_check(heroe.combate.ataque_actual == 0, "el combo se reinicia al acabar")
	# 18 + 22 + 26 = 66 de daño y 10 + 12 + 12 = 34 de stamina.
	_check(is_equal_approx(enemigo.get("vida"), 34.0),
		"los tres golpes simples dañan una vez (vida %.0f)" % enemigo.get("vida"))
	_check(is_equal_approx(estado.stamina, estado.stamina_max - 34.0),
		"el combo corto paga 34 de stamina (queda %.0f)" % estado.stamina)
	_check(not heroe.combate.ataque_def.onda,
		"attack3_simple no lanza onda")


## Sin pulsar no hay segundo golpe.
func _probar_sin_pulsar(heroe: Node) -> void:
	_reiniciar(heroe)
	heroe.call("_empezar_ataque", 1)
	var hubo_segundo := await _esperar_indice(heroe, 2, 0.8)
	_check(not hubo_segundo, "sin pulsar no encadena")
	_check(await _esperar_libre(heroe, 3.0), "el golpe suelto termina en neutral")
	_check(heroe.combate.ataque_actual == 0, "no queda índice de combo")


## Pulsar durante la recuperación se guarda y el segundo golpe arranca cuando
## el primero termina del todo.
func _probar_pulsacion_tardia(heroe: Node) -> void:
	_reiniciar(heroe)
	heroe.call("_empezar_ataque", 1)
	await create_timer(0.55).timeout   # fin_golpe está en 0.40 s; queda recuperación
	await _pulsar_ataque()
	_check(heroe.combate.cola_ataque, "la pulsación en la recuperación se guarda")
	_check(await _esperar_indice(heroe, 2, 1.0),
		"el segundo empieza al acabar el primero")
	_check(await _esperar_libre(heroe, 3.0), "el segundo golpe termina en neutral")
	_check(heroe.combate.ataque_actual == 0, "el combo se reinicia")


## Un golpe recibido antes de fin_golpe cancela la cola y el encadenado.
func _probar_interrupcion(heroe: Node) -> void:
	_reiniciar(heroe)
	heroe.call("_empezar_ataque", 1)
	await _pulsar_ataque()
	heroe.call("recibir_golpe", 5.0, enemigo)
	_check(not heroe.combate.cola_ataque, "la interrupción limpia la cola")
	var hubo_segundo := await _esperar_indice(heroe, 2, 0.8)
	_check(not hubo_segundo, "no encadena después de ser interrumpido")
	await _esperar_libre(heroe, 2.0)


func _reiniciar(heroe: Node) -> void:
	Input.action_release("atacar")
	if heroe.get("_accion") != "":
		heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.buffer.limpiar()
	estado.stamina = estado.stamina_max
	estado._sin_stamina = 0.0
	enemigo.set("vida", 100.0)
	enemigo.estados.forzar("")
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(600, 350)
	heroe.movimiento.encarar(0.0)


func _pulsar_ataque() -> void:
	Input.action_press("atacar")
	await physics_frame
	Input.action_release("atacar")
	await physics_frame


func _esperar_indice(heroe: Node, indice: int, limite: float) -> bool:
	var t := 0.0
	while heroe.combate.ataque_actual != indice and t < limite:
		await create_timer(0.02).timeout
		t += 0.02
	return heroe.combate.ataque_actual == indice


func _esperar_libre(heroe: Node, limite: float) -> bool:
	var t := 0.0
	while heroe.get("_accion") != "" and t < limite:
		await create_timer(0.05).timeout
		t += 0.05
	return heroe.get("_accion") == ""


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
