extends SceneTree
## La guardia solo amortigua por delante (`arco_bloqueo`): un golpe por la
## espalda pasa entero, no cuesta stamina y rompe la postura. Antes el bloqueo
## era omnidireccional.

var fallos := 0
var heroe: Node
var estado: Node
var atacante: Node2D


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	estado = root.get_node("Estado")
	# Atacante ficticio: solo hace falta su posición para medir el ángulo.
	atacante = Node2D.new()
	escena.add_child(atacante)

	await _probar_frente()
	await _probar_espalda()
	await _probar_costado_trasero()

	print("bloqueo_direccional_dano: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_frente() -> void:
	_preparar()
	atacante.global_position = heroe.global_position + Vector2(0, -60)
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(atacante.global_position))
	var ps0: float = estado.ps
	var st0: float = estado.stamina
	heroe.call("recibir_golpe", 10.0, atacante)
	_check(is_equal_approx(ps0 - estado.ps, 2.0),
		"de frente solo pasa el 20%% (recibido %.1f)" % (ps0 - estado.ps))
	_check(is_equal_approx(st0 - estado.stamina, heroe.coste_bloqueo),
		"de frente la guardia paga stamina")
	_check(heroe.get("_accion") == "block", "de frente la guardia se mantiene")


func _probar_espalda() -> void:
	_preparar()
	atacante.global_position = heroe.global_position + Vector2(0, 60)
	heroe.movimiento.encarar(
		heroe.movimiento.angulo_hacia(atacante.global_position) + PI)
	var ps0: float = estado.ps
	var st0: float = estado.stamina
	heroe.call("recibir_golpe", 10.0, atacante)
	_check(is_equal_approx(ps0 - estado.ps, 10.0),
		"por la espalda el daño pasa entero (recibido %.1f)" % (ps0 - estado.ps))
	_check(is_equal_approx(estado.stamina, st0),
		"por la espalda no se paga stamina")
	_check(heroe.get("_accion") != "block",
		"por la espalda la guardia se rompe")


func _probar_costado_trasero() -> void:
	_preparar()
	# Detrás del hombro: fuera de la media vuelta frontal.
	atacante.global_position = heroe.global_position + Vector2(-45, 45)
	heroe.movimiento.encarar(
		heroe.movimiento.angulo_hacia(atacante.global_position) + PI)
	var ps0: float = estado.ps
	heroe.call("recibir_golpe", 10.0, atacante)
	_check(is_equal_approx(ps0 - estado.ps, 10.0),
		"un golpe del costado trasero no se cubre")


func _preparar() -> void:
	heroe.estados.forzar("")
	heroe.defensa.cancelar_parry()
	heroe.combate.reiniciar()
	heroe.animacion.poner("idle")
	estado.ps = estado.ps_max
	estado.stamina = estado.stamina_max
	heroe.call("_empezar_accion", "block")


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
