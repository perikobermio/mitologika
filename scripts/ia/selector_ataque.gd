class_name SelectorAtaque
extends RefCounted
## Selector de ataque por utilidad (fase IA 8.3, paso 4).
##
## Recibe un contexto de decisión **inmutable** (un `Dictionary` que solo se
## lee) y elige un ataque enemigo:
##  1. Filtros duros: rango (respetando el radio real de la zona), ángulo
##     (respetando el semiángulo real del cono), línea de visión, stamina,
##     cooldown propio y global, `max_consecutivos`, condiciones del perfil,
##     `solo_apertura`, rol y token de grupo.
##  2. Puntuación multiplicativa:
##     `peso_base × curva_distancia × curva_angulo × curva_salud ×
##      curva_salud_objetivo × peso_por_fase`, con un factor de compensación
##     por número de consideraciones.
##  3. Histéresis (+0,05 al último ataque) y penalización por repetir (×0,6).
##  4. Selección ponderada con RNG sembrado (determinista en tests).
##
## No ejecuta acciones, no reserva tokens y no mueve al personaje: solo decide.
## El token de grupo se consulta a través del contexto (`tokens_libres`), que
## `Enemigo` rellena con la `CoordinacionGrupoIA` existente.

## Histéresis añadida al último ataque para no parpadear entre dos casi iguales.
const HISTERESIS := 0.05
## Penalización determinista por repetir el último ataque.
const PENALIZACION_REPETIR := 0.6
## A partir de este número de factores se aplica `producto^(1 - 1/n)`.
const FACTOR_COMPENSACION_DESDE := 3
const EPS := 0.001

var personaje: Personaje
var definicion_personaje: DefinicionPersonaje
var def_combate: DefinicionCombateIA
## Perfiles en el orden de la ficha. `_resueltos` guarda la misma lista con el
## `DefinicionAtaque` resuelto de cada uno.
var perfiles: Array[PerfilAtaqueIA] = []
## Nivel de IA (1..20) con el que se evalúan los perfiles: filtra
## `nivel_minimo`, emboscadas/poder y las cadenas de combo.
var nivel := NivelIA.MAX
var rng := RandomNumberGenerator.new()
## Ajustes de puntuación expuestos para tests/afinado sin tocar la fórmula.
var histeresis := HISTERESIS
var penalizacion_repetir := PENALIZACION_REPETIR
## Últimas puntuaciones evaluadas, ordenadas de mayor a menor (depuración).
var ultimas_puntuaciones: Array[Dictionary] = []

var _resueltos: Array[Dictionary] = []
var _cooldowns := {}
var _consecutivos := {}
var _ultimo_perfil: PerfilAtaqueIA
var _ultimo_clave := ""
var _cooldown_global_restante := 0.0
var _stamina_max := 100.0


## Configura el selector para un personaje real: resuelve los perfiles de la
## ficha de combate contra su `DefinicionPersonaje`. Sin perfiles, el selector
## queda vacío y `Enemigo` conserva la selección legada por pesos.
func configurar(p: Personaje, definicion: DefinicionCombateIA, semilla: int,
		nivel_ia := NivelIA.MAX) -> void:
	personaje = p
	definicion_personaje = p.definicion if p else null
	def_combate = definicion
	nivel = NivelIA.normalizar(nivel_ia)
	_stamina_max = maxf(p.stamina_max, 1.0) if p else 100.0
	perfiles.clear()
	if def_combate and def_combate.perfiles != null:
		for perfil in def_combate.perfiles:
			if perfil is PerfilAtaqueIA:
				perfiles.append(perfil as PerfilAtaqueIA)
	rng.seed = semilla
	_resolver_todos()
	_reiniciar_estado()


## Configuración sin escena para tests de utilidad: los perfiles usan solo sus
## propios rangos/ángulos o los ataques añadidos con `agregar_perfil()`.
func configurar_sin_escena(lista: Array, definicion: DefinicionCombateIA = null,
		semilla := 1, max_stamina := 100.0, nivel_ia := NivelIA.MAX) -> void:
	personaje = null
	definicion_personaje = null
	def_combate = definicion
	nivel = NivelIA.normalizar(nivel_ia)
	_stamina_max = maxf(max_stamina, 1.0)
	perfiles.clear()
	for perfil in lista:
		if perfil is PerfilAtaqueIA:
			perfiles.append(perfil as PerfilAtaqueIA)
	rng.seed = semilla
	_resolver_todos()
	_reiniciar_estado()


