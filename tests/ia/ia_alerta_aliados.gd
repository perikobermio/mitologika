extends SceneTree
## Fase IA 8.1: alertas entre aliados.
## Un enemigo que confirma al héroe avisa a los de su radio con la última
## posición conocida. El receptor sube a sospecha, investiga esa posición y no
## entra en combate ni retransmite el aviso. Fuera de radio no se entera.

var fallos := 0
var mundo: Node2D
var heroe: Node2D
var a: Node2D
var b: Node2D
var ca: CerebroIA
var cb: CerebroIA


func _initialize() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoAlertas"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(3000, 2850)
	mundo.add_child(heroe)
	heroe.set_physics_process(false)
	a = _crear_enemigo(Vector2(3000, 3000))
	b = _crear_enemigo(Vector2(3200, 3000))
	await process_frame
	await process_frame
	a.set_physics_process(false)
	ca = a.get("cerebro")
	cb = b.get("cerebro")

	# -------------------------------------------- Alerta dentro del radio ----
	_preparar(Vector2(3200, 3000))
	_colocar_heroe(0.0, 150.0)
	for i in 20:
		ca.actualizar(0.2)
	_check(ca.modos.modo == MaquinaModosIA.COMBATE, "el primero ve al héroe")
	_check(cb.modos.modo == MaquinaModosIA.SOSPECHA,
		"el aliado cercano pasa a SOSPECHA")
	_check(cb.memoria.estimulo_tipo == "alerta",
		"el aliado recibe un estímulo de alerta")
	_check(is_equal_approx(cb.percepcion.consciencia, 0.6),
		"la alerta sube a aggro_por_aliado (%.2f)" % cb.percepcion.consciencia)
	_check(cb.percepcion.consciencia < 1.0, "la alerta no llega a alerta plena")
	_check(cb.modos.modo != MaquinaModosIA.COMBATE,
		"la alerta no mete al aliado en COMBATE")
	_check(cb.memoria.objetivo == heroe,
		"con heredar_objetivo adopta la referencia del héroe")
	_check(is_equal_approx(cb.memoria.confianza, 0.6),
		"el objetivo heredado lleva la confianza de la alerta (%.2f)" % cb.memoria.confianza)
	var pos_alerta := cb.memoria.ultima_pos

	# El héroe se mueve: el aliado no debe conocer su nueva posición real.
	heroe.global_position = Vector2(3000, 3300)
	for i in 5:
		cb.actualizar(0.2)
	_check(cb.memoria.ultima_pos.distance_to(pos_alerta) < 1.0,
		"sigue investigando la posición alertada")
	_check(cb.memoria.ultima_pos.distance_to(heroe.global_position) > 100.0,
		"no recibe la posición real actual del héroe")
	_check(cb.modos.modo != MaquinaModosIA.COMBATE,
		"sin verlo no entra en COMBATE (sin bucles de alerta)")

	# El objetivo heredado no es eterno: caduca por la confianza, como el visto.
	cb.memoria.confianza = 0.01
	cb.memoria._t_desde_vista = 999.0
	cb.actualizar(0.1)
	_check(cb.memoria.objetivo == null,
		"el objetivo heredado caduca al agotar la confianza")
	var se_combatio := false
	for i in 30:
		cb.actualizar(0.2)
		if cb.modos.modo == MaquinaModosIA.COMBATE:
			se_combatio = true
	_check(not se_combatio, "un alertado nunca entra en COMBATE sin ver al héroe")

	# -------------------------------------------- Sin heredar objetivo ----
	_preparar(Vector2(3200, 3000), false)
	_colocar_heroe(0.0, 150.0)
	for i in 20:
		ca.actualizar(0.2)
	_check(ca.modos.modo == MaquinaModosIA.COMBATE, "el primero vuelve a ver al héroe")
	_check(cb.memoria.objetivo == null,
		"con heredar_objetivo=false el receptor no adopta objetivo")
	_check(cb.modos.modo == MaquinaModosIA.SOSPECHA,
		"con heredar_objetivo=false el receptor solo sospecha")
	_check(cb.memoria.tiene_rastro and cb.memoria.estimulo_tipo == "alerta",
		"con heredar_objetivo=false solo recibe la posición alertada")

	# -------------------------------------------- Fuera del radio ----
	_preparar(Vector2(3500, 3000))   # 500 px > 420 de radio
	_colocar_heroe(0.0, 150.0)
	for i in 20:
		ca.actualizar(0.2)
	_check(ca.modos.modo == MaquinaModosIA.COMBATE, "el primero ve al héroe")
	_check(is_equal_approx(cb.percepcion.consciencia, 0.0),
		"fuera de radio no sube la consciencia (%.2f)" % cb.percepcion.consciencia)
	_check(cb.modos.modo == MaquinaModosIA.PATRULLA,
		"fuera de radio sigue patrullando")

	# -------------------------------------------- Ignora su propia alerta ----
	_preparar(Vector2(3200, 3000))
	var modo_antes := ca.modos.modo
	ca.recibir_alerta(heroe.global_position, heroe, 0.6, a)
	_check(ca.modos.modo == modo_antes, "un enemigo ignora su propia alerta")

	_finalizar()


## Crea un enemigo con la ficha de Warrok (tiene DefinicionIA).
func _crear_enemigo(pos: Vector2) -> Node2D:
	var e: Node2D = load("res://scenes/artzai.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	e.set("definicion", load("res://definiciones/warrok.tres"))
	e.set("sparring", false)
	e.set("estatico", false)
	e.set("atacar", false)
	e.global_position = pos
	mundo.add_child(e)
	e.set_physics_process(false)
	return e


func _preparar(pos_b: Vector2, heredar := true) -> void:
	ca.configurar(a)
	cb.configurar(b)
	var d := _percepcion_rapida(heredar)
	ca.percepcion.definicion = d
	ca.memoria.definicion = d
	cb.percepcion.definicion = d
	cb.memoria.definicion = d
	a.global_position = Vector2(3000, 3000)
	a.movimiento.encarar(0.0)
	b.global_position = pos_b
	b.movimiento.encarar(0.0)
	heroe.estados.muerto = false


func _percepcion_rapida(heredar := true) -> DefinicionPercepcion:
	var d := DefinicionPercepcion.new()
	d.vision_intervalo = 0.0
	d.oido_intervalo = 999.0
	d.velocidad_subida = 2.0
	d.velocidad_bajada = 0.5
	d.reaccion_retardo = 0.0
	d.sospecha_umbral = 0.3
	d.alerta_umbral = 1.0
	d.radio_alerta_aliados = 420.0
	d.aggro_por_aliado = 0.6
	d.heredar_objetivo = heredar
	return d


func _colocar_heroe(ang_deg: float, dist: float) -> void:
	var dir_suelo := ControladorMovimiento.vector_de(deg_to_rad(ang_deg))
	var dir_pantalla := ControladorMovimiento.suelo_a_pantalla(dir_suelo).normalized()
	heroe.global_position = a.global_position + dir_pantalla * dist


func _finalizar() -> void:
	print("ia_alerta_aliados: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
