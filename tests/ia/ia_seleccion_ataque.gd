extends SceneTree
## Fase IA 8.3, paso 4: selector de ataque por utilidad.
##
## Cubre:
##  - CurvaRespuesta (7 tipos acotados 0..1 y curva constante);
##  - filtros duros: rango, rango real de la zona, ángulo y cono real, línea de
##    visión, stamina, cooldown propio/global, max_consecutivos, condiciones del
##    objetivo, solo_apertura, rol y token de grupo;
##  - puntuación multiplicativa con curvas, compensación, fase, histéresis y
##    penalización por repetir;
##  - selección ponderada determinista con semilla fija;
##  - integración con Warrok: perfiles resueltos, contexto desde Enemigo, muro
##    contra Capas.MUNDO y token de la coordinación existente.

var fallos := 0


func _initialize() -> void:
	_probar_curvas()
	_probar_perfil_y_filtros()
	_probar_puntuacion_y_ponderacion()
	await _probar_integracion_warrok()
	_finalizar()


# ------------------------------------------------------------ Curvas ----

func _probar_curvas() -> void:
	var lineal := CurvaRespuesta.new()
	_check(is_equal_approx(lineal.evaluar(0.0), 0.0), "curva lineal: 0 -> 0")
	_check(is_equal_approx(lineal.evaluar(0.5), 0.5), "curva lineal: 0,5 -> 0,5")
	_check(is_equal_approx(lineal.evaluar(1.0), 1.0), "curva lineal: 1 -> 1")
	_check(is_equal_approx(lineal.evaluar(-3.0), 0.0)
		and is_equal_approx(lineal.evaluar(4.0), 1.0),
		"curva lineal: recorta fuera de 0..1")
	for tipo in CurvaRespuesta.Tipo.values():
		var curva := CurvaRespuesta.new()
		curva.tipo = tipo
		var acotada := true
		for x in [-1.0, 0.0, 0.25, 0.5, 0.75, 1.0, 2.0]:
			var y := curva.evaluar(x)
			if y < 0.0 or y > 1.0 or is_nan(y):
				acotada = false
		_check(acotada, "curva tipo %d devuelve siempre 0..1" % tipo)
	var constante := CurvaRespuesta.constante(0.7)
	_check(is_equal_approx(constante.evaluar(0.0), 0.7)
		and is_equal_approx(constante.evaluar(1.0), 0.7),
		"curva constante mantiene su valor")
	var perfil := PerfilAtaqueIA.new()
	_check(perfil.curva_distancia != null and perfil.curva_angulo != null
		and perfil.curva_salud != null and perfil.curva_salud_objetivo != null,
		"PerfilAtaqueIA trae curvas por defecto")
	_check(is_equal_approx(perfil.curva_distancia.evaluar(0.5), 0.5),
		"curva_distancia por defecto es lineal")
	_check(is_equal_approx(perfil.curva_salud.evaluar(0.1), 1.0)
		and is_equal_approx(perfil.curva_salud_objetivo.evaluar(0.9), 1.0),
		"curvas de salud por defecto son constantes")
	_check(perfil.clave() == "1", "clave de perfil sin id usa combo:indice (%s)" % perfil.clave())
	perfil.ataque_id = "tajo"
	_check(perfil.clave() == "tajo", "clave de perfil con ataque_id")


# ------------------------------------------------------ Perfil y filtros ----