## Registra un perfil con su ataque resuelto (útil en tests sin ficha).
func agregar_perfil(perfil: PerfilAtaqueIA, ataque: DefinicionAtaque = null,
		indice := -1) -> void:
	if perfil == null:
		return
	perfiles.append(perfil)
	var indice_base := indice if indice > 0 else perfil.indice
	var secuencia: Array[Dictionary] = [{"ataque": ataque, "indice": indice_base}]
	for extra in _cadena_efectiva(perfil):
		secuencia.append({"ataque": null, "indice": int(extra)})
	_resueltos.append({
		"perfil": perfil,
		"ataque": ataque,
		"indice": indice_base,
		"combo_id": perfil.combo_id,
		"secuencia": secuencia,
		"resuelto": true,
	})


func tiene_perfiles() -> bool:
	return not perfiles.is_empty()


## Cadena de combo que el nivel actual permite encadenar. Por debajo de
## `NivelIA.COMBOS` el perfil con cadena se usa como golpe suelto (solo su
## primer eslabón).
func _cadena_efectiva(perfil: PerfilAtaqueIA) -> Array[int]:
	if perfil == null or not NivelIA.permite(nivel, NivelIA.COMBOS):
		return []
	return perfil.cadena


## Reinicia cooldowns, consecutivos, último ataque y cooldown global.
func reiniciar() -> void:
	_reiniciar_estado()


func _reiniciar_estado() -> void:
	_cooldowns.clear()
	_consecutivos.clear()
	_ultimo_perfil = null
	_ultimo_clave = ""
	_cooldown_global_restante = 0.0
	ultimas_puntuaciones.clear()


## Avanza los relojes propios (cooldowns de perfil y global). La llamada el
## cerebro cada frame de física; los tests pueden llamarlo con delta grande.
func actualizar(delta: float) -> void:
	var d := maxf(delta, 0.0)
	for clave in _cooldowns.keys():
		var restante := float(_cooldowns[clave]) - d
		if restante <= 0.0:
			_cooldowns.erase(clave)
		else:
			_cooldowns[clave] = restante
	_cooldown_global_restante = maxf(_cooldown_global_restante - d, 0.0)


## ¿Hay al menos un ataque válido y con peso > 0 ahora mismo? No consume RNG.
func hay_opciones(ctx: Dictionary) -> bool:
	if _global_bloqueado(ctx):
		return false
	for resuelto in _resueltos:
		if not _valido(resuelto, ctx):
			continue
		if _puntuar(resuelto, ctx) > 0.0:
			return true
	return false


## Elige un perfil por utilidad y devuelve null si ninguno es válido.
func elegir(ctx: Dictionary) -> PerfilAtaqueIA:
	var detalle := elegir_detalle(ctx)
	if detalle.is_empty():
		return null
	return detalle["perfil"] as PerfilAtaqueIA


## Elige un perfil y devuelve el detalle resuelto para ejecutar el ataque:
## `{perfil, ataque, indice, combo_id, clave, peso}`. Vacío si no hay opciones.
func elegir_detalle(ctx: Dictionary) -> Dictionary:
	ultimas_puntuaciones.clear()
	var candidatos: Array[Dictionary] = []
	var total := 0.0
	if not _global_bloqueado(ctx):
		for resuelto in _resueltos:
			var perfil: PerfilAtaqueIA = resuelto["perfil"]
			if not _valido(resuelto, ctx):
				continue
			var peso := _puntuar(resuelto, ctx)
			if peso <= 0.0:
				continue
			var ataque: DefinicionAtaque = resuelto.get("ataque")
			ultimas_puntuaciones.append({
				"clave": perfil.clave(),
				"ataque_id": ataque.id if ataque != null else perfil.ataque_id,
				"peso": peso,
			})
			candidatos.append({"resuelto": resuelto, "peso": peso})
			total += peso
	ultimas_puntuaciones.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["peso"]) > float(b["peso"]))
	if candidatos.is_empty() or total <= 0.0:
		return {}
	var elegido: Dictionary = candidatos[candidatos.size() - 1]
	if candidatos.size() > 1:
		var r := rng.randf() * total
		for candidato in candidatos:
			r -= float(candidato["peso"])
			if r <= 0.0:
				elegido = candidato
				break
	var resuelto: Dictionary = elegido["resuelto"]
	var perfil_elegido: PerfilAtaqueIA = resuelto["perfil"]
	return {
		"perfil": perfil_elegido,
		"ataque": resuelto.get("ataque"),
		"indice": int(resuelto.get("indice", perfil_elegido.indice)),
		"combo_id": String(resuelto.get("combo_id", perfil_elegido.combo_id)),
		"secuencia": resuelto.get("secuencia", []),
		"clave": perfil_elegido.clave(),
		"peso": float(elegido["peso"]),
	}


