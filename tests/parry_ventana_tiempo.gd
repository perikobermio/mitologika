extends SceneTree
## Ventana de parry en **tiempo del ataque** (`parry_inicio` + `parry_duracion`).
##
## La comprobación ocurre al impactar: `t_parry` es lo que ha pasado desde la
## pulsación, así que la pulsación vive en el ataque en
## `tiempo_impacto - t_parry`. Se prueban los cuatro modos (duración, hasta el
## impacto, legado y ventana fija del defensor), la precedencia sobre el modo
## legado y que Warrok conserve su parry con los datos nuevos.

var fallos := 0
var heroe: Node
var enemigo: Node
var warrok: Node
var estado: Node
var defensa


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node_or_null("Mundo/Warrok2")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Enemigo")
	warrok = escena.get_node_or_null("Mundo/Warrok")
	if warrok == null:
		warrok = enemigo
	estado = root.get_node("Estado")
	defensa = heroe.defensa

	_probar_datos()
	await _probar_aviso_y_parry_warrok()

	print("parry_ventana_tiempo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Reglas puras de la ventana, con el atacante para leer su impacto real.
func _probar_datos() -> void:
	heroe.estados.forzar("parry")
	var ataque := DefinicionAtaque.new()
	ataque.anticipacion = 0.5
	ataque.activo = 0.1

	# 1) Duración declarada: [0.4, 0.5].
	ataque.parry_inicio = 0.4
	ataque.parry_duracion = 0.1
	defensa.t_parry = 0.10   # pulsación en 0.40: abre la ventana
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"pulsar al abrir la ventana cuenta (0.40)")
	defensa.t_parry = 0.05   # pulsación en 0.45: dentro
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"pulsar dentro de la ventana cuenta (0.45)")
	defensa.t_parry = 0.11   # pulsación en 0.39: antes de la ventana
	_check(not defensa.en_ventana_parry(ataque, enemigo),
		"pulsar antes de parry_inicio no cuenta (0.39)")
	defensa.t_parry = 0.0    # pulsación en el contacto
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"pulsar en el contacto cuenta si la ventana llega al impacto")

	# La ventana se recorta al impacto: una ventana que acaba antes deja fuera
	# una pulsación posterior a su cierre.
	ataque.parry_inicio = 0.3
	ataque.parry_duracion = 0.05
	defensa.t_parry = 0.1    # pulsación en 0.40: después de 0.35
	_check(not defensa.en_ventana_parry(ataque, enemigo),
		"pulsar después de que cierre la ventana no cuenta (0.40)")
	defensa.t_parry = 0.17   # pulsación en 0.33: dentro
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"pulsar en una ventana que cierra antes del impacto cuenta (0.33)")

	# 2) Duración 0 e inicio > 0: de `parry_inicio` hasta el impacto.
	ataque.parry_inicio = 0.35
	ataque.parry_duracion = 0.0
	defensa.t_parry = 0.14   # pulsación en 0.36
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"con duración 0 la ventana llega hasta el impacto (0.36)")
	defensa.t_parry = 0.05   # pulsación en 0.45
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"con duración 0 el contacto sigue dentro (0.45)")
	defensa.t_parry = 0.2    # pulsación en 0.30
	_check(not defensa.en_ventana_parry(ataque, enemigo),
		"con duración 0 pulsar antes de parry_inicio no cuenta (0.30)")

	# 3) Ambos 0: se conserva el legado `ventana_parry` (segundos antes).
	ataque.parry_inicio = 0.0
	ataque.parry_duracion = 0.0
	ataque.ventana_parry = 0.2
	defensa.t_parry = 0.15
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"sin ventana nueva manda ventana_parry (0.15 antes)")
	defensa.t_parry = 0.25
	_check(not defensa.en_ventana_parry(ataque, enemigo),
		"ventana_parry sigue rechazando 0.25 antes")

	# La ventana nueva manda sobre la legada si conviven.
	ataque.parry_inicio = 0.4
	ataque.parry_duracion = 0.05
	ataque.ventana_parry = 0.5
	defensa.t_parry = 0.2    # legado aceptaría 0.2; la nueva abre en 0.40
	_check(not defensa.en_ventana_parry(ataque, enemigo),
		"parry_inicio/duracion tienen prioridad sobre ventana_parry")

	# 4) Sin ventana en el ataque: la fija del defensor.
	ataque.parry_inicio = 0.0
	ataque.parry_duracion = 0.0
	ataque.ventana_parry = 0.0
	defensa.t_parry = 0.2
	_check(defensa.en_ventana_parry(ataque, enemigo),
		"sin ventana propia manda la fija del defensor")
	defensa.t_parry = 0.02
	_check(not defensa.en_ventana_parry(ataque, enemigo),
		"la ventana fija no acepta un parry instantáneo")

	# 5) parryable = false anula siempre.
	ataque.parryable = false
	ataque.parry_inicio = 0.4
	ataque.parry_duracion = 0.1
	defensa.t_parry = 0.05
	_check(not defensa.en_ventana_parry(ataque, enemigo),
		"un golpe de poder no se puede parar")

	heroe.estados.forzar("")


