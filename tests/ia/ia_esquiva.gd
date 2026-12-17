extends SceneTree
## Esquiva reactiva de la IA (Warrok): al ver al héroe en `attack` reacciona con
## retardo y cooldown, reproduce un clip direccional, gana i-frames cortos y
## vuelve a la lucha. También se prueba la petición de esquiva tras un golpe.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
var combate: DefinicionCombateIA


func _initialize() -> void:
	WarrokNeutro.ficha()
	var mundo := Node2D.new()
	mundo.name = "MundoEsquivaIA"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(600, 400)
	mundo.add_child(heroe)
	heroe.set_physics_process(false)
	enemigo = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(600, 500)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame
	enemigo.set_physics_process(false)
	combate = enemigo.cerebro.def_combate
	_check(combate != null, "la IA trae parámetros de combate")
	if combate == null:
		_finalizar()
		return

	_comprobar_datos()
	_comprobar_clips()
	await _probar_esquiva_reactiva()
	await _probar_esquiva_tras_golpe()
	_finalizar()


func _comprobar_datos() -> void:
	var nueva := DefinicionCombateIA.new()
	_check(is_zero_approx(nueva.probabilidad_esquiva),
		"la esquiva está desactivada por defecto")
	_check(combate.probabilidad_esquiva > 0.0 and combate.probabilidad_esquiva <= 0.5
		and combate.cooldown_esquiva >= 3.0
		and combate.reaccion_esquiva >= 0.0 and combate.esquivar_tras_golpe > 0.0,
		"Warrok esquiva de vez en cuando, no en cada ataque (%.2f)" % combate.probabilidad_esquiva)
	_check(combate.puede_bloquear and combate.bloqueo_probabilidad > 0.0
		and combate.bloqueo_probabilidad <= 0.1,
		"Warrok bloquea muy poco: su defensa principal es la esquiva")
	_check(combate.invulnerabilidad_post_golpe > 0.0,
		"declara una ventana de protección post-golpe")


## Los cuatro clips están mapeados y cada dirección relativa elige el suyo.
func _comprobar_clips() -> void:
	enemigo.movimiento.encarar(0.0)
	for clip in ["dodge_back", "dodge_forward", "dodge_left", "dodge_right"]:
		_check(enemigo.animacion.puede(clip), "el GLB trae %s" % clip)
	_check(enemigo.call("_clip_esquiva", ControladorMovimiento.vector_de(0.0))
		== "dodge_forward", "adelante usa dodge_forward")
	_check(enemigo.call("_clip_esquiva", ControladorMovimiento.vector_de(PI * 0.5))
		== "dodge_right", "derecha usa dodge_right")
	_check(enemigo.call("_clip_esquiva", ControladorMovimiento.vector_de(-PI * 0.5))
		== "dodge_left", "izquierda usa dodge_left")
	_check(enemigo.call("_clip_esquiva", ControladorMovimiento.vector_de(PI))
		== "dodge_back", "atrás usa dodge_back")


func _probar_esquiva_reactiva() -> void:
	_preparar()
	combate.probabilidad_esquiva = 1.0
	combate.reaccion_esquiva = 0.0
	combate.cooldown_esquiva = 1.0
	enemigo.set("_cooldown_esquiva", 0.0)
	enemigo.set("_cooldown", 2.0)
	enemigo.set("atacar", false)
	_empezar_ataque_heroe()

	enemigo.call("_combatir", 0.016)
	_check(enemigo.estados.accion == "roll",
		"al ver el ataque del héroe se lanza a esquivar")
	var clip: String = enemigo.animacion.cuerpo.animacion_actual()
	_check(clip in ["dodge_back", "dodge_forward", "dodge_left", "dodge_right"],
		"reproduce un clip de esquiva direccional (%s)" % clip)
	_check(enemigo.defensa.esquiva_golpe(), "la esquiva tiene i-frames")
	_check(float(enemigo.get("_cooldown_esquiva")) > 0.0,
		"la esquiva arranca su cooldown")

	# I-frames reales: un golpe durante la esquiva no quita vida.
	var vida0: float = enemigo.vida
	enemigo.call("recibir_golpe", 20.0, heroe)
	_check(is_equal_approx(float(enemigo.vida), vida0),
		"el golpe se anula durante la esquiva")

	# La acción termina sola: el clip direccional se cierra y no deja `roll`
	# colgado (el fin se reconoce por `Personaje._fin_accion`).
	enemigo.set_physics_process(true)
	var t := 0.0
	while enemigo.estados.accion == "roll" and t < 3.0:
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
	_check(enemigo.estados.accion != "roll",
		"la esquiva termina y vuelve a una acción normal")
	enemigo.set_physics_process(false)

	# Cooldown: sin esperar, no vuelve a esquivar.
	enemigo.estados.forzar("")
	enemigo.call("_combatir", 0.016)
	_check(enemigo.estados.accion != "roll", "el cooldown impide encadenar esquivas")


func _probar_esquiva_tras_golpe() -> void:
	_preparar()
	combate.probabilidad_esquiva = 1.0
	combate.reaccion_esquiva = 0.0
	combate.cooldown_esquiva = 1.0
	combate.esquivar_tras_golpe = 1.0
	enemigo.set("_cooldown_esquiva", 0.0)
	enemigo.set("atacar", false)
	heroe.estados.forzar("")
	enemigo.call("recibir_golpe", 10.0, heroe)
	_check(bool(enemigo.get("_esquiva_tras_golpe_pendiente")),
		"recibir un golpe deja la esquiva pendiente")
	enemigo.estados.forzar("")
	enemigo.call("_combatir", 0.016)
	_check(enemigo.estados.accion == "roll",
		"tras el golpe la IA busca salir con una esquiva")


func _preparar() -> void:
	enemigo.global_position = Vector2(600, 500)
	heroe.global_position = Vector2(600, 400)
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.estadisticas.stamina = heroe.stamina_max
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.set("_bloqueando", false)
	enemigo.set("_t_bloqueo", 0.0)
	enemigo.set("_cooldown_bloqueo", 99.0)
	enemigo.set("_t_invulnerable", 0.0)
	enemigo.set("_t_reaccion_esquiva", -1.0)
	enemigo.set("_esquiva_tras_golpe_pendiente", false)
	enemigo.set("_cooldown", 2.0)
	enemigo.set("atacar", false)
	enemigo.estadisticas.stamina = enemigo.stamina_max
	enemigo.movimiento.encarar(0.0)
	enemigo.cerebro.percepcion.visto = true
	enemigo.cerebro.percepcion.objetivo = heroe
	enemigo.cerebro.memoria.objetivo = heroe
	enemigo.cerebro.memoria.recordar(heroe.global_position)
	enemigo.cerebro.modos.cambiar(MaquinaModosIA.COMBATE)


func _empezar_ataque_heroe() -> void:
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.estadisticas.stamina = heroe.stamina_max
	_check(heroe.combate.empezar_ataque(1), "el héroe arranca un ataque")


func _finalizar() -> void:
	print("ia_esquiva: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
