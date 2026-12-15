extends SceneTree
## Fase IA 8.3, paso 3 (ventanas de parry): con el parry real del héroe,
## pulsado en distintos momentos de cada golpe de Warrok,
##  - acierta dentro de la ventana (anula el golpe y aturde a Warrok) y falla
##    fuera (el héroe recibe el golpe);
##  - cada ventana dura al menos 0,12 s y termina en el impacto;
##  - el cuerpo del enemigo no cambia de color durante la ventana (sin tinte);
##  - la patada no se para nunca.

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
	heroe = mundo.get_node("Artzai")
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
		for caso in casos:
			var acierta: bool = await _parry_en(indice, caso[0])
			_check(acierta == caso[1], "'%s': parry a %.3f s %s" % [
				def.id, caso[0], "acierta" if caso[1] else "falla"])
		await _comprobar_sin_tinte(indice)

	# Patada: sin parry.
	var patada: DefinicionAtaque = warrok.combate.ataque_por_indice(3)
	var imp3: float = warrok.combate.tiempo_impacto(patada)
	_check(not await _parry_en(3, imp3 - 0.06), "la patada no se para aunque se pulse a tiempo")
	await _comprobar_sin_tinte(3)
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


## El cuerpo del atacante mantiene su tinte rojizo base durante todo el golpe:
## no hay señal azul de ventana de parry.
func _comprobar_sin_tinte(indice: int) -> void:
	await _preparar()
	var cuerpo: Sprite2D = warrok.animacion.cuerpo
	var base: Color = cuerpo.modulate
	warrok.combate.empezar_ataque(indice)
	var tenido := false
	while warrok.estados.accion == "attack":
		await physics_frame
		if not cuerpo.modulate.is_equal_approx(base):
			tenido = true
	_check(not tenido, "el golpe %d no tiñe el cuerpo de azul" % indice)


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
