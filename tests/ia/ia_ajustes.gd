extends SceneTree
## Capas de `AjustesEnemigo`: **instancia > ficha > default**.
##
## Un enemigo nuevo se define con su bloque de ajustes en la ficha de IA; cada
## instancia de escena puede sobrescribir cualquier campo por separado. También
## se comprueba que los ajustes alimentan la ventana de parry por defecto de sus
## ataques y el veto `parryable` del arquetipo.

const FICHA_IA_WARROK := "res://definiciones/ia/enemy/strong_slow_lv2.tres"
const FICHA_WARROK := "res://definiciones/warrok.tres"
const ESCENA := "res://scenes/warrok.tscn"

var fallos := 0
var ajustes_warrok: AjustesEnemigo


func _initialize() -> void:
	var ia_warrok: DefinicionIA = load(FICHA_IA_WARROK)
	ajustes_warrok = ia_warrok.ajustes
	_probar_ficha()
	var base := await _instancia(load(FICHA_WARROK) as DefinicionPersonaje, 0.0, 0.0)
	var propia := await _instancia(load(FICHA_WARROK) as DefinicionPersonaje,
		1.5, 5.0, 90.0)
	_probar_capas(base, propia)
	await _probar_parry_defecto()
	await _probar_veto(base)
	base.queue_free()
	propia.queue_free()
	await process_frame

	print("ia_ajustes: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## La ficha de IA de Warrok declara su bloque con los valores del arquetipo.
func _probar_ficha() -> void:
	_check(ajustes_warrok != null, "warrok.tres declara AjustesEnemigo")
	if ajustes_warrok:
		_check(is_equal_approx(ajustes_warrok.escala, 3.0),
			"la ficha de Warrok fija escala 3.0")
		_check(is_equal_approx(ajustes_warrok.distancia_ataque, 120.0)
			and is_equal_approx(ajustes_warrok.distancia_persecucion, 320.0)
			and is_equal_approx(ajustes_warrok.cooldown_ataque, 2.8),
			"la ficha de Warrok fija distancias y cooldown")


## Instancia `scenes/warrok.tscn` con la ficha indicada. `escala`/`radio`/
## `distancia` a 0 no tocan el campo (mandan los ajustes); con valor, la
## instancia lo sobrescribe por código (`sobrescribir`).
func _instancia(ficha: DefinicionPersonaje, escala: float,
		radio: float, distancia := 0.0) -> Enemigo:
	var e := load(ESCENA).instantiate() as Enemigo
	e.definicion = ficha
	e.sparring = true
	e.estatico = true
	if escala > 0.0:
		e.sobrescribir(&"escala_heroe", escala)
	if radio > 0.0:
		e.sobrescribir(&"radio_pies", radio)
	if distancia > 0.0:
		e.sobrescribir(&"distancia_ataque", distancia)
	root.add_child(e)
	await process_frame
	return e


## La ficha rellena los campos que la instancia dejó en su default; el override
## de la escena gana; dos instancias del mismo enemigo pueden diferir.
func _probar_capas(base: Enemigo, propia: Enemigo) -> void:
	_check(is_equal_approx(float(base.get("escala_heroe")), 3.0),
		"sin override, la instancia toma la escala de la ficha (3.0)")
	_check(is_equal_approx(float(base.get("distancia_ataque")), 120.0)
		and is_equal_approx(float(base.get("distancia_persecucion")), 320.0),
		"sin override, toma las distancias de la ficha")
	_check(is_equal_approx(float(base.get("cooldown_ataque")), 2.8),
		"sin override, toma el cooldown de la ficha")

	_check(is_equal_approx(float(propia.get("escala_heroe")), 1.5),
		"la escala de la instancia gana sobre la ficha (1.5)")
	_check(is_equal_approx(float(propia.get("distancia_ataque")), 90.0),
		"la distancia de la instancia gana sobre la ficha (90)")
	_check(is_equal_approx(float(propia.get("cooldown_ataque")), 2.8),
		"los campos sin override siguen viniendo de la ficha")

	# La huella de los pies respeta radio × escala de cada instancia.
	var pies_base := base.get_node_or_null("Pies") as CollisionShape2D
	var pies_propia := propia.get_node_or_null("Pies") as CollisionShape2D
	_check(pies_base != null and pies_base.shape is CapsuleShape2D
		and is_equal_approx(float(pies_base.shape.height), 2.0 * 9.0 * 3.0),
		"los pies de la instancia base miden radio 9 × escala 3")
	_check(pies_propia != null and pies_propia.shape is CapsuleShape2D
		and is_equal_approx(float(pies_propia.shape.height), 2.0 * 5.0 * 1.5),
		"los pies del override miden radio 5 × escala 1.5")

	# Dos instancias del mismo enemigo no comparten valores.
	_check(not is_equal_approx(float(base.get("escala_heroe")),
			float(propia.get("escala_heroe"))),
		"dos instancias del mismo enemigo pueden tener escalas distintas")


## `AjustesEnemigo.parry_inicio/duracion` son el defecto de los golpes que no
## declaran el suyo. Se prueba con una ficha clonada y un ataque sin ventana.
func _probar_parry_defecto() -> void:
	var ficha := _ficha_con_ajustes(0.3, 0.1, true)
	var e := await _instancia(ficha, 0.0, 0.0)
	_check(e.ventana_parry_defecto().is_equal_approx(Vector2(0.3, 0.1)),
		"la instancia hereda la ventana de parry de la ficha")
	var ataque := DefinicionAtaque.new()
	ataque.anticipacion = 0.5
	ataque.activo = 0.1
	_check(e.combate.ventana_parry(ataque).is_equal_approx(Vector2(0.3, 0.4)),
		"el ataque sin ventana propia usa el defecto del arquetipo")

	# Regla de defensa con el atacante real: pulsación en tiempo del ataque.
	e.estados.forzar("parry")
	e.defensa.t_parry = 0.15   # pulsación en 0.35, dentro de [0.3, 0.4]
	_check(e.defensa.en_ventana_parry(ataque, e),
		"el parry dentro de la ventana del arquetipo cuenta")
	e.defensa.t_parry = 0.05   # pulsación en 0.45, después de la ventana
	_check(not e.defensa.en_ventana_parry(ataque, e),
		"el parry después de la ventana del arquetipo no cuenta")
	e.defensa.t_parry = 0.25   # pulsación en 0.25, antes de la ventana
	_check(not e.defensa.en_ventana_parry(ataque, e),
		"el parry antes de la ventana del arquetipo no cuenta")

	# Un ataque con su propia ventana no hereda el defecto.
	var propio := DefinicionAtaque.new()
	propio.anticipacion = 0.5
	propio.parry_inicio = 0.45
	propio.parry_duracion = 0.05
	_check(e.combate.ventana_parry(propio).is_equal_approx(Vector2(0.45, 0.5)),
		"la ventana del ataque manda sobre el defecto del arquetipo")

	# Override de la instancia sobre el defecto de la ficha.
	e.queue_free()
	await process_frame
	var ficha2 := _ficha_con_ajustes(0.3, 0.1, true)
	var override := load(ESCENA).instantiate() as Enemigo
	override.definicion = ficha2
	override.sparring = true
	override.sobrescribir(&"parry_inicio", 0.4)
	override.sobrescribir(&"parry_duracion", 0.05)
	root.add_child(override)
	await process_frame
	_check(override.ventana_parry_defecto().is_equal_approx(Vector2(0.4, 0.05)),
		"la ventana de parry de la instancia gana sobre la ficha")
	override.queue_free()
	await process_frame


## `AjustesEnemigo.parryable = false` veta el parry de todos los golpes del
## arquetipo aunque el ataque diga `parryable = true`.
func _probar_veto(base: Enemigo) -> void:
	var ataque := DefinicionAtaque.new()
	ataque.anticipacion = 0.5
	ataque.activo = 0.1
	ataque.ventana_parry = 0.1
	_check(base.combate.parryable(ataque),
		"con parryable = true manda el ataque")

	var ficha := _ficha_con_ajustes(0.0, 0.0, false)
	var e := await _instancia(ficha, 0.0, 0.0)
	_check(not e.combate.parryable(ataque),
		"el arquetipo puede vetar el parry")
	e.estados.forzar("parry")
	e.defensa.t_parry = 0.05
	_check(not e.defensa.en_ventana_parry(ataque, e),
		"un enemigo vetado no se puede parar")

	var poder := DefinicionAtaque.new()
	poder.parryable = false
	_check(not base.combate.parryable(poder),
		"un golpe de poder sigue sin poder pararse")
	e.queue_free()
	await process_frame


## Clon aislado de la ficha de Warrok con sus propios ajustes de parry.
func _ficha_con_ajustes(inicio: float, duracion: float,
		parryable: bool) -> DefinicionPersonaje:
	var ficha: DefinicionPersonaje = load(FICHA_WARROK).duplicate(true) as DefinicionPersonaje
	ficha.ia = load(FICHA_IA_WARROK).duplicate(true) as DefinicionIA
	var a := AjustesEnemigo.new()
	a.parry_inicio = inicio
	a.parry_duracion = duracion
	a.parryable = parryable
	ficha.ia.ajustes = a
	return ficha


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
