extends SceneTree
## Fase IA 8.3, paso 5: combos de Warrok y pila de intenciones.
##
## Cubre:
##  - PilaIntenciones / IntencionIA: solo la cima se actualiza, EXITO/FALLO
##    desapilan e interrumpir sube hasta que alguien consume el evento;
##  - datos de combo (cadena/condiciones_continuar) y selector: secuencia
##    resuelta, clave propia, continuación por zona/ángulo/visión/stamina,
##    cooldown propio/global y max_consecutivos;
##  - Warrok: 1->2 y 1->2->3 se eligen antes de empezar, encadenan los índices
##    por ControladorCombate esperando el total de cada golpe, telegrafían
##    cada golpe (patada sin parry) y no vuelven a puntuar mientras están
##    activos;
##  - cortes: condición de continuación, fuera de rango, stamina, daño,
##    aturdimiento y muerte, con liberación de token;
##  - token de grupo reservado durante todo el combo y liberado al terminar,
##    con el otro enemigo bloqueado mientras tanto;
##  - sin spam: cooldown global/de ficha al conjunto y max_consecutivos.

var fallos := 0
var mundo: Node2D
var heroe: Node2D
var enemigo: Node2D
var cerebro: CerebroIA
var combate_ia: DefinicionCombateIA
var telegrafias: Array = []
var terminadas: Array[String] = []


func _initialize() -> void:
	WarrokNeutro.ficha()
	_probar_pila()
	_probar_datos_y_selector()
	await _crear_entorno()
	await _probar_combo_12()
	await _probar_combo_123()
	await _probar_corte_condicion()
	await _probar_corte_rango()
	await _probar_corte_stamina()
	await _probar_corte_dano()
	await _probar_corte_aturdir()
	await _probar_token_grupo()
	await _probar_corte_muerte()
	_finalizar()


# ------------------------------------------------------ Pila de intenciones ----

func _probar_pila() -> void:
	var pila := PilaIntenciones.new()
	var log: Array[String] = []
	var activadas: Array[String] = []
	var base := IntencionIA.new("base", {})
	base.al_activar = func(): activadas.append("base")
	base.al_actualizar = func(_d): return IntencionIA.Resultado.CONTINUAR
	base.al_interrumpir = func(evento, _d):
		log.append("base:" + String(evento))
		return String(evento) == "muerte"
	pila.apilar(base)
	_check(pila.tamano() == 1 and activadas == ["base"],
		"pila: apilar activa la intención")
	var hijo := IntencionIA.new("hijo", {})
	var veces := [0]
	hijo.al_actualizar = func(_d):
		veces[0] += 1
		return IntencionIA.Resultado.CONTINUAR
	pila.apilar(hijo)
	pila.actualizar(0.1)
	_check(veces[0] == 1, "pila: solo se actualiza la intención de arriba")
	_check(pila.tamano() == 2, "pila: las dos intenciones siguen apiladas")
	hijo.al_actualizar = func(_d): return IntencionIA.Resultado.EXITO
	var res: int = pila.actualizar(0.1)
	_check(res == IntencionIA.Resultado.EXITO and pila.tamano() == 1
		and pila.cima() == base, "pila: EXITO desapila la cima")
	_check(not pila.interrumpir("golpe") and log.has("base:golpe")
		and pila.tamano() == 1,
		"pila: interrupt no consumido sube hasta la base y no la quita")
	_check(pila.interrumpir("muerte") and pila.vacia(),
		"pila: el primero que consume el interrupt corta la propagación")
	var fallo := IntencionIA.new("fallo", {})
	fallo.al_actualizar = func(_d): return IntencionIA.Resultado.FALLO
	pila.apilar(fallo)
	res = pila.actualizar(0.1)
	_check(res == IntencionIA.Resultado.FALLO and pila.vacia(),
		"pila: FALLO desapila la intención")
	_check(fallo.id == "fallo" and fallo.datos is Dictionary,
		"IntencionIA: id y datos")


