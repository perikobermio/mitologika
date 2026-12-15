extends SceneTree
## Fase 4.1: cada ataque conserva su duración total. El combo encadena, pero
## solo cuando la animación del golpe actual ha llegado al final.

var fallos := 0
var heroe: Node
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	estado = root.get_node("Estado")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)

	var total1 := _total(1)
	var total2 := _total(2)
	var t1 := await _medir_hasta_siguiente(1)
	_check(absf(t1 - total1) <= 0.10,
		"el primer golpe dura su total (%.2f s, esperado %.2f)" % [t1, total1])
	var t2 := await _medir_hasta_siguiente(2, false)
	_check(absf(t2 - total2) <= 0.10,
		"el segundo golpe dura su total (%.2f s, esperado %.2f)" % [t2, total2])
	var t1b := await _medir_hasta_siguiente(1)
	_check(absf(t1 - t1b) <= 0.08,
		"la duración del mismo golpe es estable (%.2f vs %.2f)" % [t1, t1b])

	await _probar_sin_corte_prematura(total1)

	print("ataques_fijos: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Duración total que declara el ataque (anticipación + activo + recuperación).
func _total(indice: int) -> float:
	var def: DefinicionAtaque = heroe.combate.ataque_por_indice(indice)
	return def.duracion_total() if def else 0.0


## Arranca el golpe, pide el siguiente (opcional) y mide cuánto tarda en entrar
## o en terminar. El segundo se mide sin pedir el tercero: el tercer click
## corto se encadena durante su recuperación y acorta esa fase a propósito.
func _medir_hasta_siguiente(indice: int, pedir := true) -> float:
	_reiniciar()
	var t0 := Time.get_ticks_msec()
	heroe.call("_empezar_ataque", indice)
	if pedir:
		await _pulsar_ataque()
	var espera := 3.0
	while heroe.combate.ataque_actual == indice and espera > 0.0:
		await create_timer(0.01).timeout
		espera -= 0.01
	return (Time.get_ticks_msec() - t0) / 1000.0


## Antes del total no cambia de golpe y la animación ya está cerca del final.
func _probar_sin_corte_prematura(total1: float) -> void:
	_reiniciar()
	heroe.call("_empezar_ataque", 1)
	await _pulsar_ataque()
	await create_timer(0.25).timeout
	_check(heroe.combate.ataque_actual == 1,
		"no encadena a mitad del ataque")
	# Avanza hasta justo antes del total sin dejar que salte el siguiente.
	var espera := 2.0
	while heroe.combate.t_ataque < total1 - 0.08 \
			and heroe.combate.ataque_actual == 1 and espera > 0.0:
		await create_timer(0.01).timeout
		espera -= 0.01
	var cuerpo: Node = heroe.animacion.cuerpo
	var largo := float(cuerpo.call("_longitud", "attack"))
	var pos := float(cuerpo.call("_posicion"))
	_check(heroe.combate.ataque_actual == 1,
		"sigue en el primer golpe justo antes del total")
	_check(pos >= largo * 0.75,
		"la animación del primer golpe llega cerca del final (%.2f de %.2f)" % [pos, largo])
	await create_timer(0.15).timeout
	_check(heroe.combate.ataque_actual == 2,
		"el segundo golpe entra al acabar el primero")
	_reiniciar()


func _pulsar_ataque() -> void:
	Input.action_press("atacar")
	await physics_frame
	Input.action_release("atacar")
	await physics_frame


func _reiniciar() -> void:
	if heroe.estados.accion != "":
		heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.buffer.limpiar()
	heroe.movimiento.encarar(0.0)
	# Esta prueba mide tiempos, no economía de stamina: cada tramo empieza
	# con el recurso lleno para no agotar el combo por el camino.
	estado.stamina = estado.stamina_max
	estado._sin_stamina = 0.0
	Input.action_release("atacar")


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
