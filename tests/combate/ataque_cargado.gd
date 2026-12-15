extends SceneTree
## Ataque cargado del héroe (rama `new_combat`): mantener círculo más de
## `Jugador.UMBRAL_CARGA` arranca `ataque_cargado`
## (clip `standing_melee_attack_backhand`) y su preparación entra en una
## ventana de cámara lenta local cuya duración se deriva de
## `carga_ventana_escala`:
##  - un toque de círculo sigue siendo el pesado;
##  - soltar antes de la ventana cancela el ataque, sin daño;
##  - dentro de la ventana la animación avanza ralentizada (no congelada),
##    el multiplicador sube de 1× a `carga_dano_max` y aún no hay daño;
##  - soltar dentro de la ventana golpea una vez con el multiplicador del punto
##    de salida y la animación vuelve a velocidad normal hasta el contacto;
##  - mantener hasta el final de la ventana libera el ataque automáticamente
##    con `carga_dano_max` sin soltar el botón;
##  - una escala menor ralentiza más la animación y alarga la ventana; una
##    mayor la acelera y la acorta;
##  - al acabar vuelve a estar libre y respeta los parámetros de la ficha.

var fallos := 0
var heroe: Node
var enemigo: Node
var combate: ControladorCombate
var cuerpo: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(650, 420)
	heroe.get("movimiento").encarar(PI * 0.5)   # mirando al este
	await create_timer(0.3).timeout
	combate = heroe.get("combate")
	cuerpo = heroe.get("_cuerpo")
	var def: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_cargado")
	_check(def != null and def.cargable, "el repertorio tiene ataque_cargado (cargable)")
	if def == null:
		quit(1)
		return
	_check(def.clip != null and def.clip.resource_path.ends_with(
		"clips/artzai/standing_melee_attack_backhand.tres"),
		"el cargado usa standing_melee_attack_backhand.tres")
	_check(def.animacion == "standing_melee_attack_backhand",
		"el cargado usa el clip standing_melee_attack_backhand")
	_check(heroe.get("animacion").puede("standing_melee_attack_backhand"),
		"el GLB de Artzai trae el track standing_melee_attack_backhand")
	_check(def.estela and not def.onda and def.efecto == null,
		"el cargado usa estela y no tiene onda ni efecto extra")
	_check(is_equal_approx(def.carga_ventana_inicio, 0.85)
		and is_equal_approx(def.carga_ventana_escala, 0.1)
		and is_equal_approx(def.carga_dano_max, 2.0),
		"parámetros de carga de la ficha (inicio 0.85, escala 0.1, daño ×2)")
	_check(is_equal_approx(def.inicio_ventana_carga(),
		def.anticipacion_efectiva() * def.carga_ventana_inicio),
		"el inicio de la ventana es anticipación × carga_ventana_inicio")
	var duracion_derivada := (def.anticipacion_efectiva() - def.inicio_ventana_carga()) \
		/ def.carga_ventana_escala
	_check(is_equal_approx(def.duracion_ventana_carga(), duracion_derivada)
		and is_equal_approx(def.duracion_ventana_carga(), 1.2),
		"la duración de la ventana es (anticipación - inicio) / escala = %.2f s"
			% def.duracion_ventana_carga())
	_check(is_equal_approx(def.multiplicador_carga(0.0), 1.0)
		and is_equal_approx(def.multiplicador_carga(def.duracion_ventana_carga()),
			def.carga_dano_max),
		"el multiplicador va lineal de 1× a carga_dano_max en la ventana")

	# --- Toque: pesado, no cargado.
	Input.action_press("ataque_pesado")
	await physics_frame
	await physics_frame
	Input.action_release("ataque_pesado")
	await physics_frame
	_check(combate.ataque_def != null and combate.ataque_def.id == "ataque_pesado",
		"un toque de círculo es el pesado")
	await _esperar_libre()

	var inicio_ventana := def.inicio_ventana_carga()

	# --- Soltar antes de entrar en la ventana: se cancela, sin golpe.
	_vida(500.0)
	Input.action_press("ataque_pesado")
	await create_timer(0.3).timeout
	_check(combate.ataque_def == def and combate.cargando,
		"mantener círculo arranca el ataque cargado")
	_check(not combate.en_ventana_carga(), "a los 0,3 s aún no ha entrado en la ventana")
	_check(cuerpo.get("_estela_actual") != null,
		"el cargado prepara la estela de su clip (standing_melee_attack_backhand)")
	Input.action_release("ataque_pesado")
	await physics_frame
	await physics_frame
	_check(heroe.get("estados").accion == "" and combate.ataque_def == null,
		"soltar antes de la ventana cancela el ataque")
	await create_timer(def.duracion_total()).timeout
	_check(is_equal_approx(_vida(), 500.0), "el ataque cancelado no hace daño")
	await _esperar_libre()

	# --- Dentro de la ventana: cámara lenta (avanza, no se congela), sin daño.
	_vida(500.0)
	Input.action_press("ataque_pesado")
	var en_ventana := await _esperar_condicion(
		func(): return combate.en_ventana_carga(), 2.0)
	_check(en_ventana and combate.cargando,
		"la ventana de cámara lenta arranca a los %.2f s de ataque" % inicio_ventana)
	var pos_a := float(cuerpo.call("_posicion"))
	await create_timer(0.2).timeout
	_check(combate.en_ventana_carga() and combate.cargando and is_equal_approx(_vida(), 500.0),
		"dentro de la ventana sigue cargando y aún no hay daño (t_carga %.2f s)" % combate.t_carga)
	var pos_b := float(cuerpo.call("_posicion"))
	await create_timer(0.25).timeout
	var pos_c := float(cuerpo.call("_posicion"))
	var avance := pos_c - pos_b
	_check(pos_b > pos_a and pos_c > pos_b,
		"la animación avanza durante la ventana (no se congela: %.3f -> %.3f -> %.3f)"
			% [pos_a, pos_b, pos_c])
	_check(avance > 0.005 and avance < 0.15,
		"avanza ralentizada (%.3f s de clip en 0,25 s reales)" % avance)
	_check(not combate.golpe_dado and is_equal_approx(_vida(), 500.0),
		"durante la ventana todavía no se ha aplicado daño")

	# --- Soltar dentro de la ventana: multiplicador intermedio, un solo golpe.
	var t_carga_salida := combate.t_carga
	Input.action_release("ataque_pesado")
	await physics_frame
	await physics_frame
	var mult := combate.multiplicador_forzado
	_check(not combate.cargando, "soltar dentro de la ventana cierra la carga")
	_check(mult > 1.1 and mult < def.carga_dano_max,
		"multiplicador intermedio al soltar (×%.2f en t_carga %.2f s)" % [mult, t_carga_salida])
	var golpeo := await _esperar_condicion(func(): return combate.golpe_dado, 1.0)
	_check(golpeo, "el ataque sale igualmente al soltar dentro de la ventana")
	var hecho := 500.0 - _vida()
	_check(is_equal_approx(hecho, def.dano * mult),
		"daño con multiplicador intermedio: %.1f (esperado %.1f)"
			% [hecho, def.dano * mult])
	_check(hecho > def.dano and hecho < def.dano * def.carga_dano_max,
		"el daño queda entre el base y el máximo")
	await create_timer(0.4).timeout
	_check(is_equal_approx(500.0 - _vida(), hecho),
		"el daño se aplica una sola vez (%.1f)" % (500.0 - _vida()))
	await _esperar_libre()
	_check(heroe.get("estados").accion == "",
		"al acabar la recuperación vuelve a estar libre (accion=%s)"
			% heroe.get("estados").accion)

	# --- Mantener hasta el final de la ventana: liberación automática al máximo.
	_vida(500.0)
	Input.action_press("ataque_pesado")
	en_ventana = await _esperar_condicion(func(): return combate.en_ventana_carga(), 2.0)
	var t0 := Time.get_ticks_msec()
	var auto := await _esperar_condicion(func(): return not combate.cargando, 2.0)
	var transcurrido := (Time.get_ticks_msec() - t0) / 1000.0
	_check(en_ventana and auto, "manteniendo el botón, al final de la ventana se libera solo")
	_check(Input.is_action_pressed("ataque_pesado"),
		"la liberación automática ocurre sin soltar el botón")
	_check(absf(transcurrido - def.duracion_ventana_carga()) < 0.2,
		"la ventana dura lo derivado de la escala (%.2f s, esperado %.2f s)"
			% [transcurrido, def.duracion_ventana_carga()])
	_check(is_equal_approx(combate.t_carga, def.duracion_ventana_carga())
		and is_equal_approx(combate.multiplicador_forzado, def.carga_dano_max),
		"el multiplicador máximo queda fijado al cerrar la ventana (×%.2f)"
			% combate.multiplicador_forzado)
	golpeo = await _esperar_condicion(func(): return combate.golpe_dado, 0.5)
	_check(golpeo, "el golpe entra al liberarse automáticamente")
	var esperado := def.dano * def.carga_dano_max
	_check(is_equal_approx(500.0 - _vida(), esperado),
		"carga completa: %.1f de daño (esperado %.1f)" % [500.0 - _vida(), esperado])
	Input.action_release("ataque_pesado")
	await create_timer(0.3).timeout
	_check(is_equal_approx(500.0 - _vida(), esperado),
		"el golpe automático se aplica una sola vez (%.1f)" % (500.0 - _vida()))
	await _esperar_libre()
	_check(heroe.get("estados").accion == "",
		"al acabar el cargado vuelve a estar libre (accion=%s)"
			% heroe.get("estados").accion)

	# --- La escala manda: una escala menor alarga la ventana y frena la
	# animación; una mayor la acorta y la acelera. El lanzamiento automático
	# cae al final de la duración derivada.
	var rapida := await _probar_auto_con_escala(def, 0.2)
	_check(rapida["en_ventana"] and rapida["auto"] and rapida["golpeo"]
		and is_equal_approx(rapida["esperado"], 0.6)
		and absf(float(rapida["duracion"]) - 0.6) < 0.2,
		"escala 0.2: ventana derivada de %.2f s, liberación a los %.2f s"
			% [rapida["esperado"], rapida["duracion"]])
	_check(is_equal_approx(float(rapida["dano"]), def.dano * def.carga_dano_max),
		"escala 0.2: liberación automática con daño máximo (%.1f)" % rapida["dano"])
	var lenta := await _probar_auto_con_escala(def, 0.05)
	_check(lenta["en_ventana"] and lenta["auto"] and lenta["golpeo"]
		and is_equal_approx(lenta["esperado"], 2.4)
		and absf(float(lenta["duracion"]) - 2.4) < 0.25,
		"escala 0.05: ventana derivada de %.2f s, liberación a los %.2f s"
			% [lenta["esperado"], lenta["duracion"]])
	_check(is_equal_approx(float(lenta["dano"]), def.dano * def.carga_dano_max),
		"escala 0.05: liberación automática con daño máximo (%.1f)" % lenta["dano"])
	_check(float(lenta["duracion"]) > float(rapida["duracion"]) + 1.0,
		"una escala menor alarga la ventana (%.2f s > %.2f s)"
			% [lenta["duracion"], rapida["duracion"]])
	_check(float(lenta["avance"]) < float(rapida["avance"]) * 0.6
		and float(rapida["avance"]) > 0.005 and float(lenta["avance"]) > 0.003,
		"una escala menor ralentiza más la animación (avance %.3f vs %.3f en 0,15 s)"
			% [lenta["avance"], rapida["avance"]])

	# --- Protección contra escala <= 0 en la fórmula.
	def.carga_ventana_escala = 0.0
	_check(def.duracion_ventana_carga() > 0.0 and is_finite(def.duracion_ventana_carga()),
		"la fórmula protege contra escala <= 0 (%.2f s)" % def.duracion_ventana_carga())

	# --- La ficha manda: cambiar inicio, escala y daño máximo cambia el ataque.
	var inicio_orig := def.carga_ventana_inicio
	var escala_orig := def.carga_ventana_escala
	var max_orig := def.carga_dano_max
	def.carga_ventana_inicio = 0.5
	def.carga_dano_max = 3.0
	_check(is_equal_approx(def.inicio_ventana_carga(), def.anticipacion_efectiva() * 0.5),
		"el inicio de la ventana se recalcula en vivo")
	var editada := await _probar_auto_con_escala(def, 0.5)
	_check(editada["en_ventana"] and editada["auto"] and editada["golpeo"]
		and is_equal_approx(editada["esperado"], 0.8)
		and absf(float(editada["duracion"]) - 0.8) < 0.2
		and is_equal_approx(float(editada["dano"]), def.dano * 3.0),
		"respeta inicio/escala/daño máx. editados (%.2f s, %.1f de daño)"
			% [editada["duracion"], editada["dano"]])
	def.carga_ventana_inicio = inicio_orig
	def.carga_ventana_escala = escala_orig
	def.carga_dano_max = max_orig
	quit(1 if fallos > 0 else 0)


