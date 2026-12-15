extends SceneTree
## Prueba del rayo: alcance +10 % y daño al enemigo (a 280 px, fuera del
## alcance anterior y dentro del nuevo). El rayo pasa al héroe como atacante,
## así que el daño también fija objetivo y despierta el COMBATE del enemigo.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var artzai: Node = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	var cerebro: CerebroIA = enemigo.get("cerebro")
	# El maniquí estático no gasta IA al recibir daño; para medir el aggro del
	# rayo se trata como un sparring vivo, con la física apagada.
	enemigo.set("estatico", false)
	enemigo.set_physics_process(false)
	var estado: Node = root.get_node("Estado")
	artzai.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(880, 420)
	var cam := Camera2D.new()
	escena.add_child(cam)
	cam.position = Vector2(740, 420)
	cam.zoom = Vector2(2.0, 2.0)
	cam.make_current()
	await process_frame
	artzai.call("mirar", 2) # mirando al este, hacia el enemigo
	await process_frame

	Input.action_press("rayo")
	artzai.call("_empezar_lanzamiento")
	var tiempos := [0.40, 0.95, 1.25, 1.60, 2.10, 2.80]
	var anterior := 0.0
	for t in tiempos:
		await create_timer(t - anterior).timeout
		anterior = t
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/opencode/rayo_%03d.png" % int(t * 100))
		print("t ", t, " enemigo_ps ", enemigo.get("_ps") if is_instance_valid(enemigo) else "muerto",
			" magia ", round(estado.magia), " vivo ", is_instance_valid(enemigo))
	Input.action_release("rayo")
	# El rayo confirma al héroe como atacante aunque el enemigo no lo vea.
	if is_instance_valid(enemigo):
		_check(cerebro.memoria.objetivo == artzai,
			"el rayo fija al héroe como objetivo")
		_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
			"el rayo despierta el COMBATE del enemigo")
	else:
		_check(false, "el enemigo murió antes de comprobar el aggro del rayo")
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
