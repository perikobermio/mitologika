extends SceneTree
## El maniquí de la plaza usa la ficha del héroe (`sparring.tres`) para que la
## IA se pueda probar con su mismo cuerpo, animaciones y combo. Este test fija
## ese contrato: ficha, modelo, clips, golpes y arranque del primer ataque.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Abade")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)

	# Ficha: el fallback por `sparring` carga la definición nueva y no la del
	# enemigo genérico.
	var def: DefinicionPersonaje = enemigo.get("definicion")
	_check(def != null, "el sparring tiene definición")
	if def == null:
		_finalizar()
		return
	_check(def.resource_path.ends_with("definiciones/sparring.tres"),
		"el sparring carga sparring.tres")
	_check(def.nombre == "sparring", "la ficha se llama sparring")
	_check(def.grupo_propio == "enemigos", "el sparring va al grupo enemigos")
	_check(def.grupo_objetivos == "heroe", "el sparring busca al héroe")
	_check(is_equal_approx(def.magia_base, 0.0) and is_equal_approx(def.recarga_magia, 0.0)
		and def.magias.is_empty(), "el sparring no tiene magia")
	_check(def.zona_cuerpo != null and is_equal_approx(def.zona_cuerpo.radio, 18.0),
		"el hurtbox del cuerpo tiene radio 18 (2× el Abade)")
	_check(def.movimiento != null and is_equal_approx(def.movimiento.radio_pies, 9.0),
		"los pies usan radio 9 (36 px de alto con escala 2)")
	# Las fases de ataque son datos del cuerpo, no el flag `sparring`.
	_check(def.cuerpo != null and def.cuerpo.usar_fases_ataque,
		"la ficha del sparring activa usar_fases_ataque")
	var def_generica: DefinicionPersonaje = load("res://definiciones/enemigo.tres")
	_check(def_generica.cuerpo != null and not def_generica.cuerpo.usar_fases_ataque,
		"el enemigo genérico conserva el ataque sin fases")

	# El maniquí es una instancia 2× del héroe: comparte sus fases de golpe y
	# golpea en el contacto real del hacha, no por el retardo del enemigo legado.
	var cuerpo_fases = enemigo.animacion.cuerpo
	_check(cuerpo_fases != null, "el sparring monta su Cuerpo3D")
	if cuerpo_fases:
		_check(bool(cuerpo_fases.get("usar_fases_ataque")),
			"el Cuerpo3D del sparring usa fases de ataque")
	_check(bool(enemigo.combate.impacto_sincronizado),
		"el combate del sparring sincroniza el impacto con el hacha")

	# Mismo modelo que el héroe: así se ven sus mismos clips y estelas.
	var modelo_e: PackedScene = def.cuerpo.modelo_3d if def.cuerpo else null
	var modelo_h: PackedScene = heroe.definicion.cuerpo.modelo_3d
	_check(modelo_e != null and modelo_h != null, "ambos tienen modelo 3D")
	if modelo_e and modelo_h:
		_check(modelo_e.resource_path == modelo_h.resource_path,
			"el modelo del sparring es el del Abade (%s)" % modelo_e.resource_path)
		_check(modelo_e.resource_path.ends_with("brute/brute.glb"),
			"el modelo es el Brute")

	# Animaciones que necesita el moveset del héroe.
	for nombre in ["attack", "attack2", "attack3", "attack3_simple", "hurt", "die"]:
		_check(enemigo.animacion.puede(nombre),
			"existe la animación %s" % nombre)

	# Combo idéntico al del Abade: ids, daño, coste, tiempos y zona.
	var combo_e: DefinicionCombo = def.combo_por_id("doble_tajo_y_salto")
	var combo_h: DefinicionCombo = heroe.definicion.combo_por_id("doble_tajo_y_salto")
	_check(combo_e != null, "el sparring declara doble_tajo_y_salto")
	_check(combo_h != null, "el Abade declara doble_tajo_y_salto")
	if combo_e and combo_h:
		_check(def.combo_inicial == "doble_tajo_y_salto",
			"el combo inicial es doble_tajo_y_salto")
		_check(combo_e.total() == 3, "el combo del sparring tiene tres golpes")
		_check(combo_h.total() == 3, "el combo del Abade tiene tres golpes")
		for i in range(1, mini(combo_e.total(), combo_h.total()) + 1):
			var a: DefinicionAtaque = combo_e.ataque(i)
			var b: DefinicionAtaque = combo_h.ataque(i)
			_check(a != null and b != null, "existe el golpe %d en ambos combos" % i)
			if a == null or b == null:
				continue
			_check(a.id == b.id, "el golpe %d copia el id (%s)" % [i, b.id])
			_check(a.animacion == b.animacion,
				"el golpe %d usa la animación %s" % [i, b.animacion])
			_check(is_equal_approx(a.dano, b.dano),
				"el golpe %d copia el daño (%.0f)" % [i, b.dano])
			_check(is_equal_approx(a.coste_stamina, b.coste_stamina),
				"el golpe %d copia el coste (%.0f)" % [i, b.coste_stamina])
			_check(is_equal_approx(a.anticipacion, b.anticipacion)
				and is_equal_approx(a.activo, b.activo)
				and is_equal_approx(a.recuperacion, b.recuperacion),
				"el golpe %d copia anticipación/activo/recuperación" % i)
			_check(a.onda == b.onda, "el golpe %d copia la onda" % i)
			_check(a.zona != null and b.zona != null
				and a.zona.forma == b.zona.forma
				and is_equal_approx(a.zona.radio, b.zona.radio * 2.0)
				and is_equal_approx(a.zona.angulo, b.zona.angulo),
				"el golpe %d duplica la zona del Abade (radio %.0f)" % [
					i, a.zona.radio if a.zona else 0.0])
			if i == 3 and a != null and b != null:
				_check(a.onda and b.onda, "el tercer golpe conserva la onda")
				_check(is_equal_approx(a.zona.radio * a.onda_radio_mult, 280.0),
					"la onda del remate usa el radio 140 × 2 = 280")
		var ac: DefinicionAtaque = combo_e.ataque_corto
		var bc: DefinicionAtaque = combo_h.ataque_corto
		_check(ac != null and bc != null, "ambos declaran ataque_corto")
		if ac and bc:
			_check(ac.id == bc.id and ac.animacion == bc.animacion,
				"el ataque corto copia id y animación")
			_check(is_equal_approx(ac.dano, bc.dano)
				and is_equal_approx(ac.coste_stamina, bc.coste_stamina),
				"el ataque corto copia daño y coste")
			_check(not ac.onda and not bc.onda, "el ataque corto no lleva onda")
			_check(ac.zona != null and bc.zona != null
				and is_equal_approx(ac.zona.radio, bc.zona.radio * 2.0),
				"el ataque corto duplica la zona del Abade (radio %.0f)" % [
					ac.zona.radio if ac.zona else 0.0])

	# El primer golpe arranca sobre el maniquí y usa el clip `attack`.
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.estadisticas.stamina = enemigo.stamina_max
	var ok: bool = enemigo.combate.empezar_ataque(1)
	_check(ok, "empezar_ataque(1) arranca en el sparring")
	if ok:
		_check(enemigo.combate.ataque_def != null
			and enemigo.combate.ataque_def.id == "attack",
			"el primer golpe es attack")
		_check(enemigo.combate.ataque_def.animacion == "attack",
			"el primer golpe usa la animación attack")
		_check(enemigo.estados.accion == "attack",
			"el estado entra en attack")
		var cuerpo = enemigo.animacion.cuerpo
		if cuerpo:
			_check(cuerpo.animacion_actual() == "attack",
				"el modelo reproduce attack")

	_finalizar()


func _finalizar() -> void:
	print("sparring_movset: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