## Peso actual de un perfil para el contexto dado (0 si no pasa los filtros).
func calcular_peso(perfil: PerfilAtaqueIA, ctx: Dictionary) -> float:
	for resuelto in _resueltos:
		if resuelto["perfil"] == perfil:
			if not _valido(resuelto, ctx):
				return 0.0
			return _puntuar(resuelto, ctx)
	return 0.0


## Registra que un perfil se ha usado: cooldown propio, consecutivos, último y
## cooldown global. Lo llama `Enemigo` solo cuando el ataque arranca de verdad.
func registrar_uso(perfil: PerfilAtaqueIA, ataque_def: DefinicionAtaque = null) -> void:
	if perfil == null:
		return
	var clave := perfil.clave()
	for otra in _consecutivos.keys():
		if otra != clave:
			_consecutivos[otra] = 0
	_consecutivos[clave] = int(_consecutivos.get(clave, 0)) + 1
	var cd := _cooldown_perfil(perfil, ataque_def)
	if cd > 0.0:
		_cooldowns[clave] = cd
	else:
		_cooldowns.erase(clave)
	_ultimo_perfil = perfil
	_ultimo_clave = clave
	if def_combate:
		_cooldown_global_restante = maxf(def_combate.cooldown_global, 0.0)


## Renueva el cooldown propio del perfil y el global al terminar un combo
## completo (o cortado). Así el cooldown de la ficha se aplica al conjunto del
## combo y no se gasta mientras sus golpes se encadenan.
func renovar_cooldowns_tras_uso(perfil: PerfilAtaqueIA,
		ataque_def: DefinicionAtaque = null) -> void:
	if perfil == null:
		return
	var clave := perfil.clave()
	var cd := _cooldown_perfil(perfil, ataque_def)
	if cd > 0.0:
		_cooldowns[clave] = cd
	if def_combate:
		_cooldown_global_restante = maxf(_cooldown_global_restante,
			maxf(def_combate.cooldown_global, 0.0))


## ¿Se cumplen las condiciones booleanas de perfil/continuación con `ctx`?
func cumple_condiciones(condiciones: Dictionary, ctx: Dictionary) -> bool:
	for clave in condiciones.keys():
		var esperado := bool(condiciones[clave])
		var actual := bool(ctx.get(String(clave), false))
		if actual != esperado:
			return false
	return true


## Comprobación de continuación de combo para un ataque concreto: usa el
## alcance y semiángulo reales de su zona, exige línea de visión, stamina
## suficiente y las condiciones dadas. No re-puntúa ni toca cooldowns (son del
## perfil/plan que ya está comprometido).
func puede_ejecutar_ataque(ataque: DefinicionAtaque, ctx: Dictionary,
		condiciones: Dictionary = {}) -> bool:
	if ataque == null:
		return false
	var dist := maxf(float(ctx.get("distancia", 0.0)), 0.0)
	var max_dist := 0.0
	if ataque.zona != null and ataque.zona.radio > 0.0:
		max_dist = ataque.zona.radio
	if max_dist > 0.0 and dist > max_dist + EPS:
		return false
	var ang := absf(wrapf(float(ctx.get("angulo", 0.0)), -PI, PI))
	var max_ang := PI
	if ataque.zona != null and ataque.zona.forma == DefinicionZona.Forma.CONO \
			and ataque.zona.angulo > 0.0:
		max_ang = ataque.zona.angulo
	if ang > max_ang + EPS:
		return false
	if not bool(ctx.get("linea_vision", true)):
		return false
	if not _stamina_suficiente(ataque, ctx):
		return false
	return cumple_condiciones(condiciones, ctx)


func consecutivos_actuales() -> Dictionary:
	return _consecutivos.duplicate()


func cooldowns_actuales() -> Dictionary:
	return _cooldowns.duplicate()


func cooldown_global_restante() -> float:
	return _cooldown_global_restante


func ultimo_perfil() -> PerfilAtaqueIA:
	return _ultimo_perfil


# ------------------------------------------------------- Resolución ----

