extends SceneTree
## Fase IA 8.2: detección de atasco y fallback sin navmesh.
## Sin `Fondo`/`Muros` no hay capa de navegación: el enemigo usa steering
## directo. Si no avanza (velocidad 0) durante varios repaths, `atascado()` se
## activa y el cerebro entra en VOLVER para volver a casa.

var fallos := 0
var mundo: Node2D
var enemigo: Node2D
var cerebro: CerebroIA
var objetivo: Node2D


func _initialize() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoSinNavmesh"
	root.add_child(mundo)
	objetivo = Node2D.new()
	objetivo.global_position = Vector2(300, 560)
	mundo.add_child(objetivo)
	enemigo = _crear_enemigo(Vector2(300, 300))
	enemigo.set("walk_speed", 0.0)
	await process_frame
	enemigo.process_mode = Node.PROCESS_MODE_DISABLED
	enemigo.movimiento.velocidad = Vector2.ZERO
	cerebro = enemigo.get("cerebro") as CerebroIA
	cerebro.percepcion.definicion.vision_intervalo = 999.0
	cerebro.percepcion.definicion.oido_intervalo = 999.0
	cerebro.memoria.objetivo = objetivo
	cerebro.memoria.recordar(objetivo.global_position)
	cerebro.modos.cambiar(MaquinaModosIA.COMBATE)
	# Sin velocidad no puede avanzar aunque esté pidiendo moverse. Es la forma
	# determinista de provocar el atasco sin depender de geometría compleja.

	_check(not cerebro.navegacion.usar_navegacion(),
		"sin Fondo/Muros no se crea navmesh (fallback steering)")

	var se_atasco := false
	var se_volvio := false
	for i in 45:
		enemigo.call("_actualizar_control", 0.2)
		if cerebro.navegacion.atascado():
			se_atasco = true
		cerebro.actualizar(0.2)
		if cerebro.modos.modo == MaquinaModosIA.VOLVER:
			se_volvio = true

	_check(se_atasco, "la velocidad real 0 durante umbral_atasco marca atasco")
	_check(se_volvio, "un atasco persistente lleva al modo VOLVER")
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"al estar en casa, VOLVER recupera y vuelve a PATRULLA")

	# Al moverse de verdad, el contador de atasco se limpia.
	cerebro.navegacion.reiniciar_atasco()
	enemigo.movimiento.velocidad = Vector2(40, 0)
	cerebro.navegacion.seguir(Vector2(300, 560), 0.2)
	_check(not cerebro.navegacion.atascado(),
		"con velocidad real por encima del umbral no hay atasco")

	_finalizar()


func _crear_enemigo(pos: Vector2) -> Node2D:
	var e: Node2D = load("res://scenes/artzai.tscn").instantiate()
	e.set_script(load("res://scripts/enemigo.gd"))
	var ficha: DefinicionPersonaje = load("res://definiciones/warrok.tres").duplicate(true)
	var ia := DefinicionIA.new()
	ia.id = "prueba_atasco"
	ia.semilla = 11
	ia.percepcion = DefinicionPercepcion.new()
	var mov := DefinicionMovimientoIA.new()
	mov.usar_navegacion = true
	mov.umbral_atasco = 0.4
	mov.reintentos_atasco = 2
	mov.atasco_volver = true
	mov.leash_radio = 10000.0
	mov.leash_tiempo = 0.0
	ia.movimiento = mov
	var comb := DefinicionCombateIA.new()
	comb.distancia_preferida = 40.0
	comb.banda_muerta = 5.0
	comb.retroceder_si_cerca = false
	comb.strafe = false
	comb.separacion_aliados = 0.0
	ia.combate = comb
	ficha.ia = ia
	e.set("definicion", ficha)
	e.set("sparring", false)
	e.set("estatico", false)
	e.set("atacar", false)
	e.global_position = pos
	mundo.add_child(e)
	e.set_physics_process(false)
	return e


func _finalizar() -> void:
	print("ia_atasco: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
