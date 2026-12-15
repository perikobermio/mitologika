extends SceneTree
## Fase IA 8.1: memoria y búsqueda.
## Ve → objetivo y última posición; pierde → investiga esa posición; agota el
## presupuesto → patrulla; el héroe muerto se olvida. Nunca usa la posición
## real del héroe si no lo ve.

var fallos := 0
var mundo: Node2D
var heroe: Node2D
var enemigo: Node2D
var cerebro: CerebroIA


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	mundo = escena.get_node("Mundo")
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	heroe.set_physics_process(false)
	enemigo.set_physics_process(false)
	heroe.estados.muerto = false
	cerebro = enemigo.get("cerebro")

	# --------------------------------------------------- Ver y recordar ----
	_preparar()
	_colocar_heroe(0.0, 150.0)
	for i in 20:
		cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE, "ve y entra en COMBATE")
	_check(cerebro.memoria.objetivo == heroe, "la memoria guarda al héroe")
	_check(cerebro.memoria.confianza > 0.9, "la confianza sube con la vista")
	var vista := cerebro.memoria.ultima_pos
	_check(vista.distance_to(heroe.global_position) < 1.0,
		"ultima_pos es la posición vista")

	# -------------------------------------------- Perder e investigar ----
	_colocar_heroe(180.0, 300.0)
	cerebro.actualizar(0.2)
	_check(cerebro.memoria.confianza > 0.0, "mantiene la confianza durante la gracia")
	cerebro.memoria.confianza = 0.0
	cerebro.actualizar(0.1)
	_check(cerebro.modos.modo == MaquinaModosIA.INVESTIGAR,
		"sin confianza investiga la última posición")
	_check(cerebro.memoria.presupuesto_busqueda > 0.0,
		"INVESTIGAR arranca con presupuesto")
	_check(cerebro.memoria.ultima_pos.distance_to(vista) < 1.0,
		"investiga la última posición vista")
	_check(cerebro.memoria.ultima_pos.distance_to(heroe.global_position) > 100.0,
		"no conoce la nueva posición real del héroe")

	# ------------------------------------------ Agotar el presupuesto ----
	cerebro.memoria.presupuesto_busqueda = 0.0
	cerebro.actualizar(0.05)
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"sin presupuesto vuelve a PATRULLA")
	_check(not cerebro.memoria.tiene_rastro,
		"al patrullar se limpia el rastro investigado")

	# Un ruido nuevo vuelve a activar la investigación aunque el rastro se
	# haya limpiado al volver a PATRULLA.
	cerebro.percepcion.definicion.oido_intervalo = 0.0
	_colocar_heroe(180.0, 200.0)
	heroe.estados.forzar("attack")
	cerebro.actualizar(0.1)
	_check(cerebro.memoria.estimulo_tipo == "ataque",
		"un ruido nuevo vuelve a llenar el estímulo")
	_check(cerebro.modos.modo == MaquinaModosIA.INVESTIGAR,
		"un ruido nuevo vuelve a activar la investigación")
	heroe.estados.forzar("")

	# ---------------------------------------------- Héroe muerto ----
	_preparar()
	_colocar_heroe(0.0, 150.0)
	for i in 20:
		cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"vuelve a verlo antes de morir")
	heroe.estados.muerto = true
	cerebro.actualizar(0.2)
	_check(cerebro.memoria.objetivo == null,
		"si el héroe muere se olvida el objetivo")
	_check(cerebro.modos.modo in [MaquinaModosIA.INVESTIGAR, MaquinaModosIA.PATRULLA],
		"tras la muerte vuelve a investigar o patrullar")
	heroe.estados.muerto = false

	_finalizar()


func _preparar() -> void:
	cerebro.configurar(enemigo)
	var d := DefinicionPercepcion.new()
	d.vision_intervalo = 0.0
	d.oido_intervalo = 999.0
	d.velocidad_subida = 2.0
	d.velocidad_bajada = 1.0
	d.perdida_gracia = 0.2
	d.sospecha_umbral = 0.3
	d.alerta_umbral = 1.0
	d.reaccion_retardo = 0.0
	d.memoria_segundos = 12.0
	d.olvido_segundos = 8.0
	cerebro.percepcion.definicion = d
	cerebro.memoria.definicion = d
	enemigo.global_position = Vector2(3000, 3000)
	enemigo.movimiento.encarar(0.0)


func _colocar_heroe(ang_deg: float, dist: float) -> void:
	var dir_suelo := ControladorMovimiento.vector_de(deg_to_rad(ang_deg))
	var dir_pantalla := ControladorMovimiento.suelo_a_pantalla(dir_suelo).normalized()
	heroe.global_position = enemigo.global_position + dir_pantalla * dist


func _finalizar() -> void:
	print("ia_memoria: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
