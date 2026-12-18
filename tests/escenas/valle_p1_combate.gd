extends SceneTree
## Pruebas de combate y recursos del modo 3D del valle.

var _fallos := 0


func _comprobar(nombre: String, ok: bool, detalle := "") -> void:
	var linea := ("OK: " if ok else "FALLO: ") + nombre
	if detalle != "":
		linea += " -> " + detalle
	print(linea)
	if not ok:
		_fallos += 1


func _initialize() -> void:
	var packed := load("res://scenes/valle_p1.tscn") as PackedScene
	_comprobar("escena de valle cargada", packed != null)
	if packed == null:
		quit(1)
		return
	var escena := packed.instantiate() as Node3D
	root.add_child(escena)
	await process_frame
	for _i in 3:
		await physics_frame

	var heroe := escena.get_node("Heroe") as CharacterBody3D
	var objetivo := escena.get_node("Objetivo3D") as Node3D
	var estado := root.get_node("Estado")
	var camara := escena.get_node("Camara") as Camera3D
	var modelo := heroe.get_node("Modelo")
	var anim := _buscar_animacion(modelo)
	var esquina := estado.get_node("HUD/EsquinaJugador")
	var barra_ps := esquina.get("barra_vida") as Control
	var barra_magia := esquina.get("barra_magia") as Control
	var barra_stamina := esquina.get("barra_stamina") as Control
	heroe.set("control_habilitado", false)
	heroe.global_position = escena.call("punto_ruta", "RUTA_Inicio") + Vector3(0.0, 0.45, 0.0)
	heroe.rotation.y = 0.0
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	objetivo.call("restaurar")
	await physics_frame

	_comprobar("Brute conserva su repertorio de animaciones real",
		anim != null and anim.get_animation_list().size() >= 70,
		"clips=%d" % (anim.get_animation_list().size() if anim != null else 0))
	for nombre in ["standing_melee_combo_attack_ver_3_1",
			"standing_melee_combo_attack_ver_3_2", "standing_melee_attack_backhand",
			"standing_melee_run_jump_attack", "standing_2h_magic_attack_01",
			"roll", "block", "hurt", "die", "item"]:
		_comprobar("clip %s disponible" % nombre, anim != null and anim.has_animation(nombre))
	_comprobar("HUD global visible y recursos sincronizados",
		estado is CanvasLayer and estado.visible
		and float(estado.get("ps")) > 0.0
		and float(estado.get("magia")) > 0.0
		and float(estado.get("stamina")) > 0.0)
	var ps_guardados := float(estado.get("ps"))
	var magia_guardada := float(estado.get("magia"))
	var stamina_guardada := float(estado.get("stamina"))
	estado.set("ps", ps_guardados * 0.73)
	estado.set("magia", magia_guardada * 0.61)
	estado.set("stamina", stamina_guardada * 0.42)
	estado.call("emit_signal", "cambio")
	_comprobar("barras PS/magia/stamina reflejan Estado",
		is_equal_approx(float(barra_ps.get("valor")), ps_guardados * 0.73)
		and is_equal_approx(float(barra_magia.get("valor")), magia_guardada * 0.61)
		and is_equal_approx(float(barra_stamina.get("valor")), stamina_guardada * 0.42))
	estado.set("ps", ps_guardados)
	estado.set("magia", magia_guardada)
	estado.set("stamina", stamina_guardada)
	estado.call("emit_signal", "cambio")
	_comprobar("cámara activa", camara.current and camara.projection == Camera3D.PROJECTION_ORTHOGONAL)
	_comprobar("objetivo con hurtbox y salud", objetivo.is_in_group("enemigos_3d")
		and float(objetivo.get("vida")) > 0.0)

	# Golpe ligero: daño y coste proceden de ataque_ligero.tres.
	var stamina_antes := float(estado.get("stamina"))
	var vida_blanco := float(objetivo.get("vida"))
	heroe.call("_empezar_ataque", load("res://definiciones/ataques/artzai/ataque_ligero.tres"),
			"standing_melee_combo_attack_ver_3_1", false)
	# El clip completo dura 1,23 s / 1,6 = 0,77 s; el contacto cae en ~0,31 s.
	for _i in 35:
		await physics_frame
		if float(objetivo.get("vida")) < vida_blanco:
			break
	_comprobar("ataque ligero hace daño real",
		float(objetivo.get("vida")) < vida_blanco,
		"PS blanco %.1f -> %.1f" % [vida_blanco, float(objetivo.get("vida"))])
	_comprobar("ataque ligero cobra stamina",
		float(estado.get("stamina")) < stamina_antes,
		"stamina %.1f -> %.1f" % [stamina_antes, float(estado.get("stamina"))])
	for _i in 80:
		await physics_frame
		if String(heroe.get("_accion")) == "":
			break

	# El pesado conserva su fase de preparación y sus costes de ficha.
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	var stamina_antes_pesado := float(estado.get("stamina"))
	var salud_antes_pesado := float(objetivo.get("vida"))
	heroe.call("_empezar_ataque", load("res://definiciones/ataques/artzai/ataque_pesado.tres"),
			"standing_melee_combo_attack_ver_3_2", false)
	for _i in 40:
		await physics_frame
	_comprobar("ataque pesado respeta preparación y daña",
		float(objetivo.get("vida")) < salud_antes_pesado,
		"PS blanco %.1f -> %.1f" % [salud_antes_pesado, float(objetivo.get("vida"))])
	_comprobar("ataque pesado cobra su coste",
		float(estado.get("stamina")) < stamina_antes_pesado)
	for _i in 80:
		await physics_frame
		if String(heroe.get("_accion")) == "":
			break

	# Un toque breve de F resuelve en ataque pesado, no en cargado.
	heroe.set("control_habilitado", true)
	objetivo.call("restaurar")
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	Input.action_press("valle_pesado")
	await physics_frame
	Input.action_release("valle_pesado")
	await physics_frame
	for _i in 5:
		await physics_frame
	var anim_pesado_corto := anim.current_animation
	var anim_controlador: AnimationPlayer = heroe.get("_anim") as AnimationPlayer
	var longitud_pesado := anim.get_animation("standing_melee_combo_attack_ver_3_2").length
	var vida_antes_pesado_corto := float(objetivo.get("vida"))
	for _i in 40:
		await physics_frame
	_comprobar("toque corto de pesado reproduce el clip y daña",
		anim_pesado_corto == "standing_melee_combo_attack_ver_3_2"
		and float(objetivo.get("vida")) < vida_antes_pesado_corto,
		"clip=%s controlador=%s lógico=%s duración=%.2f ataque=%s acción=%s blanco %.1f -> %.1f" % [
			anim_pesado_corto,
			anim_controlador.current_animation if anim_controlador != null else "",
			String(heroe.get("_anim_actual")), longitud_pesado,
			String(heroe.get("_ataque_anim")), String(heroe.get("_accion")),
			vida_antes_pesado_corto, float(objetivo.get("vida"))])
	for _i in 80:
		await physics_frame
		if String(heroe.get("_accion")) == "":
			break

	# Mantener F inicia el cargado, ralentiza en la ventana de carga y escala daño.
	estado.set("stamina", float(estado.get("stamina_max")))
	estado.call("emit_signal", "cambio")
	objetivo.call("restaurar")
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	var salud_antes_cargado := float(objetivo.get("vida"))
	Input.action_press("valle_pesado")
	for _i in 10:
		await physics_frame
	var accion_carga := String(heroe.get("_accion"))
	for _i in 40:
		await physics_frame
	var escala_carga := anim.speed_scale
	var posicion_carga := anim.current_animation_position
	var largo_carga := anim.get_animation("standing_melee_attack_backhand").length
	var tiempo_carga := float(heroe.get("_tiempo_carga"))
	var tiempo_ventana := float(heroe.get("_tiempo_ventana_carga"))
	Input.action_release("valle_pesado")
	for _i in 40:
		await physics_frame
	_comprobar("ataque cargado entra en la ventana de cámara lenta",
		accion_carga == "carga" and escala_carga < 1.0,
		"acción=%s escala=%.2f pos=%.2f/%.2f carga=%.2f ventana=%.2f fin=%s" % [
			accion_carga, escala_carga, posicion_carga, largo_carga, tiempo_carga,
			tiempo_ventana, String(heroe.get("_accion"))])
	_comprobar("ataque cargado amplifica el daño",
		float(objetivo.get("vida")) < salud_antes_cargado - 45.0,
		"PS blanco %.1f -> %.1f" % [salud_antes_cargado, float(objetivo.get("vida"))])
	for _i in 100:
		await physics_frame
		if String(heroe.get("_accion")) == "":
			break

	# Dos toques ligeros: el segundo se pulsa durante el primero y el buffer lo
	# encadena en cuanto acaba (clip 3_1 -> clip 3_2).
	objetivo.call("restaurar")
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	heroe.call("_empezar_ataque_ligero", Vector2.ZERO)
	var clip_combo_1 := anim.current_animation
	for _i in 8:
		await physics_frame
	heroe.call("_empezar_ataque_ligero", Vector2.ZERO)
	var clip_combo_2 := ""
	for _i in 90:
		await physics_frame
		if anim.current_animation == "standing_melee_combo_attack_ver_3_2":
			clip_combo_2 = anim.current_animation
			break
	_comprobar("ataque ligero encadena los clips del combo",
		clip_combo_1 == "standing_melee_combo_attack_ver_3_1"
		and clip_combo_2 == "standing_melee_combo_attack_ver_3_2",
		"%s -> %s" % [clip_combo_1, clip_combo_2])
	for _i in 90:
		await physics_frame
		if String(heroe.get("_accion")) == "":
			break
	heroe.global_position = escena.call("punto_ruta", "RUTA_Cercado_Centro") + Vector3(0.0, 0.45, 0.0)
	heroe.velocity = Vector3.ZERO
	heroe.rotation.y = 0.0
	for _i in 12:
		await physics_frame
	heroe.velocity = Vector3(0.0, 0.0, float(heroe.get("velocidad_correr")))
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 5.0)
	Input.action_press("valle_correr")
	heroe.call("_empezar_ataque_ligero", Vector2(0.0, -1.0))
	var ataque_carrera: DefinicionAtaque = heroe.get("_def_ataque") as DefinicionAtaque
	var salud_antes_carrera := float(objetivo.get("vida"))
	heroe.rotation.y = 0.0
	for _i in 45:
		await physics_frame
	Input.action_release("valle_correr")
	_comprobar("carrera selecciona el ataque propio y daña",
		ataque_carrera != null and ataque_carrera.id == "ataque_carrera"
		and float(objetivo.get("vida")) < salud_antes_carrera,
			"ataque=%s vida %.1f -> %.1f" % [
				ataque_carrera.id if ataque_carrera != null else "",
				salud_antes_carrera, float(objetivo.get("vida"))]
			+ " avance=%.1f prep=%.2f pos=%s blanco=%s t=%.2f acción=%s golpe=%s" % [
				ataque_carrera.avance if ataque_carrera != null else 0.0,
				ataque_carrera.anticipacion_efectiva() if ataque_carrera != null else 0.0,
				str(heroe.global_position), str(objetivo.global_position),
				float(heroe.get("_tiempo_ataque")), String(heroe.get("_accion")),
				str(heroe.get("_golpe_aplicado"))])
	for _i in 40:
		await physics_frame

	# Movimiento y carrera por las entradas equivalentes al jugador 2D.
	heroe.set("control_habilitado", true)
	Input.action_press("ui_right")
	var pos_inicio := heroe.global_position
	for _i in 20:
		await physics_frame
	var recorrido_andando := Vector2(heroe.global_position.x - pos_inicio.x,
			heroe.global_position.z - pos_inicio.z).length()
	Input.action_release("ui_right")
	for _i in 20:
		await physics_frame
	Input.action_press("ui_right")
	Input.action_press("valle_correr")
	var pos_carrera := heroe.global_position
	for _i in 20:
		await physics_frame
	var recorrido_carrera := Vector2(heroe.global_position.x - pos_carrera.x,
			heroe.global_position.z - pos_carrera.z).length()
	Input.action_release("ui_right")
	Input.action_release("valle_correr")
	_comprobar("movimiento con teclas/flechas", recorrido_andando > 0.3,
		"desplazamiento=%.2f m" % recorrido_andando)
	_comprobar("correr supera el paso normal",
		recorrido_carrera > recorrido_andando * 1.15,
		"andar=%.2f correr=%.2f" % [recorrido_andando, recorrido_carrera])

	# La voltereta usa la definición, desplaza e ignora daño durante sus i-frames.
	heroe.set("control_habilitado", true)
	heroe.global_position = escena.call("punto_ruta", "RUTA_Cercado_Centro") + Vector3(0.0, 0.45, 0.0)
	heroe.velocity = Vector3.ZERO
	var stamina_antes_rodar := float(estado.get("stamina"))
	Input.action_press("valle_rodar")
	await physics_frame
	Input.action_release("valle_rodar")
	var vida_antes_iframe := float(estado.get("ps"))
	for _i in 5:
		await physics_frame
	heroe.call("recibir_golpe_3d", 20.0, objetivo, null)
	for _i in 32:
		await physics_frame
	_comprobar("rodar desplaza al héroe y consume stamina",
		float(estado.get("stamina")) < stamina_antes_rodar
		and String(heroe.get("_accion")) == "",
		"acción=%s" % String(heroe.get("_accion")))
	_comprobar("ventana de invulnerabilidad de la voltereta",
		float(estado.get("ps")) == vida_antes_iframe)

	# Una pulsación ligera durante la voltereta se guarda como estocada posterior.
	objetivo.call("restaurar")
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	var salud_antes_tras_rodar := float(objetivo.get("vida"))
	heroe.call("_empezar_esquiva", Vector2(0.0, -1.0))
	for _i in 3:
		await physics_frame
	var direccion_rodar: Vector3 = heroe.call("_direccion_mirada")
	# El dash y la estocada avanzan juntos unos seis metros; se deja espacio
	# delante para que el golpe alcance el blanco al final de su impulso.
	objetivo.global_position = heroe.global_position + direccion_rodar * 6.0
	Input.action_press("valle_ligero")
	await physics_frame
	Input.action_release("valle_ligero")
	for _i in 65:
		await physics_frame
	var ataque_actual: DefinicionAtaque = heroe.get("_def_ataque") as DefinicionAtaque
	_comprobar("ataque ligero durante la voltereta sale al terminar",
		float(objetivo.get("vida")) < salud_antes_tras_rodar,
		"PS blanco %.1f -> %.1f acción=%s ataque=%s guardado=%s anim=%s pos=%s blanco=%s" % [
			salud_antes_tras_rodar, float(objetivo.get("vida")),
			String(heroe.get("_accion")), ataque_actual.id if ataque_actual != null else "",
			String(heroe.get("_ataque_diferido")), anim.current_animation,
			str(heroe.global_position), str(objetivo.global_position)])
	for _i in 25:
		await physics_frame

	# Bloqueo frontal reduce daño; el parry perfecto lo anula.
	heroe.rotation.y = 0.0
	Input.action_press("valle_bloquear")
	await physics_frame
	heroe.set("_bloqueo", true)
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	var ps_antes_bloqueo := float(estado.get("ps"))
	var dano_bloqueado: float = heroe.call("recibir_golpe_3d", 20.0, objetivo, null)
	_comprobar("bloqueo frontal amortigua el daño",
		dano_bloqueado > 0.0 and dano_bloqueado < 20.0
		and float(estado.get("ps")) > ps_antes_bloqueo - 20.0)
	Input.action_release("valle_bloquear")
	heroe.set("_bloqueo", false)
	var stamina_antes_parry := float(estado.get("stamina"))
	Input.action_press("valle_parry")
	for _i in 7:
		await physics_frame
	Input.action_release("valle_parry")
	var ps_antes_parry := float(estado.get("ps"))
	var dano_parry: float = heroe.call("recibir_golpe_3d", 20.0, objetivo, null)
	_comprobar("parry en ventana anula daño",
		is_zero_approx(dano_parry) and is_equal_approx(float(estado.get("ps")), ps_antes_parry)
		and float(estado.get("stamina")) < stamina_antes_parry
		and String(heroe.get("_accion")) == "")

	# Rayo sostenido: coste inicial, daño periódico y liberación al soltar.
	heroe.set("control_habilitado", true)
	objetivo.call("restaurar")
	objetivo.global_position = heroe.global_position + Vector3(0.0, 0.0, 1.4)
	heroe.fijar_objetivo(objetivo)
	heroe.rotation.y = 0.0
	_comprobar("fijado orienta al héroe y muestra marcador",
		heroe.get("_objetivo") == objetivo
		and bool(heroe.get_node("MarcadorObjetivo3D").visible))
	var magia_antes := float(estado.get("magia"))
	var salud_antes_rayo := float(objetivo.get("vida"))
	Input.action_press("valle_magia")
	for _i in 26:
		await physics_frame
	Input.action_release("valle_magia")
	await physics_frame
	_comprobar("rayo mágico consume magia y daña objetivo",
		float(estado.get("magia")) < magia_antes
		and float(objetivo.get("vida")) < salud_antes_rayo,
		"magia %.1f -> %.1f; objetivo %.1f -> %.1f" % [
			magia_antes, float(estado.get("magia")), salud_antes_rayo, float(objetivo.get("vida"))]
			+ " acción=%s" % String(heroe.get("_accion")))
	# Al soltar quieto se remata el clip `cast` antes de quedar libre.
	for _i in 45:
		if String(heroe.get("_accion")) == "":
			break
		await physics_frame

	# La poción es una acción de dos segundos y cura al completar su animación.
	estado.set("ps", 25.0)
	estado.call("emit_signal", "cambio")
	Input.action_press("valle_pocion")
	await physics_frame
	Input.action_release("valle_pocion")
	for _i in 130:
		await physics_frame
	_comprobar("poción recupera PS al terminar", is_equal_approx(
			float(estado.get("ps")), float(estado.get("ps_max"))))

	# Muerte/revivir mantiene el autoload como fuente de verdad.
	estado.call("danar", float(estado.get("ps_max")))
	await process_frame
	_comprobar("muerte pone al héroe en estado muerto",
		bool(heroe.get("_muerto")) and anim.current_animation == "die")
	heroe.call("revivir")
	_comprobar("revivir restaura la vida y los recursos",
		not bool(heroe.get("_muerto"))
		and is_equal_approx(float(estado.get("ps")), float(estado.get("ps_max")))
		and is_equal_approx(float(estado.get("magia")), float(estado.get("magia_max")))
		and is_equal_approx(float(estado.get("stamina")), float(estado.get("stamina_max"))))

	# El blanco puede morir y restaurarse para siguientes intentos.
	objetivo.call("recibir_dano_3d", 1000.0, heroe, null)
	_comprobar("objetivo recibe muerte por daño", bool(objetivo.get("_muerto")))
	objetivo.call("restaurar")
	_comprobar("objetivo de pruebas puede restaurarse", not bool(objetivo.get("_muerto")))

	for accion in ["ui_right", "valle_correr", "valle_magia", "valle_pocion"]:
		Input.action_release(accion)
	escena.queue_free()
	await process_frame
	print("valle_p1_combate: fallos=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _buscar_animacion(nodo: Node) -> AnimationPlayer:
	if nodo is AnimationPlayer:
		return nodo as AnimationPlayer
	for hijo in nodo.get_children():
		var encontrado := _buscar_animacion(hijo)
		if encontrado != null:
			return encontrado
	return null
