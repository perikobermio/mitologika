extends SceneTree
## El maniquí de la plaza es una instancia 2× del Abade: sus golpes usan las
## mismas fases que el héroe y el impacto lo avisa el Cuerpo3D en el contacto
## real del hacha. Este test fija ese contrato y la reacción al recibir daño:
## un golpe antes del contacto corta el ataque sin dañar después y, en reposo,
## reproduce `hurt` y vuelve a neutral.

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
	# La física del maniquí y del héroe se congela: el cuerpo 3D sigue
	# emitiendo sus señales en `_process`, que es lo que queremos medir.
	enemigo.set_physics_process(false)
	heroe.set_physics_process(false)

	var cuerpo = enemigo.animacion.cuerpo
	_check(cuerpo != null, "el sparring monta su Cuerpo3D")
	if cuerpo == null:
		_finalizar()
		return
	_check(bool(enemigo.combate.impacto_sincronizado),
		"el combate usa el impacto sincronizado del cuerpo")
	_check(cuerpo.golpe_ataque.is_connected(Callable(enemigo, "_al_golpear")),
		"golpe_ataque está conectado a _al_golpear")
	_check(cuerpo.fin_golpe_ataque.is_connected(Callable(enemigo.combate, "fin_golpe")),
		"fin_golpe_ataque está conectado a fin_golpe")

	await _probar_cancelacion()
	await _probar_hurt_en_reposo()
	await _probar_impacto_no_instantaneo()

	print("sparring_golpe: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Un golpe antes del contacto corta el ataque y no deja un impacto pendiente.
func _probar_cancelacion() -> void:
	await _preparar()
	_check(enemigo.combate.empezar_ataque(1), "arranca attack en el sparring")
	var ps_antes: float = estado.ps
	# Golpe inmediato, con el hacha todavía en la carga.
	enemigo.call("recibir_golpe", 10.0, heroe)
	_check(enemigo.get("_accion") == "hurt", "el ataque se corta y pasa a hurt")
	_check(enemigo.combate.ataque_actual == 0, "se limpia el índice de combo")
	_check(enemigo.combate.ataque_def == null, "se limpia la definición del ataque")
	_check(not enemigo.combate.ventana_activa, "la ventana de golpe queda cerrada")
	_check(not enemigo.combate.golpe_dado, "el golpe no se marca como dado")
	_check(enemigo.hitbox.get("_golpeados").is_empty(),
		"la hitbox no conserva objetivos golpeados")
	# Pasado el contacto que habría tenido el clip, el héroe sigue intacto.
	await create_timer(0.9).timeout
	_check(is_equal_approx(estado.ps, ps_antes),
		"el hacha cancelada no daña después (PS %.0f)" % estado.ps)

	# Aunque la ventana de golpe ya estuviera abierta, el daño recibido la
	# cierra y no vuelve a repartir el impacto.
	enemigo.combate.abrir_ventana()
	_check(enemigo.combate.ventana_activa, "la ventana se puede abrir para probar")
	enemigo.call("recibir_golpe", 1.0, heroe)
	_check(not enemigo.combate.ventana_activa,
		"el golpe recibido cierra la ventana abierta")
	_check(not enemigo.combate.golpe_dado,
		"la ventana cerrada no queda marcada como golpe dado")


## Un golpe en reposo también reproduce `hurt` y vuelve a neutral.
func _probar_hurt_en_reposo() -> void:
	await _preparar()
	enemigo.call("recibir_golpe", 5.0, heroe)
	_check(enemigo.get("_accion") == "hurt", "en reposo el golpe reproduce hurt")
	_check(enemigo.animacion.cuerpo.animacion_actual() == "hurt",
		"el modelo reproduce el clip hurt")
	var t := 0.0
	while enemigo.get("_accion") != "" and t < 2.5:
		await create_timer(0.05).timeout
		t += 0.05
	_check(enemigo.get("_accion") == "", "tras hurt vuelve a neutral")


## El daño no se aplica al pulsar el ataque: llega con la fase de contacto.
func _probar_impacto_no_instantaneo() -> void:
	await _preparar()
	var ps_antes: float = estado.ps
	_check(enemigo.combate.empezar_ataque(1), "arranca attack para medir el impacto")
	await create_timer(0.12).timeout
	_check(is_equal_approx(estado.ps, ps_antes),
		"la carga del hacha no daña todavía (PS %.0f)" % estado.ps)
	var t := 0.12
	while is_equal_approx(estado.ps, ps_antes) and t < 1.2:
		await create_timer(0.02).timeout
		t += 0.02
	_check(estado.ps < ps_antes, "el golpe llega tras el contacto del clip")
	_check(t >= 0.30, "el impacto no es instantáneo (%.2f s desde el pulsado)" % t)
	_check(enemigo.combate.golpe_dado, "el golpe queda marcado como dado al contactar")


func _preparar() -> void:
	enemigo.estados.forzar("")
	enemigo.combate.reiniciar()
	enemigo.set("vida", enemigo.get("vida_max"))
	enemigo.estadisticas.stamina = enemigo.stamina_max
	enemigo.global_position = Vector2(600, 420)
	# 0 = norte: el héroe se coloca justo delante, dentro del cono de 140 px.
	enemigo.movimiento.encarar(0.0)
	enemigo.animacion.poner("idle")
	heroe.global_position = Vector2(600, 350)
	estado.ps = estado.ps_max
	await process_frame


func _finalizar() -> void:
	print("sparring_golpe: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