func _probar_perfil_y_filtros() -> void:
	# Rango del perfil.
	var p := _perfil("tajo")
	p.rango_min = 20.0
	p.rango_max = 100.0
	var sel := _selector([p], null, 11)
	_check(_peso(sel, p, _ctx({"distancia": 19.0})) <= 0.0, "rango: 19 px < rango_min se veta")
	_check(_peso(sel, p, _ctx({"distancia": 20.0})) > 0.0, "rango: 20 px entra")
	_check(_peso(sel, p, _ctx({"distancia": 99.5})) > 0.0, "rango: 99,5 px entra")
	_check(_peso(sel, p, _ctx({"distancia": 101.0})) <= 0.0, "rango: 101 px > rango_max se veta")

	# Rango real de la zona: un perfil no puede alargar el alcance de la hitbox.
	var zona := DefinicionZona.new()
	zona.forma = DefinicionZona.Forma.CONO
	zona.radio = 80.0
	zona.angulo = deg_to_rad(20.0)
	var ataque := DefinicionAtaque.new()
	ataque.id = "corto"
	ataque.zona = zona
	ataque.coste_stamina = 5.0
	var pz := _perfil("corto")
	pz.rango_max = 200.0
	pz.angulo_max = 60.0
	var selz := _selector([], null, 12)
	selz.agregar_perfil(pz, ataque, 1)
	_check(_peso(selz, pz, _ctx({"distancia": 70.0})) > 0.0,
		"zona: 70 px entra")
	_check(_peso(selz, pz, _ctx({"distancia": 150.0})) <= 0.0,
		"zona: 150 px se veta aunque el perfil diga 200 (radio real 80)")
	_check(_peso(selz, pz, _ctx({"angulo": deg_to_rad(15.0)})) > 0.0,
		"cono: 15° entra")
	_check(_peso(selz, pz, _ctx({"angulo": deg_to_rad(25.0)})) <= 0.0,
		"cono: 25° se veta aunque el perfil diga 60 (semiángulo real 20°)")

	# Ángulo del perfil y wrap.
	var pa := _perfil("tajo")
	pa.angulo_max = 30.0
	var sela := _selector([pa], null, 13)
	_check(_peso(sela, pa, _ctx({"angulo": deg_to_rad(29.5)})) > 0.0,
		"ángulo: 29,5° dentro del borde entra")
	_check(_peso(sela, pa, _ctx({"angulo": deg_to_rad(31.0)})) <= 0.0,
		"ángulo: 31° se veta")
	_check(_peso(sela, pa, _ctx({"angulo": deg_to_rad(-45.0)})) <= 0.0,
		"ángulo: -45° se veta")
	_check(_peso(sela, pa, _ctx({"angulo": deg_to_rad(360.0 + 10.0)})) > 0.0,
		"ángulo: se envuelve (370° = 10°)")

	# Línea de visión.
	var pl := _perfil("tajo")
	var sell := _selector([pl], null, 14)
	_check(_peso(sell, pl, _ctx({"linea_vision": false})) <= 0.0,
		"visión: sin línea de visión se veta")
	pl.requiere_linea_vision = false
	_check(_peso(sell, pl, _ctx({"linea_vision": false})) > 0.0,
		"visión: perfil sin requisito permite")
	pl.requiere_linea_vision = false
	pl.es_proyectil = true
	_check(_peso(sell, pl, _ctx({"linea_vision": false})) <= 0.0,
		"visión: proyectil exige línea de visión")

	# Stamina.
	var pe := _perfil("tajo")
	var def := DefinicionCombateIA.new()
	def.stamina_minima_ataque = 15.0
	var ataque_st := DefinicionAtaque.new()
	ataque_st.id = "tajo"
	ataque_st.coste_stamina = 25.0
	var sele := _selector([], def, 15)
	sele.agregar_perfil(pe, ataque_st, 1)
	_check(_peso(sele, pe, _ctx({"stamina_actual": 100.0})) > 0.0,
		"stamina: 100 permite")
	_check(_peso(sele, pe, _ctx({"stamina_actual": 20.0})) <= 0.0,
		"stamina: 20 < coste 25 se veta")
	_check(_peso(sele, pe, _ctx({"stamina_actual": 12.0})) <= 0.0,
		"stamina: 12 < mínimo 15 se veta")
	_check(_peso(sele, pe, _ctx({"stamina_actual": 10.0, "stamina_propia": 0.1})) <= 0.0,
		"stamina: solo con fracción 0,1 (10) se veta")
	_check(_peso(sele, pe, _ctx({"stamina_propia": 0.5})) > 0.0,
		"stamina: fracción 0,5 (50) permite")

	# Condiciones del objetivo.
	var pc := _perfil("castigo")
	pc.condiciones = {"objetivo_bloqueando": true, "objetivo_rodando": false}
	var selc := _selector([pc], null, 16)
	_check(_peso(selc, pc, _ctx({"objetivo_bloqueando": false})) <= 0.0,
		"condición: exige objetivo_bloqueando true")
	_check(_peso(selc, pc, _ctx({"objetivo_bloqueando": true})) > 0.0,
		"condición: bloqueando cumple")
	_check(_peso(selc, pc, _ctx({"objetivo_bloqueando": true,
		"objetivo_rodando": true})) <= 0.0,
		"condición: exige objetivo_rodando false")
	var pe2 := _perfil("espalda")
	pe2.condiciones = {"objetivo_de_espaldas": true}
	var sele2 := _selector([pe2], null, 17)
	_check(_peso(sele2, pe2, _ctx({"objetivo_de_espaldas": true})) > 0.0,
		"condición: de espaldas cumple")
	_check(_peso(sele2, pe2, _ctx({"objetivo_de_espaldas": false})) <= 0.0,
		"condición: de frente veta")

	# Apertura y rol.
	var po := _perfil("apertura")
	po.solo_apertura = true
	var selo := _selector([po], null, 18)
	_check(_peso(selo, po, _ctx({"apertura": false})) <= 0.0,
		"solo_apertura: fuera de apertura se veta")
	_check(_peso(selo, po, _ctx({"apertura": true})) > 0.0,
		"solo_apertura: en apertura permite")
	var pr := _perfil("apoyo")
	pr.rol_requerido = "apoyo"
	var selr := _selector([pr], null, 19)
	_check(_peso(selr, pr, _ctx({"rol": "atacante"})) <= 0.0,
		"rol: requiere apoyo")
	_check(_peso(selr, pr, _ctx({"rol": "apoyo"})) > 0.0,
		"rol: apoyo permite")

	# Token de grupo.
	var pt := _perfil("tajo")
	pt.coste_token = 1
	var selt := _selector([pt], null, 20)
	_check(_peso(selt, pt, _ctx({"tokens_libres": 0})) <= 0.0,
		"token: sin tokens se veta")
	_check(_peso(selt, pt, _ctx({"tokens_libres": 1})) > 0.0,
		"token: 1 token permite coste 1")
	pt.coste_token = 2
	_check(_peso(selt, pt, _ctx({"tokens_libres": 1})) <= 0.0,
		"token: coste 2 no cabe en 1")
	_check(_peso(selt, pt, _ctx({"tokens_libres": 2})) > 0.0,
		"token: coste 2 cabe en 2")

	# Consecutivos.
	var pm := _perfil("tajo")
	pm.max_consecutivos = 2
	var selm := _selector([pm], null, 21)
	_check(_peso(selm, pm, _ctx({"consecutivos": {"tajo": 1}})) > 0.0,
		"consecutivos: 1 de 2 permite")
	_check(_peso(selm, pm, _ctx({"consecutivos": {"tajo": 2}})) <= 0.0,
		"consecutivos: 2 de 2 veta")
	pm.max_consecutivos = 0
	_check(_peso(selm, pm, _ctx()) <= 0.0,
		"consecutivos: 0 inválido veta")
	pm.max_consecutivos = -1
	_check(_peso(selm, pm, _ctx({"consecutivos": {"tajo": 99}})) > 0.0,
		"consecutivos: -1 ilimitado permite")

	# Cooldown propio interno + aleatorio + cooldown global.
	var pcd := _perfil("tajo")
	pcd.cooldown = 2.0
	pcd.cooldown_aleatorio = 0.4
	var selcd := _selector([pcd], null, 22)
	_check(selcd.hay_opciones(_ctx()), "cooldown: disponible al inicio")
	selcd.registrar_uso(pcd)
	var cd := float(selcd.cooldowns_actuales().get("tajo", 0.0))
	_check(cd >= 1.6 - 0.001 and cd <= 2.4 + 0.001,
		"cooldown propio en rango aleatorio (%.2f en 1,6..2,4)" % cd)
	_check(not selcd.hay_opciones(_ctx()), "cooldown propio veta al usarlo")
	selcd.actualizar(1.0)
	_check(not selcd.hay_opciones(_ctx()), "cooldown propio sigue activo a 1 s")
	selcd.actualizar(1.5)
	_check(selcd.hay_opciones(_ctx()), "cooldown propio expira pasados 2,4 s")
	_check(_peso(selcd, pcd, _ctx({"cooldowns": {"tajo": 0.5}})) <= 0.0,
		"cooldown externo del contexto también veta")

	var pglob := _perfil("tajo")
	pglob.cooldown = 0.0
	pglob.cooldown_aleatorio = 0.0
	var defg := DefinicionCombateIA.new()
	defg.cooldown_global = 0.6
	defg.stamina_minima_ataque = 0.0
	var selg := _selector([pglob], defg, 23)
	selg.registrar_uso(pglob)
	_check(not selg.hay_opciones(_ctx()), "cooldown global veta al usar")
	selg.actualizar(0.5)
	_check(not selg.hay_opciones(_ctx()), "cooldown global sigue activo a 0,5 s")
	selg.actualizar(0.11)
	_check(selg.hay_opciones(_ctx()), "cooldown global expira pasados 0,6 s")
	_check(_peso(selg, pglob, _ctx({"cooldown_global": 0.1})) <= 0.0,
		"cooldown global del contexto también veta")


