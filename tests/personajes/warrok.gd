extends SceneTree
## Warrok, ficha única de sparring y enemigo.
##
## Comprueba la cadena completa sin depender de la colocación en la plaza:
## la ficha carga, el GLB trae los clips mapeados, el combo son golpes normales
## con su ventana de parry y fases de contacto, la IA bloquea muy poco y usa la
## esquiva direccional, y las escenas reutilizables montan el cuerpo y arrancan
## su primer golpe.
##
## Los valores de `impactos_golpe` son los medidos sobre el rig Mixamo:
##   ataque_manotazo (Zombie Attack(1), recorte 15..55): f33 -> 0,450
##   ataque_punetazo (Zombie Punching,  recorte 20..55): f39 -> 0,543
##   ataque_patada (Zombie Kicking,   recorte  8..50): f27 -> 0,452

var fallos := 0
## Ventanas de parry declaradas por cada golpe.
var ventanas: Array[float] = []


func _initialize() -> void:
	var def := load("res://definiciones/warrok.tres") as DefinicionPersonaje
	_check(def != null, "carga definiciones/warrok.tres")
	if def == null:
		_finalizar()
		return

	_comprobar_ficha(def)
	_comprobar_combo(def)

	var escena := load("res://scenes/warrok.tscn") as PackedScene
	_check(escena != null, "carga scenes/warrok.tscn")
	if escena == null:
		_finalizar()
		return
	var enemigo: Node = escena.instantiate()
	root.add_child(enemigo)
	for i in 6:
		await process_frame
	await _comprobar_escena(def, enemigo)

	enemigo.queue_free()
	await process_frame
	await _comprobar_escena_enemigo(def)
	_finalizar()


func _comprobar_ficha(def: DefinicionPersonaje) -> void:
	_check(def.nombre == "warrok", "la ficha se llama warrok")
	_check(def.grupo_propio == "enemigos", "entra en el grupo enemigos")
	_check(def.grupo_objetivos == "heroe", "sus objetivos son el héroe")
	_check(def.vida_base >= 150.0, "tiene vida de sparring grande (%.0f)" % def.vida_base)
	_check(def.cuerpo != null and def.cuerpo.modelo_3d != null,
		"declara el modelo warrok.glb")
	_check(def.cuerpo != null and def.cuerpo.usar_fases_ataque,
		"usa fases de ataque por contacto real")
	_check(def.cuerpo != null and def.cuerpo.estela == DefinicionCuerpo.Estela.NINGUNA,
		"un enemigo sin arma no dibuja estela de viento")
	_check(def.movimiento != null and def.movimiento.radio_pies >= 8.0,
		"los pies cubren el tamaño del ogro (radio %.1f)" % def.movimiento.radio_pies)
	_check(def.movimiento != null and def.movimiento.escala_heroe > 0.0,
		"la escala del modelo está declarada")
	_check(def.movimiento != null and def.movimiento.reduccion_bloqueo > 0.0
		and def.movimiento.coste_bloqueo > 0.0,
		"Warrok puede reducir daño y pagar coste si bloquea")
	_check(def.zona_cuerpo != null and def.zona_cuerpo.radio > def.movimiento.radio_pies,
		"la hurtbox del torso es mayor que los pies")

	var ia := def.ia
	_check(ia != null, "la ficha trae DefinicionIA")
	if ia == null:
		return
	_check(ia.id == "enemy/strong_slow_lv2", "la IA se identifica como enemy/strong_slow_lv2")
	_check(ia.nombre == "Enemy Strong Slow Lv2", "la IA tiene nombre visible")
	_check(ia.arquetipo == DefinicionIA.Arquetipo.BRUTO,
		"el arquetipo es BRUTO")
	_check(ia.percepcion != null, "la IA declara percepción")
	if ia.percepcion:
		_check(ia.percepcion.vision_rango > 0.0 and ia.percepcion.vision_angulo > 0.0,
			"tiene cono de visión")
		_check(ia.percepcion.oido_radio > 0.0, "tiene oído")
	_check(ia.semilla == 1, "la semilla de IA es fija para tests")
	var combate := ia.combate
	_check(combate != null, "la IA declara parámetros de combate")
	if combate:
		_check(combate.ataques_pesos.size() >= 3
			and combate.ataques_pesos[0] > 0.0 and combate.ataques_pesos[1] > 0.0
			and combate.ataques_pesos[2] > 0.0,
			"los tres golpes tienen peso de selección")
		_check(combate.cooldown_min > 0.0 and combate.cooldown_max >= combate.cooldown_min,
			"el cooldown varía dentro de un rango")
		_check(combate.puede_bloquear and combate.bloqueo_probabilidad > 0.0
			and combate.bloqueo_probabilidad <= 0.1 and combate.bloqueo_cooldown >= 8.0,
			"Warrok bloquea muy poco (prob %.2f)" % combate.bloqueo_probabilidad)
		_check(not combate.correr_persecucion
			and ia.movimiento != null and not ia.movimiento.correr_patrulla
			and is_equal_approx(def.movimiento.multiplicador_correr, 1.0),
			"la IA no pide carrera: persigue y patrulla caminando")
		_check(combate.probabilidad_esquiva > 0.0 and combate.probabilidad_esquiva <= 0.5
			and combate.cooldown_esquiva >= 3.0
			and combate.reaccion_esquiva >= 0.0 and combate.esquivar_tras_golpe > 0.0
			and combate.invulnerabilidad_post_golpe > 0.0,
			"usa esquiva reactiva ocasional para evitar algunos golpes")
		_check(combate.grupo_activo and combate.max_atacantes >= 1
			and combate.radio_anillo > 0.0 and combate.slots_grupo >= 2,
			"declara coordinación de grupo")


