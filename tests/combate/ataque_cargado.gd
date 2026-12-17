extends SceneTree
## Ataque cargado del héroe (rama `new_combat`): mantener círculo más de
## `DefinicionAtaque.carga_umbral` del ataque cargado (`ataque_cargado.tres`,
## 0,44 s) arranca `ataque_cargado` (clip `standing_melee_attack_backhand`) y su
## preparación entra en una ventana de cámara lenta local cuando el clip llega a
## `carga_ventana_clip_inicio` (0,29), con velocidad `carga_ventana_escala`
## (0,1 = 10 % de la normal) y duración real `carga_ventana_duracion` (1,2 s):
##  - un toque de círculo sigue siendo el pesado;
##  - el umbral de carga es un dato del ataque cargado (`mantener`);
##  - el inicio de la ventana se calcula desde el momento del clip;
##  - la escala y la duración de la cámara lenta son independientes;
##  - soltar antes de la ventana cancela el ataque, sin daño;
##  - dentro de la ventana la animación avanza ralentizada (no congelada),
##    el multiplicador sube de 1× a `carga_dano_max` y aún no hay daño;
##  - soltar dentro de la ventana golpea una vez con el multiplicador del punto
##    de salida y la animación vuelve a velocidad normal hasta el contacto;
##  - mantener hasta agotar la duración libera el golpe automáticamente con
##    `carga_dano_max` (si el clip no llegó antes al contacto);
##  - al acabar vuelve a estar libre y respeta los parámetros de la ficha;
##  - el modo debug F2 muestra los nombres exactos de las propiedades y el archivo
##    que hay que editar.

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
	var pesado: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_pesado")
	_check(def != null and def.cargable and pesado != null,
		"el repertorio tiene ataque_cargado (cargable) y ataque_pesado")
	if def == null or pesado == null:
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
	_check(def.carga_umbral > 0.0 and def.carga_umbral <= 2.0
		and def.carga_ventana_clip_inicio >= 0.0 and def.carga_ventana_clip_inicio <= 1.0
		and is_equal_approx(def.carga_ventana_escala, 0.1)
		and def.carga_ventana_duracion > 0.0
		and is_equal_approx(def.carga_dano_max, 2.0),
		"parámetros de carga válidos (umbral %.2f, clip %.2f, escala %.2f, duración %.2f, daño ×%.2f)"
			% [def.carga_umbral, def.carga_ventana_clip_inicio,
				def.carga_ventana_escala, def.carga_ventana_duracion, def.carga_dano_max])
	var inicio_esperado := def.anticipacion_efectiva() * pow(
		def.carga_ventana_clip_inicio / def.clip.contacto,
		1.0 / def.curva_carga)
	_check(is_equal_approx(def.inicio_ventana_carga(), inicio_esperado)
		and def.inicio_ventana_carga() > 0.0
		and def.inicio_ventana_carga() <= def.anticipacion_efectiva(),
		"el inicio de la ventana sale del momento del clip (%.3f s, clip %.2f)"
			% [def.inicio_ventana_carga(), def.carga_ventana_clip_inicio])
	_check(is_equal_approx(def.duracion_ventana_carga(), def.carga_ventana_duracion),
		"la duración de la ventana es el parámetro explícito (%.2f s)"
			% def.duracion_ventana_carga())
	_check(is_equal_approx(def.multiplicador_carga(0.0), 1.0)
		and is_equal_approx(def.multiplicador_carga(def.duracion_ventana_carga()),
			def.carga_dano_max),
		"el multiplicador va lineal de 1× a carga_dano_max en la ventana")

	# --- Debug F2: nombres exactos de propiedad y archivo que se edita.
	var modo_debug: Node = root.get_node_or_null("ModoDebug")
	_check(modo_debug != null, "el modo debug F2 está disponible")
	if modo_debug != null:
		modo_debug.call("seleccionar", heroe)
		var indice_cargado := -1
		var ataques_debug: Array = modo_debug.call("ataques_personaje")
		for i in ataques_debug.size():
			if String(ataques_debug[i].id) == "ataque_cargado":
				indice_cargado = i
				break
		_check(indice_cargado >= 0, "el debug lista el ataque cargado del héroe")
		if indice_cargado >= 0:
			modo_debug.call("seleccionar_ataque_indice", indice_cargado)
		var filas_debug: Array = modo_debug.call("filas_parametros")
		var fila_carga := {}
		for f in filas_debug:
			if String(f.get("clave", "")) == "carga_ventana_clip_inicio" \
					and String(f.get("archivo", "")).ends_with("ataque_cargado.tres"):
				fila_carga = f
				break
		_check(not fila_carga.is_empty()
			and String(fila_carga.get("nombre", "")).ends_with("carga_ventana_clip_inicio")
			and String(fila_carga.get("archivo", "")).ends_with("ataque_cargado.tres"),
			"el debug F2 usa el nombre de la propiedad y muestra el archivo a editar (%s)"
				% fila_carga.get("archivo", "sin archivo"))
		var fila_umbral := {}
		for f in filas_debug:
			if String(f.get("clave", "")) == "carga_umbral" \
					and String(f.get("archivo", "")).ends_with("ataque_cargado.tres"):
				fila_umbral = f
				break
		_check(not fila_umbral.is_empty()
			and String(fila_umbral.get("nombre", "")).begins_with("ataque_cargado")
			and String(fila_umbral.get("archivo", "")).ends_with("ataque_cargado.tres"),
			"el debug F2 expone carga_umbral en el ataque cargado (%s)"
				% fila_umbral.get("archivo", "sin archivo"))

	# --- Umbral por ataque cargado: `carga_umbral` se lee de `ataque_cargado`.
	var umbral_orig := def.carga_umbral
	def.carga_umbral = 0.5
	Input.action_press("ataque_pesado")
	await create_timer(0.3).timeout
	_check(combate.ataque_def == null and heroe.get("estados").accion == "",
		"con carga_umbral = 0.5 en el cargado, a los 0.3 s aún se está decidiendo")
	await create_timer(0.3).timeout
	_check(combate.ataque_def == def and combate.cargando,
		"al superar carga_umbral arranca el ataque cargado")
	Input.action_release("ataque_pesado")
	await physics_frame
	await physics_frame
	_check(combate.ataque_def == null,
		"soltar antes de la ventana cancela el cargado")
	def.carga_umbral = umbral_orig
	await _esperar_libre()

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
	var umbral_antes := def.carga_umbral
	def.carga_umbral = maxf(minf(umbral_antes, def.inicio_ventana_carga() - 0.15), 0.0)
	Input.action_press("ataque_pesado")
	await create_timer(def.carga_umbral + 0.06).timeout
	_check(combate.ataque_def == def and combate.cargando,
		"mantener círculo arranca el ataque cargado")
	_check(not combate.en_ventana_carga(), "antes de la ventana aún no ha entrado en ella")
	_check(cuerpo.get("_estela_actual") != null,
		"el cargado prepara la estela de su clip (standing_melee_attack_backhand)")
	Input.action_release("ataque_pesado")
	await physics_frame
	await physics_frame
	_check(heroe.get("estados").accion == "" and combate.ataque_def == null,
		"soltar antes de la ventana cancela el ataque")
	def.carga_umbral = umbral_antes
	await create_timer(def.anticipacion_efectiva()).timeout
	_check(is_equal_approx(_vida(), 500.0), "el ataque cancelado no hace daño")
	await _esperar_libre()

	# --- Dentro de la ventana: cámara lenta (avanza, no se congela), sin daño.
	_vida(500.0)
	Input.action_press("ataque_pesado")
	var en_ventana := await _esperar_condicion(
		func(): return combate.en_ventana_carga(), 2.0)
	_check(en_ventana and combate.cargando,
		"la ventana de cámara lenta arranca a los %.2f s de ataque" % inicio_ventana)
	var largo_clip := float(cuerpo.get("_ataque_datos").get("len", 1.0))
	var fraccion_clip := float(cuerpo.call("_posicion")) / maxf(largo_clip, 0.001)
	_check(absf(fraccion_clip - def.carga_ventana_clip_inicio) < 0.04,
		"la ventana arranca en el momento del clip pedido (%.3f, esperado %.3f)"
			% [fraccion_clip, def.carga_ventana_clip_inicio])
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
		"la ventana dura carga_ventana_duracion (%.2f s, esperado %.2f s)"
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

	# --- Duración independiente de la escala: con la misma escala, una ventana
	# más larga dura más y libera más tarde.
	var corta := await _probar_ventana(def, 0.1, 0.5)
	_check(corta["en_ventana"] and corta["auto"] and corta["golpeo"]
		and is_equal_approx(corta["esperado"], 0.5)
		and absf(float(corta["duracion"]) - 0.5) < 0.2
		and is_equal_approx(float(corta["dano"]), def.dano * def.carga_dano_max),
		"duración 0.5 s con escala 0.1: liberación a los %.2f s con daño máximo"
			% corta["duracion"])
	var larga := await _probar_ventana(def, 0.1, 1.0)
	_check(larga["en_ventana"] and larga["auto"] and larga["golpeo"]
		and is_equal_approx(larga["esperado"], 1.0)
		and absf(float(larga["duracion"]) - 1.0) < 0.2
		and float(larga["duracion"]) > float(corta["duracion"]) + 0.3
		and is_equal_approx(float(larga["dano"]), def.dano * def.carga_dano_max),
		"duración 1.0 s con la misma escala: dura más (%.2f s) y da daño máximo"
			% larga["duracion"])

	# --- La escala manda en la lentitud: a igual duración, una escala menor
	# avanza menos animación y deja la misma duración de ventana.
	var rapida := await _probar_ventana(def, 0.5, 0.2)
	_check(rapida["en_ventana"] and rapida["auto"] and rapida["golpeo"]
		and absf(float(rapida["duracion"]) - 0.2) < 0.2
		and is_equal_approx(float(rapida["dano"]), def.dano * def.carga_dano_max),
		"escala 0.5 y duración 0.2: liberación a los %.2f s" % rapida["duracion"])
	var lenta := await _probar_ventana(def, 0.05, 1.0)
	_check(lenta["en_ventana"] and lenta["auto"] and lenta["golpeo"]
		and absf(float(lenta["duracion"]) - 1.0) < 0.2
		and is_equal_approx(float(lenta["dano"]), def.dano * def.carga_dano_max),
		"escala 0.05 y duración 1.0: liberación a los %.2f s" % lenta["duracion"])
	_check(float(lenta["avance"]) < float(rapida["avance"]) * 0.6
		and float(rapida["avance"]) > 0.005 and float(lenta["avance"]) > 0.003,
		"una escala menor ralentiza más la animación (avance %.3f vs %.3f en 0,15 s)"
			% [lenta["avance"], rapida["avance"]])

	# --- Protección contra duración <= 0 en la fórmula.
	def.carga_ventana_duracion = 0.0
	_check(def.duracion_ventana_carga() > 0.0 and is_finite(def.duracion_ventana_carga()),
		"la fórmula protege contra duración <= 0 (%.2f s)" % def.duracion_ventana_carga())

	# --- La ficha manda: cambiar el momento del clip, la escala, la duración y
	# el daño máximo cambia el ataque en vivo.
	var clip_orig := def.carga_ventana_clip_inicio
	var escala_orig := def.carga_ventana_escala
	var duracion_orig := def.carga_ventana_duracion
	var max_orig := def.carga_dano_max
	def.carga_ventana_clip_inicio = clip_orig * 0.5
	def.carga_dano_max = 3.0
	var inicio_editado := def.anticipacion_efectiva() * pow(
		def.carga_ventana_clip_inicio / def.clip.contacto, 1.0 / def.curva_carga)
	_check(is_equal_approx(def.inicio_ventana_carga(), inicio_editado)
		and inicio_editado < inicio_esperado,
		"cambiar carga_ventana_clip_inicio adelanta el inicio de la ventana en vivo")
	var editada := await _probar_ventana(def, 0.1, 0.6)
	_check(editada["en_ventana"] and editada["auto"] and editada["golpeo"]
		and absf(float(editada["duracion"]) - 0.6) < 0.2
		and is_equal_approx(float(editada["dano"]), def.dano * 3.0),
		"respeta clip/escala/duración/daño máx. editados (%.2f s, %.1f de daño)"
			% [editada["duracion"], editada["dano"]])
	def.carga_ventana_clip_inicio = clip_orig
	def.carga_ventana_escala = escala_orig
	def.carga_ventana_duracion = duracion_orig
	def.carga_dano_max = max_orig
	quit(1 if fallos > 0 else 0)


## Mantiene el botón hasta la liberación automática con la escala y duración
## indicadas y devuelve duración observada, avance de la animación en 0,15 s y
## daño.
func _probar_ventana(def: DefinicionAtaque, escala: float, duracion: float) -> Dictionary:
	def.carga_ventana_escala = escala
	def.carga_ventana_duracion = duracion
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
	var golpeo := await _esperar_condicion(func(): return combate.golpe_dado, 1.0)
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
