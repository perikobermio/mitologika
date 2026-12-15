class_name WarrokNeutro
## Apoyo de tests: deja la ficha de Warrok sin lo de la fase IA 8.4 (poise,
## reacciones nuevas, huida, curación, refuerzos e hiperarmadura) y con la
## esquiva tras golpe de antes (0,6), para que los tests de otras mecánicas
## midan solo lo suyo. Modifica los recursos en memoria del proceso del test.


static func aplicar(enemigo: Node) -> void:
	var cerebro = enemigo.get("cerebro")
	if cerebro != null and cerebro.def_combate != null:
		neutralizar(cerebro.def_combate)
		cerebro.recargar_recursos()
	var def: DefinicionPersonaje = enemigo.get("definicion")
	if def != null:
		for combo in def.combos:
			for ataque in combo.ataques:
				ataque.hiperarmadura = false


static func neutralizar(d: DefinicionCombateIA) -> void:
	d.poise = 0.0
	d.reaccion_contraatacar = 0.0
	d.reaccion_bloquear = 0.0
	d.reaccion_retroceder = 0.0
	d.esquivar_tras_golpe = 0.6
	d.huir_salud = 0.0
	d.curar_usos = 0
	d.pedir_refuerzos = false


## Neutraliza la ficha compartida de Warrok (`definiciones/warrok.tres`) antes
## de instanciar: todas las instancias del test la comparten.
static func ficha() -> void:
	var def: DefinicionPersonaje = load("res://definiciones/warrok.tres")
	if def.ia != null and def.ia.combate != null:
		neutralizar(def.ia.combate)
	for combo in def.combos:
		for ataque in combo.ataques:
			ataque.hiperarmadura = false
