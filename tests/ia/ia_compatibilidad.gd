extends SceneTree
## Fase IA 8.1: la IA nueva convive con el cerebro legado.
##
## Warrok es la única ficha de enemigo/sparring: se comprueba su definición de
## personaje y su `DefinicionIA`, los valores por defecto de la percepción, que
## arranca en PATRULLA (ya no en LEGADO), que `actualizar()` no mueve ni ataca,
## que un clon sin `DefinicionIA` sigue en LEGADO y que el sparring estático
## ejecuta la IA sin desplazarse: recibe daño, alerta a los aliados y no usa el
## ritmo de `_control_estatico`.

var fallos := 0
var mundo: Node2D


func _initialize() -> void:
	WarrokNeutro.ficha()
	mundo = Node2D.new()
	mundo.name = "MundoCompatibilidad"
	root.add_child(mundo)

	var heroe: Node = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(600, 420)
	heroe.set_physics_process(false)
	mundo.add_child(heroe)

	var enemigo: Node2D = load("res://scenes/warrok.tscn").instantiate()
	# `warrok.tscn` ya no es sparring por sí misma: lo decide cada instancia.
	enemigo.set("sparring", true)
	enemigo.global_position = Vector2(900, 620)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame

	# ------------------------------------------------------------------ Ficha ----
	var def: DefinicionPersonaje = enemigo.get("definicion")
	_check(def != null, "el sparring tiene DefinicionPersonaje")
	if def == null:
		_finalizar()
		return
	_check(def.resource_path.ends_with("definiciones/warrok.tres"),
		"el sparring carga warrok.tres")
	_check(def.ia != null, "warrok.tres trae una DefinicionIA")
	var cerebro: CerebroIA = enemigo.get("cerebro")
	_check(cerebro != null, "el enemigo crea su CerebroIA")
	if def.ia != null:
		_check(def.ia.id == "enemy/strong_slow_lv2", "la ficha de IA se llama enemy/strong_slow_lv2")
		_check(def.ia.nombre == "Enemy Strong Slow Lv2", "la ficha de IA tiene nombre visible")

	# ------------------------------------------------- Valores por defecto ----
	var d := DefinicionPercepcion.new()
	_check(is_equal_approx(d.vision_rango, 420.0), "visión: rango 420 px")
	_check(is_equal_approx(d.vision_angulo, 100.0), "visión: ángulo 100°")
	_check(is_equal_approx(d.vision_rango_cercano, 90.0), "visión: burbuja cercana 90 px")
	_check(is_equal_approx(d.vision_intervalo, 0.12), "visión: intervalo 0,12 s")
	_check(d.vision_puntos.size() == 3
		and d.vision_puntos[0] == Vector2(0, -20)
		and d.vision_puntos[1] == Vector2.ZERO
		and d.vision_puntos[2] == Vector2(0, 12),
		"visión: muestrea cabeza, torso y pies")
	_check(d.requiere_linea_vision, "visión: requiere línea de visión")
	_check(d.mascara_vision == Capas.MUNDO, "visión: solo el mundo tapa la vista")
	_check(is_equal_approx(d.oido_radio, 260.0)
		and is_equal_approx(d.oido_radio_correr, 380.0)
		and is_equal_approx(d.oido_radio_ataque, 300.0)
		and is_equal_approx(d.oido_radio_magia, 420.0)
		and is_equal_approx(d.oido_intervalo, 0.5),
		"oído: radios 260/380/300/420 e intervalo 0,5 s")
	_check(is_equal_approx(d.sospecha_umbral, 0.30)
		and is_equal_approx(d.alerta_umbral, 1.0),
		"consciencia: umbrales 0,30 y 1,0")
	_check(is_equal_approx(d.reaccion_retardo, 0.25)
		and is_equal_approx(d.perdida_gracia, 0.8)
		and is_equal_approx(d.memoria_segundos, 12.0)
		and is_equal_approx(d.olvido_segundos, 8.0),
		"consciencia: reacción, gracia, memoria y olvido")
	_check(d.velocidad_subida > d.velocidad_bajada,
		"consciencia: sube más rápido de lo que baja (%.1f > %.1f)" % [
			d.velocidad_subida, d.velocidad_bajada])
	_check(is_equal_approx(d.aggro_por_dano, 1.0)
		and is_equal_approx(d.aggro_por_aliado, 0.6)
		and is_equal_approx(d.radio_alerta_aliados, 420.0)
		and d.heredar_objetivo
		and d.ignorar_muerto
		and not d.ver_a_traves_de_paredes,
		"agresión: daño, aliado, radio, herencia, ignorar muerto y paredes")

	var ficha := DefinicionIA.new()
	_check(ficha.id == "enemigo" and ficha.nombre == "Enemigo",
		"DefinicionIA: id y nombre por defecto")
	_check(ficha.arquetipo == DefinicionIA.Arquetipo.SOLDADO,
		"DefinicionIA: arquetipo por defecto SOLDADO")
	_check(ficha.semilla == 0 and ficha.depuracion_color == Color.CYAN,
		"DefinicionIA: semilla 0 y color de depuración cian")
	_check(ficha.percepcion == null, "DefinicionIA: percepción opcional (null por defecto)")

	# -------------------------------------------------- Modo con ficha IA ----
	if cerebro != null:
		_check(cerebro.definicion == def.ia, "el cerebro lee definicion.ia")
		_check(cerebro.percepcion != null, "el cerebro crea percepción")
		_check(cerebro.memoria != null, "el cerebro crea memoria")
		_check(cerebro.modos != null, "el cerebro crea la máquina de modos")
		_check(cerebro.percepcion.definicion != null,
			"la percepción tiene su DefinicionPercepcion")
		if cerebro.percepcion.definicion:
			_check(cerebro.percepcion.definicion == def.ia.percepcion,
				"la percepción usa la ficha del arquetipo")
		_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
			"con ficha de IA el modo inicial es PATRULLA")
		_check(not cerebro.usando_legado(), "usando_legado() es false")
		_check(cerebro.memoria.objetivo == null, "la memoria arranca sin objetivo")
		_check(is_equal_approx(cerebro.percepcion.consciencia, 0.0),
			"la consciencia arranca en 0")
		var resumen: String = DepuracionIA.resumen(cerebro)
		_check(resumen.contains("modo=patrulla"),
			"DepuracionIA resume el modo (%s)" % resumen)

		# ------------------------------------------- actualizar() no mueve ----
		var accion_antes: String = enemigo.estados.accion
		var pos_antes: Vector2 = enemigo.global_position
		var vida_antes: float = enemigo.get("vida")
		cerebro.actualizar(0.1)
		_check(enemigo.estados.accion == accion_antes,
			"actualizar() no cambia la acción")
		_check(enemigo.global_position.is_equal_approx(pos_antes),
			"actualizar() no mueve al enemigo")
		_check(is_equal_approx(float(enemigo.get("vida")), float(vida_antes)),
			"actualizar() no cambia la vida")

	# ------------------------------------------- Enemigo genérico sin IA ----
	# La compatibilidad se mantiene con un clon de Warrok sin `DefinicionIA`:
	# el cerebro se queda en LEGADO y `actualizar()` es inerte.
	var ficha_legado: DefinicionPersonaje = load(
		"res://definiciones/warrok.tres").duplicate(true) as DefinicionPersonaje
	ficha_legado.ia = null
	var generico: Node2D = load("res://scenes/artzai.tscn").instantiate()
	generico.set_script(load("res://scripts/enemigo.gd"))
	generico.set("definicion", ficha_legado)
	generico.set("sparring", false)
	generico.set("estatico", true)
	generico.set("atacar", false)
	generico.global_position = Vector2(3000, 3000)
	mundo.add_child(generico)
	generico.set_physics_process(false)
	await process_frame
	await process_frame
	var def_generica: DefinicionPersonaje = generico.get("definicion")
	_check(def_generica != null, "el enemigo genérico carga su definición")
	if def_generica:
		_check(def_generica.ia == null, "el clon sin IA no tiene DefinicionIA")
		_check(def_generica.nombre == "warrok", "el clon conserva la ficha de Warrok")
	var cerebro_generico: CerebroIA = generico.get("cerebro")
	_check(cerebro_generico != null, "el enemigo genérico también crea CerebroIA")
	if cerebro_generico:
		_check(cerebro_generico.definicion == null, "sin ficha de IA, el cerebro no tiene definición")
		_check(cerebro_generico.percepcion != null,
			"sin ficha de IA, la percepción usa valores por defecto")
		_check(cerebro_generico.modos.modo == MaquinaModosIA.LEGADO,
			"sin ficha de IA, el modo es LEGADO")
		_check(cerebro_generico.usando_legado(), "sin ficha de IA, usando_legado() es true")
		var pos_generico: Vector2 = generico.global_position
		cerebro_generico.actualizar(1.0)
		_check(is_equal_approx(cerebro_generico.percepcion.consciencia, 0.0),
			"actualizar() en LEGADO no percibe")
		_check(generico.global_position.is_equal_approx(pos_generico),
			"actualizar() en LEGADO no mueve")

	# ------------------------------------------ Sparring estático con IA ----
	# Contrato nuevo: `estatico` solo quita el desplazamiento. La IA sigue
	# percibiendo, reaccionando al daño y avisando a los aliados.
	enemigo.global_position = Vector2(3000, 3000)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.estados.forzar("")
	enemigo.get("combate").reiniciar()
	cerebro.configurar(enemigo)
	# El Warrok de la escena ya es móvil por defecto: al forzar el flag para
	# esta prueba hay que limpiar la inercia del desplazamiento previo.
	enemigo.movimiento.velocidad = Vector2.ZERO
	var ataques: Array = []
	enemigo.estados.accion_cambiada.connect(func(_anterior: String, nueva: String):
		if nueva == "attack":
			ataques.append(nueva))
	var inicio := enemigo.global_position
	await create_timer(1.2).timeout
	_check(enemigo.global_position.distance_to(inicio) < 0.5,
		"el sparring estático no se desplaza, pero ejecuta la IA")
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"sin ver al héroe sigue en PATRULLA")
	_check(ataques.is_empty(), "con atacar=false no ataca (ataques=%s)" % [ataques])

	# El ritmo legado ya no manda: con IA, `_t_estatico = 0` no dispara nada
	# sin percepción (el `_control_estatico` antiguo atacaría de inmediato).
	enemigo.set("_t_estatico", 0.0)
	enemigo.set("atacar", true)
	await create_timer(0.3).timeout
	_check(ataques.is_empty(),
		"con DefinicionIA, intervalo_estatico no dispara ataques sin ver")
	enemigo.set("atacar", false)

	# ------------------------------------------------- Daño y alertas ----
	# Un testigo con IA cerca: el golpe al estático debe despertarlo y alertarlo.
	var testigo: Node2D = load("res://scenes/artzai.tscn").instantiate()
	testigo.set_script(load("res://scripts/enemigo.gd"))
	testigo.set("definicion", load("res://definiciones/warrok.tres"))
	testigo.set("sparring", false)
	testigo.set("estatico", false)
	testigo.set("atacar", false)
	testigo.global_position = enemigo.global_position + Vector2(0, 180)
	mundo.add_child(testigo)
	testigo.set_physics_process(false)
	await process_frame
	await process_frame
	var cerebro_testigo: CerebroIA = testigo.get("cerebro")
	cerebro.configurar(enemigo)
	enemigo.estados.forzar("")
	enemigo.get("combate").reiniciar()
	var consciencia_antes := cerebro_testigo.percepcion.consciencia
	enemigo.call("recibir_golpe", 5.0, heroe)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"el sparring estático entra en COMBATE al recibir daño")
	_check(cerebro.memoria.objetivo == heroe,
		"el sparring estático fija al atacante como objetivo")
	_check(cerebro_testigo.modos.modo == MaquinaModosIA.SOSPECHA,
		"el sparring estático alerta a los aliados")
	_check(cerebro_testigo.percepcion.consciencia > consciencia_antes,
		"la alerta sube la consciencia del aliado (%.2f)" %
			cerebro_testigo.percepcion.consciencia)
	_check(enemigo.estados.accion == "hurt",
		"el sparring estático sí reproduce hurt")

	# Alerta recibida: también sospecha/investiga, sin desplazarse.
	cerebro.configurar(enemigo)
	enemigo.call("recibir_alerta", heroe.global_position, heroe, 0.6, testigo)
	_check(cerebro.modos.modo == MaquinaModosIA.SOSPECHA,
		"el sparring estático recibe alertas de aliados")
	_check(cerebro.memoria.tiene_rastro,
		"la alerta deja un rastro para investigar")
	testigo.queue_free()

	_finalizar()


func _finalizar() -> void:
	print("ia_compatibilidad: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
