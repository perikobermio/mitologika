extends SceneTree
## Fase 4.4: coste de stamina en ataques y combos. Comprueba el gasto, la
## regeneración con espera, que nunca baja de 0, que un golpe sin stamina no
## arranca, el coste por golpe, el corte del combo cuando no llega para el
## siguiente (sin cortar el actual), la duración fija y que el enemigo sigue
## atacando gratis (coste 0).

var fallos := 0
var heroe: Node
var enemigo: Node
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node("Mundo/Enemigo")
	estado = root.get_node("Estado")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)
	await process_frame

	await _probar_gasto()
	await _probar_regeneracion()
	_probar_no_negativa()
	_probar_sin_stamina_no_arranca()
	_probar_coste_por_golpe()
	await _probar_combo_cortado()
	await _probar_duracion_fija()
	_probar_enemigo_sin_cambios()

	_reiniciar()
	print("stamina: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Gasto inmediato del recurso global del héroe.
func _probar_gasto() -> void:
	_reiniciar()
	_check(is_equal_approx(estado.stamina, estado.stamina_max),
		"la stamina empieza llena (%d/%d)" % [roundi(estado.stamina), roundi(estado.stamina_max)])
	_check(estado.gastar_stamina(30.0), "se puede gastar stamina disponible")
	_check(is_equal_approx(estado.stamina, estado.stamina_max - 30.0),
		"el gasto descuenta exactamente 30 (queda %d)" % roundi(estado.stamina))
	# El reflejo en el componente ocurre en el siguiente _process.
	await process_frame
	_check(is_equal_approx(heroe.estadisticas.stamina, estado.stamina),
		"las estadísticas del héroe reflejan el Estado global")


## La recarga espera `espera_stamina` y luego sube al ritmo configurado.
func _probar_regeneracion() -> void:
	_reiniciar()
	estado.stamina = 50.0
	estado._sin_stamina = 0.0
	await create_timer(0.30).timeout
	_check(is_equal_approx(estado.stamina, 50.0),
		"durante la espera no se recupera (stamina %d)" % roundi(estado.stamina))
	await create_timer(1.00).timeout
	_check(estado.stamina > 55.0,
		"pasada la espera la stamina se recupera (stamina %d)" % roundi(estado.stamina))
	_check(estado.stamina <= estado.stamina_max,
		"la recarga no pasa del máximo")


## Ni el gasto directo ni el continuo dejan la stamina por debajo de 0.
func _probar_no_negativa() -> void:
	_reiniciar()
	estado.stamina = 5.0
	_check(not estado.gastar_stamina(10.0),
		"gastar de más falla sin descontar")
	_check(is_equal_approx(estado.stamina, 5.0), "la stamina no cambia al fallar el gasto")
	_check(not estado.consumir_stamina(999.0), "el gasto continuo devuelve false al agotarse")
	_check(is_equal_approx(estado.stamina, 0.0), "la stamina se queda en 0, nunca negativa")


## Sin stamina suficiente el golpe no arranca ni cobra nada.
func _probar_sin_stamina_no_arranca() -> void:
	_reiniciar()
	estado.stamina = 0.0
	var arrancado: bool = heroe.combate.empezar_ataque(1)
	_check(not arrancado, "sin stamina el ataque no arranca")
	_check(heroe.estados.accion != "attack", "el personaje no entra en la acción attack")
	_check(heroe.combate.ataque_actual == 0, "no queda golpe en curso")
	_check(is_equal_approx(estado.stamina, 0.0), "no se cobra un ataque que no arranca")
	# Un coste 0 sí se puede pagar aunque no haya stamina.
	_check(estado.gastar_stamina(0.0), "un coste 0 siempre se puede pagar")


## Cada golpe del combo descuenta su propio coste una sola vez.
func _probar_coste_por_golpe() -> void:
	_reiniciar()
	var costes := [10.0, 12.0, 25.0]
	for i in costes.size():
		var indice := i + 1
		var def: DefinicionAtaque = heroe.combate.ataque_por_indice(indice)
		_check(is_equal_approx(def.coste_stamina, costes[i]),
			"attack%d cuesta %d de stamina" % [indice, roundi(costes[i])])
		_reiniciar()
		var antes: float = estado.stamina
		var ok: bool = heroe.combate.empezar_ataque(indice)
		_check(ok, "el golpe attack%d arranca con stamina" % indice)
		_check(is_equal_approx(estado.stamina, antes - costes[i]),
			"attack%d descuenta su coste (%d -> %d)" % [
				indice, roundi(antes), roundi(estado.stamina)])
		_check(is_equal_approx(estado.stamina, estado.stamina_max - costes[i]),
			"el coste se paga una sola vez (sin duplicar)")
	_reiniciar()


## Si no llega la stamina para el segundo golpe, el primero termina entero y
## el combo se corta; no se cobra el golpe que no arranca.
func _probar_combo_cortado() -> void:
	_reiniciar()
	var def1: DefinicionAtaque = heroe.combate.ataque_por_indice(1)
	var total1 := def1.duracion_total()
	_check(total1 < estado.espera_stamina,
		"el primer golpe dura menos que la espera de recarga (%.2f s)" % total1)
	_check(heroe.combate.empezar_ataque(1), "arranca el primer golpe")
	# Ya se pagó el primero; dejamos solo 5, que no llegan para los 12 del segundo.
	estado.stamina = 5.0
	estado._sin_stamina = 0.0
	await _pulsar_ataque()
	_check(heroe.combate.cola_ataque, "la pulsación encola el segundo golpe")

	var t0 := Time.get_ticks_msec()
	var espera := 2.0
	while heroe.combate.ataque_actual == 1 and espera > 0.0:
		await create_timer(0.01).timeout
		espera -= 0.01
	var duracion := (Time.get_ticks_msec() - t0) / 1000.0
	_check(duracion >= total1 - 0.08,
		"el golpe actual se reproduce entero antes de cortar (%.2f s de %.2f)" % [duracion, total1])
	_check(heroe.combate.ataque_actual == 0, "sin stamina no arranca el siguiente golpe")
	_check(heroe.estados.accion == "" or heroe.estados.accion == "recuperacion",
		"el combo vuelve a neutral al cortarse")
	_check(estado.stamina >= 0.0, "la stamina nunca es negativa")
	_check(estado.stamina < 12.0, "no se cobró el segundo golpe que no arrancó")
	_reiniciar()


## La duración fija del ataque sigue intacta al encadenar con stamina.
func _probar_duracion_fija() -> void:
	_reiniciar()
	var total1: float = heroe.combate.ataque_por_indice(1).duracion_total()
	var t0 := Time.get_ticks_msec()
	_check(heroe.combate.empezar_ataque(1), "arranca el primer golpe con stamina llena")
	await _pulsar_ataque()
	var espera := 3.0
	while heroe.combate.ataque_actual == 1 and espera > 0.0:
		await create_timer(0.01).timeout
		espera -= 0.01
	var duracion := (Time.get_ticks_msec() - t0) / 1000.0
	_check(heroe.combate.ataque_actual == 2, "con stamina el combo encadena el segundo golpe")
	_check(absf(duracion - total1) <= 0.12,
		"el encadenado respeta la duración fija (%.2f s de %.2f)" % [duracion, total1])
	_check(is_equal_approx(estado.stamina, estado.stamina_max - 22.0),
		"el combo pagó los dos golpes (10 + 12)")
	_reiniciar()


## El enemigo genérico mantiene coste 0 y ataca igual aunque su stamina sea 0.
## El maniquí de la plaza ya no vale para esta comprobación: usa la ficha del
## héroe (`sparring.tres`) y sus golpes cuestan stamina como los del Abade.
func _probar_enemigo_sin_cambios() -> void:
	enemigo.set("definicion", load("res://definiciones/enemigo.tres"))
	var def: DefinicionAtaque = enemigo.combate.ataque_por_indice(1)
	_check(is_equal_approx(def.coste_stamina, 0.0), "el ataque del enemigo no cuesta stamina")
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.estadisticas.stamina = 0.0
	var ok: bool = enemigo.combate.empezar_ataque(1)
	_check(ok, "el enemigo ataca con 0 de stamina (coste 0)")
	_check(enemigo.estados.accion == "attack", "el ataque del enemigo arranca")
	enemigo.combate.reiniciar()
	enemigo.estados.forzar("")
	enemigo.estadisticas.stamina = enemigo.stamina_max


func _reiniciar() -> void:
	if heroe.estados.accion != "":
		heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.buffer.limpiar()
	heroe.movimiento.encarar(0.0)
	heroe.global_position = Vector2(600, 420)
	estado.stamina = estado.stamina_max
	estado._sin_stamina = 0.0
	Input.action_release("atacar")


func _pulsar_ataque() -> void:
	Input.action_press("atacar")
	await physics_frame
	Input.action_release("atacar")
	await physics_frame


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