# --------------------------------------------------- Datos y selector ----

func _probar_datos_y_selector() -> void:
	var def_ia := load("res://definiciones/ia/enemy/strong_slow_lv2.tres") as DefinicionIA
	_check(def_ia != null and def_ia.combate != null, "carga la ficha de IA enemy/strong_slow_lv2")
	if def_ia == null or def_ia.combate == null:
		return
	var por_clave := {}
	for perfil in def_ia.combate.perfiles:
		por_clave[perfil.clave()] = perfil
	_check(por_clave.has("1") and por_clave.has("2")
		and por_clave.has("3") and por_clave.has("1>2")
		and por_clave.has("1>2>3"),
		"enemy/strong_slow_lv2 declara ataques sueltos por índice y los combos 1->2 y 1->2->3")
	var p12: PerfilAtaqueIA = por_clave.get("1>2")
	var p123: PerfilAtaqueIA = por_clave.get("1>2>3")
	if p12 != null:
		_check(p12.cadena == [2], "perfil 1->2: cadena [2]")
		_check(not p12.condiciones_continuar.is_empty(),
			"perfil 1->2 declara condiciones de continuación")
	if p123 != null:
		_check(p123.cadena == [2, 3], "perfil 1->2->3: cadena [2, 3]")
		_check(p123.peso_base < p12.peso_base if p12 else false,
			"el combo completo pesa menos que la presión 1->2 (%.2f < %.2f)" % [
				p123.peso_base, p12.peso_base if p12 else 0.0])
		_check(p123.max_consecutivos == 1,
			"el combo completo tiene max_consecutivos = 1")
		_check(p123.condiciones.get("objetivo_bloqueando", true) == false
			and p123.condiciones.get("objetivo_rodando", true) == false,
			"el combo completo solo se inicia si el objetivo no bloquea ni rueda")

	# Selector puro: cadena, clave, continuación por zona, condición y cooldown.
	var z1 := DefinicionZona.new()
	z1.forma = DefinicionZona.Forma.CONO
	z1.radio = 120.0
	z1.angulo = deg_to_rad(45.0)
	var at1 := DefinicionAtaque.new()
	at1.id = "a"
	at1.zona = z1
	var z2 := DefinicionZona.new()
	z2.forma = DefinicionZona.Forma.CONO
	z2.radio = 100.0
	z2.angulo = deg_to_rad(30.0)
	var at2 := DefinicionAtaque.new()
	at2.id = "b"
	at2.zona = z2
	at2.coste_stamina = 20.0
	var pc := PerfilAtaqueIA.new()
	pc.ataque_id = "a"
	pc.indice = 1
	pc.cadena = [2]
	pc.rango_max = 150.0
	pc.angulo_max = 60.0
	pc.cooldown = 3.0
	pc.cooldown_aleatorio = 0.0
	pc.max_consecutivos = 1
	pc.condiciones_continuar = {"objetivo_rodando": false}
	var defc := DefinicionCombateIA.new()
	defc.cooldown_global = 1.5
	defc.stamina_minima_ataque = 10.0
	var sel := SelectorAtaque.new()
	sel.configurar_sin_escena([pc], defc, 42, 100.0)
	# `configurar_sin_escena` ya tiene el perfil; para la continuación directa
	# usamos el DefinicionAtaque con su zona real.
	_check(pc.clave() == "a>2", "clave de perfil con cadena (%s)" % pc.clave())
	var ctx := _ctx_selector()
	_check(sel.calcular_peso(pc, ctx) > 0.0, "selector: combo disponible al inicio")
	_check(sel.puede_ejecutar_ataque(at2, ctx),
		"continuación: 50 px, 0°, visión y stamina 100 entra")
	_check(not sel.puede_ejecutar_ataque(at2, _ctx_selector({"distancia": 120.0})),
		"continuación: 120 px > radio real 100 se veta")
	_check(not sel.puede_ejecutar_ataque(at2, _ctx_selector({"angulo": deg_to_rad(40.0)})),
		"continuación: 40° > semiángulo real 30 se veta")
	_check(not sel.puede_ejecutar_ataque(at2, _ctx_selector({"linea_vision": false})),
		"continuación: sin visión se veta")
	_check(not sel.puede_ejecutar_ataque(at2, _ctx_selector({"stamina_actual": 15.0})),
		"continuación: stamina 15 < coste 20 se veta")
	_check(not sel.puede_ejecutar_ataque(at2, _ctx_selector({"stamina_actual": 5.0})),
		"continuación: stamina 5 < mínimo 10 se veta")
	_check(sel.puede_ejecutar_ataque(at2, _ctx_selector({"objetivo_rodando": false})),
		"continuación: condición objetivo_rodando=false cumple")
	_check(not sel.puede_ejecutar_ataque(at2, _ctx_selector({"objetivo_rodando": true}),
		{"objetivo_rodando": false}),
		"continuación: objetivo_rodando=true corta")
	sel.registrar_uso(pc, at1)
	_check(sel.calcular_peso(pc, ctx) <= 0.0, "selector: cooldown propio veta")
	_check(absf(sel.cooldown_global_restante() - 1.5) < 0.001,
		"selector: el cooldown global se registra una vez para el combo")
	_check(int(sel.consecutivos_actuales().get("a>2", 0)) == 1,
		"selector: max_consecutivos cuenta el combo bajo su clave")
	sel.actualizar(5.0)
	_check(sel.calcular_peso(pc, ctx) <= 0.0,
		"selector: max_consecutivos=1 sigue vetando tras expirar cooldown")
	var otro := PerfilAtaqueIA.new()
	otro.ataque_id = "otro"
	otro.cooldown = 0.0
	otro.max_consecutivos = -1
	sel.agregar_perfil(otro, null, 3)
	sel.registrar_uso(otro, null)
	sel.actualizar(5.0)
	_check(sel.calcular_peso(pc, ctx) > 0.0,
		"selector: otro perfil resetea los consecutivos del combo")
	sel.registrar_uso(pc, at1)
	sel.actualizar(5.0)
	sel.renovar_cooldowns_tras_uso(pc, at1)
	_check(absf(float(sel.cooldowns_actuales().get("a>2", 0.0)) - 3.0) < 0.001
		and absf(sel.cooldown_global_restante() - 1.5) < 0.001,
		"selector: renovar_cooldowns_tras_uso re-arma propio y global al cerrar combo")
	_check(sel.calcular_peso(pc, ctx) <= 0.0,
		"selector: tras cerrar el combo el cooldown veta de nuevo")


