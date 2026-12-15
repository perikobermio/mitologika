extends SceneTree
## Fase IA 8.1: consciencia y transiciones básicas.
## La consciencia sube al ver, baja al perder de vista, pasa por SOSPECHA y
## COMBATE, no atraviesa muros y el daño confirma al atacante. Los timings se
## fijan con una percepción de test para que el resultado sea determinista.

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
	# Este test mide el cerebro vivo; el maniquí de la plaza no gasta IA al
	# recibir daño (eso lo cubre ia_compatibilidad), así que se trata como un
	# sparring normal con la física apagada.
	enemigo.set("estatico", false)
	cerebro = enemigo.get("cerebro")

	# ------------------------------------------ Sube al ver y llega a COMBATE ----
	_preparar(1.0, 1.0)
	_colocar_heroe(0.0, 150.0)
	var c0 := cerebro.percepcion.consciencia
	cerebro.actualizar(0.2)
	var c1 := cerebro.percepcion.consciencia
	_check(c1 > c0, "la consciencia sube al ver (%.2f -> %.2f)" % [c0, c1])
	cerebro.actualizar(0.2)
	_check(cerebro.percepcion.consciencia > c1, "sigue subiendo mientras lo ve")
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"con poca consciencia todavía patrulla")
	for i in 20:
		cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"con consciencia llena pasa a COMBATE")
	_check(cerebro.memoria.objetivo == heroe, "COMBATE fija al héroe como objetivo")
	_check(cerebro.memoria.ultima_pos.distance_to(heroe.global_position) < 1.0,
		"la memoria guarda la posición vista")
	var pos_antes := enemigo.global_position
	cerebro.actualizar(0.2)
	_check(enemigo.global_position.is_equal_approx(pos_antes),
		"actualizar() no mueve al enemigo (solo decide)")

	# ------------------------------------------- Baja al perder de vista ----
	var ultima_vista := cerebro.memoria.ultima_pos
	_colocar_heroe(180.0, 300.0)
	cerebro.actualizar(0.2)
	var c_alto := cerebro.percepcion.consciencia
	for i in 20:
		cerebro.actualizar(0.2)
	_check(cerebro.percepcion.consciencia < c_alto,
		"la consciencia baja al perder de vista (%.2f -> %.2f)" % [
			c_alto, cerebro.percepcion.consciencia])
	# La salida de COMBATE la decide la memoria, no la consciencia.
	cerebro.memoria.confianza = 0.0
	cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.INVESTIGAR,
		"sin confianza pasa de COMBATE a INVESTIGAR")
	_check(cerebro.memoria.ultima_pos.distance_to(ultima_vista) < 1.0,
		"investiga la última posición vista, no la posición real")
	_check(cerebro.memoria.ultima_pos.distance_to(heroe.global_position) > 100.0,
		"no persigue la posición real del héroe oculto")

	# ------------------------------------------------------------ SOSPECHA ----
	_preparar(0.5, 1.0)
	_colocar_heroe(0.0, 150.0)
	cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"una sola muestra no basta para sospechar")
	var vio_sospecha := false
	var vio_combate := false
	for i in 60:
		cerebro.actualizar(0.2)
		if cerebro.modos.modo == MaquinaModosIA.SOSPECHA:
			vio_sospecha = true
		if cerebro.modos.modo == MaquinaModosIA.COMBATE:
			vio_combate = true
			break
	_check(vio_sospecha, "la consciencia intermedia dispara SOSPECHA")
	_check(vio_combate, "siguiendo a la vista acaba en COMBATE")

	# ------------------------------------------------------- No ve por muro ----
	_preparar(1.0, 1.0)
	_colocar_heroe(0.0, 150.0)
	var muro := _muro(Vector2(3000, 2925))
	await physics_frame
	for i in 12:
		cerebro.actualizar(0.2)
	_check(is_equal_approx(cerebro.percepcion.consciencia, 0.0),
		"un muro impide subir la consciencia (%.2f)" % cerebro.percepcion.consciencia)
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"sin verlo a través del muro sigue en PATRULLA")
	muro.queue_free()
	await physics_frame

	# ----------------------------------------------------- Aggro por daño ----
	_preparar(1.0, 1.0)
	_colocar_heroe(180.0, 200.0)   # de espaldas
	cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"de espaldas no lo detecta por vista")
	enemigo.recibir_golpe(1.0, heroe)
	_check(is_equal_approx(cerebro.percepcion.consciencia, 1.0),
		"recibir daño llena la consciencia")
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"recibir daño confirma el combate")
	_check(cerebro.memoria.objetivo == heroe,
		"recibir daño fija como objetivo al atacante")

	_finalizar()


func _preparar(subida: float, bajada: float) -> void:
	cerebro.configurar(enemigo)
	var d := DefinicionPercepcion.new()
	d.vision_intervalo = 0.0
	d.oido_intervalo = 999.0   # el oído tiene su propio test
	d.velocidad_subida = subida
	d.velocidad_bajada = bajada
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
	enemigo.estados.forzar("")


func _colocar_heroe(ang_deg: float, dist: float) -> void:
	var dir_suelo := ControladorMovimiento.vector_de(deg_to_rad(ang_deg))
	var dir_pantalla := ControladorMovimiento.suelo_a_pantalla(dir_suelo).normalized()
	heroe.global_position = enemigo.global_position + dir_pantalla * dist


func _muro(pos: Vector2) -> StaticBody2D:
	var m := StaticBody2D.new()
	m.collision_layer = Capas.MUNDO
	var forma := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(80, 24)
	forma.shape = rect
	m.add_child(forma)
	m.global_position = pos
	mundo.add_child(m)
	return m


func _finalizar() -> void:
	print("ia_percepcion: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
