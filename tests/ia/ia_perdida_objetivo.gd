extends SceneTree
## Fase IA 8.4: pérdida de objetivo.
##
## Si el objetivo muere en combate, el enemigo investiga su última posición y,
## al agotar la búsqueda lejos de su zona, vuelve a casa (y se cura allí). Si
## la búsqueda acaba cerca de casa, retoma la patrulla sin más.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
var c: CerebroIA


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoPerdida"
	root.add_child(mundo)
	heroe = load("res://scenes/abade.tscn").instantiate()
	heroe.global_position = Vector2(700, 420)
	mundo.add_child(heroe)
	enemigo = load("res://scenes/warrok_enemigo.tscn").instantiate()
	enemigo.global_position = Vector2(380, 520)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame
	heroe.set_physics_process(false)
	c = enemigo.cerebro
	c.configurar(enemigo)
	var hogar := c.hogar

	# Lejos de casa (300 px > patrulla 120 + margen) y herido.
	enemigo.global_position = hogar + Vector2(300, 0)
	enemigo.vida = enemigo.vida_max * 0.5
	enemigo.set("atacar", false)
	_cocer()
	await physics_frame
	heroe.estados.muerto = true
	var vistos := {}
	var t := 0.0
	while t < 1.0:
		await physics_frame
		t += 1.0 / 60.0
		vistos[c.modos.modo] = true
	_check(vistos.has(MaquinaModosIA.INVESTIGAR),
		"objetivo muerto: investiga (%s)" % [vistos.keys()])
	_check(c.memoria.objetivo == null, "olvida al objetivo muerto")
	# Agota la búsqueda.
	c.memoria.presupuesto_busqueda = 0.01
	t = 0.0
	while t < 0.5 and c.modos.modo == MaquinaModosIA.INVESTIGAR:
		await physics_frame
		t += 1.0 / 60.0
	_check(c.modos.modo == MaquinaModosIA.VOLVER,
		"lejos de casa, al acabar la búsqueda vuelve (%s)" % c.modos.modo)
	t = 0.0
	while t < 8.0 and c.modos.modo == MaquinaModosIA.VOLVER:
		await physics_frame
		t += 1.0 / 60.0
	_check(c.modos.modo == MaquinaModosIA.PATRULLA,
		"llega a casa y patrulla (%s, %.1f s)" % [c.modos.modo, t])
	_check(is_equal_approx(enemigo.vida, enemigo.vida_max), "se cura al llegar")

	# Cerca de casa: patrulla directamente.
	enemigo.global_position = c.hogar + Vector2(20, 0)
	c.memoria.estimar(enemigo.global_position, "ruido")
	c.memoria.iniciar_busqueda(0.01)
	c.modos.cambiar(MaquinaModosIA.INVESTIGAR)
	t = 0.0
	while t < 0.5 and c.modos.modo == MaquinaModosIA.INVESTIGAR:
		await physics_frame
		t += 1.0 / 60.0
	_check(c.modos.modo == MaquinaModosIA.PATRULLA,
		"cerca de casa retoma la patrulla (%s)" % c.modos.modo)
	_finalizar()


func _cocer() -> void:
	c.modos.cambiar(MaquinaModosIA.COMBATE)
	c.percepcion.visto = true
	c.percepcion.objetivo = heroe
	c.percepcion.consciencia = 1.0
	c.memoria.objetivo = heroe
	c.memoria.recordar(heroe.global_position)


func _finalizar() -> void:
	print("ia_perdida_objetivo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
