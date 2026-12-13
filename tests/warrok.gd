extends SceneTree
## Warrok, segundo sparring estático.
##
## Comprueba la cadena completa sin depender de la colocación en la plaza:
## la ficha carga, el GLB trae los clips mapeados, el combo son golpes normales
## con su ventana de parry y fases de contacto, la IA tiene ficha propia y la
## escena reutilizable monta el cuerpo y arranca su primer golpe.
##
## Los valores de `impactos_golpe` son los medidos sobre el rig Mixamo:
##   attack  (Zombie Attack(1), recorte 15..55): f33 -> 0,450
##   attack2 (Zombie Punching,  recorte 20..55): f39 -> 0,543
##   attack3 (Zombie Kicking,   recorte  8..50): f27 -> 0,452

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
	await _comprobar_plaza(def)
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
	_check(def.movimiento != null and def.movimiento.radio_pies >= 10.0,
		"los pies cubren el tamaño del ogro (radio %.1f)" % def.movimiento.radio_pies)
	_check(def.movimiento != null and def.movimiento.escala_heroe > 0.0,
		"la escala del modelo está declarada")
	_check(def.zona_cuerpo != null and def.zona_cuerpo.radio > def.movimiento.radio_pies,
		"la hurtbox del torso es mayor que los pies")

	var ia := def.ia
	_check(ia != null, "la ficha trae DefinicionIA")
	if ia == null:
		return
	_check(ia.id == "warrok", "la IA se identifica como warrok")
	_check(ia.nombre == "Warrok", "la IA tiene nombre visible")
	_check(ia.arquetipo == DefinicionIA.Arquetipo.BRUTO,
		"el arquetipo es BRUTO")
	_check(ia.percepcion != null, "la IA declara percepción")
	if ia.percepcion:
		_check(ia.percepcion.vision_rango > 0.0 and ia.percepcion.vision_angulo > 0.0,
			"tiene cono de visión")
		_check(ia.percepcion.oido_radio > 0.0, "tiene oído")
	_check(ia.semilla == 1, "la semilla de IA es fija para tests")


