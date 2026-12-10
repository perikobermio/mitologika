extends SceneTree
## Fase 4.1: ataque doble y triple. Encadenado dentro de la ventana, reinicio
## del combo, pulsación tardía ignorada, interrupción y daño por golpe.

var fallos := 0
var enemigo: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node("Mundo/Enemigo")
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


## 1 → 2 → 3 con pulsaciones dentro de la ventana y un golpe por ataque.
func _probar_combo_completo(heroe: Node) -> void:
	_reiniciar(heroe)
	heroe.call("_empezar_ataque", 1)
	await _pulsar_ataque()
	_check(await _esperar_indice(heroe, 2, 1.0), "ataca el segundo golpe")
	await _pulsar_ataque()
	_check(await _esperar_indice(heroe, 3, 1.2), "ataca el tercer golpe")
	_check(await _esperar_libre(heroe, 3.0), "el combo termina y vuelve a neutral")
	_check(heroe.combate.ataque_actual == 0, "el combo se reinicia al acabar")
	# 3 golpes de 25 + la onda del remate (20) = 95 de daño al maniquí.
	_check(is_equal_approx(enemigo.get("vida"), 5.0),
		"los tres golpes y la onda dañan una vez (vida %.0f)" % enemigo.get("vida"))


## Sin pulsar no hay segundo golpe.
func _probar_sin_pulsar(heroe: Node) -> void:
	_reiniciar(heroe)
	heroe.call("_empezar_ataque", 1)
	var hubo_segundo := await _esperar_indice(heroe, 2, 0.8)
	_check(not hubo_segundo, "sin pulsar no encadena")
	_check(await _esperar_libre(heroe, 3.0), "el golpe suelto termina en neutral")
	_check(heroe.combate.ataque_actual == 0, "no queda índice de combo")


## Pulsar después del tramo activo (en la recuperación) no encadena.
func _probar_pulsacion_tardia(heroe: Node) -> void:
	_reiniciar(heroe)
	heroe.call("_empezar_ataque", 1)
	await create_timer(0.55).timeout   # fin_golpe está en 0.40 s
	await _pulsar_ataque()
	_check(not heroe.combate.cola_ataque, "la pulsación tardía no se encola")
	_check(await _esperar_libre(heroe, 3.0), "el ataque termina sin encadenar")
	_check(heroe.combate.ataque_actual == 0, "el combo no arranca fuera de ventana")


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
	if heroe.get("_accion") != "":
		heroe.estados.forzar("")
	heroe.combate.reiniciar()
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
