extends SceneTree
## Fase IA 8.3, paso 1 (compromiso del ataque): mientras el héroe rodea a
## Warrok durante un golpe,
##  - el enemigo corrige la puntería solo en la primera parte de la
##    anticipación (`seguimiento_ataque`), a `giro_ataque` grados/s;
##  - nunca gira más de `giro_ataque_max` desde el inicio del golpe;
##  - pasado el seguimiento, la mirada queda bloqueada hasta el final;
##  - con seguimiento 0 el golpe sale hacia donde miraba (comportamiento previo);
##  - el héroe (sin ficha de IA) no tiene seguimiento.

var fallos := 0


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
	var ficha: DefinicionCombateIA = w.cerebro.def_combate
	_check(ficha != null, "Warrok tiene ficha de combate")
	if ficha == null:
		_finalizar()
		return

	# ---------------------------------------- Seguimiento y bloqueo ----
	var r := await _golpe_rodeado(w, heroe, 3.0)
	var anticipo: float = w.combate.ataque_def.anticipacion_efectiva()
	var fin_seg := ficha.seguimiento_ataque * anticipo
	_check(r.giro_en_seguimiento > 5.0,
		"corrige la puntería al empezar (%.1f°)" % r.giro_en_seguimiento)
	_check(r.giro_tras_seguimiento < 0.5,
		"tras %.2f s la mirada queda bloqueada (cambio %.2f°)" % [fin_seg, r.giro_tras_seguimiento])
	_check(r.giro_total <= ficha.giro_ataque_max + 0.5,
		"no supera el giro máximo (%.1f° <= %.0f°)" % [r.giro_total, ficha.giro_ataque_max])
	_check(r.paso_max <= ficha.giro_ataque / 60.0 + 0.5,
		"gira a la velocidad del seguimiento (%.2f°/frame <= %.2f)" % [r.paso_max, ficha.giro_ataque / 60.0])

	# Giro máximo: rodeándolo muy deprisa, el tope corta la corrección.
	var tope := ficha.giro_ataque_max
	ficha.giro_ataque_max = 20.0
	r = await _golpe_rodeado(w, heroe, 8.0)
	_check(r.giro_total <= 20.5, "con tope de 20° gira %.1f°" % r.giro_total)
	ficha.giro_ataque_max = tope

	# ------------------------------------------ Sin seguimiento ----
	var seg := ficha.seguimiento_ataque
	ficha.seguimiento_ataque = 0.0
	r = await _golpe_rodeado(w, heroe, 3.0)
	_check(r.giro_total < 0.5, "con seguimiento 0 no gira (%.2f°)" % r.giro_total)
	ficha.seguimiento_ataque = seg

	# ---------------------------------------------------- Héroe ----
	_check(heroe.combate._resolver_seguimiento(heroe.combate.ataque_por_indice(1)) == Vector3.ZERO,
		"el héroe no tiene seguimiento")
	_finalizar()


## Lanza el primer golpe de `w` y hace que el héroe lo rodee a `velocidad`
## rad/s. Devuelve el giro en el seguimiento, después, el total y el mayor
## paso por frame (grados).
func _golpe_rodeado(w: Node2D, heroe: Node2D, velocidad: float) -> Dictionary:
	w.combate.reiniciar()
	w.estados.forzar("")
	w.global_position = Vector2(600, 420)
	heroe.global_position = Vector2(660, 420)
	await physics_frame
	w.movimiento.encarar(w.movimiento.angulo_hacia(heroe.global_position))
	_check(w.combate.empezar_ataque(1), "Warrok empieza el golpe", false)
	var ficha: DefinicionCombateIA = w.cerebro.def_combate
	var fin_seg: float = ficha.seguimiento_ataque * w.combate.ataque_def.anticipacion_efectiva()
	var a0: float = w.movimiento.mira
	var anterior := a0
	var en_seg := 0.0
	var mira_fin_seg := a0
	var paso_max := 0.0
	var total := 0.0
	var t := 0.0
	while w.estados.accion == "attack" and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
		var ang := t * velocidad
		heroe.global_position = w.global_position + Vector2(cos(ang), sin(ang) * 0.5) * 60.0
		var mira: float = w.movimiento.mira
		paso_max = maxf(paso_max, absf(rad_to_deg(wrapf(mira - anterior, -PI, PI))))
		anterior = mira
		var desde_inicio := absf(rad_to_deg(wrapf(mira - a0, -PI, PI)))
		total = maxf(total, desde_inicio)
		if t <= fin_seg + 1.0 / 60.0:
			en_seg = desde_inicio
			mira_fin_seg = mira
	var tras := absf(rad_to_deg(wrapf(w.movimiento.mira - mira_fin_seg, -PI, PI)))
	return {"giro_en_seguimiento": en_seg, "giro_tras_seguimiento": tras,
		"giro_total": total, "paso_max": paso_max}


func _finalizar() -> void:
	print("ia_compromiso_ataque: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String, contar := true) -> void:
	if condicion:
		if contar:
			print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
