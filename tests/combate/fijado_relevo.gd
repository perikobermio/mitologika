extends SceneTree
## Relevo automático del fijado: si el objetivo muere o desaparece y queda otro
## candidato, el héroe fija al más cercano sin soltar el modo fijado ni dejar
## marcadores huérfanos. Sin candidatos conserva el fijado sin objetivo y no se
## reengancha a los que aparezcan después. El sparring muere temporalmente: se
## releva al morir y al revivir no recupera el fijado.

const MARCADOR := "res://scripts/marcador_objetivo.gd"

var fallos := 0
var escena: Node
var mundo: Node2D
var heroe: Node


func _initialize() -> void:
	escena = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame

	mundo = escena.get_node("Mundo")
	heroe = escena.get_node("Mundo/Artzai")
	heroe.set_physics_process(false)
	# Aislar la prueba: la plaza trae el maniquí y Warrok. El controlador se
	# actualiza a mano para que cada caso sea determinista.
	for n in get_nodes_in_group("enemigos"):
		n.queue_free()
	await process_frame
	heroe.global_position = Vector2(600, 420)
	await physics_frame

	# --- Dos candidatos: al morir el fijado se releva al otro ---------------
	var e1 := _crear_enemigo(Vector2(800, 420), false)
	var e2 := _crear_enemigo(Vector2(1000, 420), false)
	await physics_frame
	_check(_candidatos().size() == 2, "hay dos enemigos fijables")
	heroe.call("_fijar", e1)
	await process_frame
	_check(heroe.objetivo.fijado and heroe.objetivo.objetivo == e1,
		"el primero queda fijado")
	_check(_marcadores().size() == 1 and _marcador_de() == e1,
		"su marcador es el único y apunta al fijado")

	_matar(e1)
	heroe.objetivo.actualizar()
	_check(heroe.objetivo.fijado, "al morir el fijado se conserva el modo fijado")
	_check(heroe.objetivo.objetivo == e2,
		"el relevo fija al único candidato que queda")
	await process_frame
	_check(_marcadores().size() == 1,
		"no queda el marcador anterior huérfano")
	_check(_marcador_de() == e2 and _marcador_sobre(e2),
		"el marcador nuevo aparece sobre el enemigo correcto")

	# --- Un solo candidato: no se fija a nadie ------------------------------
	heroe.objetivo.soltar()
	e2.queue_free()
	if is_instance_valid(e1):
		e1.queue_free()
	await process_frame
	var e3 := _crear_enemigo(Vector2(800, 420), false)
	await physics_frame
	heroe.call("_fijar", e3)
	await process_frame
	_matar(e3)
	heroe.objetivo.actualizar()
	await process_frame
	_check(heroe.objetivo.fijado, "sin candidatos el modo fijado sigue activo")
	_check(heroe.objetivo.objetivo == null,
		"sin candidatos no se inventa un objetivo")
	_check(_marcadores().is_empty(), "sin objetivo no queda marcador")

	# --- Desaparición (queue_free) con otro candidato -----------------------
	var e4 := _crear_enemigo(Vector2(700, 420), false)
	var e5 := _crear_enemigo(Vector2(900, 420), false)
	await physics_frame
	heroe.call("_fijar", e4)
	await process_frame
	e4.queue_free()
	# `queue_free` mantiene el nodo vivo hasta el final del frame; el relevo
	# llega en cuanto desaparece de verdad.
	await process_frame
	heroe.objetivo.actualizar()
	_check(heroe.objetivo.fijado and heroe.objetivo.objetivo == e5,
		"si el fijado desaparece con otro candidato, hay relevo")
	await process_frame
	_check(_marcadores().size() == 1 and _marcador_de() == e5,
		"el relevo por desaparición deja un solo marcador sobre el nuevo")

	# --- El relevo respeta la lista de candidatos ---------------------------
	var muerto := _crear_enemigo(Vector2(820, 420), false)
	var fuera := _crear_enemigo(Vector2(9000, 420), false)
	var valido := _crear_enemigo(Vector2(1000, 420), false)
	await physics_frame
	_matar(muerto)
	fuera.global_position = Vector2(9000, 420)
	await physics_frame
	heroe.call("_fijar", e5)
	await process_frame
	_matar(e5)
	heroe.objetivo.actualizar()
	_check(heroe.objetivo.objetivo == valido,
		"el relevo no fija a un muerto ni a uno fuera de pantalla")
	_check(_marcador_de() == valido, "el marcador sigue al candidato válido")

	# --- Sparring: relevo al morir y sin recuperar el fijado al revivir -----
	valido.global_position = Vector2(9000, 420)
	await physics_frame
	var sparring := _crear_enemigo(Vector2(700, 420), true)
	var otro := _crear_enemigo(Vector2(900, 420), false)
	await physics_frame
	heroe.call("_fijar", sparring)
	await process_frame
	_matar(sparring)
	heroe.objetivo.actualizar()
	_check(heroe.objetivo.fijado and heroe.objetivo.objetivo == otro,
		"el sparring también se releva al morir")
	await create_timer(1.6).timeout
	_check(not sparring.get("_muerto"), "el sparring revive")
	heroe.objetivo.actualizar()
	_check(heroe.objetivo.objetivo == otro,
		"al revivir el sparring no recupera el fijado")

	_finalizar()


## Enemigo genérico, quieto y sin IA para controlar los candidatos.
func _crear_enemigo(pos: Vector2, sparring: bool) -> Node:
	var e: Node = load("res://scenes/artzai.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	e.set("sparring", sparring)
	e.set("estatico", true)
	e.set("atacar", false)
	e.global_position = pos
	mundo.add_child(e)
	e.set_physics_process(false)
	return e


func _matar(e: Node) -> void:
	e.recibir_golpe(9999.0, heroe)


func _candidatos() -> Array:
	return heroe.detector_objetivos.candidatos(heroe.get("grupo_objetivos"))


## Los marcadores cuelgan de la escena actual o, en las pruebas, de la raíz.
func _marcadores() -> Array:
	var encontrados := []
	var raiz: Node = current_scene
	if raiz == null:
		raiz = root
	for n in raiz.get_children():
		var s = n.get_script()
		if s != null and s.resource_path == MARCADOR and not n.is_queued_for_deletion():
			encontrados.append(n)
	return encontrados


func _marcador_de():
	var lista := _marcadores()
	if lista.is_empty():
		return null
	var o = lista[0].get("objetivo")
	return o if is_instance_valid(o) else null


func _marcador_sobre(e: Node) -> bool:
	var lista := _marcadores()
	if lista.is_empty():
		return false
	var m: Node2D = lista[0]
	return absf(m.global_position.x - e.global_position.x) < 2.0 \
		and m.global_position.y < e.global_position.y


func _finalizar() -> void:
	print("fijado_relevo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