# ------------------------------------------------------------ Entorno ----

func _crear_entorno() -> void:
	mundo = Node2D.new()
	mundo.name = "MundoCombosIA"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(600, 500)
	mundo.add_child(heroe)
	await process_frame
	heroe.set_physics_process(false)
	enemigo = load("res://scenes/warrok.tscn").instantiate()
	enemigo.set("estatico", true)
	enemigo.set("sparring", false)
	enemigo.set("atacar", false)
	enemigo.global_position = Vector2(600, 450)
	mundo.add_child(enemigo)
	for i in 5:
		await process_frame
	cerebro = enemigo.get("cerebro")
	combate_ia = cerebro.def_combate
	_check(combate_ia != null and cerebro != null, "entorno: Warrok con cerebro y ficha")
	enemigo.combate.telegrafia.connect(_al_telegrafia)
	enemigo.animacion.cuerpo.accion_terminada.connect(_al_terminar_animacion)


func _al_telegrafia(def: DefinicionAtaque, admite: bool) -> void:
	telegrafias.append({
		"id": def.id,
		"parry": admite,
		"t": enemigo.combate.t_ataque,
	})


func _al_terminar_animacion(nombre: String) -> void:
	terminadas.append(nombre)


## Deja el escenario limpio y hace que el enemigo vea al héroe en COMBATE sin
## depender de esperas largas de percepción. El enemigo es estático y con
## `atacar = false`, así que solo actúa el combo que empieza el test.
func _reset_escenario() -> void:
	if enemigo != null and is_instance_valid(enemigo):
		if bool(enemigo.call("combo_en_curso")):
			enemigo.call("_descartar_plan_combo", "reset", false)
		enemigo.estados.forzar("")
		enemigo.estados.aturdido = 0.0
		enemigo.estados.muerto = false
		enemigo.combate.reiniciar()
		enemigo.animacion.poner("idle")
		enemigo.vida = enemigo.vida_max
		enemigo.estadisticas.stamina = enemigo.stamina_max
		enemigo.set("_cooldown", 0.0)
		enemigo.set("_retardo_ataque", -1.0)
		enemigo.set("_t_invulnerable", 0.0)
		enemigo.set("_bloqueando", false)
		enemigo.set("_cooldown_bloqueo", 0.0)
		enemigo.set("_t_reaccion_esquiva", -1.0)
		enemigo.set("_cooldown_esquiva", 0.0)
		enemigo.set("_esquiva_tras_golpe_pendiente", false)
		enemigo.set("_cooldowns_ataque", {})
		enemigo.set("_en_apertura", true)
		enemigo.set("_modo_ia_previo", MaquinaModosIA.LEGADO)
		enemigo.set("_ultimo_combo_resultado", "")
		enemigo.set("_ultimo_combo_motivo", "")
		enemigo.global_position = Vector2(600, 450)
		enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))
	CoordinacionGrupoIA.limpiar_reservas()
	heroe.global_position = Vector2(600, 500)
	heroe.estados.forzar("")
	heroe.estados.muerto = false
	heroe.combate.reiniciar()
	heroe.movimiento.velocidad = Vector2.ZERO
	if cerebro != null and is_instance_valid(cerebro):
		cerebro.configurar(enemigo)
	_cocer_percepcion()
	telegrafias.clear()
	terminadas.clear()


