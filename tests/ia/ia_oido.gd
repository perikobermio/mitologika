extends SceneTree
## Fase IA 8.1: oído lógico.
## Correr, atacar y lanzar magia generan un estímulo en la posición del héroe y
## llevan a SOSPECHA/INVESTIGAR, nunca a COMBATE. Andar lejos no se oye. El oído
## se sondea del estado del héroe, sin bus de eventos y sin tocar al héroe.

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
	cerebro = enemigo.get("cerebro")

	# ------------------------------------------------------------ Ataque ----
	_preparar()
	_colocar_heroe(180.0, 200.0)   # de espaldas: no hay vista
	heroe.estados.forzar("attack")
	cerebro.actualizar(0.2)
	_check(cerebro.percepcion.estimulo_tipo == "ataque",
		"un ataque genera estímulo de ataque (%s)" % cerebro.percepcion.estimulo_tipo)
	_check(cerebro.percepcion.estimulo_pos.distance_to(heroe.global_position) < 1.0,
		"el estímulo está en la posición del héroe")
	_check(is_equal_approx(cerebro.percepcion.consciencia, 0.6),
		"el oído sube la consciencia a aggro_por_aliado (%.2f)" % cerebro.percepcion.consciencia)
	_check(cerebro.modos.modo == MaquinaModosIA.SOSPECHA,
		"el ruido lleva a SOSPECHA, no a COMBATE")
	cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.INVESTIGAR,
		"tras la reacción investiga el sonido")
	_check(cerebro.memoria.ultima_pos.distance_to(heroe.global_position) < 1.0,
		"investiga la posición del ruido")

	# ------------------------------------------------------------ Correr ----
	_preparar()
	_colocar_heroe(180.0, 300.0)
	heroe.movimiento.velocidad = Vector2(200, 0)
	cerebro.actualizar(0.2)
	_check(cerebro.percepcion.estimulo_tipo == "correr",
		"correr genera estímulo de carrera (%s)" % cerebro.percepcion.estimulo_tipo)
	_check(cerebro.modos.modo == MaquinaModosIA.SOSPECHA,
		"correr despierta la sospecha")

	# ------------------------------------------------------------- Magia ----
	_preparar()
	_colocar_heroe(180.0, 350.0)
	heroe.hechizos.activa = true
	cerebro.actualizar(0.2)
	_check(cerebro.percepcion.estimulo_tipo == "magia",
		"la magia genera estímulo de magia (%s)" % cerebro.percepcion.estimulo_tipo)
	_check(cerebro.modos.modo == MaquinaModosIA.SOSPECHA,
		"la magia despierta la sospecha")

	# ------------------------------------------------- Andar lejos: no se oye ----
	_preparar()
	_colocar_heroe(180.0, 400.0)
	heroe.movimiento.velocidad = Vector2(40, 0)   # andar, no correr
	cerebro.actualizar(0.2)
	_check(cerebro.percepcion.estimulo_tipo == "",
		"andar lejos no genera estímulo (%s)" % cerebro.percepcion.estimulo_tipo)
	_check(is_equal_approx(cerebro.percepcion.consciencia, 0.0),
		"andar lejos no sube la consciencia")
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"andar lejos no cambia el modo")

	# ----------------------------------------- El oído no confirma objetivo ----
	_preparar()
	_colocar_heroe(180.0, 200.0)
	heroe.estados.forzar("attack")
	cerebro.actualizar(0.2)
	_check(cerebro.percepcion.consciencia < 1.0,
		"el oído no llega a alerta plena")
	_check(cerebro.modos.modo != MaquinaModosIA.COMBATE,
		"el oído no entra en COMBATE por sí solo")

	_finalizar()


func _preparar() -> void:
	cerebro.configurar(enemigo)
	var d := DefinicionPercepcion.new()
	d.vision_intervalo = 0.0
	d.oido_intervalo = 0.0
	d.velocidad_subida = 0.0      # aísla el oído de la vista
	d.velocidad_bajada = 1.0
	d.perdida_gracia = 0.8
	d.sospecha_umbral = 0.3
	d.alerta_umbral = 1.0
	d.reaccion_retardo = 0.1
	cerebro.percepcion.definicion = d
	cerebro.memoria.definicion = d
	enemigo.global_position = Vector2(3000, 3000)
	enemigo.movimiento.encarar(0.0)
	heroe.estados.forzar("")
	heroe.hechizos.activa = false
	heroe.movimiento.velocidad = Vector2.ZERO


func _colocar_heroe(ang_deg: float, dist: float) -> void:
	var dir_suelo := ControladorMovimiento.vector_de(deg_to_rad(ang_deg))
	var dir_pantalla := ControladorMovimiento.suelo_a_pantalla(dir_suelo).normalized()
	heroe.global_position = enemigo.global_position + dir_pantalla * dist


func _finalizar() -> void:
	print("ia_oido: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