func _comprobar_combo(def: DefinicionPersonaje) -> void:
	var combo := def.combo_por_defecto()
	_check(combo != null, "la ficha trae combo")
	if combo == null:
		return
	_check(combo.resource_path == "res://definiciones/combos/warrok/golpes_de_warrok.tres",
		"el combo vive en su propio .tres externo")
	_check(combo.total() == 3, "el combo tiene tres golpes normales")
	_check(combo.ataque_corto == null, "no hay variante de golpe de poder")
	_check(combo.id == def.combo_inicial, "combo_inicial apunta al combo")
	for i in range(1, combo.total() + 1):
		var a := combo.ataque(i)
		_check(a != null, "existe el golpe %d" % i)
		if a == null:
			continue
		_check(a.nombre != "", "el golpe %d tiene nombre visible (%s)" % [i, a.nombre])
		_check(a.resource_path == "res://definiciones/ataques/warrok/%s.tres" % a.id,
			"el golpe %d es un DefinicionAtaque externo (%s)" % [i, a.resource_path])
		_check(a.clip != null and a.clip.resource_path
				== "res://definiciones/clips/warrok/%s.tres" % a.clip.animacion,
			"el golpe %d apunta a su DefinicionClip externo (%s)" % [i,
				a.clip.resource_path if a.clip else "sin clip"])
		# Fase IA 8.3: la patada (golpe 3) no admite parry.
		if i == 3:
			_check(not a.parryable, "el golpe 3 (patada) no es parryable")
		else:
			_check(a.parryable, "el golpe %d es parryable" % i)
		_check(not a.onda, "el golpe %d no lanza onda" % i)
		# Fase IA 8.3: ventanas amplias (0,12–0,15 s) en los golpes con parry.
		if a.parryable:
			_check(a.ventana_parry >= 0.12 and a.ventana_parry <= 0.15,
				"el golpe %d tiene ventana de parry en rango (%.2f s)"
				% [i, a.ventana_parry])
		_check(a.anticipacion_efectiva() >= 0.35,
			"el golpe %d se telegrafía (%.2f s)" % [i, a.anticipacion_efectiva()])
		_check(a.usa_ventanas(), "el golpe %d usa ventanas estándar" % i)
		_check(a.activo_efectivo() > 0.0 and a.recuperacion > 0.0,
			"el golpe %d tiene activo y recuperación" % i)
		_check(a.zona != null and a.zona.forma == DefinicionZona.Forma.CONO
			and a.zona.radio > 0.0, "el golpe %d declara cono de alcance" % i)
		ventanas.append(a.ventana_parry)
	_check(ventanas.size() == 3
		and not is_equal_approx(ventanas[0], ventanas[1])
		and not is_equal_approx(ventanas[1], ventanas[2])
		and not is_equal_approx(ventanas[0], ventanas[2]),
		"cada golpe tiene su propia ventana (%s)" % [ventanas])


