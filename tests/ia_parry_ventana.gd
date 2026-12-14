extends SceneTree
## Fase IA 8.3, paso 3 (ventanas de parry): con el parry real del héroe,
## pulsado en distintos momentos de cada golpe de Warrok,
##  - acierta dentro de la ventana (anula el golpe y aturde a Warrok) y falla
##    fuera (el héroe recibe el golpe);
##  - cada ventana dura al menos 0,12 s y termina en el impacto;
##  - el tinte azul se enciende `senal_parry_adelanto` antes de la ventana,
##    a tiempo para reaccionar, y nunca antes: quien pulsa 0,2–0,28 s después
##    de verlo acierta;
##  - la patada no se para nunca ni se tiñe.

const FRAME := 1.0 / 60.0

var fallos := 0
var heroe: Node2D
var warrok: Node2D
var estado: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	estado = root.get_node("Estado")
	var mundo := escena.get_node("Mundo")
	heroe = mundo.get_node("Abade")
	warrok = mundo.get_node("Warrok")
	for n in mundo.get_children():
		if n != heroe and n != warrok and n is CharacterBody2D:
			n.set_physics_process(false)
			n.global_position = Vector2(3000, 3000)

	for indice in [1, 2]:
		var def: DefinicionAtaque = warrok.combate.ataque_por_indice(indice)
		var ventana: Vector2 = warrok.combate.ventana_parry(def)
		var impacto: float = warrok.combate.tiempo_impacto(def)
		_check(ventana.y - ventana.x >= 0.12 - 0.001,
			"'%s': la ventana dura %.2f s (>= 0,12)" % [def.id, ventana.y - ventana.x])
		_check(is_equal_approx(ventana.y, impacto),
			"'%s': la ventana termina en el impacto (%.2f s)" % [def.id, impacto])
		# Barrido: muy pronto, justo antes de abrir, al abrir, en medio y al final.
		var casos := [
			[0.10, false], [ventana.x - 2.0 * FRAME, false], [ventana.x + FRAME, true],
			[(ventana.x + ventana.y) * 0.5, true], [ventana.y - 2.0 * FRAME, true]]
		# Jugador que espera al azul y reacciona con 0,2 s (normal) o 0,28 s (lento).
		var azul: float = ventana.x - warrok.combate.adelanto_senal_parry()
		casos.append([azul + 0.2, true])
		casos.append([azul + 0.28, true])
		for caso in casos:
			var acierta: bool = await _parry_en(indice, caso[0])
			_check(acierta == caso[1], "'%s': parry a %.3f s %s" % [
				def.id, caso[0], "acierta" if caso[1] else "falla"])
		await _comprobar_tinte(indice, ventana)

	# Patada: sin parry y sin tinte.
	var patada: DefinicionAtaque = warrok.combate.ataque_por_indice(3)
	var imp3: float = warrok.combate.tiempo_impacto(patada)
	_check(not await _parry_en(3, imp3 - 0.06), "la patada no se para aunque se pulse a tiempo")
	await _preparar()
	var base: Color = warrok.animacion.cuerpo.modulate
	warrok.combate.empezar_ataque(3)
	var tenido := false
	while warrok.estados.accion == "attack":
		await physics_frame
		if not warrok.animacion.cuerpo.modulate.is_equal_approx(base):
			tenido = true
	_check(not tenido, "la patada no tiñe de azul")
	_finalizar()


## Lanza el golpe y pulsa parry cuando el reloj del ataque llega a `momento`.
## Devuelve true si el parry anuló el golpe.
func _parry_en(indice: int, momento: float) -> bool:
	await _preparar()
	var ps0: float = estado.ps
	warrok.combate.empezar_ataque(indice)
	var pulsado := false
	while warrok.estados.accion == "attack" and float(warrok.get("_aturdido")) <= 0.0:
		if not pulsado and warrok.combate.t_ataque >= momento - 0.001:
			pulsado = true
			heroe.defensa.empezar_parry()
		await physics_frame
	await physics_frame
	return float(warrok.get("_aturdido")) > 0.0 and is_equal_approx(estado.ps, ps0)


## El tinte se enciende `adelanto` antes de la ventana y no antes.
func _comprobar_tinte(indice: int, ventana: Vector2) -> void:
	await _preparar()
	var adelanto: float = warrok.combate.adelanto_senal_parry()
	var cuerpo: Sprite2D = warrok.animacion.cuerpo
	var base: Color = cuerpo.modulate
	warrok.combate.empezar_ataque(indice)
	var primero := -1.0
	while warrok.estados.accion == "attack" and warrok.combate.t_ataque < ventana.y:
		await physics_frame
		if primero < 0.0 and not cuerpo.modulate.is_equal_approx(base):
			primero = warrok.combate.t_ataque
	var esperado := ventana.x - adelanto
	_check(primero >= esperado - 0.001 and primero <= esperado + 2.0 * FRAME,
		"el tinte se enciende a %.3f s (%.2f s antes de la ventana, que abre a %.2f)" % [
			primero, adelanto, ventana.x])
	while warrok.estados.accion == "attack":
		await physics_frame


func _preparar() -> void:
	heroe.estados.forzar("")
	heroe.defensa.cancelar_parry()
	heroe.combate.reiniciar()
	heroe.global_position = Vector2(380, 470)
	warrok.global_position = Vector2(380, 420)
	warrok.set("atacar", false)
	warrok.set("estatico", true)
	warrok.set("_aturdido", 0.0)
	warrok.combate.reiniciar()
	warrok.estados.forzar("")
	warrok.animacion.poner("idle")
	warrok.movimiento.encarar(warrok.movimiento.angulo_hacia(heroe.global_position))
	heroe.movimiento.encarar(heroe.movimiento.angulo_hacia(warrok.global_position))
	estado.ps = estado.ps_max
	estado.stamina = estado.stamina_max
	for i in 12:
		await physics_frame


func _finalizar() -> void:
	print("ia_parry_ventana: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
