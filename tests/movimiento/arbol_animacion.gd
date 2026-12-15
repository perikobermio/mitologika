extends SceneTree
## Fase 2.3 (AnimationTree): comprueba que
##  - el cuerpo 3D crea un AnimationTree activo que sustituye al AnimationPlayer;
##  - hay una entrada por animación del modelo y la de reposo o idle;
##  - las mezclas de la definición se aplican al cambiar de entrada;
##  - pararse pasa a la entrada de reposo (o idle, si el modelo la trae);
##  - las acciones sin bucle siguen avisando con accion_terminada;
##  - retener congela la animación y liberar la deja seguir;
##  - el árbol se puede exportar como escena para verlo en el editor.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Artzai")
	var enemigo: Node2D = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	enemigo.global_position = Vector2(2000, 420)
	heroe.global_position = Vector2(500, 420)
	var cuerpo = heroe.get("_cuerpo")
	var arbol: AnimationTree = cuerpo.get("_arbol")
	var ap: AnimationPlayer = cuerpo.get("_ap")
	var entradas: Dictionary = cuerpo.get("_entradas")
	print("arbol: existe=", arbol != null, " activo=", arbol.active, " ap_activo=", ap.active,
		" (esperado true, true, false)")
	print("entradas: walk=", entradas.has("walk"), " run=", entradas.has("run"),
		" die=", entradas.has("die"), " estocada=", entradas.has("estocada"),
		" idle=", entradas.has("idle"), " reposo=", entradas.has(ArbolAnimacion.REPOSO),
		" (esperado true x5 + idle, sin reposo)")

	await create_timer(0.3).timeout
	print("quieto: entrada=", cuerpo.entrada_actual(), " (esperado idle)")

	# Andar: entra en walk con la mezcla de locomoción (idle>walk).
	heroe.call("mirar", 2)   # mira al este para que el primer clip sea walk
	_stick(Vector2.RIGHT)
	await create_timer(0.3).timeout
	var trans := arbol.tree_root.get_node("accion") as AnimationNodeTransition
	print("andar: entrada=", cuerpo.entrada_actual(), " xfade=", trans.xfade_time,
		" (esperado walk, 0.2)")
	_stick(Vector2.ZERO)
	await create_timer(0.4).timeout
	print("parar: entrada=", cuerpo.entrada_actual(), " xfade=", trans.xfade_time,
		" (esperado idle, 0.2)")

	# Acción sin bucle: accion_terminada sigue llegando (antes animation_finished).
	var terminadas: Array[String] = []
	cuerpo.accion_terminada.connect(func(n): terminadas.append(n))
	Input.action_press("rodar")
	await physics_frame
	Input.action_release("rodar")
	await create_timer(1.5).timeout
	print("rodar: terminadas=", terminadas, " (esperado contiene roll)")

	# Retener / liberar: con la escala a 0 la posición no avanza. (El héroe se
	# detiene para que su controlador no cambie la animación.)
	heroe.set_physics_process(false)
	cuerpo.poner("die", 0)
	cuerpo.retener(0.2)
	await create_timer(0.6).timeout
	var p1: float = cuerpo._posicion()
	await create_timer(0.3).timeout
	var p2: float = cuerpo._posicion()
	print("retener: congelada=", is_equal_approx(p1, p2), " en=", snappedf(p1, 0.05),
		" (esperado true, ~0.2)")
	cuerpo.liberar()
	await create_timer(0.3).timeout
	print("liberar: avanza=", cuerpo._posicion() > p2, " (esperado true)")

	# Exportar el árbol a una escena del editor.
	var ruta := "user://arbol_prueba.tscn"
	var err: int = cuerpo.exportar_arbol(ruta)
	var copia: Node = (load(ruta) as PackedScene).instantiate() if err == OK else null
	var arbol_copia: Array = copia.find_children("*", "AnimationTree", true, false) if copia else []
	print("exportar: ok=", err == OK, " con_arbol=", not arbol_copia.is_empty(),
		" (esperado true, true)")
	if copia:
		copia.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	quit()


func _stick(d: Vector2) -> void:
	for eje in [[JOY_AXIS_LEFT_X, d.x], [JOY_AXIS_LEFT_Y, d.y]]:
		var e := InputEventJoypadMotion.new()
		e.device = 0
		e.axis = eje[0]
		e.axis_value = eje[1]
		Input.parse_input_event(e)
