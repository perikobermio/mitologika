extends SceneTree
## Fase IA 8.4: refuerzos al morir.
##
## Por defecto un enemigo que muere no llama a nadie. Con `pedir_refuerzos`,
## los aliados dentro de `radio_refuerzos` acuden a investigar el sitio de la
## muerte y heredan al asesino; los que están más lejos no se enteran.

var fallos := 0
var mundo: Node2D
var heroe: Node2D
var cerca: Node2D
var lejos: Node2D


func _initialize() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoRefuerzos"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(380, 420)
	mundo.add_child(heroe)
	# Más allá de la alerta normal (420 px) pero dentro de los refuerzos (600).
	cerca = _enemigo(Vector2(380 + 520, 520))
	lejos = _enemigo(Vector2(380 + 1200, 520))
	for i in 6:
		await process_frame
	heroe.set_physics_process(false)
	for e in [cerca, lejos]:
		e.set_physics_process(false)
		e.cerebro.configurar(e)
	var d: DefinicionCombateIA = cerca.cerebro.def_combate
	_check(not DefinicionCombateIA.new().pedir_refuerzos, "por defecto no pide refuerzos")
	_check(d.pedir_refuerzos, "Warrok pide refuerzos en su ficha")
	d.pedir_refuerzos = false

	await _matar(Vector2(380, 520))
	_check(cerca.cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"sin refuerzos el aliado sigue patrullando (%s)" % cerca.cerebro.modos.modo)

	d.pedir_refuerzos = true
	d.radio_refuerzos = 600.0
	var pos := Vector2(390, 530)
	await _matar(pos)
	var c: CerebroIA = cerca.cerebro
	_check(c.modos.modo == MaquinaModosIA.INVESTIGAR,
		"con refuerzos el aliado cercano acude (%s)" % c.modos.modo)
	_check(c.memoria.objetivo == heroe, "hereda al asesino como objetivo")
	_check(c.memoria.ultima_pos.distance_to(pos) < 1.0,
		"va al sitio de la muerte, no a la posición del héroe")
	_check(lejos.cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"el aliado lejano no se entera (%s)" % lejos.cerebro.modos.modo)
	d.pedir_refuerzos = false
	_finalizar()


func _enemigo(pos: Vector2) -> Node2D:
	var e: Node2D = load("res://scenes/warrok.tscn").instantiate()
	e.global_position = pos
	mundo.add_child(e)
	return e


func _matar(pos: Vector2) -> void:
	var v := _enemigo(pos)
	await process_frame
	await process_frame
	v.set_physics_process(false)
	v.call("recibir_golpe", 9999.0, heroe)
	await process_frame


func _finalizar() -> void:
	print("ia_refuerzos: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
