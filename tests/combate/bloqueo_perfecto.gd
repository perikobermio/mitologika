extends SceneTree
## Bloqueo perfecto / parry con el mismo botón de guardia (L1/LB o Z):
##  - pulsar bloqueo dentro de la ventana del ataque anula el golpe, aturde al
##    atacante y no gasta stamina;
##  - si llega tarde (o el ataque no es parryable / viene por la espalda) es
##    bloqueo normal o guardia rota;
##  - mantener el botón no renueva la ventana; soltar y volver a pulsar
##    demasiado pronto choca con el rearme anti-spam;
##  - retomar la guardia tras atacar con L1 pulsado no abre ventana nueva.

var fallos := 0
var heroe: Node
var enemigo: Node
var estado: Node
var defensa
var ataque_parry: DefinicionAtaque
var ataque_poder: DefinicionAtaque


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	estado = root.get_node_or_null("Estado")
	defensa = heroe.get("defensa")
	enemigo.set("sparring", false)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)

	ataque_parry = DefinicionAtaque.new()
	ataque_parry.id = "prueba_parry"
	ataque_parry.anticipacion = 0.5
	ataque_parry.activo = 0.1
	ataque_parry.recuperacion = 0.3
	ataque_parry.dano = 20.0
	ataque_parry.parryable = true
	ataque_parry.parry_inicio = 0.37
	ataque_parry.parry_duracion = 0.13

	ataque_poder = ataque_parry.duplicate(true) as DefinicionAtaque
	ataque_poder.id = "prueba_poder"
	ataque_poder.parryable = false

	_check(is_equal_approx(float(heroe.bloqueo_perfecto_rearme), 0.18),
		"rearme anti-spam por defecto 0.18 s")

	await _probar_perfecto()
	await _probar_tarde_es_bloqueo_normal()
	await _probar_no_parryable()
	await _probar_por_la_espalda()
	await _probar_sin_definicion_de_ataque()
	await _probar_mantener_no_renueva()
	await _probar_rearme()
	await _probar_tras_atacar()

	_soltar_inputs()
	print("bloqueo_perfecto: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Pulsar bloqueo 0.08 s antes del golpe: cae dentro de [0.37, 0.50].
func _probar_perfecto() -> void:
	await _preparar()
	var ps0 := float(estado.ps)
	var st0 := float(estado.stamina)
	Input.action_press("bloquear")
	await create_timer(0.08).timeout
	_check(heroe.estados.accion == "block", "el botón de bloqueo entra en guardia")
	_check(defensa.perfecto_disponible(), "la pulsación nueva abre la ventana perfecta")
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	_check(is_equal_approx(float(estado.ps), ps0),
		"bloqueo perfecto: no entra daño (%.1f)" % float(estado.ps))
	_check(is_equal_approx(float(estado.stamina), st0),
		"bloqueo perfecto: no cuesta stamina (%.1f)" % float(estado.stamina))
	_check(heroe.estados.accion == "block", "bloqueo perfecto: sigue en guardia")
	_check(enemigo.estados.aturdido > 0.0,
		"bloqueo perfecto: el atacante queda aturdido (%.2f s)" % enemigo.estados.aturdido)
	_check(not defensa.perfecto_disponible(),
		"bloqueo perfecto: la pulsación consume la ventana")


## Mantener desde antes de la ventana: bloqueo normal, sin aturdir al atacante.
func _probar_tarde_es_bloqueo_normal() -> void:
	await _preparar()
	var ps0 := float(estado.ps)
	var st0 := float(estado.stamina)
	Input.action_press("bloquear")
	await create_timer(0.25).timeout
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	var esperado := 20.0 * (1.0 - float(heroe.reduccion_bloqueo))
	_check(is_equal_approx(ps0 - float(estado.ps), esperado),
		"bloqueo tardío: daño reducido (%.1f)" % (ps0 - float(estado.ps)))
	_check(is_equal_approx(st0 - float(estado.stamina), float(heroe.coste_bloqueo)),
		"bloqueo tardío: cuesta coste_bloqueo (%.1f)" % (st0 - float(estado.stamina)))
	_check(enemigo.estados.aturdido <= 0.0, "bloqueo tardío: no aturde al atacante")
	_check(heroe.estados.accion == "block", "bloqueo tardío: sigue en guardia")


## parryable = false: el golpe no se anula ni aturde, pero el bloqueo normal sí.
func _probar_no_parryable() -> void:
	await _preparar()
	var ps0 := float(estado.ps)
	var st0 := float(estado.stamina)
	Input.action_press("bloquear")
	await create_timer(0.08).timeout
	heroe.recibir_golpe(20.0, enemigo, ataque_poder)
	var esperado := 20.0 * (1.0 - float(heroe.reduccion_bloqueo))
	_check(is_equal_approx(ps0 - float(estado.ps), esperado),
		"no parryable: lo amortigua como bloqueo normal (%.1f)" % (ps0 - float(estado.ps)))
	_check(is_equal_approx(st0 - float(estado.stamina), float(heroe.coste_bloqueo)),
		"no parryable: paga la stamina del bloqueo normal")
	_check(enemigo.estados.aturdido <= 0.0,
		"no parryable: no aturde al atacante")


## Un golpe por la espalda no puede ser bloqueo perfecto (ni bloqueo normal).
func _probar_por_la_espalda() -> void:
	await _preparar()
	heroe.movimiento.encarar(PI * 0.5)
	enemigo.global_position = Vector2(heroe.global_position.x - 60.0,
		heroe.global_position.y)
	var ps0 := float(estado.ps)
	Input.action_press("bloquear")
	await create_timer(0.08).timeout
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	_check(is_equal_approx(ps0 - float(estado.ps), 20.0),
		"por la espalda: el daño entra entero (%.1f)" % (ps0 - float(estado.ps)))
	_check(heroe.estados.accion != "block", "por la espalda: rompe la guardia")
	_check(enemigo.estados.aturdido <= 0.0, "por la espalda: no hay bloqueo perfecto")


## Daño sin DefinicionAtaque (ambiental, rayo...) nunca es bloqueo perfecto.
func _probar_sin_definicion_de_ataque() -> void:
	await _preparar()
	var ps0 := float(estado.ps)
	var st0 := float(estado.stamina)
	Input.action_press("bloquear")
	await create_timer(0.08).timeout
	heroe.recibir_golpe(20.0, enemigo)
	var esperado := 20.0 * (1.0 - float(heroe.reduccion_bloqueo))
	_check(is_equal_approx(ps0 - float(estado.ps), esperado),
		"sin ataque definido: bloqueo normal (%.1f)" % (ps0 - float(estado.ps)))
	_check(is_equal_approx(st0 - float(estado.stamina), float(heroe.coste_bloqueo)),
		"sin ataque definido: paga stamina normal")
	_check(enemigo.estados.aturdido <= 0.0,
		"sin ataque definido: no hay aturdimiento")


## Mantener el botón después del primer perfecto no renueva la ventana.
func _probar_mantener_no_renueva() -> void:
	await _preparar()
	var ps0 := float(estado.ps)
	Input.action_press("bloquear")
	await create_timer(0.08).timeout
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	_check(is_equal_approx(float(estado.ps), ps0), "primer golpe: perfecto")
	enemigo.estados.aturdido = 0.0
	await create_timer(0.08).timeout
	var ps1 := float(estado.ps)
	var st1 := float(estado.stamina)
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	var esperado := 20.0 * (1.0 - float(heroe.reduccion_bloqueo))
	_check(is_equal_approx(ps1 - float(estado.ps), esperado),
		"segundo golpe manteniendo: bloqueo normal (%.1f)" % (ps1 - float(estado.ps)))
	_check(is_equal_approx(st1 - float(estado.stamina), float(heroe.coste_bloqueo)),
		"segundo golpe manteniendo: paga stamina")
	_check(enemigo.estados.aturdido <= 0.0,
		"segundo golpe manteniendo: no aturde")


## Soltar y volver a pulsar antes del rearme no abre ventana perfecta; pasados
## los 0.18 s, sí. Se suelta en movimiento para no pasar por `levantarse`.
func _probar_rearme() -> void:
	await _preparar()
	Input.action_press("bloquear")
	await physics_frame
	await physics_frame
	Input.action_press("mando_derecha", 1.0)
	await physics_frame
	Input.action_release("bloquear")
	await physics_frame
	var rearme := float(defensa._rearme_perfecto)
	_check(rearme > 0.0, "soltar la guardia arma el rearme (%.2f s)" % rearme)
	Input.action_release("mando_derecha")
	# Re-pulsación inmediata: bloquea, pero sin ventana perfecta.
	Input.action_press("bloquear")
	await create_timer(0.08).timeout
	_check(heroe.estados.accion == "block", "re-pulsación inmediata entra en guardia")
	_check(not defensa.perfecto_disponible(),
		"re-pulsación inmediata: sin ventana perfecta por el rearme")
	var ps0 := float(estado.ps)
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	_check(float(estado.ps) < ps0, "re-pulsación inmediata: bloqueo normal, no perfecto")
	_check(enemigo.estados.aturdido <= 0.0, "re-pulsación inmediata: no aturde")

	# Soltar, esperar a que pase el rearme y volver a pulsar: perfecto de nuevo.
	await _soltar_en_movimiento()
	await create_timer(0.22).timeout
	await _preparar(true)
	var ps1 := float(estado.ps)
	Input.action_press("bloquear")
	await create_timer(0.08).timeout
	_check(defensa.perfecto_disponible(),
		"tras el rearme, la nueva pulsación recupera la ventana")
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	_check(is_equal_approx(float(estado.ps), ps1),
		"tras el rearme: bloqueo perfecto de nuevo")
	_check(enemigo.estados.aturdido > 0.0, "tras el rearme: aturde al atacante")


## Retomar la guardia con L1 aún pulsado al acabar un ataque no abre ventana.
func _probar_tras_atacar() -> void:
	await _preparar()
	Input.action_press("bloquear")
	await physics_frame
	await physics_frame
	Input.action_press("atacar")
	await physics_frame
	await physics_frame
	Input.action_release("atacar")
	var volvio := false
	for i in 240:
		await physics_frame
		if heroe.estados.accion == "block":
			volvio = true
			break
	_check(volvio, "al acabar el ataque vuelve a block manteniendo L1")
	_check(not defensa.perfecto_disponible(),
		"retomar la guardia con L1 pulsado no abre ventana perfecta")
	var ps0 := float(estado.ps)
	heroe.recibir_golpe(20.0, enemigo, ataque_parry)
	_check(float(estado.ps) < ps0,
		"tras atacar manteniendo L1: el golpe es bloqueo normal")


func _soltar_en_movimiento() -> void:
	Input.action_press("mando_derecha", 1.0)
	await physics_frame
	Input.action_release("bloquear")
	await physics_frame
	Input.action_release("mando_derecha")


func _preparar(sin_input := false) -> void:
	if not sin_input:
		_soltar_inputs()
	else:
		Input.action_release("bloquear")
		Input.action_release("mando_derecha")
		Input.action_release("atacar")
	heroe.estados.forzar("")
	heroe.animacion.poner("idle")
	heroe.combate.reiniciar()
	heroe.movimiento.parar_retroceso()
	heroe.movimiento.velocidad = Vector2.ZERO
	heroe.velocity = Vector2.ZERO
	defensa.cancelar_parry()
	defensa.t_bloqueo = 0.0
	defensa.t_reaccion = 0.0
	defensa._rearme_perfecto = 0.0
	defensa._perfecto_disponible = false
	enemigo.estados.forzar("")
	enemigo.estados.aturdido = 0.0
	enemigo.combate.reiniciar()
	heroe.global_position = Vector2(500, 420)
	enemigo.global_position = Vector2(560, 420)
	heroe.movimiento.encarar(PI * 0.5)
	enemigo.movimiento.encarar(
		enemigo.movimiento.angulo_hacia(heroe.global_position))
	if estado:
		estado.ps = estado.ps_max
		estado.stamina = estado.stamina_max
	await physics_frame
	await physics_frame


func _soltar_inputs() -> void:
	Input.action_release("bloquear")
	Input.action_release("mando_derecha")
	Input.action_release("atacar")


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