## Datos de Warrok: la ventana nueva equivale a su `ventana_parry`; el cuerpo se
## tiñe de azul en `parry_inicio` y el golpe se puede seguir parando.
func _probar_aviso_y_parry_warrok() -> void:
	var combo = warrok.combate.combo_actual()
	_check(combo != null, "Warrok trae combo")
	if combo == null:
		return
	_check(warrok.senal_parry,
		"Warrok trae senal_parry activa por defecto en la instancia")
	_check(warrok.definicion.ia.ajustes.senal_parry,
		"Warrok trae senal_parry activa por defecto en la ficha")
	for i in range(1, combo.total() + 1):
		var a: DefinicionAtaque = combo.ataque(i)
		var impacto := a.anticipacion_efectiva()
		var esperado := Vector2(impacto - a.ventana_parry, impacto)
		var resuelta := a.ventana_parry_resuelta(impacto)
		_check(resuelta.is_equal_approx(esperado),
			"el golpe %d resuelve [%.2f, %.2f] igual que su ventana legada"
			% [i, esperado.x, esperado.y])

	await _preparar_warrok()
	var a1: DefinicionAtaque = combo.ataque(1)
	var cuerpo: Sprite2D = warrok.animacion.cuerpo
	var base: Color = cuerpo.modulate
	warrok.combate.empezar_ataque(1)
	var ventana: Vector2 = warrok.combate.ventana_parry(a1)
	var inicio := ventana.x
	var fin := ventana.y
	var antes := true
	var en_ventana := false
	var t_ataque := 0.0
	while t_ataque < fin + 0.1:
		await create_timer(0.005).timeout
		t_ataque = warrok.combate.t_ataque
		# El tinte se adelanta `adelanto_senal_parry()` a la ventana (IA 8.3).
		if t_ataque < inicio - warrok.combate.adelanto_senal_parry() - 0.02 \
				and not cuerpo.modulate.is_equal_approx(base):
			antes = false
		elif t_ataque >= inicio + 0.015 and t_ataque < fin:
			if not cuerpo.modulate.is_equal_approx(base):
				en_ventana = true
	_check(antes, "Warrok no se tiñe antes del aviso adelantado")
	_check(en_ventana, "Warrok se tiñe dentro de la ventana")
	await create_timer(0.25).timeout
	await process_frame
	_check(cuerpo.modulate.is_equal_approx(base),
		"el tinte de Warrok se restaura al impactar")

	# Parry en el contacto: la pulsación cae al final de la ventana.
	await _preparar_warrok()
	var ps0: float = estado.ps
	heroe.defensa.empezar_parry()
	await create_timer(0.01).timeout
	warrok.combate.empezar_ataque(1)
	warrok.call("_al_golpear")
	await create_timer(0.10).timeout
	_check(is_equal_approx(estado.ps, ps0),
		"el parry de Warrok en el contacto anula el golpe (PS %.1f)" % estado.ps)
	_check(float(warrok.get("_aturdido")) > 0.0,
		"Warrok queda aturdido tras el parry")

	# Pulsar 0.2 s antes queda fuera de su ventana de 0.08.
	await _preparar_warrok()
	var ps1: float = estado.ps
	heroe.defensa.empezar_parry()
	await create_timer(0.20).timeout
	warrok.combate.empezar_ataque(1)
	warrok.call("_al_golpear")
	await create_timer(0.10).timeout
	_check(estado.ps < ps1,
		"pulsar 0.2 s antes no parrya a Warrok (PS %.1f)" % estado.ps)


func _preparar_warrok() -> void:
	heroe.estados.forzar("")
	heroe.animacion.poner("idle")
	defensa.cancelar_parry()
	heroe.combate.reiniciar()
	heroe.global_position = Vector2(600, 420)
	warrok.global_position = Vector2(660, 420)
	warrok.set("atacar", false)
	warrok.set("estatico", true)
	warrok.set("_aturdido", 0.0)
	warrok.combate.reiniciar()
	warrok.estados.forzar("")
	warrok.animacion.poner("idle")
	warrok.movimiento.encarar(
		warrok.movimiento.angulo_hacia(heroe.global_position))
	heroe.movimiento.encarar(
		heroe.movimiento.angulo_hacia(warrok.global_position))
	estado.ps = estado.ps_max
	estado.stamina = estado.stamina_max
	await process_frame


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
