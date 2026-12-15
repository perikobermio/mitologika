extends SceneTree
## Fase IA 8.4: hiperarmadura por ataque (`DefinicionAtaque.hiperarmadura`).
##
## Por defecto ningún golpe la tiene. Con ella, recibir daño durante el golpe
## no lo corta (sin `hurt`, el combo sigue); el daño entra igual. Vale para el
## enemigo y para el héroe, porque vive en la definición del ataque.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoHiperarmadura"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(600, 400)
	mundo.add_child(heroe)
	enemigo = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(600, 500)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame
	heroe.set_physics_process(false)
	enemigo.set_physics_process(false)

	_check(not DefinicionAtaque.new().hiperarmadura, "por defecto no hay hiperarmadura")
	for i in range(1, 4):
		var d: DefinicionAtaque = enemigo.combate.ataque_por_indice(i)
		_check(d != null and d.hiperarmadura == (i == 3),
			"Warrok golpe %d %s hiperarmadura" % [i, "con" if i == 3 else "sin"])
	WarrokNeutro.aplicar(enemigo)

	_probar_enemigo()
	_probar_heroe()
	_finalizar()


func _probar_enemigo() -> void:
	var def: DefinicionAtaque = enemigo.combate.ataque_por_indice(1)
	# Sin hiperarmadura: el golpe corta el ataque.
	_preparar(enemigo)
	enemigo.combate.empezar_ataque_def(def, 1)
	var vida0: float = enemigo.vida
	enemigo.call("recibir_golpe", 10.0, heroe)
	_check(enemigo.estados.accion == "hurt",
		"enemigo sin hiperarmadura: el golpe lo interrumpe (%s)" % enemigo.estados.accion)

	# Con hiperarmadura: el ataque sigue y el daño entra.
	def.hiperarmadura = true
	_preparar(enemigo)
	enemigo.combate.empezar_ataque_def(def, 1)
	vida0 = enemigo.vida
	enemigo.call("recibir_golpe", 10.0, heroe)
	_check(enemigo.estados.accion == "attack" and enemigo.combate.ataque_def == def,
		"enemigo con hiperarmadura: el ataque sigue (%s)" % enemigo.estados.accion)
	_check(is_equal_approx(vida0 - float(enemigo.vida), 10.0),
		"enemigo con hiperarmadura: el daño entra igual")
	_check(enemigo.call("reaccion_pendiente") == "",
		"enemigo con hiperarmadura: no prepara reacción al daño")
	# Fuera del ataque la hiperarmadura no protege.
	_preparar(enemigo)
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.set("sparring", true)
	enemigo.call("recibir_golpe", 10.0, heroe)
	_check(enemigo.estados.accion == "hurt",
		"sin atacar, la hiperarmadura no existe (%s)" % enemigo.estados.accion)
	enemigo.set("sparring", false)
	def.hiperarmadura = false


func _probar_heroe() -> void:
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	var ok: bool = heroe.combate.empezar_ataque(1)
	var def: DefinicionAtaque = heroe.combate.ataque_def
	_check(ok and def != null, "el héroe arranca su golpe 1")
	if def == null:
		return
	def.hiperarmadura = true
	heroe.recibir_golpe(5.0, enemigo)
	_check(heroe.estados.accion == "attack",
		"héroe con hiperarmadura: el golpe no le corta (%s)" % heroe.estados.accion)
	def.hiperarmadura = false
	heroe.recibir_golpe(5.0, enemigo)
	_check(heroe.estados.accion == "hurt",
		"héroe sin hiperarmadura: el golpe le corta (%s)" % heroe.estados.accion)


func _preparar(e: Node2D) -> void:
	e.estados.forzar("")
	e.estados.aturdido = 0.0
	e.combate.reiniciar()
	e.vida = e.vida_max
	e.set("_t_invulnerable", 0.0)
	e.call("_limpiar_reacciones")


func _finalizar() -> void:
	print("ia_hiperarmadura: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