func _comprobar_escena(def: DefinicionPersonaje, enemigo: Node) -> void:
	_check(enemigo is CharacterBody2D, "la escena monta un CharacterBody2D")
	_check(enemigo.get("definicion") == def, "la escena usa la ficha warrok")
	_check(not enemigo.get("sparring"),
		"la escena base no es sparring (lo decide cada instancia)")
	_check(not bool(enemigo.get("estatico")), "comparte la IA móvil, no es estático")
	_check(enemigo.get("atacar"), "ataca cuando percibe")
	_check(enemigo.get("usar_perspectiva"), "usa perspectiva isométrica")
	_check(is_equal_approx(float(enemigo.get("escala_heroe")), 3.0),
		"escala_heroe = 3.0")
	_check(is_equal_approx(float(enemigo.get("multiplicador_correr")),
		def.movimiento.multiplicador_correr),
		"multiplicador_correr sale de la definición (no de artzai.tscn)")
	_check(float(enemigo.get("distancia_ataque")) >= 100.0, "alcance de combate declarado")
	_check(float(enemigo.get("cooldown_ataque")) > 0.0, "cooldown de ataque declarado")
	_check(enemigo.is_in_group("enemigos"), "termina en el grupo enemigos")
	_check(str(enemigo.get("grupo_objetivos")) == "heroe", "daña al grupo heroe")
	_check(is_equal_approx(float(enemigo.get("vida_max")), def.vida_base),
		"la vida de la escena sale de la ficha (%.0f)" % float(enemigo.get("vida_max")))

	var animacion = enemigo.get("animacion")
	var cuerpo = animacion.get("cuerpo") if animacion else null
	_check(cuerpo != null, "el cuerpo 3D se monta en la escena")
	if cuerpo == null:
		return
	_check(cuerpo.get("usar_fases_ataque"), "el cuerpo golpea con fases")

	# Clips reales del GLB, no solo el mapa de la ficha.
	var ap = cuerpo.get("_ap")
	_check(ap != null, "el modelo trae AnimationPlayer")
	if ap == null:
		return
	var nombres: PackedStringArray = ap.get_animation_list()
	var mapeadas: Dictionary = def.cuerpo.animaciones_3d
	for clave in mapeadas:
		var clip := str(mapeadas[clave])
		_check(nombres.has(clip), "el GLB contiene el clip %s" % clip)
		var anim = ap.get_animation(clip)
		_check(anim != null and anim.length > 0.0,
			"el clip %s tiene duración" % clip)
		_check(bool(cuerpo.call("tiene", clave)),
			"el clip %s está mapeado en el cuerpo" % clip)

	for clave in ["idle", "walk", "run", "ataque_manotazo", "ataque_punetazo", "ataque_patada",
			"block", "block_react", "dodge_back", "dodge_forward", "dodge_left",
			"dodge_right", "hurt", "die", "levantarse", "walk_back", "run_back",
			"walk_left", "walk_right", "run_left", "run_right"]:
		_check(bool(cuerpo.call("tiene", clave)),
			"el GLB trae la animación obligatoria %s" % clave)

	# La IA mira al objetivo mientras se aleja: el selector debe pedir el clip
	# posterior tanto al andar como al correr, sin requerir un set fijado.
	_check(str(animacion.call("_variante_lado", "walk", Vector2.LEFT, PI))
		== "walk_back", "el movimiento contrario a la mirada elige walk_back")
	_check(str(animacion.call("_variante_lado", "run", Vector2.LEFT, PI))
		== "run_back", "la carrera contraria a la mirada elige run_back")

	# El mismo selector usado por la locomoción de la IA debe escoger los clips
	# laterales según el lado de la órbita, en vez de caer en el walk frontal.
	_check(str(animacion.call("_variante_lado", "walk", Vector2.RIGHT, PI / 2.0))
		== "walk_right", "la órbita derecha elige walk_right")
	_check(str(animacion.call("_variante_lado", "walk", Vector2.LEFT, -PI / 2.0))
		== "walk_left", "la órbita izquierda elige walk_left")

	# Fases e impactos de la escena, medidos sobre el rig.
	var fases: Dictionary = enemigo.get("fases_golpe")
	var impactos: Dictionary = enemigo.get("impactos_golpe")
	var combo := def.combo_por_defecto()
	if combo:
		for i in range(1, combo.total() + 1):
			var a := combo.ataque(i)
			if a == null:
				continue
			var tramo: Array = fases.get(a.animacion, [])
			var impacto := float(impactos.get(a.animacion, -1.0))
			_check(tramo.size() == 2, "hay tramo de golpe para %s" % a.animacion)
			_check(impacto > 0.0 and impacto < 1.0,
				"el impacto de %s está dentro del clip (%.3f)" % [a.animacion, impacto])
			if tramo.size() == 2:
				_check(impacto >= float(tramo[0]) and impacto <= float(tramo[1]),
					"el impacto de %s cae en su barrido" % a.animacion)
	_check(is_equal_approx(float(impactos.get("ataque_manotazo", -1.0)), 0.45),
		"el contacto de ataque_manotazo está en 0,450")
	_check(is_equal_approx(float(impactos.get("ataque_punetazo", -1.0)), 0.543),
		"el contacto de ataque_punetazo está en 0,543")
	_check(is_equal_approx(float(impactos.get("ataque_patada", -1.0)), 0.452),
		"el contacto de ataque_patada está en 0,452")

	# La IA nueva manda; no es el cerebro legado.
	var cerebro = enemigo.get("cerebro")
	_check(cerebro != null and not cerebro.usando_legado(),
		"Warrok ejecuta la IA con DefinicionIA")

	# La escena puede arrancar el golpe 1 y el cuerpo recibe sus tiempos.
	var combate = enemigo.get("combate")
	_check(combate != null, "la escena monta el controlador de combate")
	if combate:
		_check(combate.impacto_sincronizado,
			"el impacto lo avisa el cuerpo, no un temporizador")
		_check(combate.empezar_ataque(1), "arranca el golpe 1 desde la escena")
		_check(str(cuerpo.call("animacion_actual")) == "ataque_manotazo",
			"el cuerpo reproduce ataque_manotazo")
		_check(bool(cuerpo.get("usar_ventanas")), "el ataque usa ventanas")
		_check(is_equal_approx(float(cuerpo.get("anticipacion")), 0.5),
			"la anticipación llega al cuerpo (0,50 s)")
		_check(is_equal_approx(float(cuerpo.call("impacto_actual")), 0.5),
			"la ventana de parry se coloca en el impacto")


