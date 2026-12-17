extends SceneTree
## Fase IA 8.4: el sparring revive limpio.
##
## Al morir, el sparring suelta lo que tuviera (pila, reacciones) y, pasado
## `tiempo_revivir`, vuelve con la vida llena, en PATRULLA, sin cooldowns ni
## poise acumulado, con huidas y curaciones recargadas y su sitio como hogar.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D


func _initialize() -> void:
	var mundo := Node2D.new()
	mundo.name = "MundoRevivir"
	root.add_child(mundo)
	heroe = load("res://scenes/artzai.tscn").instantiate()
	heroe.global_position = Vector2(380, 420)
	mundo.add_child(heroe)
	enemigo = load("res://scenes/warrok.tscn").instantiate()
	enemigo.global_position = Vector2(380, 520)
	enemigo.set("sparring", true)
	mundo.add_child(enemigo)
	for i in 6:
		await process_frame
	heroe.set_physics_process(false)
	var c: CerebroIA = enemigo.cerebro
	var d: DefinicionCombateIA = c.def_combate
	d.curar_usos = 2
	d.huidas_max = 1
	c.recargar_recursos()
	# Estado «sucio» de un combate.
	c.modos.cambiar(MaquinaModosIA.COMBATE)
	c.memoria.objetivo = heroe
	c.curas_restantes = 0
	c.huidas_restantes = 0
	c.pila.apilar(IntencionIA.new("prueba", {}))
	enemigo.set("_cooldowns_ataque", {"ataque_manotazo": 5.0})
	enemigo.set("_poise_acumulado", 12.0)
	enemigo.set("_reaccion_pendiente", "contraatacar")
	enemigo.set("_t_caducidad_reaccion", 5.0)

	enemigo.call("recibir_golpe", 9999.0, heroe)
	_check(enemigo.estados.muerto, "el sparring muere")
	_check(c.pila.vacia(), "al morir vacía la pila")
	_check(enemigo.call("reaccion_pendiente") == "", "al morir olvida la reacción")

	var t := 0.0
	var espera: float = enemigo.tiempo_revivir + 0.5
	while t < espera and enemigo.estados.muerto:
		await physics_frame
		t += 1.0 / 60.0
	c = enemigo.cerebro
	_check(not enemigo.estados.muerto, "revive (%.2f s)" % t)
	_check(is_equal_approx(enemigo.vida, enemigo.vida_max), "con la vida llena")
	_check(c.modos.modo == MaquinaModosIA.PATRULLA, "vuelve a patrullar (%s)" % c.modos.modo)
	_check(c.memoria.objetivo == null, "sin objetivo del combate anterior")
	_check((enemigo.get("_cooldowns_ataque") as Dictionary).is_empty(), "sin cooldowns")
	_check(is_zero_approx(float(enemigo.call("poise_acumulado"))), "sin poise acumulado")
	_check(c.curas_restantes == 2 and c.huidas_restantes == 1,
		"huidas y curaciones recargadas (%d, %d)" % [c.huidas_restantes, c.curas_restantes])
	_check(c.hogar.distance_to(enemigo.global_position) < 1.0, "su sitio es el hogar")
	d.curar_usos = 0
	_finalizar()


func _finalizar() -> void:
	print("ia_revivir: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