func _cocer_percepcion() -> void:
	# Fija el estado de combate/visión de forma determinista; los frames de
	# física siguientes lo confirman con la percepción real (héroe delante).
	cerebro.modos.cambiar(MaquinaModosIA.COMBATE)
	cerebro.percepcion.visto = true
	cerebro.percepcion.objetivo = heroe
	cerebro.percepcion.consciencia = 1.0
	cerebro.memoria.objetivo = heroe
	cerebro.memoria.recordar(heroe.global_position)
	enemigo.movimiento.encarar(enemigo.movimiento.angulo_hacia(heroe.global_position))


func _forzar_perfil(clave: String) -> Dictionary:
	var pesos := {}
	for perfil in combate_ia.perfiles:
		pesos[perfil] = perfil.peso_base
		perfil.peso_base = perfil.peso_base if perfil.clave() == clave else 0.0
	return pesos


func _restaurar_pesos(pesos: Dictionary) -> void:
	for perfil in pesos.keys():
		perfil.peso_base = pesos[perfil]


func _iniciar_combo(clave: String, dist := 50.0) -> bool:
	var pesos := _forzar_perfil(clave)
	var ok: bool = enemigo.call("_lanzar_ataque", dist, heroe)
	_restaurar_pesos(pesos)
	return ok


func _esperar_fin_combo(target: Node, max_t := 8.0) -> Dictionary:
	var inicios := {}
	var secuencia: Array[int] = []
	var t := 0.0
	var dt := 1.0 / 60.0
	var idx0: int = target.combate.ataque_actual
	if idx0 > 0:
		secuencia.append(idx0)
		inicios[idx0] = 0.0
	while t < max_t:
		await physics_frame
		t += dt
		var idx: int = target.combate.ataque_actual
		if idx > 0 and (secuencia.is_empty()
				or int(secuencia[secuencia.size() - 1]) != idx):
			secuencia.append(idx)
			inicios[idx] = t
		if not bool(target.call("combo_en_curso")) \
				and target.estados.accion != "attack":
			if secuencia.size() > 0:
				break
	return {"secuencia": secuencia, "inicios": inicios, "tiempo": t}


