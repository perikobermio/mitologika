extends SceneTree
## Combos como entidades: cada uno tiene id, nombre y sus propios ataques.
## Comprueba el combo nombrado del héroe y que una copia no comparte parámetros.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	heroe.set_physics_process(false)

	var d: DefinicionPersonaje = heroe.definicion
	_check(d.combos.size() == 1, "el héroe declara un combo")
	var combo: DefinicionCombo = d.combo_por_id("doble_tajo_y_salto")
	_check(combo != null, "existe el combo doble_tajo_y_salto")
	if combo:
		_check(combo.nombre == "Doble Tajo y Salto", "el combo tiene nombre propio")
		_check(combo.total() == 3, "el combo tiene tres golpes")
		_check(combo.ataque(3).onda, "el tercer golpe conserva la onda")
		_check(is_equal_approx(combo.multiplicador_dano(3), 1.2),
			"el tercer golpe escala 1,2")
		_check(combo.ataque_corto != null
			and combo.ataque_corto.id == "attack3_simple",
			"el combo declara el tercer golpe corto attack3_simple")
		if combo.ataque_corto:
			_check(not combo.ataque_corto.onda, "attack3_simple no lleva onda")
			_check(is_equal_approx(combo.ataque_corto.dano, 26.0)
				and is_equal_approx(combo.ataque_corto.coste_stamina, 12.0),
				"attack3_simple hace 26 y cuesta 12")
			_check(d.todos_los_ataques().has(combo.ataque_corto),
				"todos_los_ataques incluye el ataque corto")
		_check(d.combo_por_defecto() == combo, "es el combo por defecto")
		_check(combo.entrada == "atacar", "declara su acción de entrada")
		_check(not heroe.call("_permite_tercer_golpe"),
			"sin pulsación prolongada no se permite el tercer golpe")
		_check(enemigo.call("_permite_tercer_golpe"),
			"la IA/sparring permite el tercer golpe por defecto")

	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	_check(heroe.combate.empezar_combo("doble_tajo_y_salto"),
		"empezar_combo lanza el combo por id")
	_check(heroe.combate.ataque_actual == 1, "arranca por el primer golpe")
	_check(heroe.combate.combo_actual_id() == "doble_tajo_y_salto",
		"el controlador recuerda el combo activo")

	# Una copia del combo no comparte los ataques con el original.
	if combo:
		var copia := DefinicionCombo.new()
		copia.id = "prueba"
		copia.nombre = "Combo de prueba"
		for a in combo.ataques:
			copia.ataques.append((a as DefinicionAtaque).duplicate(true))
		d.combos.append(copia)
		copia.ataque(1).dano = 99.0
		_check(not is_equal_approx(combo.ataque(1).dano, 99.0),
			"los combos no comparten el daño de sus ataques")
		_check(heroe.combate.seleccionar_combo("prueba"),
			"seleccionar_combo elige el combo de prueba")
		_check(heroe.combate.total_combo() == copia.total(),
			"total_combo pasa a ser el del combo activo")
		_check(is_equal_approx(heroe.combate.ataque_por_indice(1).dano, 99.0),
			"ataque_por_indice usa el combo activo")

	# El maniquí de la plaza usa la ficha del héroe para probar la IA con su
	# mismo moveset; el enemigo genérico sigue con su ataque legado.
	var ds: DefinicionPersonaje = enemigo.definicion
	_check(ds.combo_por_id("doble_tajo_y_salto") != null,
		"el sparring usa el combo doble_tajo_y_salto")
	_check(enemigo.combate.total_combo() == 3, "el sparring tiene tres golpes")

	var dg: DefinicionPersonaje = load("res://definiciones/enemigo.tres")
	_check(dg.combos.is_empty(), "enemigo.tres no declara combos")
	_check(dg.combo_por_defecto() == null, "enemigo.tres no tiene combo por defecto")
	_check(dg.total_combo() == 1, "enemigo.tres conserva su ataque legado")

	print("combos: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