func _resolver_todos() -> void:
	_resueltos.clear()
	for perfil in perfiles:
		_resueltos.append(_resolver_perfil(perfil))


func _resolver_perfil(perfil: PerfilAtaqueIA) -> Dictionary:
	var base := {
		"perfil": perfil,
		"ataque": null,
		"indice": perfil.indice,
		"combo_id": perfil.combo_id,
		"secuencia": [],
		"resuelto": false,
	}
	if definicion_personaje == null:
		var secuencia_vacia: Array[Dictionary] = [
			{"ataque": null, "indice": perfil.indice}]
		for extra in _cadena_efectiva(perfil):
			secuencia_vacia.append({"ataque": null, "indice": int(extra)})
		base["secuencia"] = secuencia_vacia
		base["resuelto"] = true
		return base
	var combo: DefinicionCombo = null
	if perfil.combo_id != "":
		combo = definicion_personaje.combo_por_id(perfil.combo_id)
		if combo == null:
			return base
	else:
		combo = definicion_personaje.combo_por_defecto()
	if combo != null and combo.total() > 0:
		var indice := perfil.indice
		var ataque: DefinicionAtaque = null
		if perfil.ataque_id != "":
			for i in range(1, combo.total() + 1):
				var candidato := combo.ataque(i)
				if candidato != null and candidato.id == perfil.ataque_id:
					ataque = candidato
					indice = i
					break
			if ataque == null and combo.ataque_corto != null \
					and combo.ataque_corto.id == perfil.ataque_id:
				ataque = combo.ataque_corto
			if ataque == null:
				return base
		else:
			ataque = combo.ataque(indice)
			if ataque == null:
				return base
		var secuencia := _resolver_cadena(perfil, ataque, indice, combo)
		if secuencia.is_empty():
			return base
		base["ataque"] = ataque
		base["indice"] = indice
		base["combo_id"] = combo.id
		base["secuencia"] = secuencia
		base["resuelto"] = true
		return base
	if perfil.combo_id != "":
		return base
	if perfil.ataque_id != "":
		for i in range(1, definicion_personaje.total_combo() + 1):
			var candidato := definicion_personaje.ataque(i)
			if candidato != null and candidato.id == perfil.ataque_id:
				var secuencia := _resolver_cadena(perfil, candidato, i, null)
				if secuencia.is_empty():
					return base
				base["ataque"] = candidato
				base["indice"] = i
				base["secuencia"] = secuencia
				base["resuelto"] = true
				return base
		return base
	var ataque := definicion_personaje.ataque(perfil.indice)
	if ataque == null:
		return base
	var secuencia := _resolver_cadena(perfil, ataque, perfil.indice, null)
	if secuencia.is_empty():
		return base
	base["ataque"] = ataque
	base["secuencia"] = secuencia
	base["resuelto"] = true
	return base


## Resuelve el primer eslabón y los índices de `perfil.cadena` en orden.
## Devuelve [] si algún eslabón no existe en el combo/definición.
func _resolver_cadena(perfil: PerfilAtaqueIA, primero: DefinicionAtaque,
		indice: int, combo: DefinicionCombo) -> Array[Dictionary]:
	var secuencia: Array[Dictionary] = [
		{"ataque": primero, "indice": indice}]
	for extra in _cadena_efectiva(perfil):
		var indice_extra := int(extra)
		var siguiente: DefinicionAtaque = null
		if combo != null:
			siguiente = combo.ataque(indice_extra)
		elif definicion_personaje != null:
			siguiente = definicion_personaje.ataque(indice_extra)
		if siguiente == null:
			return []
		secuencia.append({"ataque": siguiente, "indice": indice_extra})
	return secuencia


# --------------------------------------------------------- Filtros ----