# -------------------------------------------------------- Combos Warrok ----

func _probar_combo_12() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	var ok := _iniciar_combo("1>2")
	_check(ok, "1->2: el combo se elige antes de empezar")
	_check(enemigo.estados.accion == "attack" and enemigo.combate.ataque_actual == 1,
		"1->2: arranca por el golpe 1")
	_check(bool(enemigo.call("combo_en_curso")), "1->2: el plan de combo está activo")
	var plan: Dictionary = enemigo.call("plan_combo_actual")
	var pasos: Array = plan.get("pasos", [])
	_check(pasos.size() == 2 and int(pasos[0]["indice"]) == 1
		and int(pasos[1]["indice"]) == 2,
		"1->2: la secuencia planificada es [1, 2]")
	_check(cerebro.pila.tamano() == 1 and cerebro.pila.cima() != null
		and cerebro.pila.cima().id == "combo",
		"1->2: hay una intención de combo en la pila")
	_check(cerebro.coordinacion.tiene_reserva(),
		"1->2: el token queda reservado al empezar el combo")
	var r := await _esperar_fin_combo(enemigo)
	_check(r.secuencia == [1, 2], "1->2: encadena exactamente [1, 2] (%s)" % [r.secuencia])
	_check(terminadas == ["ataque_manotazo", "ataque_punetazo"],
		"1->2: cada golpe termina su animación completa antes del siguiente (%s)" % [terminadas])
	_check(telegrafias.size() == 2
		and telegrafias[0]["id"] == "ataque_manotazo" and telegrafias[0]["parry"] == true
		and telegrafias[1]["id"] == "ataque_punetazo" and telegrafias[1]["parry"] == true,
		"1->2: telegrafía cada golpe con su parry (%s)" % [telegrafias])
	var telegrafia_temprana := true
	for aviso in telegrafias:
		if float(aviso["t"]) > 0.06:
			telegrafia_temprana = false
	_check(telegrafia_temprana, "1->2: cada golpe se anuncia al empezar su carga")
	_check(not bool(enemigo.call("combo_en_curso")),
		"1->2: el plan se cierra al terminar el segundo golpe")
	_check(cerebro.pila.vacia(), "1->2: la pila queda vacía al terminar")
	_check(not cerebro.coordinacion.tiene_reserva(),
		"1->2: el token se libera al terminar el combo")
	_check(str(enemigo.call("ultimo_combo_resultado")) == "completado",
		"1->2: resultado completado")
	_check(float(enemigo.get("_cooldown")) > 0.0,
		"1->2: el cooldown de ficha se fija para el conjunto del combo")
	# Al terminar no se lanza otro ataque inmediatamente (atacar=false ayuda,
	# pero el cooldown de ficha también debe estar activo).
	await _esperar(0.5)
	_check(enemigo.estados.accion != "attack"
		and not bool(enemigo.call("combo_en_curso")),
		"1->2: no encadena ningún golpe extra tras terminar")


