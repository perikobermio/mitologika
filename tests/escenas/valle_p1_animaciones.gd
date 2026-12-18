extends SceneTree
## Animaciones del Brute en el valle 3D: bucles, retimado de ataques por fases
## y marcas del clip (sin cortes), voltereta ajustada a su duración real,
## locomoción con la velocidad de ciclo de la ficha, reacción `hurt`, castro
## con pose retenida y mezclas entre clips.

var _fallos := 0
var _heroe: CharacterBody3D
var _anim: AnimationPlayer
var _estado: Node


func _comprobar(nombre: String, ok: bool, detalle := "") -> void:
	var linea := ("OK: " if ok else "FALLO: ") + nombre
	if detalle != "":
		linea += " -> " + detalle
	print(linea)
	if not ok:
		_fallos += 1


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/valle_p1.tscn") as PackedScene
	var escena: Node3D = packed.instantiate() as Node3D
	root.add_child(escena)
	await process_frame
	for _i in 3:
		await physics_frame
	_heroe = escena.get_node("Heroe") as CharacterBody3D
	_estado = root.get_node("Estado")
	var objetivo := escena.get_node("Objetivo3D") as Node3D
	objetivo.global_position = Vector3(0.0, -100.0, 0.0)
	_anim = _buscar_animation_player(_heroe.get_node("Modelo")) as AnimationPlayer
	_heroe.set("control_habilitado", false)
	_heroe.global_position = escena.call("punto_ruta", "RUTA_Cruce_Central") + Vector3(0.0, 0.45, 0.0)
	_heroe.velocity = Vector3.ZERO
	_heroe.rotation.y = 0.0
	for _i in 30:
		await physics_frame

	# --- Bucles y velocidades de ciclo.
	var bucles := ["idle", "walk", "walk_back", "walk_left", "walk_right", "run",
		"run_back", "run_fijado", "run_left", "run_right", "block",
		"crouch_idle", "crouch_walk", "crouch_walk_back", "crouch_walk_left",
		"crouch_walk_right", "defense_walk", "defense_walk_back",
		"defense_walk_left", "defense_walk_right", "cast_walk"]
	var malos := []
	for nombre in bucles:
		if _anim.has_animation(nombre) \
				and _anim.get_animation(nombre).loop_mode != Animation.LOOP_LINEAR:
			malos.append(nombre)
	_comprobar("todos los clips de ciclo son LOOP_LINEAR", malos.is_empty(), str(malos))
	var velocidades: Dictionary = _heroe.get("_velocidades_anim") as Dictionary
	_comprobar("velocidades de ciclo de la ficha (walk/run/roll)",
		is_equal_approx(float(velocidades.get("walk", 0.0)), 3.43 * 75.0 / 110.0)
		and is_equal_approx(float(velocidades.get("run", 0.0)),
				2.65 * 75.0 / 110.0 * 1.068)
		and is_equal_approx(float(velocidades.get("roll", 0.0)), 2.0),
		"walk=%.3f run=%.3f roll=%.3f" % [
			float(velocidades.get("walk", 0.0)), float(velocidades.get("run", 0.0)),
			float(velocidades.get("roll", 0.0))])
	_comprobar("velocidades de suelo de la ficha en m/s",
		is_equal_approx(float(_heroe.get("velocidad_caminar")), 75.0 / 25.5)
		and is_equal_approx(float(_heroe.get("velocidad_correr")), 75.0 / 25.5 * 2.2),
		"andar=%.2f correr=%.2f" % [
			float(_heroe.get("velocidad_caminar")), float(_heroe.get("velocidad_correr"))])
	_comprobar("en reposo idle en bucle",
		_anim.current_animation == "idle" and _anim.is_playing())

	# --- Ataque ligero: el clip entero se ve desde el primer fotograma
	# (viento/stance inicial incluido) hasta la recuperación final.
	var clip_ligero := "standing_melee_combo_attack_ver_3_1"
	var largo_ligero: float = float(_anim.get_animation(clip_ligero).length)
	_heroe.call("_empezar_ataque_ligero", Vector2.ZERO)
	var inicio_ligero := _anim.current_animation_position / largo_ligero
	_comprobar("ligero: clip completo empieza por el principio (0.0)",
		_anim.current_animation == clip_ligero and inicio_ligero < 0.02,
		"%s pos=%.2f/%.2f (%.2f)" % [_anim.current_animation,
			_anim.current_animation_position, largo_ligero, inicio_ligero])
	var max_ligero := 0.0
	var en_ataque := 0
	var ligero_principio := false
	var ligero_final := false
	for i in 70:
		await physics_frame
		if _anim.current_animation == clip_ligero:
			max_ligero = maxf(max_ligero, _anim.current_animation_position)
		if String(_heroe.get("_accion")) == "ataque":
			en_ataque += 1
		if i == 10 and _anim.current_animation == clip_ligero \
				and _anim.current_animation_position > largo_ligero * 0.12 \
				and _anim.current_animation_position < largo_ligero * 0.5:
			ligero_principio = true
		if i == 42 and _anim.current_animation == clip_ligero \
				and _anim.current_animation_position > largo_ligero * 0.85:
			ligero_final = true
	_comprobar("ligero: se ve el principio, el golpe y se completa el final del clip",
		ligero_principio and ligero_final and max_ligero > largo_ligero * 0.97
		and en_ataque >= 40 and String(_heroe.get("_accion")) == "",
		"principio=%s final=%s max=%.2f/%.2f frames_ataque=%d" % [str(ligero_principio),
			str(ligero_final), max_ligero, largo_ligero, en_ataque])
	_comprobar("ligero: vuelve a idle tras la recuperación",
		_anim.current_animation == "idle")

	# --- Pesado: la preparación muestra el windup (empieza por 0) y termina
	# el clip completo.
	var clip_pesado := "standing_melee_combo_attack_ver_3_2"
	var largo_pesado: float = float(_anim.get_animation(clip_pesado).length)
	var pesado: DefinicionAtaque = load("res://definiciones/ataques/artzai/ataque_pesado.tres") as DefinicionAtaque
	_heroe.call("_empezar_ataque", pesado, clip_pesado, false)
	var inicio_pesado := _anim.current_animation_position / largo_pesado
	var max_pesado := 0.0
	var pesado_activo_en_medio := false
	for i in 95:
		await physics_frame
		if _anim.current_animation == clip_pesado:
			max_pesado = maxf(max_pesado, _anim.current_animation_position)
		if i == 25:
			pesado_activo_en_medio = _anim.current_animation == clip_pesado \
					and String(_heroe.get("_accion")) == "ataque"
	_comprobar("pesado: empieza por el principio del clip (windup)",
		absf(inicio_pesado) < 0.02, "inicio=%.3f" % inicio_pesado)
	_comprobar("pesado: sigue activo a mitad y completa el clip",
		pesado_activo_en_medio and max_pesado > largo_pesado * 0.96
		and String(_heroe.get("_accion")) == "" and _anim.current_animation == "idle",
		"medio=%s max=%.2f/%.2f accion=%s" % [str(pesado_activo_en_medio),
			max_pesado, largo_pesado, String(_heroe.get("_accion"))])

	# --- Combo: pulsar X durante el primer golpe lo deja en buffer y encadena
	# el segundo clip (3_2) en cuanto acaba el primero, también desde el inicio.
	# (Se deja pasar la ventana de 0,8 s para que el contador de combo arranque en 0.)
	for _i in 60:
		await physics_frame
	_heroe.call("_empezar_ataque_ligero", Vector2.ZERO)
	var clip_primero := _anim.current_animation
	for _i in 8:
		await physics_frame
	_heroe.call("_empezar_ataque_ligero", Vector2.ZERO)
	var clip_combo := "standing_melee_combo_attack_ver_3_2"
	var largo_combo: float = float(_anim.get_animation(clip_combo).length)
	var inicio_combo := -1.0
	for _i in 90:
		await physics_frame
		if _anim.current_animation == clip_combo and inicio_combo < 0.0:
			inicio_combo = _anim.current_animation_position / largo_combo
		if inicio_combo >= 0.0 and String(_heroe.get("_accion")) == "":
			break
	_comprobar("combo: buffer encadena el segundo clip 3_2 desde el principio",
		clip_primero == "standing_melee_combo_attack_ver_3_1"
		and inicio_combo >= 0.0 and inicio_combo < 0.05,
		"primero=%s segundo_inicio=%.2f" % [clip_primero, inicio_combo])
	for _i in 70:
		await physics_frame
		if String(_heroe.get("_accion")) == "":
			break

	# --- Voltereta: el clip roll se acelera para durar lo que la esquiva
	# (0,58 s) y se ve durante todo el dash.
	var clip_roll := "roll"
	var largo_roll: float = float(_anim.get_animation(clip_roll).length)
	var voltereta: DefinicionEsquiva = load("res://definiciones/esquivas/artzai/voltereta.tres") as DefinicionEsquiva
	var velocidad_roll_esperada := largo_roll / voltereta.duracion_total()
	_estado.set("stamina", 100.0)
	_heroe.call("_empezar_esquiva", Vector2(0.0, -1.0))
	var max_roll := 0.0
	var roll_medio := false
	var roll_anim_inicio := _anim.current_animation
	var roll_speed_inicio := _anim.speed_scale
	var roll_inicio := roll_anim_inicio == clip_roll \
			and is_equal_approx(roll_speed_inicio, velocidad_roll_esperada)
	for i in 50:
		await physics_frame
		if _anim.current_animation == clip_roll:
			max_roll = maxf(max_roll, _anim.current_animation_position)
		if i == 18:
			roll_medio = _anim.current_animation == clip_roll \
					and String(_heroe.get("_accion")) == "esquiva"
	_comprobar("voltereta: roll a la velocidad que ajusta su duración",
		roll_inicio, "inicio anim=%s speed=%.3f esperada=%.3f" % [
			roll_anim_inicio, roll_speed_inicio, velocidad_roll_esperada])
	_comprobar("voltereta: el clip sigue en mitad del dash y completa su recorrido",
		roll_medio and max_roll > largo_roll * 0.9
		and String(_heroe.get("_accion")) == "" and _anim.current_animation == "idle",
		"medio=%s max=%.2f/%.2f accion=%s anim=%s" % [str(roll_medio), max_roll,
			largo_roll, String(_heroe.get("_accion")), _anim.current_animation])

	# --- Reacción al daño: hurt se reproduce y bloquea acciones sin cortarse.
	var ps_antes := float(_estado.get("ps"))
	_heroe.call("recibir_golpe_3d", 5.0, null, null)
	_comprobar("hurt: al recibir daño reproduce hurt",
		String(_heroe.get("_accion")) == "hurt" and _anim.current_animation == "hurt")
	await physics_frame
	_comprobar("hurt: no se corta al frame siguiente",
		String(_heroe.get("_accion")) == "hurt" and _anim.current_animation == "hurt")
	for _i in 45:
		await physics_frame
		if String(_heroe.get("_accion")) == "":
			break
	_comprobar("hurt: termina y vuelve a idle",
		String(_heroe.get("_accion")) == "" and _anim.current_animation == "idle"
		and float(_estado.get("ps")) < ps_antes)

	# --- Rayo: `cast` se reproduce de forma nativa mientras se mantiene.
	_estado.set("magia", 100.0)
	_heroe.set("control_habilitado", true)
	Input.action_press("valle_magia")
	await process_frame
	for _i in 6:
		await physics_frame
	var clip_cast := "cast"
	var pos_cast_1 := _anim.current_animation_position
	_comprobar("rayo: reproduce cast de forma nativa (sin congelar)",
		_anim.current_animation == clip_cast and _anim.is_playing()
		and _anim.speed_scale > 0.5 and pos_cast_1 > 0.01,
		"%s pos=%.2f speed=%.2f playing=%s" % [_anim.current_animation,
			pos_cast_1, _anim.speed_scale, str(_anim.is_playing())])
	for _i in 5:
		await physics_frame
	var pos_cast_2 := _anim.current_animation_position
	_comprobar("rayo: el gesto de cast avanza mientras se mantiene",
		_anim.current_animation == clip_cast and pos_cast_2 > pos_cast_1 + 0.02,
		"pos %.2f -> %.2f" % [pos_cast_1, pos_cast_2])
	Input.action_release("valle_magia")
	await process_frame
	await physics_frame
	_comprobar("rayo: al soltar queda libre y vuelve a idle",
		String(_heroe.get("_accion")) == "" and _anim.current_animation == "idle")

	# --- Locomoción: clips con bucle, velocidad de ciclo y cambio walk→run.
	_heroe.set("control_habilitado", true)
	Input.action_release("ui_right")
	Input.action_press("ui_right")
	await process_frame
	for _i in 18:
		await physics_frame
	var anim_andar := _anim.current_animation
	var escala_andar := _anim.speed_scale
	_comprobar("andar: clip walk en bucle a su velocidad de ciclo",
		anim_andar == "walk" and is_equal_approx(escala_andar,
			float(velocidades.get("walk", 0.0))),
		"%s speed=%.3f" % [anim_andar, escala_andar])
	Input.action_press("valle_correr")
	for _i in 12:
		await physics_frame
	var anim_correr := _anim.current_animation
	var escala_correr := _anim.speed_scale
	_comprobar("correr: cambia a run a su velocidad de ciclo",
		anim_correr == "run" and is_equal_approx(escala_correr,
			float(velocidades.get("run", 0.0))),
		"%s speed=%.3f" % [anim_correr, escala_correr])
	Input.action_release("ui_right")
	Input.action_release("valle_correr")
	for _i in 30:
		await physics_frame
	_comprobar("al parar vuelve a idle", _anim.current_animation == "idle")

	escena.queue_free()
	await process_frame
	for accion in ["ui_right", "valle_correr", "valle_magia", "valle_pesado"]:
		Input.action_release(accion)
	print("valle_p1_animaciones: fallos=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _buscar_animation_player(nodo: Node) -> AnimationPlayer:
	if nodo is AnimationPlayer:
		return nodo as AnimationPlayer
	for hijo in nodo.get_children():
		var encontrado := _buscar_animation_player(hijo)
		if encontrado != null:
			return encontrado
	return null