## Mantiene el botón hasta la liberación automática con la escala indicada y
## devuelve duración observada, avance de la animación en 0,15 s y daño.
func _probar_auto_con_escala(def: DefinicionAtaque, escala: float) -> Dictionary:
	def.carga_ventana_escala = escala
	var esperado := def.duracion_ventana_carga()
	_vida(500.0)
	Input.action_press("ataque_pesado")
	var en_ventana := await _esperar_condicion(
		func(): return combate.en_ventana_carga(), 2.0)
	var t0 := Time.get_ticks_msec()
	var pos_a := float(cuerpo.call("_posicion"))
	await create_timer(0.15).timeout
	var pos_b := float(cuerpo.call("_posicion"))
	var auto := await _esperar_condicion(
		func(): return not combate.cargando, maxf(esperado, 0.5) + 1.0)
	var transcurrido := (Time.get_ticks_msec() - t0) / 1000.0
	var golpeo := await _esperar_condicion(func(): return combate.golpe_dado, 0.5)
	var hecho := 500.0 - _vida()
	Input.action_release("ataque_pesado")
	await _esperar_libre()
	return {
		"en_ventana": en_ventana, "auto": auto, "duracion": transcurrido,
		"esperado": esperado, "avance": pos_b - pos_a,
		"golpeo": golpeo, "dano": hecho,
	}


## Espera a que se cumpla una condición, con límite en segundos reales.
func _esperar_condicion(cond: Callable, limite: float) -> bool:
	var t := 0.0
	while not bool(cond.call()) and t < limite:
		await create_timer(0.01).timeout
		t += 0.01
	return bool(cond.call())


## Vida del enemigo; con valor, la fija antes de medir.
func _vida(valor := -1.0) -> float:
	var est = enemigo.get("estadisticas")
	if valor >= 0.0:
		est.vida = valor
	return float(est.vida)


func _esperar_libre() -> void:
	var t := 0.0
	while heroe.get("estados").accion != "" and t < 5.0:
		await create_timer(0.05).timeout
		t += 0.05
	await create_timer(0.1).timeout


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