func _probar_combo_123() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	var ok := _iniciar_combo("1>2>3")
	_check(ok, "1->2->3: el combo completo se elige antes de empezar")
	var plan: Dictionary = enemigo.call("plan_combo_actual")
	var pasos: Array = plan.get("pasos", [])
	_check(pasos.size() == 3 and int(pasos[0]["indice"]) == 1
		and int(pasos[1]["indice"]) == 2 and int(pasos[2]["indice"]) == 3,
		"1->2->3: la secuencia planificada es [1, 2, 3]")
	var r := await _esperar_fin_combo(enemigo, 10.0)
	_check(r.secuencia == [1, 2, 3],
		"1->2->3: encadena exactamente [1, 2, 3] (%s)" % [r.secuencia])
	_check(terminadas == ["ataque_manotazo", "ataque_punetazo", "ataque_patada"],
		"1->2->3: encadena al terminar la animación completa de cada golpe (%s)" % [terminadas])
	_check(telegrafias.size() == 3
		and telegrafias[0]["id"] == "ataque_manotazo" and telegrafias[0]["parry"] == true
		and telegrafias[1]["id"] == "ataque_punetazo" and telegrafias[1]["parry"] == true
		and telegrafias[2]["id"] == "ataque_patada" and telegrafias[2]["parry"] == false,
		"1->2->3: telegrafía cada golpe; la patada sin parry (%s)" % [telegrafias])
	_check(str(enemigo.call("ultimo_combo_resultado")) == "completado"
		and str(enemigo.call("ultimo_combo_motivo")) == "completado",
		"1->2->3: termina completado")
	_check(not cerebro.coordinacion.tiene_reserva() and cerebro.pila.vacia(),
		"1->2->3: suelta token y vacía la pila")
	# max_consecutivos=1 del combo completo: no se puede volver a elegir ya.
	var perfil123 := _perfil_por_clave("1>2>3")
	var ctx: Dictionary = enemigo.call("_contexto_ataque", 50.0, heroe)
	if perfil123 != null:
		_check(cerebro.selector.calcular_peso(perfil123, ctx) <= 0.0,
			"1->2->3: max_consecutivos=1 impide encadenar dos combos completos seguidos")
	# Con el objetivo bloqueando, el perfil completo no es válido.
	var ctx_bloqueo := _ctx_selector({"distancia": 50.0,
		"objetivo_bloqueando": true})
	if perfil123 != null:
		_check(cerebro.selector.calcular_peso(perfil123, ctx_bloqueo) <= 0.0,
			"1->2->3: con el objetivo bloqueando no se inicia el combo completo")


func _probar_corte_condicion() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	_check(_iniciar_combo("1>2>3"), "corte condición: arranca el combo completo")
	await physics_frame
	heroe.estados.forzar("roll")   # objetivo rodando: corta la continuación
	var r := await _esperar_fin_combo(enemigo, 10.0)
	_check(r.secuencia == [1],
		"corte condición: solo sale el golpe 1 (%s)" % [r.secuencia])
	_check(not bool(enemigo.call("combo_en_curso"))
		and str(enemigo.call("ultimo_combo_resultado")) == "cortado",
		"corte condición: el plan se cierra como cortado")
	_check(cerebro.pila.vacia() and not cerebro.coordinacion.tiene_reserva(),
		"corte condición: pila vacía y token liberado")
	heroe.estados.forzar("")


func _probar_corte_rango() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	_check(_iniciar_combo("1>2"), "corte rango: arranca 1->2")
	heroe.global_position = Vector2(600, 420 + 250)   # fuera del radio de ataque_punetazo
	var r := await _esperar_fin_combo(enemigo)
	_check(r.secuencia == [1],
		"corte rango: no encadena si el objetivo sale de rango (%s)" % [r.secuencia])
	_check(str(enemigo.call("ultimo_combo_resultado")) == "cortado"
		and not cerebro.coordinacion.tiene_reserva(),
		"corte rango: plan cortado y token liberado")


func _probar_corte_stamina() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	_check(_iniciar_combo("1>2"), "corte stamina: arranca 1->2")
	var minimo_original := combate_ia.stamina_minima_ataque
	combate_ia.stamina_minima_ataque = 50.0
	enemigo.estadisticas.stamina = 5.0
	enemigo.estadisticas.set("_sin_stamina", 0.0)
	var r := await _esperar_fin_combo(enemigo)
	combate_ia.stamina_minima_ataque = minimo_original
	enemigo.estadisticas.stamina = enemigo.stamina_max
	_check(r.secuencia == [1],
		"corte stamina: sin stamina para el siguiente golpe solo sale 1 (%s)" % [r.secuencia])
	_check(str(enemigo.call("ultimo_combo_resultado")) == "cortado"
		and not cerebro.coordinacion.tiene_reserva(),
		"corte stamina: plan cortado y token liberado")


