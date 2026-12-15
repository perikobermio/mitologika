extends SceneTree
## Cámara lenta breve al empezar la carga de un ataque enemigo:
##  - al arrancar un ataque de Warrok, `Engine.time_scale` baja a la escala
##    declarada por el ataque y luego vuelve sola a 1.0;
##  - una petición mientras ya hay una en curso se ignora (no se apila);
##  - el héroe no activa la cámara lenta;
##  - un ataque con `camara_lenta_duracion = 0` tampoco la activa.
##
## En headless la cámara lenta está omitida por defecto; el test la fuerza.

const MARGEN := 0.30

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var mundo := escena.get_node("Mundo")
	var heroe: Node2D = mundo.get_node("Artzai")
	var warrok: Node2D = mundo.get_node("Warrok")
	for n in mundo.get_children():
		if n != heroe and n != warrok and n is CharacterBody2D:
			n.set_physics_process(false)
			n.global_position = Vector2(3000, 3000)
	heroe.set_physics_process(false)
	warrok.set("atacar", false)
	warrok.set("estatico", true)
	var camara: Node = root.get_node("CamaraLenta")
	camara.set("forzar_en_headless", true)
	camara.call("cancelar")
	_check(Engine.time_scale == 1.0, "arranca a velocidad normal")

	var def: DefinicionAtaque = warrok.combate.ataque_por_indice(1)
	_check(def.camara_lenta_duracion > 0.0 and def.camara_lenta_escala < 1.0,
		"el ataque declara cámara lenta (%.2f s a escala %.2f)" % [
			def.camara_lenta_duracion, def.camara_lenta_escala])

	# ---------------------------------------------------- Héroe ----
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	await physics_frame
	heroe.combate.empezar_ataque(1)
	await physics_frame
	_check(Engine.time_scale == 1.0 and not bool(camara.call("activa")),
		"el ataque del héroe no ralentiza el tiempo")
	heroe.combate.reiniciar()
	heroe.estados.forzar("")

	# ---------------------------------------------------- Warrok ----
	await _preparar(warrok, heroe)
	var ok: bool = warrok.combate.empezar_ataque(1)
	_check(ok, "Warrok arranca el golpe")
	_check(is_equal_approx(Engine.time_scale, def.camara_lenta_escala),
		"el golpe arranca a cámara lenta (escala %.2f)" % Engine.time_scale)
	_check(bool(camara.call("activa")), "la cámara lenta queda activa")
	# Otra petición mientras está activa no la pisa ni la alarga.
	var encolada: bool = bool(camara.call("pedir", 0.5, 0.2))
	_check(not encolada, "una segunda petición se ignora mientras dura")
	_check(is_equal_approx(Engine.time_scale, def.camara_lenta_escala),
		"la escala no cambia con la segunda petición")

	# Espera en tiempo real a que el fundido de vuelta termine.
	var inicio_us := Time.get_ticks_usec()
	var intermedio := false
	while float(Time.get_ticks_usec() - inicio_us) / 1_000_000.0 < MARGEN:
		await process_frame
		if Engine.time_scale > def.camara_lenta_escala + 0.001 \
				and Engine.time_scale < 1.0:
			intermedio = true
	_check(intermedio, "el fundido de salida pasa por escalas intermedias")
	_check(Engine.time_scale == 1.0 and not bool(camara.call("activa")),
		"al terminar vuelve exactamente a velocidad normal (%.2f)" % Engine.time_scale)

	# ----------------------------------------- Ataque sin cámara lenta ----
	await _preparar(warrok, heroe)
	var original := def.camara_lenta_duracion
	def.camara_lenta_duracion = 0.0
	warrok.combate.empezar_ataque(1)
	await physics_frame
	_check(Engine.time_scale == 1.0 and not bool(camara.call("activa")),
		"con duración 0 no ralentiza")
	def.camara_lenta_duracion = original

	camara.call("cancelar")
	_finalizar()


func _preparar(warrok: Node2D, heroe: Node2D) -> void:
	warrok.combate.reiniciar()
	warrok.estados.forzar("")
	heroe.global_position = Vector2(380, 470)
	warrok.global_position = Vector2(380, 420)
	warrok.set("_aturdido", 0.0)
	warrok.movimiento.encarar(warrok.movimiento.angulo_hacia(heroe.global_position))
	for i in 4:
		await physics_frame


func _finalizar() -> void:
	print("ia_camara_lenta: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
