extends SceneTree
## Antistunlock: ventana breve de protección tras recibir un golpe. Comprueba
## que el segundo golpe inmediato no vuelve a quitar vida ni a reproducir
## `hurt`, que pasada la ventana el daño vuelve, y que no es invulnerabilidad
## permanente. También valida que el valor por defecto es 0.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
var combate: DefinicionCombateIA


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoPoise"
	root.add_child(mundo)
	heroe = load("res://scenes/abade.tscn").instantiate()
	heroe.global_position = Vector2(600, 400)
	mundo.add_child(heroe)
	heroe.set_physics_process(false)
	enemigo = load("res://scenes/warrok_enemigo.tscn").instantiate()
	enemigo.global_position = Vector2(600, 500)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame
	combate = enemigo.cerebro.def_combate
	_check(combate != null, "la IA trae parámetros de combate")
	if combate == null:
		_finalizar()
		return
	_check(is_equal_approx(DefinicionCombateIA.new().invulnerabilidad_post_golpe, 0.25),
		"la protección post-golpe tiene un default conservador (0,25 s)")
	_check(combate.invulnerabilidad_post_golpe > 0.0,
		"Warrok declara su ventana de protección")

	await _probar_ventana()
	_finalizar()


func _probar_ventana() -> void:
	# El enemigo de prueba reproduce `hurt` en reposo como el sparring; así se
	# puede medir la reacción sin depender de que estuviera atacando.
	enemigo.set("sparring", true)
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.set("_t_invulnerable", 0.0)
	enemigo.set("_esquiva_tras_golpe_pendiente", false)
	enemigo.estadisticas.stamina = enemigo.stamina_max
	# Sin guardia ni esquiva para aislar la ventana de protección.
	combate.puede_bloquear = false
	combate.probabilidad_esquiva = 0.0
	var vida0: float = enemigo.vida

	enemigo.call("recibir_golpe", 10.0, heroe)
	var vida1: float = enemigo.vida
	_check(is_equal_approx(vida0 - vida1, 10.0),
		"el primer golpe sí daña (%.1f)" % (vida0 - vida1))
	_check(enemigo.estados.accion == "hurt", "el primer golpe reacciona con hurt")
	_check(float(enemigo.get("_t_invulnerable")) > 0.0,
		"se abre la ventana de protección")

	# Segundo golpe inmediato: ni daño ni nueva reacción.
	enemigo.call("recibir_golpe", 10.0, heroe)
	_check(is_equal_approx(float(enemigo.vida), vida1),
		"el golpe inmediato no entra (sin stunlock)")
	var t_inv: float = combate.invulnerabilidad_post_golpe
	var accion_hurt: bool = enemigo.estados.accion == "hurt"

	# Pasada la ventana, vuelve a recibir daño.
	await _esperar(t_inv + 0.15)
	enemigo.estados.forzar("")
	enemigo.call("recibir_golpe", 10.0, heroe)
	_check(is_equal_approx(float(enemigo.vida), vida1 - 10.0),
		"pasada la ventana el daño vuelve (%.1f)" % (vida1 - float(enemigo.vida)))
	_check(accion_hurt, "la protección mantuvo una sola reacción hurt")


func _esperar(segundos: float) -> void:
	var t := 0.0
	while t < segundos:
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)


func _finalizar() -> void:
	print("ia_poise: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