func _probar_corte_dano() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	_check(_iniciar_combo("1>2"), "corte daño: arranca 1->2")
	await _esperar(0.12)
	enemigo.call("recibir_golpe", 5.0, heroe)
	_check(not bool(enemigo.call("combo_en_curso")),
		"corte daño: el plan se corta al recibir daño")
	_check(cerebro.pila.vacia() and not cerebro.coordinacion.tiene_reserva(),
		"corte daño: pila vacía y token liberado")
	_check(str(enemigo.call("ultimo_combo_resultado")) == "cortado"
		and str(enemigo.call("ultimo_combo_motivo")) == "dano",
		"corte daño: motivo dano (%s/%s)" % [
			enemigo.call("ultimo_combo_resultado"), enemigo.call("ultimo_combo_motivo")])
	_check(enemigo.estados.accion == "hurt", "corte daño: reacciona con hurt")
	await _esperar(1.6)
	_check(enemigo.estados.accion != "attack"
		and not bool(enemigo.call("combo_en_curso")),
		"corte daño: no continúa el combo tras el aturdimiento/hurt")


func _probar_corte_aturdir() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	_check(_iniciar_combo("1>2"), "corte aturdir: arranca 1->2")
	await _esperar(0.1)
	enemigo.aturdir(0.8)
	_check(not bool(enemigo.call("combo_en_curso"))
		and cerebro.pila.vacia() and not cerebro.coordinacion.tiene_reserva(),
		"corte aturdir: plan cerrado, pila vacía y token liberado")
	_check(str(enemigo.call("ultimo_combo_motivo")) == "aturdir",
		"corte aturdir: motivo aturdir")


