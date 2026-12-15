extends SceneTree
## Fase 2.4 (transiciones entre animaciones): comprueba
##  - las mezclas por pareja (`origen>destino`) mandan sobre las del destino;
##  - la locomoción conserva la fase del ciclo al cambiar de clip;
##  - las acciones empiezan desde su inicio, sin heredar la fase anterior;
##  - las mezclas se pueden sobrescribir por personaje.

var cuerpo
var arbol: AnimationTree
var trans: AnimationNodeTransition


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Artzai")
	var enemigo: Node2D = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(3000, 3000)
	heroe.global_position = Vector2(600, 420)
	cuerpo = heroe.get("_cuerpo")
	arbol = cuerpo.get("_arbol")
	trans = arbol.tree_root.get_node("accion")
	# Control manual: el árbol solo avanza cuando lo pide el test.
	heroe.set_physics_process(false)
	cuerpo.set_process(false)

	print("--- mezclas por pareja")
	_cambiar("walk")
	_cambiar("run")
	_imprimir("walk>run", 0.1)
	_cambiar("walk")
	_imprimir("run>walk", 0.15)
	_cambiar("walk_right")
	_imprimir("walk>walk_right", 0.12)
	_cambiar("walk")
	_imprimir("walk_right>walk", 0.12)
	_cambiar("idle")
	_imprimir("walk>idle", 0.2)

	_cambiar("standing_melee_combo_attack_ver_3_1")
	_cambiar("idle")
	_imprimir("standing_melee_combo_attack_ver_3_1>idle", 0.25)

	_cambiar("block")
	_cambiar("defense_walk")
	_imprimir("block>defense_walk", 0.1)
	_cambiar("block")
	_imprimir("defense_walk>block", 0.1)

	print("\n--- sincronía de fase")
	_cambiar("walk")
	_fase("walk", 0.5)
	var fase_antes: float = cuerpo.call("_fase_actual")
	_cambiar("run")
	var fase_run: float = cuerpo.call("_fase_actual")
	print("walk->run: antes=", snappedf(fase_antes, 0.01), " despues=", snappedf(fase_run, 0.01),
		" desvio=", snappedf(absf(fase_run - fase_antes), 0.01), " (esperado ~0)")

	_cambiar("walk")
	_fase("walk", 0.3)
	fase_antes = cuerpo.call("_fase_actual")
	_cambiar("walk_left")
	var fase_lado: float = cuerpo.call("_fase_actual")
	print("walk->walk_left: desvio=", snappedf(absf(fase_lado - fase_antes), 0.01),
		" (esperado ~0)")

	print("\n--- las acciones no heredan la fase")
	_cambiar("walk")
	_fase("walk", 0.5)
	_cambiar("standing_melee_combo_attack_ver_3_1")
	var fase_ataque: float = cuerpo.call("_fase_actual")
	print("walk->standing_melee_combo_attack_ver_3_1: fase=", snappedf(fase_ataque, 0.01), " (esperado 0)")

	print("\n--- sobrescritura por personaje")
	cuerpo.mezclas["walk>run"] = 0.07
	_cambiar("walk")
	_cambiar("run")
	print("walk>run personalizada=", snappedf(trans.xfade_time, 0.01), " (esperado 0.07)")
	cuerpo.mezclas["walk>run"] = 0.1
	quit()


## Cambia de animación y deja que el árbol aplique el seek/transición.
func _cambiar(nombre: String) -> void:
	cuerpo.call("poner", nombre, 2)
	cuerpo.call("_process", 0.0)


## Salta la animación activa a una fase normalizada.
func _fase(nombre: String, fase: float) -> void:
	var longitud: float = cuerpo.call("_longitud", nombre)
	cuerpo.call("_buscar", longitud * fase)
	cuerpo.call("_process", 0.0)


func _imprimir(par: String, esperado: float) -> void:
	print(par, "=", snappedf(trans.xfade_time, 0.01),
		" entrada=", cuerpo.call("entrada_actual"),
		" (esperado ", esperado, ")")