func _comprobar_combo(def: DefinicionPersonaje) -> void:
	var combo := def.combo_por_defecto()
	_check(combo != null, "la ficha trae combo")
	if combo == null:
		return
	_check(combo.total() == 3, "el combo tiene tres golpes normales")
	_check(combo.ataque_corto == null, "no hay variante de golpe de poder")
	_check(combo.id == def.combo_inicial, "combo_inicial apunta al combo")
	for i in range(1, combo.total() + 1):
		var a := combo.ataque(i)
		_check(a != null, "existe el golpe %d" % i)
		if a == null:
			continue
		_check(a.parryable, "el golpe %d es parryable" % i)
		_check(not a.onda, "el golpe %d no lanza onda" % i)
		_check(a.ventana_parry >= 0.05 and a.ventana_parry <= 0.08,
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
	_check(enemigo.get("sparring"), "es sparring")
	_check(enemigo.get("estatico"), "es estático")
	_check(enemigo.get("atacar"), "ataca cuando percibe")
	_check(enemigo.get("usar_perspectiva"), "usa perspectiva isométrica")
	_check(is_equal_approx(float(enemigo.get("escala_heroe")), 3.0),
		"escala_heroe = 3.0")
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

	for clave in ["idle", "walk", "run", "attack", "attack2", "attack3",
			"hurt", "die", "levantarse"]:
		_check(bool(cuerpo.call("tiene", clave)),
			"el GLB trae la animación obligatoria %s" % clave)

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
	_check(is_equal_approx(float(impactos.get("attack", -1.0)), 0.45),
		"el contacto de attack está en 0,450")
	_check(is_equal_approx(float(impactos.get("attack2", -1.0)), 0.543),
		"el contacto de attack2 está en 0,543")
	_check(is_equal_approx(float(impactos.get("attack3", -1.0)), 0.452),
		"el contacto de attack3 está en 0,452")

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
		_check(str(cuerpo.call("animacion_actual")) == "attack",
			"el cuerpo reproduce attack")
		_check(bool(cuerpo.get("usar_ventanas")), "el ataque usa ventanas")
		_check(is_equal_approx(float(cuerpo.get("anticipacion")), 0.5),
			"la anticipación llega al cuerpo (0,50 s)")
		_check(is_equal_approx(float(cuerpo.call("impacto_actual")), 0.5),
			"el aviso de parry se coloca en el impacto")


## Warrok convive en la plaza con el sparring de siempre: cada uno en su sitio,
## estático y atacando, con su propia ficha de IA y su propio cerebro.
func _comprobar_plaza(def: DefinicionPersonaje) -> void:
	var plaza: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(plaza)
	for i in 6:
		await process_frame
	var warrok: Node2D = plaza.get_node_or_null("Mundo/Warrok")
	var otro: Node2D = plaza.get_node_or_null("Mundo/Enemigo")
	var heroe: Node2D = plaza.get_node_or_null("Mundo/Abade")
	_check(warrok != null, "la plaza instancia a Warrok")
	if warrok == null or otro == null or heroe == null:
		plaza.queue_free()
		return
	_check(warrok != otro, "Warrok y el sparring anterior son nodos distintos")
	_check(warrok.scene_file_path == "res://scenes/warrok.tscn",
		"el nodo de la plaza es la escena warrok.tscn")
	_check(warrok.get("definicion") == def, "la plaza usa la ficha warrok")
	_check(bool(warrok.get("sparring")) and bool(warrok.get("estatico"))
		and bool(warrok.get("atacar")),
		"Warrok llega a la plaza estático y atacando")
	_check(bool(otro.get("sparring")) and bool(otro.get("estatico"))
		and bool(otro.get("atacar")),
		"el sparring anterior sigue estático y atacando")
	_check(otro.global_position.distance_to(warrok.global_position) > 250.0,
		"los dos sparrings no comparten sitio (%.0f px)"
		% otro.global_position.distance_to(warrok.global_position))
	_check(heroe.global_position.distance_to(warrok.global_position) > 200.0,
		"Warrok no se solapa con el héroe (%.0f px)"
		% heroe.global_position.distance_to(warrok.global_position))

	# Y-sort: ninguna tira con base mayor que sus pies puede pasarle por delante.
	var tapado := _tira_delante(warrok, plaza.get_node("Mundo"))
	_check(tapado == "", "ninguna tira con base mayor lo tapa%s"
		% ("" if tapado == "" else " (" + tapado + ")"))
	_check(warrok.global_position.y > 580.0,
		"está en la banda delantera (y=%.0f)" % warrok.global_position.y)

	# Escala ×3 y lo que la acompaña: pies (radio 11 × 3) y hurtbox efectiva.
	_check(is_equal_approx(float(warrok.get("escala_heroe")), 3.0),
		"la plaza hereda la escala 3× de warrok.tscn")
	var pies := warrok.get_node_or_null("Pies") as CollisionShape2D
	var alto_pies := 0.0
	if pies != null and pies.shape is CapsuleShape2D:
		alto_pies = float(pies.shape.height)
	_check(alto_pies >= 60.0, "los pies cubren el radio 33 (alto %.0f)" % alto_pies)
	if def.zona_cuerpo != null:
		var hurtbox: float = def.zona_cuerpo.radio \
			* float(warrok.get("factor_perspectiva"))
		_check(hurtbox >= 35.0,
			"la hurtbox efectiva ronda los 40 px (%.0f)" % hurtbox)

	var cerebro_warrok: CerebroIA = warrok.get("cerebro")
	var cerebro_otro: CerebroIA = otro.get("cerebro")
	_check(cerebro_warrok != null and cerebro_otro != null
		and cerebro_warrok != cerebro_otro,
		"cada sparring tiene su propio CerebroIA")
	if cerebro_warrok != null and cerebro_otro != null:
		_check(cerebro_warrok.definicion == def.ia,
			"el cerebro de Warrok lee definiciones/ia/warrok.tres")
		_check(cerebro_otro.definicion != cerebro_warrok.definicion,
			"el otro cerebro no comparte la IA de Warrok")
		_check(cerebro_warrok.percepcion != cerebro_otro.percepcion
			and cerebro_warrok.memoria != cerebro_otro.memoria
			and cerebro_warrok.modos != cerebro_otro.modos,
			"percepción, memoria y modos son independientes")
	plaza.queue_free()
	await process_frame


## Primera tira (Sprite2D con región) que se dibuja delante de Warrok por su
## base (`position.y`) y cuya imagen pisa su caja visual. "" si está despejado.
func _tira_delante(nodo: Node2D, mundo: Node) -> String:
	var pies := nodo.global_position
	var caja := Rect2(pies + Vector2(-70, -170), Vector2(140, 180))
	for hijo in mundo.find_children("*", "Sprite2D", true, false):
		var spr := hijo as Sprite2D
		if spr == null or not spr.region_enabled:
			continue
		if spr.global_position.y <= pies.y:
			continue
		var local := spr.get_rect()
		var rect := Rect2(spr.global_position + local.position, local.size)
		if rect.intersects(caja):
			return "%s base=%.0f" % [spr.name, spr.global_position.y]
	return ""


func _finalizar() -> void:
	print("warrok: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
