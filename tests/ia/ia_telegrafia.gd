extends SceneTree
## Fase IA 8.3, paso 2 (telegrafía):
##  - al empezar la carga, Warrok emite `telegrafia` y muestra un destello sobre
##    su cabeza real (más alta que la estatura del héroe);
##  - blanco si el golpe admite parry; rojo si no (la patada);
##  - el destello sigue al atacante y desaparece al acabar su duración;
##  - `telegrafia_momento` retrasa el aviso; `telegrafia = false` lo quita;
##  - el héroe no telegrafía;
##  - `aviso_telegrafia()` avisa si la carga es menor que el mínimo (0,35 s;
##    0,6 s en golpes graves) y los golpes de Warrok cumplen.

var fallos := 0
var _avisos: Array = []


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var mundo := escena.get_node("Mundo")
	var heroe: Node2D = mundo.get_node("Artzai")
	var w: Node2D = mundo.get_node("Warrok")
	for n in mundo.get_children():
		if n != heroe and n != w and n is CharacterBody2D:
			n.set_physics_process(false)
			n.global_position = Vector2(3000, 3000)
	heroe.set_physics_process(false)
	heroe.global_position = Vector2(380, 520)
	w.global_position = Vector2(380, 420)
	w.combate.telegrafia.connect(func(def, admite): _avisos.append([def.id, admite, w.combate.t_ataque]))

	# ------------------------------------------------ Golpe con parry ----
	await _atacar(w, 1)
	_check(_avisos.size() == 1 and _avisos[0][1] == true,
		"el zarpazo se anuncia como golpe con parry (%s)" % [_avisos])
	_check(_avisos.size() == 1 and _avisos[0][2] <= 0.05,
		"se anuncia al empezar la carga (t=%.3f)" % (_avisos[0][2] if _avisos.size() else -1.0))
	var d := _destello(mundo)
	_check(d != null, "aparece el destello")
	if d:
		_check(d.color() == DestelloTelegrafia.COLOR_PARRY, "el destello es blanco")
		var alto: float = w.global_position.y - d.global_position.y
		var estatura: float = Personaje.ESTATURA * float(w.get("factor_perspectiva"))
		_check(alto > estatura, "va sobre la cabeza real de Warrok (%.0f px > estatura estándar %.0f)" % [alto, estatura])
		var antes := d.global_position
		w.global_position += Vector2(30, 0)
		await process_frame
		await process_frame
		_check(is_instance_valid(d) and absf(d.global_position.x - antes.x - 30.0) < 1.0,
			"sigue al atacante")
		w.global_position -= Vector2(30, 0)
		await create_timer(0.35).timeout
		_check(not is_instance_valid(d), "desaparece al terminar")
	await _esperar_fin(w)

	# ------------------------------------------------ Golpe sin parry ----
	_avisos.clear()
	await _atacar(w, 3)
	_check(_avisos.size() == 1 and _avisos[0][1] == false,
		"la patada se anuncia como golpe sin parry (%s)" % [_avisos])
	d = _destello(mundo)
	_check(d != null and d.color() == DestelloTelegrafia.COLOR_PELIGRO, "el destello de la patada es rojo")
	await _esperar_fin(w)

	# ------------------------------------------------ Momento y apagado ----
	var def1: DefinicionAtaque = w.combate.ataque_por_indice(1)
	def1.telegrafia_momento = 0.2
	_avisos.clear()
	await _atacar(w, 1)
	_check(_avisos.is_empty(), "con momento 0,2 s no se anuncia al empezar")
	await create_timer(0.25).timeout
	_check(_avisos.size() == 1 and _avisos[0][2] >= 0.2,
		"se anuncia a los 0,2 s (t=%.3f)" % (_avisos[0][2] if _avisos.size() else -1.0))
	await _esperar_fin(w)
	def1.telegrafia_momento = 0.0
	def1.telegrafia = false
	_avisos.clear()
	await _atacar(w, 1)
	await create_timer(0.2).timeout
	_check(_avisos.is_empty() and _destello(mundo) == null, "con telegrafía apagada no hay aviso")
	await _esperar_fin(w)
	def1.telegrafia = true

	# ------------------------------------------------------ Héroe ----
	var avisos_heroe := []
	heroe.combate.telegrafia.connect(func(def, admite): avisos_heroe.append(def.id))
	heroe.set_physics_process(true)
	heroe.combate.empezar_ataque(1)
	await create_timer(0.2).timeout
	_check(avisos_heroe.is_empty(), "el héroe no telegrafía")

	# ------------------------------------------------ Margen mínimo ----
	for i in range(1, w.combate.total_combo() + 1):
		var def: DefinicionAtaque = w.combate.ataque_por_indice(i)
		_check(def.aviso_telegrafia() == "", "'%s' cumple el margen mínimo (%.2f s)" % [def.id, def.anticipacion_efectiva()])
	var corto := DefinicionAtaque.new()
	corto.anticipacion = 0.3
	_check(corto.aviso_telegrafia() != "", "una carga de 0,3 s avisa")
	var grave := DefinicionAtaque.new()
	grave.anticipacion = 0.5
	grave.parryable = false
	_check(grave.aviso_telegrafia() != "", "un golpe sin parry con 0,5 s avisa (mínimo 0,6)")
	_finalizar()


func _atacar(w: Node2D, indice: int) -> void:
	w.combate.reiniciar()
	w.estados.forzar("")
	await physics_frame
	w.combate.empezar_ataque(indice)
	await physics_frame
	await physics_frame


func _esperar_fin(w: Node2D) -> void:
	var t := 0.0
	while w.estados.accion != "" and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0


func _destello(mundo: Node) -> DestelloTelegrafia:
	for n in mundo.get_children():
		if n is DestelloTelegrafia and not n.is_queued_for_deletion():
			return n
	return null


func _finalizar() -> void:
	print("ia_telegrafia: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
