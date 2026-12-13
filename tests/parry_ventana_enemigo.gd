extends SceneTree
## La ventana de parry vive en cada ataque (`parryable`, `ventana_parry`) y cada
## golpe del combo declara su propio momento de contacto (`anticipacion`). El
## sparring parrya en el contacto; el remate de poder no se puede parar.

var fallos := 0
var heroe: Node
var enemigo: Node
var estado: Node
var defensa


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node("Mundo/Enemigo")
	estado = root.get_node("Estado")
	defensa = heroe.defensa

	_probar_regla()
	await _probar_datos_y_aviso()
	await _probar_parry_en_contacto()
	await _probar_demasiado_pronto()

	print("parry_ventana_enemigo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Regla pura: la ventana del ataque sustituye a la fija del defensor.
func _probar_regla() -> void:
	var ataque := DefinicionAtaque.new()
	heroe.estados.forzar("parry")
	defensa.t_parry = 0.28

	ataque.ventana_parry = 0.30
	_check(defensa.en_ventana_parry(ataque),
		"0.28 s antes entra en una ventana de 0.30")

	ataque.ventana_parry = 0.20
	_check(not defensa.en_ventana_parry(ataque),
		"0.28 s no entra en una ventana de 0.20")

	ataque.ventana_parry = 0.0
	defensa.t_parry = 0.20
	_check(defensa.en_ventana_parry(ataque),
		"sin ventana propia manda la fija del defensor")
	defensa.t_parry = 0.02
	_check(not defensa.en_ventana_parry(ataque),
		"la ventana fija no acepta un parry instantáneo")

	ataque.parryable = false
	ataque.ventana_parry = 0.30
	_check(not defensa.en_ventana_parry(ataque),
		"un golpe de poder no se puede parar")

	heroe.estados.forzar("")


## Datos por golpe y aviso: cada tajo tiene su contacto; el remate no se para.
func _probar_datos_y_aviso() -> void:
	await _preparar()
	var combo = enemigo.combate.combo_actual()
	_check(combo != null, "el sparring trae un combo")
	if combo == null:
		return
	var a1: DefinicionAtaque = combo.ataque(1)
	var a2: DefinicionAtaque = combo.ataque(2)
	var a3: DefinicionAtaque = combo.ataque(3)
	_check(a1 != null and a1.parryable and a1.ventana_parry > 0.0,
		"el primer tajo se puede parar")
	_check(a2 != null and a2.parryable and a2.ventana_parry > 0.0,
		"el segundo tajo se puede parar")
	_check(a1 != null and a2 != null
			and not is_equal_approx(a1.anticipacion_efectiva(),
				a2.anticipacion_efectiva()),
		"cada tajo tiene su propio timing de contacto")
	_check(a3 != null and not a3.parryable,
		"el remate de poder no se puede parar")

	enemigo.combate.empezar_ataque(1)
	var visto := false
	var aviso: Node = null
	var t := 0.0
	while t < a1.anticipacion_efectiva() + 0.1:
		await create_timer(0.005).timeout
		t += 0.005
		aviso = enemigo.combate.get("_aviso_parry")
		if aviso != null:
			visto = true
			break
	_check(visto, "el aviso de parry se enciende antes del contacto")
	await create_timer(0.40).timeout
	await process_frame
	_check(not is_instance_valid(aviso),
		"el aviso de ese golpe se retira al impactar")


## Parry determinista en el contacto: pulsar justo antes del golpe lo anula.
func _probar_parry_en_contacto() -> void:
	await _preparar()
	var ps0: float = estado.ps
	heroe.defensa.empezar_parry()
	await create_timer(0.01).timeout
	enemigo.combate.empezar_ataque(1)
	enemigo.call("_al_golpear")
	await create_timer(0.10).timeout
	_check(is_equal_approx(estado.ps, ps0),
		"el parry en el contacto anula el hachazo (PS %.1f)" % estado.ps)
	_check(float(enemigo.get("_aturdido")) > 0.0,
		"el sparring queda aturdido tras el parry")


## Pulsar 0.2 s antes queda fuera de la ventana: el hachazo entra.
func _probar_demasiado_pronto() -> void:
	await _preparar()
	var ps0: float = estado.ps
	heroe.defensa.empezar_parry()
	await create_timer(0.20).timeout
	enemigo.combate.empezar_ataque(1)
	enemigo.call("_al_golpear")
	await create_timer(0.10).timeout
	_check(estado.ps < ps0,
		"pulsar 0.2 s antes no parrya: el hachazo entra (PS %.1f)" % estado.ps)
	_check(float(enemigo.get("_aturdido")) <= 0.0,
		"el sparring no queda aturdido")


## Deja a ambos en neutral, con el sparring aislado de la IA.
func _preparar() -> void:
	heroe.estados.forzar("")
	heroe.animacion.poner("idle")
	defensa.cancelar_parry()
	heroe.combate.reiniciar()
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	enemigo.set("sparring", true)
	enemigo.set("atacar", false)
	enemigo.set("estatico", true)
	enemigo.set("_aturdido", 0.0)
	enemigo.combate.reiniciar()
	enemigo.estados.forzar("")
	enemigo.animacion.poner("idle")
	enemigo.movimiento.encarar(
		enemigo.movimiento.angulo_hacia(heroe.global_position))
	heroe.movimiento.encarar(
		heroe.movimiento.angulo_hacia(enemigo.global_position))
	estado.ps = estado.ps_max
	estado.stamina = estado.stamina_max
	await process_frame


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