func _valido(resuelto: Dictionary, ctx: Dictionary) -> bool:
	var perfil: PerfilAtaqueIA = resuelto["perfil"]
	if perfil == null or not bool(resuelto.get("resuelto", false)):
		return false
	if perfil.peso_base <= 0.0:
		return false
	var ataque: DefinicionAtaque = resuelto.get("ataque")
	var dist := maxf(float(ctx.get("distancia", 0.0)), 0.0)
	if dist + EPS < perfil.rango_min:
		return false
	var max_dist := _max_distancia(perfil, ataque)
	if max_dist <= 0.0 or dist > max_dist + EPS:
		return false
	var ang := absf(wrapf(float(ctx.get("angulo", 0.0)), -PI, PI))
	var max_ang := _max_angulo(perfil, ataque)
	if perfil.angulo_max < 0.0 or ang > max_ang + EPS:
		return false
	if (perfil.requiere_linea_vision or perfil.es_proyectil) \
			and not bool(ctx.get("linea_vision", true)):
		return false
	if not _stamina_suficiente(ataque, ctx):
		return false
	if _en_cooldown(perfil, ataque, ctx):
		return false
	if _global_bloqueado(ctx):
		return false
	if perfil.max_consecutivos == 0:
		return false
	if perfil.max_consecutivos > 0 \
			and _consecutivos_efectivos(perfil, ctx) >= perfil.max_consecutivos:
		return false
	if not cumple_condiciones(perfil.condiciones, ctx):
		return false
	if perfil.solo_apertura and not bool(ctx.get("apertura", false)):
		return false
	if perfil.rol_requerido != "" \
			and String(ctx.get("rol", "atacante")) != perfil.rol_requerido:
		return false
	if perfil.coste_token > 0 \
			and int(ctx.get("tokens_libres", 1)) < perfil.coste_token:
		return false
	if not _perfil_por_nivel(perfil, ctx):
		return false
	return true


## Filtros dependientes del nivel de IA: `nivel_minimo` explícito del perfil,
## emboscada (nivel 13+ y objetivo de espaldas o apertura) y ataque de poder
## (nivel 8+).
func _perfil_por_nivel(perfil: PerfilAtaqueIA, ctx: Dictionary) -> bool:
	var n := NivelIA.normalizar(nivel)
	if maxi(perfil.nivel_minimo, NivelIA.MIN) > n:
		return false
	if perfil.es_emboscada:
		if not NivelIA.permite(n, NivelIA.EMBOSCADA):
			return false
		if not (bool(ctx.get("objetivo_de_espaldas", false)) \
				or bool(ctx.get("apertura", false))):
			return false
	if perfil.es_poder and not NivelIA.permite(n, NivelIA.ATAQUE_PODER):
		return false
	return true


func _max_distancia(perfil: PerfilAtaqueIA, ataque: DefinicionAtaque) -> float:
	var maximo := perfil.rango_max
	if ataque != null and ataque.zona != null and ataque.zona.radio > 0.0:
		if maximo > 0.0:
			maximo = minf(maximo, ataque.zona.radio)
		else:
			maximo = ataque.zona.radio
	return maximo


func _max_angulo(perfil: PerfilAtaqueIA, ataque: DefinicionAtaque) -> float:
	var maximo := deg_to_rad(maxf(perfil.angulo_max, 0.0))
	if ataque != null and ataque.zona != null \
			and ataque.zona.forma == DefinicionZona.Forma.CONO \
			and ataque.zona.angulo > 0.0:
		if maximo > 0.0:
			maximo = minf(maximo, ataque.zona.angulo)
		else:
			maximo = ataque.zona.angulo
	return maximo


func _stamina_actual(ctx: Dictionary) -> float:
	if ctx.has("stamina_actual"):
		return float(ctx["stamina_actual"])
	if ctx.has("stamina_propia"):
		var maxima := maxf(float(ctx.get("stamina_max", _stamina_max)), 1.0)
		return clampf(float(ctx["stamina_propia"]), 0.0, 1.0) * maxima
	return INF


func _stamina_suficiente(ataque: DefinicionAtaque, ctx: Dictionary) -> bool:
	var actual := _stamina_actual(ctx)
	if is_inf(actual):
		return true
	if def_combate != null and def_combate.stamina_minima_ataque > 0.0 \
			and actual + EPS < def_combate.stamina_minima_ataque:
		return false
	if ataque != null and ataque.coste_stamina > 0.0 \
			and actual + EPS < ataque.coste_stamina:
		return false
	return true


func _en_cooldown(perfil: PerfilAtaqueIA, ataque: DefinicionAtaque,
		ctx: Dictionary) -> bool:
	var clave := perfil.clave()
	if float(_cooldowns.get(clave, 0.0)) > 0.0:
		return true
	var mapa = ctx.get("cooldowns")
	if mapa is Dictionary:
		var claves: Array[String] = [clave]
		if perfil.ataque_id != "":
			claves.append(perfil.ataque_id)
		if ataque != null and ataque.id != "":
			claves.append(ataque.id)
		for k in claves:
			if float(mapa.get(k, 0.0)) > 0.0:
				return true
	return false


