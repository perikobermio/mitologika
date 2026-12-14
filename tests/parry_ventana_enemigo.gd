extends SceneTree
## La ventana de parry vive en cada ataque (`parryable`, `ventana_parry`) y cada
## golpe del combo declara su propio momento de contacto (`anticipacion`). Los
## tres golpes de Warrok se pueden parar en el contacto; un ataque sintético con
## `parryable = false` cubre el caso de golpe de poder. La señal visual es el
## tinte azul del cuerpo del atacante, activo por defecto y opcional por
## instancia/arquetipo (`senal_parry`).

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
	enemigo = escena.get_node_or_null("Mundo/Warrok")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Warrok2")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Enemigo")
	estado = root.get_node("Estado")
	defensa = heroe.defensa

	_probar_regla()
	await _probar_datos_y_aviso()
	await _probar_cancelacion()
	await _probar_senal_apagada()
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


## Datos por golpe y señal: cada tajo tiene su contacto; los dos primeros de
## Warrok se pueden parar y la patada no (fase IA 8.3). La señal es el tinte
## azul del cuerpo del atacante, no un anillo
## aparte.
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
	# Fase IA 8.3: la patada de Warrok no admite parry (destello rojo).
	_check(a3 != null and not a3.parryable,
		"la patada de Warrok no se puede parar")
	_check(enemigo.senal_parry,
		"el sparring trae senal_parry activa por defecto en la instancia")
	_check(enemigo.definicion.ia.ajustes.senal_parry,
		"el sparring trae senal_parry activa por defecto en la ficha")

	var cuerpo: Sprite2D = enemigo.animacion.cuerpo
	var base: Color = cuerpo.modulate
	enemigo.combate.empezar_ataque(1)
	var ventana: Vector2 = enemigo.combate.ventana_parry(a1)
	var antes := true
	var en_ventana := false
	var tono := base
	var t := 0.0
	while t < ventana.y + 0.12:
		await create_timer(0.005).timeout
		t += 0.005
		var ta: float = enemigo.combate.t_ataque
		# El tinte se adelanta `adelanto_senal_parry()` a la ventana (IA 8.3).
		if ta < ventana.x - enemigo.combate.adelanto_senal_parry() - 0.02 \
				and not cuerpo.modulate.is_equal_approx(base):
			antes = false
		elif ta >= ventana.x + 0.015 and ta < ventana.y:
			tono = cuerpo.modulate
			if not tono.is_equal_approx(base):
				en_ventana = true
	_check(antes, "el cuerpo no se tiñe antes del aviso adelantado")
	_check(en_ventana, "el cuerpo se tiñe dentro de la ventana")
	_check(tono.b > tono.r, "el tinte de parry es azul (b > r)")
	await create_timer(0.30).timeout
	await process_frame
	_check(cuerpo.modulate.is_equal_approx(base),
		"el tinte se restaura al impactar")


## Cancelar el ataque a mitad de la ventana restaura el color original.
func _probar_cancelacion() -> void:
	await _preparar()
	var combo = enemigo.combate.combo_actual()
	if combo == null:
		_check(false, "no se pudo probar la cancelación sin combo")
		return
	var a1: DefinicionAtaque = combo.ataque(1)
	var cuerpo: Sprite2D = enemigo.animacion.cuerpo
	var base: Color = cuerpo.modulate
	var arrancado: bool = enemigo.combate.empezar_ataque(1)
	_check(arrancado, "arranca el ataque para probar la cancelación")
	var ventana: Vector2 = enemigo.combate.ventana_parry(a1)
	# Se espera al reloj del ataque (no al tiempo de pared): con el modelo
	# grande de Warrok los frames de física pueden ir por detrás del timer.
	var t := 0.0
	while t < 3.0:
		await create_timer(0.005).timeout
		t += 0.005
		var ta: float = enemigo.combate.t_ataque
		if ta >= ventana.x + 0.04 and ta < ventana.y:
			break
	await process_frame
	await process_frame
	_check(not cuerpo.modulate.is_equal_approx(base),
		"el tinte está encendido antes de cancelar")
	enemigo.combate.reiniciar()
	enemigo.estados.forzar("")
	await create_timer(0.15).timeout
	_check(cuerpo.modulate.is_equal_approx(base),
		"el tinte se restaura al cancelar el ataque")


## `senal_parry = false` en la instancia o en la ficha apaga la señal.
func _probar_senal_apagada() -> void:
	await _preparar()
	var combo = enemigo.combate.combo_actual()
	if combo == null:
		_check(false, "no se pudo probar la señal apagada sin combo")
		return
	var a1: DefinicionAtaque = combo.ataque(1)
	var cuerpo: Sprite2D = enemigo.animacion.cuerpo
	var base: Color = cuerpo.modulate
	enemigo.senal_parry = false
	enemigo.combate.empezar_ataque(1)
	var ventana: Vector2 = enemigo.combate.ventana_parry(a1)
	await create_timer(maxf(ventana.y, 0.05)).timeout
	_check(cuerpo.modulate.is_equal_approx(base),
		"con senal_parry=false la instancia no se tiñe")
	enemigo.combate.reiniciar()
	enemigo.senal_parry = true
	await create_timer(0.15).timeout
	var ajustes: AjustesEnemigo = enemigo.definicion.ia.ajustes
	var original: bool = ajustes.senal_parry
	ajustes.senal_parry = false
	_check(not enemigo.senal_parry_efectiva(),
		"la ficha apagada veta la señal aunque la instancia siga activa")
	ajustes.senal_parry = original
	_check(enemigo.senal_parry and enemigo.senal_parry_efectiva(),
		"con instancia y ficha activas la señal está encendida")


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
