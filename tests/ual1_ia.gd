extends SceneTree
## Comprueba que la ficha `ual1.tres` usa el pack UAL1 y que la IA puede
## controlarla: el modelo tiene los clips mapeados, el cuerpo los reconoce y el
## cerebro mueve al enemigo con locomoción UAL1.

var fallos := 0


func _initialize() -> void:
	var ficha := load("res://definiciones/ual1.tres") as DefinicionPersonaje
	_check(ficha != null, "existe definiciones/ual1.tres")
	if ficha == null:
		_finalizar()
		return
	_check(ficha.ia != null, "la ficha UAL1 declara DefinicionIA")
	_check(ficha.cuerpo != null and ficha.cuerpo.modelo_3d != null,
		"la ficha UAL1 usa un modelo 3D")

	# Los nombres del mapping deben existir de verdad en el GLB.
	var glb: Node = load("res://assets/UAL1_Standard.glb").instantiate()
	root.add_child(glb)
	await process_frame
	var aps: Array = glb.find_children("*", "AnimationPlayer", true, false)
	_check(not aps.is_empty(), "el GLB UAL1 trae AnimationPlayer")
	var ap: AnimationPlayer = aps[0] if not aps.is_empty() else null
	if ficha.cuerpo and ap:
		for logico in ["idle", "walk", "run", "crouch_idle", "crouch_walk",
				"attack", "hurt", "die", "roll"]:
			var clip := str(ficha.cuerpo.animaciones_3d.get(logico, ""))
			_check(clip != "" and ap.has_animation(clip),
				"%s -> %s existe en UAL1" % [logico, clip])
		_check(not ap.has_animation("walk_left"),
			"UAL1 Standard no trae strafe izquierdo (se deja sin mapear)")
	glb.queue_free()
	await process_frame

	# La escena reutilizable que se puede arrastrar a una plaza.
	var escena_ual1: Node = load("res://scenes/enemigo_ual1.tscn").instantiate()
	root.add_child(escena_ual1)
	await process_frame
	_check(escena_ual1.animacion.puede("walk"),
		"scenes/enemigo_ual1.tscn monta el cuerpo UAL1")
	escena_ual1.queue_free()
	await process_frame

	# Integración: un Enemigo con esta ficha en la plaza, controlado por la IA.
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var enemigo: Node = load("res://scenes/abade.tscn").instantiate()
	enemigo.set_script(load("res://scripts/enemigo.gd"))
	enemigo.set("definicion", ficha)
	enemigo.set("sparring", false)
	enemigo.set("estatico", false)
	enemigo.set("atacar", false)
	enemigo.global_position = Vector2(360, 500)
	escena.get_node("Mundo").add_child(enemigo)
	for i in 5:
		await physics_frame
	var cerebro: CerebroIA = enemigo.get("cerebro") as CerebroIA
	_check(cerebro != null and not cerebro.usando_legado(),
		"la IA nueva controla al enemigo UAL1")
	_check(enemigo.animacion.cuerpo != null and enemigo.animacion.puede("walk"),
		"el cuerpo reconoce walk de UAL1")
	_check(enemigo.animacion.puede("run"), "el cuerpo reconoce run de UAL1")
	_check(enemigo.animacion.puede("crouch_idle"),
		"el cuerpo reconoce crouch_idle de UAL1")
	_check(not enemigo.animacion.puede("walk_left"),
		"no inventa strafe que UAL1 no tiene")

	var heroe := escena.get_node("Mundo/Abade") as Node2D
	heroe.global_position = Vector2(900, 450)
	enemigo.global_position = Vector2(480, 630)
	cerebro.configurar(enemigo)
	await physics_frame
	cerebro.recibir_dano(1.0, heroe)
	var inicio: Vector2 = enemigo.global_position
	var movido := false
	var loc: String = ""
	for i in 180:
		await physics_frame
		loc = enemigo.animacion.cuerpo.animacion_actual()
		if enemigo.global_position.distance_to(inicio) > 24.0:
			movido = true
			break
	_check(movido, "la IA lo desplaza con la locomoción UAL1")
	_check(loc in ["walk", "run"],
		"la animación lógica en movimiento es walk/run (%s)" % loc)

	_finalizar()


func _finalizar() -> void:
	print("ual1_ia: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