# ------------------------------------------ Puntuación y ponderación ----

func _probar_puntuacion_y_ponderacion() -> void:
	# Curva de distancia: cae al alejarse.
	var pcerca := _perfil("tajo")
	pcerca.rango_max = 100.0
	var sel := _selector([pcerca], null, 31)
	var p0 := _peso(sel, pcerca, _ctx({"distancia": 0.0}))
	var p50 := _peso(sel, pcerca, _ctx({"distancia": 50.0}))
	var p99 := _peso(sel, pcerca, _ctx({"distancia": 99.0}))
	_check(p0 > p50 and p50 > p99 and p99 > 0.0,
		"curva distancia: el peso cae con la distancia (%.3f > %.3f > %.3f)" % [p0, p50, p99])

	# Curva de ángulo: cae al abrirse.
	var pang := _perfil("tajo")
	pang.angulo_max = 60.0
	var selang := _selector([pang], null, 32)
	var a0 := _peso(selang, pang, _ctx({"angulo": 0.0}))
	var a30 := _peso(selang, pang, _ctx({"angulo": deg_to_rad(30.0)}))
	var a59 := _peso(selang, pang, _ctx({"angulo": deg_to_rad(59.0)}))
	_check(a0 > a30 and a30 > a59 and a59 > 0.0,
		"curva ángulo: el peso cae al abrirse (%.3f > %.3f > %.3f)" % [a0, a30, a59])

	# Curva de salud propia: con una curva lineal, menos salud = menos peso.
	var psal := _perfil("tajo")
	psal.curva_salud = CurvaRespuesta.new()
	var selsal := _selector([psal], null, 33)
	var s_lleno := _peso(selsal, psal, _ctx({"salud_propia": 1.0}))
	var s_medio := _peso(selsal, psal, _ctx({"salud_propia": 0.5}))
	var s_bajo := _peso(selsal, psal, _ctx({"salud_propia": 0.1}))
	_check(s_lleno > s_medio and s_medio > s_bajo and s_bajo > 0.0,
		"curva salud: el peso cae con la salud (%.3f > %.3f > %.3f)" % [
			s_lleno, s_medio, s_bajo])

	# Peso por fase.
	var pfase := _perfil("tajo")
	pfase.peso_por_fase = [1.0, 0.5]
	var selfase := _selector([pfase], null, 34)
	_check(_peso(selfase, pfase, _ctx({"fase": 1})) > _peso(selfase, pfase, _ctx({"fase": 2})),
		"peso_por_fase: la fase 2 reduce el peso")

	# Compensación con varios factores: (0,5^4)^(1-1/4) = 0,125.
	var pcomp := _perfil("tajo")
	pcomp.curva_distancia = CurvaRespuesta.constante(0.5)
	pcomp.curva_angulo = CurvaRespuesta.constante(0.5)
	pcomp.curva_salud = CurvaRespuesta.constante(0.5)
	pcomp.curva_salud_objetivo = CurvaRespuesta.constante(0.5)
	var selcomp := _selector([pcomp], null, 35)
	var esperado := pow(0.5 * 0.5 * 0.5 * 0.5, 1.0 - 1.0 / 4.0)
	var peso_comp := _peso(selcomp, pcomp, _ctx())
	_check(absf(peso_comp - esperado) < 0.0001,
		"compensación: 4 factores a 0,5 dan %.4f (esperado %.4f)" % [peso_comp, esperado])

	# Histéresis + penalización por repetir el último.
	var u1 := _perfil("uno")
	var u2 := _perfil("dos")
	var selu := _selector([u1, u2], null, 36)
	var base := _peso(selu, u1, _ctx())
	selu.registrar_uso(u1)
	var pesado := _peso(selu, u1, _ctx())
	var otro := _peso(selu, u2, _ctx())
	_check(pesado < base, "repetir el último penaliza el peso (%.3f < %.3f)" % [pesado, base])
	_check(pesado < otro, "el otro ataque pesa más que el repetido (%.3f < %.3f)" % [
		pesado, otro])
	_check(absf(pesado - (base * 0.6 + 0.05)) < 0.0001,
		"histéresis: penalización ×0,6 y +0,05 (%.4f)" % pesado)

	# Selección ponderada determinista y no siempre el máximo.
	var qa := _perfil("fuerte")
	qa.peso_base = 3.0
	qa.max_consecutivos = -1
	var qb := _perfil("debil")
	qb.peso_base = 1.0
	qb.max_consecutivos = -1
	var perfiles: Array = [qa, qb]
	var sel_rng1 := _selector(perfiles, null, 12345)
	var sel_rng2 := _selector(perfiles, null, 12345)
	var secuencia1: Array[String] = []
	var secuencia2: Array[String] = []
	var cuenta_fuerte := 0
	var cuenta_debil := 0
	for i in 60:
		var e1: PerfilAtaqueIA = sel_rng1.elegir(_ctx())
		var e2: PerfilAtaqueIA = sel_rng2.elegir(_ctx())
		secuencia1.append(e1.clave() if e1 else "")
		secuencia2.append(e2.clave() if e2 else "")
		if e1 == qa:
			cuenta_fuerte += 1
		elif e1 == qb:
			cuenta_debil += 1
	_check(secuencia1 == secuencia2, "selección determinista con la misma semilla")
	_check(cuenta_fuerte > 0 and cuenta_debil > 0,
		"selección ponderada elige ambos (%d/%d)" % [cuenta_fuerte, cuenta_debil])
	_check(cuenta_fuerte > cuenta_debil,
		"el peso mayor sale más a menudo (%d > %d)" % [cuenta_fuerte, cuenta_debil])