func _global_bloqueado(ctx: Dictionary) -> bool:
	if _cooldown_global_restante > 0.0:
		return true
	return float(ctx.get("cooldown_global", 0.0)) > 0.0


func _consecutivos_efectivos(perfil: PerfilAtaqueIA, ctx: Dictionary) -> int:
	var clave := perfil.clave()
	var mapa = ctx.get("consecutivos")
	if mapa is Dictionary:
		if mapa.has(clave):
			return int(mapa[clave])
		if perfil.ataque_id != "" and mapa.has(perfil.ataque_id):
			return int(mapa[perfil.ataque_id])
	return int(_consecutivos.get(clave, 0))


# -------------------------------------------------------- Puntuación ----

func _puntuar(resuelto: Dictionary, ctx: Dictionary) -> float:
	var perfil: PerfilAtaqueIA = resuelto["perfil"]
	var ataque: DefinicionAtaque = resuelto.get("ataque")
	var dist := maxf(float(ctx.get("distancia", 0.0)), 0.0)
	var max_dist := _max_distancia(perfil, ataque)
	var x_dist := 1.0
	var recorrido := max_dist - perfil.rango_min
	if recorrido > EPS:
		x_dist = 1.0 - clampf((dist - perfil.rango_min) / recorrido, 0.0, 1.0)
	var ang := absf(wrapf(float(ctx.get("angulo", 0.0)), -PI, PI))
	var max_ang := _max_angulo(perfil, ataque)
	var x_ang := 1.0
	if max_ang > EPS:
		x_ang = 1.0 - clampf(ang / max_ang, 0.0, 1.0)
	var salud_propia := clampf(float(ctx.get("salud_propia", 1.0)), 0.0, 1.0)
	var salud_objetivo := clampf(float(ctx.get("salud_objetivo", 1.0)), 0.0, 1.0)
	var factores: Array[float] = [
		_evaluar(perfil.curva_distancia, x_dist, true),
		_evaluar(perfil.curva_angulo, x_ang, true),
		_evaluar(perfil.curva_salud, salud_propia, false),
		_evaluar(perfil.curva_salud_objetivo, salud_objetivo, false),
	]
	var peso := maxf(perfil.peso_base, 0.0)
	for factor in factores:
		peso *= clampf(factor, 0.0, 1.0)
	if peso <= 0.0:
		return 0.0
	if factores.size() >= FACTOR_COMPENSACION_DESDE:
		peso = pow(peso, 1.0 - 1.0 / float(factores.size()))
	peso *= _multiplicador_fase(perfil, ctx)
	if peso <= 0.0:
		return 0.0
	if _es_ultimo(perfil, ctx):
		peso *= penalizacion_repetir
		if histeresis > 0.0:
			peso += histeresis
	return maxf(peso, 0.0)


func _evaluar(curva: CurvaRespuesta, x: float, lineal_por_defecto: bool) -> float:
	if curva != null:
		return clampf(curva.evaluar(x), 0.0, 1.0)
	return clampf(x, 0.0, 1.0) if lineal_por_defecto else 1.0


func _multiplicador_fase(perfil: PerfilAtaqueIA, ctx: Dictionary) -> float:
	if perfil.peso_por_fase.is_empty():
		return 1.0
	var fase := maxi(int(ctx.get("fase", 1)), 1)
	var indice := fase - 1
	if indice >= 0 and indice < perfil.peso_por_fase.size():
		return maxf(float(perfil.peso_por_fase[indice]), 0.0)
	return 1.0


func _es_ultimo(perfil: PerfilAtaqueIA, ctx: Dictionary) -> bool:
	if _ultimo_perfil != null and _ultimo_perfil == perfil:
		return true
	var clave := perfil.clave()
	if _ultimo_clave != "" and _ultimo_clave == clave:
		return true
	var ultimo = ctx.get("ultimo")
	if ultimo is PerfilAtaqueIA and ultimo == perfil:
		return true
	return ultimo is String and String(ultimo) == clave


func _cooldown_perfil(perfil: PerfilAtaqueIA,
		ataque_def: DefinicionAtaque) -> float:
	var base := maxf(perfil.cooldown, 0.0)
	if base <= 0.0:
		if ataque_def != null and ataque_def.cooldown > 0.0:
			return ataque_def.cooldown
		return 0.0
	var aleatorio := maxf(perfil.cooldown_aleatorio, 0.0)
	if aleatorio <= 0.0:
		return base
	return maxf(rng.randf_range(base - aleatorio, base + aleatorio), 0.0)
