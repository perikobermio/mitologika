extends SceneTree
## La ventana de parry viaja en el ataque enemigo (`ventana_parry`, segundos
## antes del impacto): cada enemigo tiene su ritmo. Sin ese dato manda la
## ventana fija del defensor. El sparring se prueba de extremo a extremo con la
## regla pedida: solo parrya cuando el hachazo está tocando al héroe.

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
	await _probar_en_el_contacto()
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

	heroe.estados.forzar("")


## Pulsar justo antes del contacto: la ventana corta del sparring lo anula.
func _probar_en_el_contacto() -> void:
	var ataque: DefinicionAtaque = await _preparar()
	var impacto := ataque.anticipacion_efectiva()
	_check(ataque.ventana_parry > 0.0 and ataque.ventana_parry <= 0.15,
		"el sparring declara una ventana de contacto (%.2f s)" % ataque.ventana_parry)

	var ps0: float = estado.ps
	enemigo.combate.empezar_ataque(1)
	await create_timer(impacto - 0.06).timeout
	_check(enemigo.combate.get("_aviso_parry") != null,
		"el aviso de parry aparece en el contacto")
	heroe.defensa.empezar_parry()
	await create_timer(0.20).timeout
	_check(is_equal_approx(estado.ps, ps0),
		"el parry en el contacto anula el hachazo (PS %.1f)" % estado.ps)
	_check(enemigo.combate.get("_aviso_parry") == null,
		"el aviso desaparece al impactar")
	_check(float(enemigo.get("_aturdido")) > 0.0,
		"el sparring queda aturdido tras el parry")


## Pulsar 0.2 s antes del contacto queda fuera de la ventana: el hachazo entra.
func _probar_demasiado_pronto() -> void:
	var ataque: DefinicionAtaque = await _preparar()
	var impacto := ataque.anticipacion_efectiva()
	var ps0: float = estado.ps
	enemigo.combate.empezar_ataque(1)
	await create_timer(impacto - 0.20).timeout
	_check(enemigo.combate.get("_aviso_parry") == null,
		"el aviso todavía no ha aparecido")
	heroe.defensa.empezar_parry()
	await create_timer(0.30).timeout
	_check(estado.ps < ps0,
		"pulsar 0.2 s antes no parrya: el hachazo entra (PS %.1f)" % estado.ps)
	_check(float(enemigo.get("_aturdido")) <= 0.0,
		"el sparring no queda aturdido")


## Deja a ambos en neutral y devuelve el ataque simple del sparring.
func _preparar() -> DefinicionAtaque:
	heroe.estados.forzar("")
	heroe.animacion.poner("idle")
	defensa.cancelar_parry()
	heroe.combate.reiniciar()
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(660, 420)
	enemigo.set("sparring", true)
	enemigo.set("atacar", false)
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
	return enemigo.combate.ataque_por_indice(1)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
