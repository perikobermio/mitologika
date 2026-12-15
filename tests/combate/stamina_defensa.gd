extends SceneTree
## Fases 5 y 6 del roadmap: stamina de defensa.
##  - bloquear un impacto paga `coste_bloqueo` y reduce el daño;
##  - sin stamina el bloqueo se rompe: el daño pasa entero y la guardia cae;
##  - el parry paga `coste_parry` y no arranca sin stamina;
##  - la voltereta paga `coste_voltereta` y no arranca sin stamina.

var fallos := 0
var heroe: Node
var enemigo: Node
var estado: Node
var est: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	estado = root.get_node("Estado")
	enemigo.set_physics_process(false)
	enemigo.set("sparring", false)
	enemigo.set("atacar", false)
	est = heroe.get("estados")
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(760, 420)
	heroe.set("sparring", false)
	await process_frame

	await _probar_bloqueo()
	await _probar_guardia_rota()
	await _probar_parry()
	await _probar_voltereta()

	print("stamina_defensa: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_bloqueo() -> void:
	_reiniciar()
	_preparar_guardia()
	var ps0: float = estado.ps
	heroe.call("recibir_golpe", 10.0, enemigo)
	await process_frame
	_check(is_equal_approx(estado.stamina, estado.stamina_max - heroe.coste_bloqueo),
		"bloquear paga coste_bloqueo (%d)" % roundi(heroe.coste_bloqueo))
	_check(is_equal_approx(ps0 - estado.ps, 2.0),
		"bloquear sigue reduciendo el daño al 20%% (recibido %.1f)" % (ps0 - estado.ps))
	_check(est.accion == "block", "el bloqueo con stamina mantiene la guardia")


func _probar_guardia_rota() -> void:
	_reiniciar()
	_preparar_guardia()
	estado.stamina = heroe.coste_bloqueo - 1.0
	var ps0: float = estado.ps
	var stamina0: float = estado.stamina
	heroe.call("recibir_golpe", 10.0, enemigo)
	await process_frame
	_check(is_equal_approx(ps0 - estado.ps, 10.0),
		"sin stamina el daño pasa entero (recibido %.1f)" % (ps0 - estado.ps))
	_check(est.accion != "block", "sin stamina la guardia se rompe")
	_check(is_equal_approx(estado.stamina, stamina0),
		"la guardia rota no descuenta stamina que no existe")
	_check(est.accion == "hurt", "la reacción de daño deja al héroe expuesto")


func _probar_parry() -> void:
	_reiniciar()
	estado.stamina = 0.0
	heroe.defensa.empezar_parry()
	_check(est.accion != "parry", "sin stamina el parry no arranca")
	_check(is_equal_approx(estado.stamina, 0.0), "el parry fallido no deja stamina negativa")

	_reiniciar()
	estado.stamina = heroe.coste_parry + 2.0
	heroe.defensa.empezar_parry()
	_check(est.accion == "parry", "con stamina el parry arranca")
	_check(is_equal_approx(estado.stamina, 2.0),
		"el parry descuenta coste_parry (%d)" % roundi(heroe.coste_parry))
	heroe.defensa.cancelar_parry()
	_reiniciar()


func _probar_voltereta() -> void:
	_reiniciar()
	estado.stamina = 0.0
	heroe.defensa.empezar_esquiva(Vector2.RIGHT)
	_check(est.accion != "roll", "sin stamina la voltereta no arranca")

	_reiniciar()
	estado.stamina = heroe.coste_voltereta + 5.0
	heroe.defensa.empezar_esquiva(Vector2.RIGHT)
	_check(est.accion == "roll", "con stamina la voltereta arranca")
	_check(is_equal_approx(estado.stamina, 5.0),
		"la voltereta descuenta coste_voltereta (%d)" % roundi(heroe.coste_voltereta))
	_reiniciar()


func _preparar_guardia() -> void:
	est.forzar("block")
	heroe.defensa.empezar_bloqueo()
	# La guardia solo cubre el arco frontal: se encara al atacante.
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))


func _reiniciar() -> void:
	if est.accion != "":
		est.forzar("")
	heroe.combate.reiniciar()
	heroe.defensa.cancelar_parry()
	heroe.defensa.t_reaccion = 0.0
	heroe.movimiento.parar_retroceso()
	heroe.animacion.liberar()
	heroe.animacion.poner("idle")
	heroe.buffer.limpiar()
	estado.ps = estado.ps_max
	estado.stamina = estado.stamina_max
	estado._sin_stamina = 0.0


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