func _probar_token_grupo() -> void:
	_reset_escenario()
	var segundo: Node2D = load("res://scenes/warrok.tscn").instantiate()
	segundo.set("estatico", true)
	segundo.set("sparring", false)
	segundo.set("atacar", false)
	segundo.global_position = Vector2(570, 470)
	mundo.add_child(segundo)
	for i in 5:
		await process_frame
	var cerebro2: CerebroIA = segundo.get("cerebro")
	segundo.set("estatico", true)
	segundo.set("sparring", false)
	segundo.set("atacar", false)
	segundo.set("_cooldown", 0.0)
	segundo.set("_retardo_ataque", -1.0)
	segundo.estados.forzar("")
	segundo.combate.reiniciar()
	segundo.vida = segundo.vida_max
	segundo.estadisticas.stamina = segundo.stamina_max
	segundo.movimiento.encarar(segundo.movimiento.angulo_hacia(heroe.global_position))
	cerebro2.modos.cambiar(MaquinaModosIA.COMBATE)
	cerebro2.percepcion.visto = true
	cerebro2.percepcion.objetivo = heroe
	cerebro2.percepcion.consciencia = 1.0
	cerebro2.memoria.objetivo = heroe
	cerebro2.memoria.recordar(heroe.global_position)
	_cocer_percepcion()
	await physics_frame
	await physics_frame

	var max_orig := combate_ia.max_atacantes
	var tiempo_orig := combate_ia.tiempo_token
	var grupo_orig := combate_ia.grupo_activo
	combate_ia.grupo_activo = true
	combate_ia.max_atacantes = 1
	combate_ia.tiempo_token = 0.0
	# Delta > INTERVALO_ALIADOS para forzar el refresco de la foto del grupo
	# justo después de configurar el segundo enemigo.
	cerebro.coordinacion.actualizar(0.3, heroe)
	cerebro2.coordinacion.actualizar(0.3, heroe)
	_check(cerebro.coordinacion.numero_grupo() == 2
		and cerebro2.coordinacion.numero_grupo() == 2,
		"token combo: los dos enemigos se ven en el mismo grupo")
	var portador: Node2D = enemigo
	var portador_cerebro: CerebroIA = cerebro
	var otro_nodo: Node2D = segundo
	var otro_cerebro: CerebroIA = cerebro2
	if cerebro2.coordinacion.tiene_token() \
			and not cerebro.coordinacion.tiene_token():
		portador = segundo
		portador_cerebro = cerebro2
		otro_nodo = enemigo
		otro_cerebro = cerebro
	_check(portador_cerebro.coordinacion.tiene_token()
		and not otro_cerebro.coordinacion.tiene_token(),
		"token combo: con cupo 1 solo uno empieza con token")

	var pesos := _forzar_perfil("1>2")
	var dist := portador.global_position.distance_to(heroe.global_position)
	var ok: bool = portador.call("_lanzar_ataque", dist, heroe)
	_restaurar_pesos(pesos)
	_check(ok and bool(portador.call("combo_en_curso")),
		"token combo: el portador arranca el combo")
	_check(portador_cerebro.coordinacion.tiene_reserva()
		and CoordinacionGrupoIA.reservas_activas() > 0,
		"token combo: el token queda reservado mientras dura el combo")
	await _esperar(0.2)
	otro_cerebro.coordinacion.actualizar(0.05, heroe)
	_check(not otro_cerebro.coordinacion.tiene_token(),
		"token combo: el otro enemigo no recibe token durante el combo")
	var ctx_otro: Dictionary = otro_nodo.call("_contexto_ataque", dist, heroe)
	_check(int(ctx_otro.get("tokens_libres", 1)) == 0,
		"token combo: su contexto no tiene tokens libres")
	otro_nodo.estados.forzar("")
	otro_nodo.combate.reiniciar()
	otro_nodo.set("_cooldown", 0.0)
	var lanzado_otro: bool = otro_nodo.call("_lanzar_ataque", dist, heroe)
	_check(not lanzado_otro and otro_nodo.estados.accion != "attack",
		"token combo: el otro no puede iniciar ataque mientras hay reserva")
	var r := await _esperar_fin_combo(portador)
	_check(r.secuencia == [1, 2],
		"token combo: el combo del portador se completa pese a la espera")
	_check(not portador_cerebro.coordinacion.tiene_reserva()
		and CoordinacionGrupoIA.reservas_activas() == 0,
		"token combo: la reserva se libera al terminar el combo")
	combate_ia.max_atacantes = max_orig
	combate_ia.tiempo_token = tiempo_orig
	combate_ia.grupo_activo = grupo_orig
	segundo.queue_free()
	await process_frame
	CoordinacionGrupoIA.limpiar_reservas()


func _probar_corte_muerte() -> void:
	_reset_escenario()
	await physics_frame
	await physics_frame
	_check(_iniciar_combo("1>2>3"), "corte muerte: arranca el combo completo")
	await _esperar(0.12)
	enemigo.call("recibir_golpe", 999.0, heroe)
	_check(not bool(enemigo.call("combo_en_curso"))
		and cerebro.pila.vacia() and not cerebro.coordinacion.tiene_reserva(),
		"corte muerte: plan cerrado, pila vacía y token liberado")
	_check(str(enemigo.call("ultimo_combo_resultado")) == "cortado"
		and str(enemigo.call("ultimo_combo_motivo")) == "muerte",
		"corte muerte: motivo muerte")


# --------------------------------------------------------- Utilidades ----

func _perfil_por_clave(clave: String) -> PerfilAtaqueIA:
	if combate_ia == null:
		return null
	for perfil in combate_ia.perfiles:
		if perfil.clave() == clave:
			return perfil
	return null


func _ctx_selector(overrides := {}) -> Dictionary:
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


func _esperar(segundos: float) -> void:
	var t := 0.0
	while t < segundos:
		await physics_frame
		t += 1.0 / 60.0


func _finalizar() -> void:
	print("ia_combos_enemigos: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
