extends SceneTree
## Estado del personaje en el HUD: viñeta de daño, aviso de vida baja y
## pantalla de muerte. La HUD solo reacciona a señales; no cambia el combate.

var fallos := 0


func _initialize() -> void:
	var estado: Node = root.get_node("Estado")
	await process_frame
	var hud := estado.get_node_or_null("HUD")
	_check(hud != null, "el HUD existe")
	if hud == null:
		_finalizar()
		return
	var esquina = hud.esquina
	var atenuador = hud.atenuador
	var muerte = hud.aviso_muerte
	_check(esquina != null and atenuador != null and muerte != null,
		"esquina, atenuador y aviso de muerte están montados")

	estado.ps = estado.ps_max
	estado.cambio.emit()
	await process_frame
	_check(esquina.visible, "con vida se ve el estado del jugador")
	_check(esquina.barra_vida.numeros_visibles(),
		"la vida muestra su número en la HUD")
	_check(esquina.barra_vida.texto_numeros() == "%d/%d" % [
		roundi(esquina.barra_vida.valor), roundi(esquina.barra_vida.maximo)],
		"el número de vida usa actual/máximo")
	_check(not muerte.esta_visible(), "con vida no hay pantalla de muerte")

	estado.danar(10.0)
	_check(esquina.barra_vida.texto_numeros() == "%d/%d" % [
		roundi(esquina.barra_vida.valor), roundi(esquina.barra_vida.maximo)],
		"el número de vida cambia con el golpe")
	_check(atenuador.pulso > 0.9, "recibir daño dispara la viñeta")
	await create_timer(0.15).timeout
	_check(atenuador._textura.modulate.a > 0.0, "la viñeta se dibuja")

	estado.ps = estado.ps_max * 0.20
	estado.cambio.emit()
	await process_frame
	_check(atenuador.vida_baja, "vida baja activa el aviso continuo")
	_check(esquina.visible, "con vida baja todavía se ve la esquina")

	estado.ps = 0.0
	estado.cambio.emit()
	await process_frame
	_check(muerte.esta_visible(), "al morir aparece la pantalla de muerte")
	_check(not esquina.visible, "al morir se oculta el HUD de combate")
	_check(not atenuador.vida_baja, "la alarma de vida baja se apaga al morir")
	_check(muerte.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"la pantalla de muerte no bloquea la entrada")

	estado.ps = estado.ps_max
	estado.cambio.emit()
	await process_frame
	_check(not muerte.esta_visible(), "al revivir se retira la pantalla de muerte")
	_check(esquina.visible, "al revivir vuelve el estado del jugador")

	_finalizar()


func _finalizar() -> void:
	print("hud_estado: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