# ------------------------------------------- Integración con Warrok ----

func _probar_integracion_warrok() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoSelector"
	root.add_child(mundo)
	var heroe: Node2D = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(600, 520)
	heroe.set_physics_process(false)
	mundo.add_child(heroe)
	var enemigo: Node2D = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(600, 420)
	mundo.add_child(enemigo)
	for i in 5:
		await process_frame
	enemigo.set_physics_process(false)
	var cerebro: CerebroIA = enemigo.get("cerebro")
	var combate_ia: DefinicionCombateIA = cerebro.def_combate
	_check(combate_ia != null, "Warrok tiene ficha de combate")
	_check(combate_ia.perfiles.size() >= 5,
		"Warrok declara sus perfiles de ataque y combos (%d)" % combate_ia.perfiles.size())
	var claves_perfiles := {}
	for perfil in combate_ia.perfiles:
		claves_perfiles[perfil.clave()] = true
	_check(claves_perfiles.has("1") and claves_perfiles.has("1>2")
		and claves_perfiles.has("1>2>3"),
		"enemy/strong_slow_lv2 declara ataques sueltos y los combos 1->2 y 1->2->3 (%s)" % [claves_perfiles.keys()])
	_check(cerebro.selector != null and cerebro.selector.tiene_perfiles(),
		"el cerebro crea SelectorAtaque con los perfiles")
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))
	await physics_frame

	var ctx: Dictionary = enemigo.call("_contexto_ataque", 50.0, heroe)
	var claves := ["distancia", "angulo", "salud_propia", "salud_objetivo",
		"stamina_propia", "objetivo_bloqueando", "objetivo_curando",
		"objetivo_atacando", "objetivo_rodando", "objetivo_de_espaldas",
		"fase", "tokens_libres", "cooldowns", "consecutivos", "linea_vision"]
	var todas := true
	for clave in claves:
		if not ctx.has(clave):
			todas = false
			print("    falta contexto: ", clave)
	_check(todas, "el contexto de Enemigo trae todos los campos de decisión")
	_check(absf(float(ctx["angulo"])) < 0.01,
		"contexto: encarado al héroe el ángulo es ~0 (%.3f)" % float(ctx["angulo"]))
	_check(int(ctx["tokens_libres"]) == 1,
		"contexto: un enemigo solo tiene token")
	_check(bool(ctx["linea_vision"]), "contexto: línea de visión libre en campo abierto")
	_check(cerebro.selector.hay_opciones(ctx),
		"con perfiles hay ataque disponible a 50 px de frente")
	_check(not cerebro.selector.hay_opciones(
		enemigo.call("_contexto_ataque", 160.0, heroe)),
		"a 160 px ningún perfil de Warrok llega")

	# Muro contra Capas.MUNDO: el contexto queda sin línea de visión y se veta.
	var muro := StaticBody2D.new()
	muro.collision_layer = Capas.MUNDO
	var forma := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(120.0, 14.0)
	forma.shape = rect
	muro.add_child(forma)
	muro.global_position = Vector2(600, 470)
	mundo.add_child(muro)
	await physics_frame
	var ctx_muro: Dictionary = enemigo.call("_contexto_ataque", 50.0, heroe)
	_check(not bool(ctx_muro["linea_vision"]),
		"un muro en Capas.MUNDO corta la línea de visión del ataque")
	_check(not cerebro.selector.hay_opciones(ctx_muro),
		"sin línea de visión el selector no ofrece ataques con requisito")
	muro.queue_free()
	await physics_frame
	_check(bool((enemigo.call("_contexto_ataque", 50.0, heroe) as Dictionary)["linea_vision"]),
		"al quitar el muro vuelve la línea de visión")

	# Token de grupo: con dos enemigos compartiendo objetivo y cupo 1, uno de
	# los dos no tiene token y el selector se lo veta.
	var segundo: Node2D = load("res://scenes/warrok.tscn").instantiate()
	segundo.global_position = Vector2(700, 520)
	mundo.add_child(segundo)
	for i in 5:
		await process_frame
	segundo.set_physics_process(false)
	var cerebro2: CerebroIA = segundo.get("cerebro")
	var grupo_original := combate_ia.grupo_activo
	combate_ia.grupo_activo = true
	combate_ia.max_atacantes = 1
	combate_ia.tiempo_token = 0.0
	for c in [cerebro, cerebro2]:
		c.memoria.objetivo = heroe
		c.memoria.recordar(heroe.global_position)
	cerebro.coordinacion.actualizar(0.05, heroe)
	cerebro2.coordinacion.actualizar(0.05, heroe)
	enemigo.call("_contexto_ataque", 50.0, heroe)
	var con_token := 0
	var sin_token := 0
	for pareja in [[enemigo, cerebro], [segundo, cerebro2]]:
		var nodo: Node2D = pareja[0]
		var c: CerebroIA = pareja[1]
		nodo.movimiento.encarar(nodo.movimiento.angulo_hacia(heroe.global_position))
		await physics_frame
		var c_ctx: Dictionary = nodo.call("_contexto_ataque", 50.0, heroe)
		if int(c_ctx["tokens_libres"]) >= 1:
			con_token += 1
		else:
			sin_token += 1
		_check(c.selector.hay_opciones(c_ctx) == (int(c_ctx["tokens_libres"]) >= 1),
			"el selector respeta el token de CoordinacionGrupoIA")
	_check(con_token == 1 and sin_token == 1,
		"con cupo 1 exactamente uno tiene token (%d/%d)" % [con_token, sin_token])

	# El enemigo sin token no puede lanzar ataque (se elige antes de empezar).
	for pareja in [[enemigo, cerebro], [segundo, cerebro2]]:
		var nodo: Node2D = pareja[0]
		var c: CerebroIA = pareja[1]
		var c_ctx: Dictionary = nodo.call("_contexto_ataque", 50.0, heroe)
		if int(c_ctx["tokens_libres"]) >= 1:
			continue
		nodo.estados.forzar("")
		nodo.combate.reiniciar()
		nodo.set("_cooldown", 0.0)
		nodo.set("_retardo_ataque", -1.0)
		var lanzado: bool = nodo.call("_lanzar_ataque", 50.0, heroe)
		_check(not lanzado and nodo.estados.accion != "attack",
			"sin token no arranca ningún ataque")

	combate_ia.grupo_activo = grupo_original
	mundo.queue_free()
	await process_frame


