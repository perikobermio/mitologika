extends SceneTree
## Nivel de IA enemiga (1..20): franjas, rasgos desbloqueados y filtros del
## selector por perfil. Warrok está declarado en nivel 10/20 (competente).
##
## - 1..3  Tonto: ataca directo, sin strafe, reacciones, combos ni grupo.
## - 4..7  Básico: spacing, strafe, combos cortos y reacciones al daño.
## - 8..12 Competente: combos completos, poder, esquiva reactiva y grupo.
## - 13..16 Veterano: emboscadas y combos de poder/emboscada.
## - 17..20 Maestro: todo desbloqueado; perfiles de nivel 17..20.

var fallos := 0
var mundo: Node2D
var heroe: Node2D


func _initialize() -> void:
	_probar_franjas_y_rasgos()
	_probar_selector_por_nivel()
	await _probar_warrok_y_componentes()
	print("ia_nivel: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _probar_franjas_y_rasgos() -> void:
	_check(DefinicionIA.new().nivel_ia == NivelIA.DEFECTO,
		"DefinicionIA: nivel por defecto %d" % NivelIA.DEFECTO)
	_check(NivelIA.normalizar(0) == 1 and NivelIA.normalizar(25) == 20,
		"normalizar acota a 1..20")
	var franjas := {
		1: NivelIA.TONTO, 3: NivelIA.TONTO,
		4: NivelIA.BASICO, 7: NivelIA.BASICO,
		8: NivelIA.COMPETENTE, 12: NivelIA.COMPETENTE,
		13: NivelIA.VETERANO, 16: NivelIA.VETERANO,
		17: NivelIA.MAESTRO, 20: NivelIA.MAESTRO,
	}
	for n in franjas.keys():
		_check(NivelIA.id_franja(int(n)) == franjas[n],
			"nivel %d -> franja %s" % [int(n), str(franjas[n])])
	_check(NivelIA.resumen(10) == "10/20 (competente)",
		"resumen legible del nivel (%s)" % NivelIA.resumen(10))

	# Nivel 1: tonto, sin ninguna capacidad táctica.
	for rasgo in [NivelIA.ESTRAFE, NivelIA.RETROCESO, NivelIA.REACCION_DANO,
			NivelIA.BLOQUEO, NivelIA.ESQUIVA_REACTIVA, NivelIA.COMBOS,
			NivelIA.GRUPO, NivelIA.SEGUIMIENTO, NivelIA.SUPERVIVENCIA,
			NivelIA.REFUERZOS, NivelIA.EMBOSCADA, NivelIA.ATAQUE_PODER]:
		_check(not NivelIA.permite(1, rasgo),
			"nivel 1 no tiene %s" % rasgo)

	# Nivel 4: el básico despierta spacing, reacciones y seguimiento.
	for rasgo in [NivelIA.ESTRAFE, NivelIA.RETROCESO, NivelIA.SEPARACION,
			NivelIA.REACCION_DANO, NivelIA.BLOQUEO, NivelIA.SUPERVIVENCIA,
			NivelIA.SEGUIMIENTO]:
		_check(NivelIA.permite(4, rasgo), "nivel 4 tiene %s" % rasgo)
	_check(not NivelIA.permite(4, NivelIA.COMBOS),
		"nivel 4 aún no encadena combos")
	_check(not NivelIA.permite(4, NivelIA.ESQUIVA_REACTIVA)
		and not NivelIA.permite(4, NivelIA.GRUPO)
		and not NivelIA.permite(4, NivelIA.EMBOSCADA),
		"nivel 4 aún no esquiva, coordina grupo ni embosca")

	_check(NivelIA.permite(6, NivelIA.COMBOS), "nivel 6 desbloquea combos")
	_check(not NivelIA.permite(6, NivelIA.GRUPO),
		"nivel 6 aún no coordina grupo")
	_check(NivelIA.permite(8, NivelIA.ESQUIVA_REACTIVA)
		and NivelIA.permite(8, NivelIA.GRUPO)
		and NivelIA.permite(8, NivelIA.REFUERZOS)
		and NivelIA.permite(8, NivelIA.ATAQUE_PODER),
		"nivel 8 desbloquea esquiva reactiva, grupo, refuerzos y poder")
	_check(not NivelIA.permite(8, NivelIA.EMBOSCADA),
		"nivel 8 aún no embosca")
	_check(NivelIA.permite(13, NivelIA.EMBOSCADA),
		"nivel 13 desbloquea emboscada")
	_check(NivelIA.rasgos(20).size() == NivelIA.MINIMOS.size(),
		"nivel 20 desbloquea todos los rasgos (%d)" % NivelIA.rasgos(20).size())


func _probar_selector_por_nivel() -> void:
	var p := PerfilAtaqueIA.new()
	_check(p.nivel_minimo == 1 and not p.es_emboscada and not p.es_poder,
		"PerfilAtaqueIA: nivel mínimo 1 y sin etiquetas por defecto")
	p.ataque_id = "tajo"
	p.rango_max = 100.0
	p.angulo_max = 60.0
	p.cooldown = 0.0
	p.cooldown_aleatorio = 0.0
	p.nivel_minimo = 13
	var ctx := _ctx()
	var sel10 := _selector([p], 10)
	var sel13 := _selector([p], 13)
	_check(sel10.calcular_peso(p, ctx) <= 0.0,
		"selector: perfil nivel_minimo 13 vetado a nivel 10")
	_check(sel13.calcular_peso(p, ctx) > 0.0,
		"selector: perfil nivel_minimo 13 disponible a nivel 13")

	# Etiquetas de emboscada y poder.
	var emb := PerfilAtaqueIA.new()
	emb.ataque_id = "emboscada"
	emb.rango_max = 100.0
	emb.angulo_max = 60.0
	emb.cooldown = 0.0
	emb.cooldown_aleatorio = 0.0
	emb.nivel_minimo = 1
	emb.es_emboscada = true
	var sel_emb12 := _selector([emb], 12)
	var sel_emb13 := _selector([emb], 13)
	var ctx_apertura := _ctx({"apertura": true})
	_check(sel_emb12.calcular_peso(emb, ctx_apertura) <= 0.0,
		"emboscada: nivel 12 aún no la puede usar")
	_check(sel_emb13.calcular_peso(emb, _ctx({"objetivo_de_espaldas": false,
			"apertura": false})) <= 0.0,
		"emboscada: exige objetivo de espaldas o apertura")
	_check(sel_emb13.calcular_peso(emb, _ctx({"objetivo_de_espaldas": true})) > 0.0,
		"emboscada: disponible por la espalda a nivel 13")
	_check(sel_emb13.calcular_peso(emb, ctx_apertura) > 0.0,
		"emboscada: disponible en apertura a nivel 13")

	var poder := PerfilAtaqueIA.new()
	poder.ataque_id = "poder"
	poder.rango_max = 100.0
	poder.angulo_max = 60.0
	poder.cooldown = 0.0
	poder.cooldown_aleatorio = 0.0
	poder.es_poder = true
	_check(_selector([poder], 7).calcular_peso(poder, ctx) <= 0.0,
		"poder: vetado a nivel 7")
	_check(_selector([poder], 8).calcular_peso(poder, ctx) > 0.0,
		"poder: disponible a nivel 8")

	# La cadena de combo solo se encadena desde COMBOS (nivel 6).
	var combo := PerfilAtaqueIA.new()
	combo.ataque_id = "a"
	combo.cadena = [2]
	combo.rango_max = 100.0
	combo.angulo_max = 60.0
	combo.cooldown = 0.0
	combo.cooldown_aleatorio = 0.0
	var sel_combo5 := _selector([combo], 5)
	var sel_combo6 := _selector([combo], 6)
	var det5 := sel_combo5.elegir_detalle(ctx)
	var det6 := sel_combo6.elegir_detalle(ctx)
	_check(not det5.is_empty() and (det5.get("secuencia", []) as Array).size() == 1,
		"combos: a nivel 5 el perfil encadenado se usa como golpe suelto")
	_check(not det6.is_empty() and (det6.get("secuencia", []) as Array).size() == 2,
		"combos: a nivel 6 la cadena tiene sus dos eslabones")


func _probar_warrok_y_componentes() -> void:
	var def_warrok: DefinicionPersonaje = load("res://definiciones/warrok.tres")
	var ia_warrok: DefinicionIA = def_warrok.ia
	_check(ia_warrok != null and ia_warrok.nivel_ia == 10,
		"Warrok declara nivel_ia = 10/20")
	_check(NivelIA.id_franja(10) == NivelIA.COMPETENTE,
		"Warrok cae en la franja competente")
	var perfil_emboscada: PerfilAtaqueIA = null
	for perfil in ia_warrok.combate.perfiles:
		if perfil.clave() == "golpes_de_warrok:2>3":
			perfil_emboscada = perfil
	_check(perfil_emboscada != null and perfil_emboscada.es_emboscada
		and perfil_emboscada.es_poder and perfil_emboscada.nivel_minimo == 13,
		"Warrok trae un combo de emboscada reservado a nivel 13+")

	mundo = Node2D.new()
	mundo.name = "MundoNivelIA"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(600, 400)
	heroe.set_physics_process(false)
	mundo.add_child(heroe)

	var enemigo: Node2D = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(600, 525)
	mundo.add_child(enemigo)
	var def_baja: DefinicionPersonaje = def_warrok.duplicate(true) as DefinicionPersonaje
	def_baja.ia = def_warrok.ia.duplicate(true) as DefinicionIA
	def_baja.ia.nivel_ia = 1
	var enemigo_bajo: Node2D = load("res://scenes/warrok.tscn").instantiate()
	enemigo_bajo.set("definicion", def_baja)
	enemigo_bajo.global_position = Vector2(600, 525)
	mundo.add_child(enemigo_bajo)
	for i in 5:
		await process_frame
	enemigo.set_physics_process(false)
	enemigo_bajo.set_physics_process(false)

	var cerebro: CerebroIA = enemigo.cerebro
	var cerebro_bajo: CerebroIA = enemigo_bajo.cerebro
	_check(cerebro.nivel_ia == 10, "el cerebro de Warrok lee nivel 10")
	_check(cerebro.selector.nivel == 10 and cerebro.tactica.nivel == 10
		and cerebro.coordinacion.nivel == 10,
		"los componentes reciben el nivel 10")
	_check(cerebro.permite(NivelIA.ESTRAFE) and cerebro.permite(NivelIA.GRUPO)
		and cerebro.permite(NivelIA.ESQUIVA_REACTIVA)
		and not cerebro.permite(NivelIA.EMBOSCADA),
		"Warrok nivel 10 usa tácticas competentes y aún no embosca")
	_check(DepuracionIA.resumen(cerebro).contains("nivel=10/20 (competente)"),
		"el resumen de depuración incluye el nivel")
	_check(cerebro_bajo.nivel_ia == 1
		and cerebro_bajo.selector.nivel == 1
		and cerebro_bajo.tactica.nivel == 1,
		"el clon de nivel 1 propaga su nivel a los componentes")
	_check(not cerebro_bajo.permite(NivelIA.ESTRAFE)
		and not cerebro_bajo.permite(NivelIA.COMBOS)
		and not cerebro_bajo.permite(NivelIA.REACCION_DANO),
		"el clon de nivel 1 no tiene capacidades tácticas")

	# Movimiento táctico: dentro de la banda muerta el nivel 10 orbita, el 1
	# se queda quieto y ataca sin más.
	enemigo.global_position = Vector2(600, 500)
	enemigo_bajo.global_position = Vector2(600, 500)
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))
	enemigo_bajo.movimiento.encarar(
		enemigo_bajo.movimiento.angulo_hacia(heroe.global_position))
	enemigo.cerebro.tactica.fijar_alcance(125.0)
	enemigo_bajo.cerebro.tactica.fijar_alcance(125.0)
	cerebro.tactica.planear(0.1, heroe, true, heroe.global_position)
	cerebro_bajo.tactica.planear(0.1, heroe, true, heroe.global_position)
	_check(cerebro.tactica.moverse and cerebro.tactica.modo == "orbitar",
		"nivel 10: dentro de la banda orbita (%s)" % cerebro.tactica.modo)
	_check(not cerebro_bajo.tactica.moverse and cerebro_bajo.tactica.modo == "quieto",
		"nivel 1: dentro de la banda se queda quieto (%s)" % cerebro_bajo.tactica.modo)

	# Selector de Warrok: los perfiles con nivel mínimo quedan vetados al nivel 1.
	var ctx: Dictionary = enemigo.call("_contexto_ataque", 80.0, heroe)
	var ctx_bajo: Dictionary = enemigo_bajo.call("_contexto_ataque", 80.0, heroe)
	var p2: PerfilAtaqueIA = null
	var p123: PerfilAtaqueIA = null
	for perfil in ia_warrok.combate.perfiles:
		if perfil.clave() == "attack2":
			p2 = perfil
		elif perfil.clave() == "attack>2>3":
			p123 = perfil
	_check(p2 != null and p123 != null, "Warrok conserva perfiles attack2 y combo 1->2->3")
	if p2 != null and p123 != null:
		_check(cerebro.selector.calcular_peso(p2, ctx) > 0.0,
			"nivel 10: attack2 (nivel_minimo 4) está disponible")
		_check(cerebro_bajo.selector.calcular_peso(p2, ctx_bajo) <= 0.0,
			"nivel 1: attack2 queda vetado")
		_check(cerebro.selector.calcular_peso(p123, ctx) > 0.0,
			"nivel 10: combo 1->2->3 (nivel_minimo 8) está disponible")
		_check(cerebro_bajo.selector.calcular_peso(p123, ctx_bajo) <= 0.0,
			"nivel 1: combo 1->2->3 queda vetado")
	if perfil_emboscada != null:
		_check(cerebro.selector.calcular_peso(perfil_emboscada, ctx) <= 0.0,
			"nivel 10: el perfil de emboscada aún está vetado")
		cerebro.selector.nivel = 13
		cerebro.nivel_ia = 13
		var ctx_emb: Dictionary = enemigo.call("_contexto_ataque", 80.0, heroe)
		_check(cerebro.selector.calcular_peso(perfil_emboscada, ctx_emb) > 0.0,
			"nivel 13: el perfil de emboscada se desbloquea")
		cerebro.selector.nivel = 10
		cerebro.nivel_ia = 10

	# Coordinación de grupo: a nivel 1 cada enemigo va por su cuenta.
	var otro: Node2D = load("res://scenes/warrok.tscn").instantiate()
	otro.set("definicion", def_baja)
	otro.global_position = Vector2(700, 525)
	mundo.add_child(otro)
	await process_frame
	otro.set_physics_process(false)
	var cerebro_otro: CerebroIA = otro.cerebro
	for c in [cerebro_bajo, cerebro_otro]:
		c.modos.cambiar(MaquinaModosIA.COMBATE)
		c.percepcion.visto = true
		c.percepcion.objetivo = heroe
		c.memoria.objetivo = heroe
		c.memoria.recordar(heroe.global_position)
		c.coordinacion.actualizar(0.05, heroe)
	_check(cerebro_bajo.coordinacion.numero_grupo() == 1
		and cerebro_bajo.coordinacion.tiene_token()
		and cerebro_otro.coordinacion.tiene_token(),
		"nivel 1: dos enemigos no comparten cupo ni slots")

	enemigo.queue_free()
	enemigo_bajo.queue_free()
	otro.queue_free()
	mundo.queue_free()
	await process_frame


func _selector(perfiles: Array, nivel: int) -> SelectorAtaque:
	var sel := SelectorAtaque.new()
	sel.configurar_sin_escena(perfiles, null, 7, 100.0, nivel)
	return sel


func _ctx(overrides := {}) -> Dictionary:
	var base := {
		"distancia": 50.0,
		"angulo": 0.0,
		"salud_propia": 1.0,
		"salud_objetivo": 1.0,
		"stamina_propia": 1.0,
		"stamina_actual": 100.0,
		"stamina_max": 100.0,
		"objetivo_bloqueando": false,
		"objetivo_curando": false,
		"objetivo_atacando": false,
		"objetivo_rodando": false,
		"objetivo_de_espaldas": false,
		"apertura": false,
		"fase": 1,
		"tokens_libres": 1,
		"cooldowns": {},
		"consecutivos": {},
		"linea_vision": true,
		"rol": "atacante",
	}
	base.merge(overrides, true)
	return base


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
