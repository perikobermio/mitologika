extends SceneTree
## Fase 4.5: cada golpe del combo tiene su daño base y una escala de combo
## propia. Comprueba los valores y que se aplique una sola vez por golpe.

var fallos := 0
var heroe: Node
var enemigo: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	# Maniquí de daño del combo: el sparring estático (sin i-frames post-golpe,
	# que en el Warrok móvil bloquearían el segundo y el tercer golpe).
	enemigo = escena.get_node("Mundo/Warrok")
	# La plaza ya no trae un maniquí estático: se fuerza para medir daño.
	enemigo.set("estatico", true)
	var movil: Node = EscenaPrueba.warrok_movil(escena)
	if movil == null:
		movil = escena.get_node_or_null("Mundo/Enemigo")
	if movil:
		movil.set_physics_process(false)
		movil.global_position = Vector2(3000, 3000)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	await process_frame

	var combo: DefinicionCombo = heroe.definicion.combo_por_defecto()
	_check(combo != null, "el héroe tiene su combo por defecto")
	if combo:
		_check(combo.ataque(1).dano == 18.0, "attack base = 18")
		_check(combo.ataque(2).dano == 22.0, "attack2 base = 22")
		_check(combo.ataque(3).dano == 30.0, "attack3 base = 30")
		_check(is_equal_approx(combo.multiplicador_dano(1), 1.0), "attack escala 1,0")
		_check(is_equal_approx(combo.multiplicador_dano(2), 1.0), "attack2 escala 1,0")
		_check(is_equal_approx(combo.multiplicador_dano(3), 1.2), "attack3 escala 1,2")

	_probar_golpe(1, 18.0)
	_probar_golpe(2, 22.0)
	_probar_golpe(3, 36.0)

	print("dano_combo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_golpe(indice: int, esperado: float) -> void:
	_preparar()
	_check(heroe.combate.empezar_ataque(indice), "arranca el golpe %d" % indice)
	heroe.combate.abrir_ventana()
	heroe.combate.golpear()
	_check(is_equal_approx(enemigo.get("vida"), 100.0 - esperado),
		"el golpe %d hace %.0f de daño (vida %.0f)" % [
			indice, esperado, enemigo.get("vida")])
	# Repetir en la misma ventana no vuelve a dañar.
	heroe.combate.golpear()
	_check(is_equal_approx(enemigo.get("vida"), 100.0 - esperado),
		"el golpe %d solo daña una vez" % indice)
	heroe.combate.reiniciar()


func _preparar() -> void:
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)
	enemigo.global_position = Vector2(600, 350)
	enemigo.estados.forzar("")
	enemigo.set("vida", 100.0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