# --------------------------------------------------------- Utilidades ----

func _perfil(ataque_id: String) -> PerfilAtaqueIA:
	var p := PerfilAtaqueIA.new()
	p.ataque_id = ataque_id
	p.rango_min = 0.0
	p.rango_max = 110.0
	p.angulo_max = 60.0
	p.peso_base = 1.0
	p.cooldown = 0.0
	p.cooldown_aleatorio = 0.0
	p.max_consecutivos = -1
	p.requiere_linea_vision = true
	return p


func _selector(perfiles: Array, def: DefinicionCombateIA, semilla: int) -> SelectorAtaque:
	var sel := SelectorAtaque.new()
	sel.configurar_sin_escena(perfiles, def, semilla, 100.0)
	return sel


func _peso(sel: SelectorAtaque, perfil: PerfilAtaqueIA, ctx: Dictionary) -> float:
	return sel.calcular_peso(perfil, ctx)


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
		"fase": 1,
		"tokens_libres": 1,
		"cooldowns": {},
		"consecutivos": {},
		"linea_vision": true,
		"apertura": false,
		"rol": "atacante",
		"cooldown_global": 0.0,
	}
	for clave in overrides.keys():
		base[clave] = overrides[clave]
	return base


func _finalizar() -> void:
	print("ia_seleccion_ataque: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
