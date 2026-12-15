extends SceneTree
## Fase 2.5 (control de interrupciones): comprueba que
##  - un golpe corta ataque, magia, parry y recuperación, y limpia sus estados;
##  - la poción del héroe sigue bebiendo aunque reciba daño;
##  - el aturdimiento y la muerte cortan también la magia;
##  - el bloqueo absorbe sin interrumpir y la voltereta ignora el golpe;
##  - al revivir no queda magia ni rayo activo.

var heroe: Node2D
var enemigo: Node2D
var estado: Node
var hechizos
var combate
var defensa
var estadisticas


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node_or_null("Mundo/Warrok2")
	if enemigo == null:
		enemigo = escena.get_node_or_null("Mundo/Enemigo")
	enemigo.set_physics_process(false)
	enemigo.set("sparring", false)
	enemigo.global_position = Vector2(660, 420)
	estado = root.get_node("Estado")
	hechizos = heroe.get("hechizos")
	combate = heroe.get("combate")
	defensa = heroe.get("defensa")
	estadisticas = heroe.get("estadisticas")
	await create_timer(0.2).timeout

	# 1. Magia: un golpe corta el rayo y deja la reacción de daño.
	_reset()
	hechizos.empezar()
	var magia_antes: bool = hechizos.activa
	heroe.call("recibir_golpe", 10.0, enemigo)
	print("magia interrumpida: antes=", magia_antes, " ahora=", hechizos.activa,
		" accion=", heroe.get("_accion"), " (esperado true, false, hurt)")

	# 2. Poción: el héroe sigue bebiendo aunque le golpeen.
	_reset()
	estado.ps = 20.0
	estadisticas.empezar_pocima()
	heroe.call("recibir_golpe", 10.0, enemigo)
	print("pocima sigue: accion=", heroe.get("_accion"), " ps=", snappedf(estado.ps, 0.1),
		" (esperado pocima, 10)")
	await create_timer(heroe.get("duracion_pocima") + 0.3).timeout
	print("pocima termina: accion=", heroe.get("_accion"), " ps=", snappedf(estado.ps, 0.1),
		" (esperado neutral, ", estado.ps_max, ")")

	# 3. Ataque: el golpe cancela el combo y sus temporizadores.
	_reset()
	heroe.call("_empezar_ataque", 1)
	combate.cola_ataque = true
	heroe.call("recibir_golpe", 10.0, enemigo)
	print("ataque interrumpido: accion=", heroe.get("_accion"),
		" ataque=", combate.ataque_actual, " cola=", combate.cola_ataque,
		" def_null=", combate.ataque_def == null,
		" (esperado hurt, 0, false, true)")

	# 4. Recuperación: también se limpia al recibir un golpe.
	_reset()
	heroe.get("estados").forzar("recuperacion")
	combate.recuperacion = 1.0
	combate.t_recuperacion = 0.5
	heroe.call("recibir_golpe", 10.0, enemigo)
	print("recuperacion interrumpida: accion=", heroe.get("_accion"),
		" t_rec=", snappedf(combate.t_recuperacion, 0.01),
		" rec=", snappedf(combate.recuperacion, 0.01),
		" (esperado hurt, 0, 0)")

	# 5. Aturdimiento: corta la magia y al acabar vuelve a neutral.
	_reset()
	hechizos.empezar()
	heroe.call("aturdir", 0.3)
	print("aturdido corta magia: activa=", hechizos.activa, " accion=", heroe.get("_accion"),
		" (esperado false, aturdido)")
	await create_timer(0.4).timeout
	print("tras aturdimiento: accion=", heroe.get("_accion"), " activa=", hechizos.activa,
		" (esperado neutral, false)")

	# 6. Muerte: corta la magia y el revivir deja todo limpio.
	_reset()
	hechizos.empezar()
	heroe.call("recibir_golpe", 999.0, enemigo)
	print("muerte corta magia: muerto=", heroe.get("_muerto"), " activa=", hechizos.activa,
		" accion=", heroe.get("_accion"), " (esperado true, false, die)")
	await create_timer(heroe.get("tiempo_revivir") + 0.5).timeout
	print("revive limpio: muerto=", heroe.get("_muerto"), " activa=", hechizos.activa,
		" accion=", heroe.get("_accion"), " (esperado false, false, neutral)")

	# 7. Bloqueo: absorbe el daño sin interrumpir.
	_reset()
	heroe.call("_empezar_accion", "block")
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(enemigo.global_position))
	var ps0: float = estado.ps
	heroe.call("recibir_golpe", 10.0, enemigo)
	print("bloqueo absorbe: accion=", heroe.get("_accion"),
		" danio=", snappedf(ps0 - estado.ps, 0.1), " (esperado block, 2.0)")
	defensa.salir_bloqueo()

	# 8. Voltereta: los i-frames ignoran el golpe.
	_reset()
	heroe.call("_empezar_rodar")
	var ps1: float = estado.ps
	heroe.call("recibir_golpe", 10.0, enemigo)
	print("esquiva i-frames: accion=", heroe.get("_accion"),
		" ps_igual=", is_equal_approx(estado.ps, ps1), " (esperado roll, true)")

	_reset()
	quit()


## Deja al héroe neutral, sin magia/poción/parry y con los recursos llenos.
func _reset() -> void:
	var est: MaquinaEstados = heroe.get("estados")
	est.aturdido = 0.0
	est.forzar("")
	combate.reiniciar()
	hechizos.reiniciar()
	defensa.cancelar_parry()
	estadisticas.cancelar_pocima()
	heroe.get("animacion").liberar()
	heroe.get("animacion").poner("idle")
	heroe.global_position = Vector2(600, 420)
	estado.ps = estado.ps_max
	estado.magia = estado.magia_max
