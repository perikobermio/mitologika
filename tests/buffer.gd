extends SceneTree
## Fase 4.2: buffer de pulsaciones. Comprueba la ventana, el consumo único y
## que una pulsación guardada durante otra acción se ejecute al quedar libre.

var fallos := 0
var heroe: Node
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	estado = root.get_node("Estado")
	var enemigo: Node = escena.get_node("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)
	heroe.set_physics_process(false)

	_probar_ventana()
	_probar_consumo()
	await _probar_ejecucion_libre()
	await _probar_roll_buffer()
	await _probar_pocima_buffer()
	await _probar_magia_sin_mana()
	await _probar_buffer_durante_hurt()
	await _probar_ataque_tras_rodar()
	await _probar_ataque_al_soltar_bloqueo()
	await _probar_parry_desde_bloqueo()
	await _probar_combo_nuevo_tras_ultimo_golpe()
	_probar_ventana_cero()
	await _probar_ventana_cero_jugable()

	print("buffer: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_ventana() -> void:
	heroe.buffer_ventana = 0.18
	heroe.buffer.limpiar()
	heroe.buffer.pulsar("attack")
	_check(heroe.buffer.hay("attack"), "la pulsación entra en el buffer")
	heroe.buffer.actualizar(0.10)
	_check(heroe.buffer.hay("attack"), "sigue viva dentro de la ventana")
	heroe.buffer.actualizar(0.10)
	_check(not heroe.buffer.hay("attack"), "caduca al pasar la ventana")


func _probar_consumo() -> void:
	heroe.buffer.limpiar()
	heroe.buffer.pulsar("roll", Vector2.LEFT)
	var datos: Dictionary = heroe.buffer.consumir("roll")
	_check(str(datos.get("accion", "")) == "roll", "consumir devuelve la acción")
	_check(datos.get("direccion", Vector2.ZERO) == Vector2.LEFT,
		"conserva la dirección de la voltereta")
	_check(not heroe.buffer.hay(), "consumir deja el buffer vacío")
	_check(heroe.buffer.consumir("roll").is_empty(), "no se consume dos veces")
	heroe.buffer.pulsar("attack")
	heroe.buffer.pulsar("roll")
	_check(heroe.buffer.hay("roll") and not heroe.buffer.hay("attack"),
		"si se pulsan dos, manda la última")
	heroe.buffer.limpiar()


func _probar_ejecucion_libre() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.buffer.pulsar("attack")
	await physics_frame
	await physics_frame
	_check(heroe.estados.accion == "attack", "la pulsación se ejecuta al quedar libre")
	_check(not heroe.buffer.hay(), "la pulsación se consume al ejecutarse")
	await create_timer(0.15).timeout
	_check(heroe.combate.ataque_actual == 1, "no se ejecuta dos veces")
	_check(heroe.combate.t_ataque > 0.10, "el ataque no se reinicia")
	heroe.set_physics_process(false)


func _probar_roll_buffer() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.buffer.pulsar("roll", Vector2.RIGHT)
	await physics_frame
	await physics_frame
	_check(heroe.estados.accion == "roll",
		"la voltereta guardada se ejecuta al quedar libre")
	heroe.set_physics_process(false)


func _probar_magia_sin_mana() -> void:
	_reiniciar()
	var estado: Node = root.get_node("Estado")
	estado.magia = 0.0
	heroe.set_physics_process(true)
	Input.action_press("rayo")
	heroe.buffer.pulsar("magia")
	await physics_frame
	await physics_frame
	_check(heroe.estados.accion != "magia", "sin maná la magia no arranca")
	_check(heroe.buffer.hay("magia"), "la pulsación se conserva si no arranca")
	estado.magia = estado.magia_max
	await physics_frame
	await physics_frame
	_check(heroe.estados.accion == "magia" or heroe.hechizos.activa,
		"la magia se reintenta al tener maná")
	Input.action_release("rayo")
	heroe.hechizos.terminar()
	heroe.estados.forzar("")
	heroe.set_physics_process(false)
	estado.magia = estado.magia_max


func _probar_buffer_durante_hurt() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.estados.forzar("hurt")
	heroe.buffer.pulsar("attack")
	await physics_frame
	heroe.estados.forzar("")
	await physics_frame
	await physics_frame
	_check(heroe.estados.accion == "attack",
		"una pulsación durante hurt se ejecuta al acabar")
	heroe.set_physics_process(false)


func _probar_pocima_buffer() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.buffer.pulsar("pocima")
	await physics_frame
	await physics_frame
	_check(heroe.estados.accion == "pocima",
		"la poción guardada se ejecuta al quedar libre")
	heroe.set_physics_process(false)


func _probar_ataque_tras_rodar() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.estados.forzar("roll")
	heroe.buffer.pulsar("attack")
	await physics_frame
	_check(heroe.combate.ataque_tras_rodar,
		"el ataque pulsado durante la voltereta se guarda")
	heroe.set_physics_process(false)


func _probar_ataque_al_soltar_bloqueo() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.estados.forzar("block")
	Input.action_press("bloquear")
	heroe.buffer.pulsar("attack")
	await physics_frame
	Input.action_release("bloquear")
	await physics_frame
	await physics_frame
	# El ataque no corta la incorporación: primero se ve `levantarse`.
	_check(heroe.estados.accion == "levantarse",
		"soltar el bloqueo pasa por levantarse")
	await create_timer(0.75).timeout
	_check(heroe.estados.accion == "",
		"al acabar levantarse vuelve a neutral")
	_check(heroe.call("_empezar_ataque", 1), "después de levantarse se puede atacar")
	heroe.set_physics_process(false)


func _probar_parry_desde_bloqueo() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.estados.forzar("block")
	Input.action_press("bloquear")
	heroe.buffer.pulsar("parry")
	await physics_frame
	await physics_frame
	_check(heroe.estados.accion == "parry",
		"el parry pulsado durante el bloqueo pasa a parry")
	Input.action_release("bloquear")
	heroe.set_physics_process(false)


func _probar_combo_nuevo_tras_ultimo_golpe() -> void:
	_reiniciar()
	heroe.set_physics_process(true)
	heroe.call("_empezar_ataque", 3)
	var def: DefinicionAtaque = heroe.combate.ataque_por_indice(3)
	# Pulso repetido en el último tramo: el buffer es de 0,18 s y el reloj de
	# física puede no coincidir exactamente con el temporizador de proceso.
	await create_timer(maxf(def.duracion_total() - 0.30, 0.10)).timeout
	var ultimo := 0.35
	while ultimo > 0.0:
		heroe.buffer.pulsar("attack")
		await create_timer(0.03).timeout
		ultimo -= 0.03
	var limite := 1.0
	while limite > 0.0 and heroe.combate.ataque_actual != 1:
		await physics_frame
		limite -= 1.0 / Engine.physics_ticks_per_second
	_check(heroe.estados.accion == "attack" and heroe.combate.ataque_actual == 1,
		"una pulsación al final del tercer golpe inicia un combo nuevo")
	heroe.set_physics_process(false)


func _probar_ventana_cero() -> void:
	heroe.buffer.limpiar()
	heroe.buffer_ventana = 0.0
	heroe.buffer.pulsar("attack")
	_check(not heroe.buffer.hay(), "la ventana 0 desactiva el buffer")
	heroe.buffer_ventana = 0.18


## Con el buffer desactivado la entrada debe seguir funcionando directamente.
func _probar_ventana_cero_jugable() -> void:
	_reiniciar()
	heroe.buffer_ventana = 0.0
	heroe.set_physics_process(true)
	Input.action_press("atacar")
	await physics_frame
	Input.action_release("atacar")
	await physics_frame
	_check(heroe.estados.accion == "attack",
		"la ventana 0 mantiene las acciones directas")
	heroe.set_physics_process(false)
	heroe.buffer_ventana = 0.18


func _reiniciar() -> void:
	heroe.set_physics_process(false)
	heroe.buffer.limpiar()
	if heroe.estados.accion != "":
		heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.combate.ataque_tras_rodar = false
	heroe.combate.ataque_rodar_activo = false
	heroe.movimiento.encarar(0.0)
	# La prueba mide el buffer, no la economía de stamina: cada tramo empieza
	# con el recurso lleno para que un combo nuevo no se corte por gasto.
	estado.stamina = estado.stamina_max
	estado._sin_stamina = 0.0
	Input.action_release("bloquear")


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