## Variante de enemigo: misma ficha, cuerpo, escala e IA móvil que el sparring,
## sin `sparring` (no revive). Es la escena que usa el segundo Warrok de una
## escena jugable (la colocación la decide el pipeline).
func _comprobar_escena_enemigo(def: DefinicionPersonaje) -> void:
	var escena := load("res://scenes/warrok.tscn") as PackedScene
	_check(escena != null, "carga scenes/warrok.tscn")
	if escena == null:
		return
	var enemigo := escena.instantiate()
	root.add_child(enemigo)
	for i in 6:
		await process_frame
	_check(enemigo.get("definicion") == def, "la variante usa la ficha warrok")
	_check(not bool(enemigo.get("sparring")), "la variante NO es sparring")
	_check(not bool(enemigo.get("estatico")), "la variante se mueve")
	_check(bool(enemigo.get("atacar")), "la variante ataca")
	_check(enemigo.is_in_group("enemigos"), "la variante entra en enemigos")
	_check(is_equal_approx(float(enemigo.get("escala_heroe")), 3.0),
		"hereda la escala 3× de la ficha de IA")
	var cerebro: CerebroIA = enemigo.get("cerebro")
	_check(cerebro != null and not cerebro.usando_legado(),
		"la variante ejecuta la IA con DefinicionIA")
	if cerebro:
		_check(cerebro.definicion == def.ia,
			"la variante lee definiciones/ia/enemy/strong_slow_lv2.tres")
		_check(cerebro.def_combate.puede_bloquear
			and cerebro.def_combate.bloqueo_probabilidad <= 0.1
			and cerebro.def_combate.probabilidad_esquiva > 0.0,
			"la variante bloquea muy poco y usa esquiva")
	var cuerpo = enemigo.get("animacion").get("cuerpo")
	_check(cuerpo != null and bool(cuerpo.call("tiene", "dodge_back"))
		and bool(cuerpo.call("tiene", "dodge_forward"))
		and bool(cuerpo.call("tiene", "dodge_left"))
		and bool(cuerpo.call("tiene", "dodge_right")),
		"la variante monta los clips de esquiva direccional")
	enemigo.queue_free()
	await process_frame


func _finalizar() -> void:
	print("warrok: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
