extends SceneTree
## Fijado «visible o alertado»: un enemigo con IA alertada se puede adquirir
## aunque una pared corte la línea de visión. Sin alerta, sin IA (LEGADO) o
## fuera de pantalla, no se adquiere. El fijado no abre la puerta a golpear a
## través del muro: `Hitbox` sigue exigiendo línea de visión.

const GRUPO := "enemigos"

var fallos := 0
var mundo: Node2D
var heroe: Node
var ia: Node
var legado: Node
var muro: StaticBody2D


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame

	mundo = escena.get_node("Mundo")
	heroe = escena.get_node("Mundo/Abade")
	ia = escena.get_node("Mundo/Enemigo")

	# Aislar la prueba: la plaza trae Warrok y el maniquí. Warrok podría estar
	# ya alertado y ensuciar la lista de candidatos.
	for n in get_nodes_in_group(GRUPO):
		if n != ia:
			n.queue_free()
	await process_frame

	heroe.set_physics_process(false)
	ia.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	ia.global_position = Vector2(800, 420)
	await physics_frame

	_check(heroe.detector_objetivos.linea_vision(ia),
		"sin muro, el héroe ve al enemigo")
	_check(not ia.call("esta_alerta"),
		"el enemigo en PATRULLA no está alertado")

	# Pared determinista entre el héroe y ambos enemigos. El rayo de visión y el
	# de la hitbox usan Capas.MUNDO, así que un StaticBody2D basta.
	muro = _crear_muro(Vector2(700, 420), Vector2(40, 320))
	await physics_frame

	_check(not heroe.detector_objetivos.linea_vision(ia),
		"el muro tapa la línea de visión del enemigo con IA")

	legado = _crear_legado(Vector2(800, 560))
	await physics_frame
	_check(not heroe.detector_objetivos.linea_vision(legado),
		"el muro tapa la línea de visión del enemigo LEGADO")
	_check(not legado.call("esta_alerta"),
		"un enemigo sin DefinicionIA nunca está alertado")

	var lista := _candidatos()
	_check(not _contiene(lista, ia),
		"en PATRULLA y sin visión no se puede fijar")
	_check(not _contiene(lista, legado),
		"el enemigo LEGADO sin visión no es candidato")
	heroe.objetivo.alternar()
	_check(not heroe.objetivo.fijado,
		"sin candidatos el fijado no se activa")

	# Alertar por daño es determinista y no depende del cono ni del oído.
	var cerebro: CerebroIA = ia.get("cerebro")
	cerebro.recibir_dano(1.0, heroe)
	_check(ia.call("esta_alerta"),
		"tras recibir daño el enemigo con IA está alertado")
	_check(not heroe.detector_objetivos.linea_vision(ia),
		"sigue sin línea de visión: el muro no desaparece")

	# Un alertado fuera de pantalla no se adquiere: se conserva ese requisito.
	ia.global_position = Vector2(2000, 420)
	await physics_frame
	_check(not _contiene(_candidatos(), ia),
		"alertado pero fuera de pantalla no es candidato")
	heroe.objetivo.alternar()
	_check(not heroe.objetivo.fijado,
		"alertado fuera de pantalla no se fija")
	ia.global_position = Vector2(800, 420)
	await physics_frame

	heroe.objetivo.alternar()
	_check(heroe.objetivo.fijado and heroe.objetivo.objetivo == ia,
		"alertado y en pantalla se fija aunque el muro tape la visión")
	_check(not heroe.detector_objetivos.linea_vision(ia),
		"el fijado se hace a través de la pared")

	# Fijar a través del muro no permite dañar a través del muro.
	var vida_antes: float = float(ia.get("vida"))
	var ataque := DefinicionAtaque.new()
	ataque.dano = 13.0
	var zona := DefinicionZona.new()
	zona.forma = DefinicionZona.Forma.CIRCULO
	zona.radio = 500.0
	heroe.hitbox.golpear(ataque, zona, Vector2.RIGHT, 1.0)
	await process_frame
	_check(is_equal_approx(float(ia.get("vida")), vida_antes),
		"la hitbox respeta el muro y no daña al objetivo fijado")

	# Perder la alerta no rompe un fijado ya activo; solo se pierde al soltar o
	# al morir/desaparecer.
	cerebro.modos.cambiar(MaquinaModosIA.PATRULLA)
	cerebro.percepcion.consciencia = 0.0
	_check(not ia.call("esta_alerta"), "el enemigo deja de estar alertado")
	heroe.objetivo.actualizar()
	_check(heroe.objetivo.fijado and heroe.objetivo.objetivo == ia,
		"el fijado se mantiene al perder la alerta")

	# LEGADO aislado: aunque lo golpeen, sigue sin poder fijarse tras la pared.
	heroe.objetivo.soltar()
	ia.queue_free()
	await process_frame
	_check(not heroe.detector_objetivos.linea_vision(legado),
		"el LEGADO sigue tras la pared")
	legado.get("cerebro").recibir_dano(1.0, heroe)
	_check(not legado.call("esta_alerta"),
		"el daño no alerta a un enemigo LEGADO")
	_check(not _contiene(_candidatos(), legado),
		"el LEGADO sigue sin ser candidato")
	heroe.objetivo.alternar()
	_check(not heroe.objetivo.fijado,
		"el enemigo LEGADO tras la pared no se puede fijar")

	_finalizar()


func _candidatos() -> Array:
	return heroe.detector_objetivos.candidatos(GRUPO)


func _contiene(lista: Array, nodo: Node) -> bool:
	for c in lista:
		if c == nodo:
			return true
	return false


func _crear_muro(centro: Vector2, tam: Vector2) -> StaticBody2D:
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "MuroPruebaFijado"
	cuerpo.collision_layer = Capas.MUNDO
	cuerpo.collision_mask = 0
	cuerpo.global_position = centro
	var forma := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = tam
	forma.shape = rect
	cuerpo.add_child(forma)
	mundo.add_child(cuerpo)
	return cuerpo


## Enemigo con `enemigo.tres`: sin `DefinicionIA`, el cerebro se queda en LEGADO.
func _crear_legado(pos: Vector2) -> Node:
	var e: Node = load("res://scenes/abade.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	e.set("sparring", false)
	e.set("estatico", true)
	e.set("atacar", false)
	e.global_position = pos
	mundo.add_child(e)
	e.set_physics_process(false)
	return e


func _finalizar() -> void:
	print("fijado_alerta: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
