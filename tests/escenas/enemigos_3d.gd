extends SceneTree
## Personajes 3D del valle: lobo y Warrok usan `EnemigoValle` con su ficha,
## modelo, animaciones, IA, daño, reacción, muerte y restauración en 3D.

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
	_comprobar("valle carga", packed != null)
	if packed == null:
		quit(1)
		return
	var escena := packed.instantiate() as Node3D
	root.add_child(escena)
	for _i in 4:
		await physics_frame

	# --- Los dos personajes están en el valle como EnemigoValle 3D.
	var warrok := escena.get_node_or_null("Warrok") as EnemigoValle
	var lobo1 := escena.get_node_or_null("Lobo1") as EnemigoValle
	var lobo2 := escena.get_node_or_null("Lobo2") as EnemigoValle
	var objetivo := escena.get_node_or_null("Objetivo3D") as EnemigoValle
	_comprobar("Warrok 3D, dos lobos 3D y Objetivo3D presentes",
		warrok != null and lobo1 != null and lobo2 != null and objetivo != null)
	if warrok == null or lobo1 == null or lobo2 == null or objetivo == null:
		escena.queue_free()
		await process_frame
		quit(1)
		return
	for e in [warrok, lobo1, lobo2, objetivo]:
		_comprobar("%s está en enemigos_3d y colisiona con el mundo" % e.name,
			e.is_in_group("enemigos_3d") and e.collision_layer == 4
			and e.collision_mask == 1)
		_comprobar("%s tiene modelo con AnimationPlayer y barra de vida" % e.name,
			e.get("_anim") is AnimationPlayer and e.get("_barra") != null)
	_comprobar("Warrok usa definiciones/warrok.tres y 180 PS",
		warrok.definicion == load("res://definiciones/warrok.tres")
		and is_equal_approx(warrok.vida_max, 180.0))
	_comprobar("los lobos usan definiciones/lobo.tres y 40 PS",
		lobo1.definicion == load("res://definiciones/lobo.tres")
		and lobo2.definicion == load("res://definiciones/lobo.tres")
		and is_equal_approx(lobo1.vida_max, 40.0))
	_comprobar("Objetivo3D es un Warrok 3D estático de pruebas",
		objetivo.estatico and not objetivo.atacar
		and objetivo.definicion == load("res://definiciones/warrok.tres"))
	var clips_lobo: PackedStringArray = (lobo1.get("_anim") as AnimationPlayer).get_animation_list()
	_comprobar("GLB del lobo trae Idle/Correr/Morder/Recibir_Dano/Morir",
		clips_lobo.has("Idle") and clips_lobo.has("Correr")
		and clips_lobo.has("Morder") and clips_lobo.has("Recibir_Dano")
		and clips_lobo.has("Morir"))
	_comprobar("clips del lobo mapeados a la lógica 3D",
		String(lobo1.call("_clip_de", "ataque_mordisco")) == "Morder"
		and String(lobo1.call("_clip_de", "run")) == "Correr"
		and String(lobo1.call("_clip_de", "idle")) == "Idle")
	var anim_lobo := lobo1.get("_anim") as AnimationPlayer
	_comprobar("Idle y Correr del lobo en bucle; Morder no",
		anim_lobo.get_animation("Idle").loop_mode == Animation.LOOP_LINEAR
		and anim_lobo.get_animation("Correr").loop_mode == Animation.LOOP_LINEAR
		and anim_lobo.get_animation("Morder").loop_mode == Animation.LOOP_NONE)
	_comprobar("clips de Warrok mapeados (idle, walk, run, ataques, block, hurt, die)",
		String(warrok.call("_clip_de", "ataque_manotazo")) == "attack"
		and String(warrok.call("_clip_de", "ataque_punetazo")) == "attack2"
		and String(warrok.call("_clip_de", "ataque_patada")) == "attack3"
		and String(warrok.call("_clip_de", "idle")) == "idle"
		and String(warrok.call("_clip_de", "block")) == "block"
		and String(warrok.call("_clip_de", "die")) == "die")
	# El lobo monta el modelo del lobo y Warrok el suyo (no están intercambiados).
	var modelo_lobo := lobo1.get("_modelo") as Node3D
	var modelo_warrok := warrok.get("_modelo") as Node3D
	_comprobar("el lobo monta lobo_negro.glb y Warrok monta warrok.glb",
		modelo_lobo != null and modelo_warrok != null
		and modelo_lobo.scene_file_path == "res://assets/characters/lobo/lobo_negro.glb"
		and modelo_warrok.scene_file_path == "res://assets/characters/warrok/warrok.glb"
		and lobo1.definicion.cuerpo.modelo_3d.resource_path
			== "res://assets/characters/lobo/lobo_negro.glb"
		and warrok.definicion.cuerpo.modelo_3d.resource_path
			== "res://assets/characters/warrok/warrok.glb",
		"lobo=%s warrok=%s" % [
			modelo_lobo.scene_file_path if modelo_lobo != null else "sin modelo",
			modelo_warrok.scene_file_path if modelo_warrok != null else "sin modelo"])

	# Guías de debug F2 creadas para todos los enemigos 3D del valle.
	for nombre_guia in ["GuiaDebug3D_Warrok", "GuiaDebug3D_Lobo1",
			"GuiaDebug3D_Lobo2", "GuiaDebug3D_Objetivo3D"]:
		_comprobar("guía debug %s montada" % nombre_guia,
			escena.get_node_or_null(nombre_guia) != null)

	# --- El lobo 3D percibe, persigue, muerde, reacciona y muere.
	var heroe := escena.get_node("Heroe") as CharacterBody3D
	var estado := root.get_node("Estado")
	heroe.set("control_habilitado", false)
	var cruce: Vector3 = escena.call("punto_ruta", "RUTA_Cruce_Central")
	heroe.global_position = cruce + Vector3(0.0, 0.45, 0.0)
	heroe.velocity = Vector3.ZERO
	heroe.rotation.y = 0.0
	for _i in 30:
		await physics_frame
	estado.set("ps", float(estado.get("ps_max")))
	estado.call("emit_signal", "cambio")
	var ps_inicial := float(estado.get("ps"))
	var lobo := load("res://scenes/lobo.tscn").instantiate() as EnemigoValle
	escena.add_child(lobo)
	lobo.global_position = heroe.global_position + Vector3(0.0, 0.3, -4.0)
	var accion_vista := ""
	var ataque_id := ""
	var clip_ataque := ""
	for _i in 120:
		await physics_frame
		if String(lobo.get("_accion")) == "ataque":
			accion_vista = "ataque"
			var def := lobo.get("_def_ataque") as DefinicionAtaque
			if def != null:
				ataque_id = def.id
			clip_ataque = String(lobo.get("_anim_actual"))
		if float(estado.get("ps")) < ps_inicial:
			break
	_comprobar("lobo 3D detecta al héroe y entra en combate",
		bool(lobo.get("_en_combate")))
	_comprobar("lobo 3D ataca con Morder y hace daño real (15)",
		accion_vista == "ataque" and ataque_id == "ataque_mordisco"
		and clip_ataque == "Morder" and float(estado.get("ps")) < ps_inicial,
		"ps %.0f -> %.0f" % [ps_inicial, float(estado.get("ps"))])

	# Reacción al daño, muerte y restauración.
	for _i in 90:
		await physics_frame
		if String(lobo.get("_accion")) == "":
			break
	lobo.call("recibir_dano_3d", 10.0, heroe)
	_comprobar("lobo 3D recibe daño y reacciona con hurt",
		is_equal_approx(lobo.vida, 30.0) and String(lobo.get("_accion")) == "hurt"
		and String(lobo.get("_anim_actual")) == "Recibir_Dano",
		"vida=%.0f accion=%s clip=%s" % [lobo.vida, String(lobo.get("_accion")),
			String(lobo.get("_anim_actual"))])
	for _i in 60:
		await physics_frame
		if String(lobo.get("_accion")) == "":
			break
	_comprobar("lobo 3D vuelve a idle tras hurt",
		String(lobo.get("_accion")) == "" and String(lobo.get("_anim_actual")) == "Idle")
	lobo.call("recibir_dano_3d", 1000.0, heroe)
	_comprobar("lobo 3D muere con Morir",
		bool(lobo.get("_muerto")) and String(lobo.get("_accion")) == "die"
		and String(lobo.get("_anim_actual")) == "Morir")
	lobo.call("restaurar")
	_comprobar("lobo 3D se restaura a vida llena e idle",
		not bool(lobo.get("_muerto")) and is_equal_approx(lobo.vida, 40.0)
		and String(lobo.get("_anim_actual")) == "Idle")
	lobo.queue_free()
	await process_frame

	# --- Warrok 3D: ataca con su combo, recibe daño y puede aturdirse (parry).
	estado.set("ps", float(estado.get("ps_max")))
	estado.call("emit_signal", "cambio")
	for _i in 40:
		await physics_frame
		if String(heroe.get("_accion")) == "":
			break
	var ps_w := float(estado.get("ps"))
	var warrok_prueba := load("res://scenes/warrok.tscn").instantiate() as EnemigoValle
	escena.add_child(warrok_prueba)
	warrok_prueba.global_position = heroe.global_position + Vector3(0.0, 0.3, -4.2)
	var ataques_vistos := {}
	var clip_warrok := ""
	for _i in 300:
		await physics_frame
		if String(warrok_prueba.get("_accion")) == "ataque":
			var def := warrok_prueba.get("_def_ataque") as DefinicionAtaque
			if def != null:
				ataques_vistos[def.id] = true
				clip_warrok = String(warrok_prueba.get("_anim_actual"))
		if ataques_vistos.size() >= 3:
			break
	_comprobar("Warrok 3D encadena su combo de tres golpes con sus clips",
		ataques_vistos.has("ataque_manotazo") and ataques_vistos.has("ataque_punetazo")
		and ataques_vistos.has("ataque_patada")
		and clip_warrok in ["attack", "attack2", "attack3"],
		"ataques=%s clip=%s" % [str(ataques_vistos.keys()), clip_warrok])
	_comprobar("Warrok 3D hace daño al héroe",
		float(estado.get("ps")) < ps_w,
		"ps %.0f -> %.0f" % [ps_w, float(estado.get("ps"))])
	warrok_prueba.call("aturdir", 0.5)
	_comprobar("Warrok 3D entra en aturdimiento (parry)",
		String(warrok_prueba.get("_accion")) == "stun")
	for _i in 60:
		await physics_frame
		if String(warrok_prueba.get("_accion")) != "stun":
			break
	_comprobar("Warrok 3D sale del aturdimiento",
		String(warrok_prueba.get("_accion")) != "stun")
	warrok_prueba.call("restaurar")
	_comprobar("Warrok 3D se restaura",
		not bool(warrok_prueba.get("_muerto"))
		and is_equal_approx(warrok_prueba.vida, 180.0))

	escena.queue_free()
	await process_frame
	print("enemigos_3d: fallos=%d" % _fallos)
	quit(1 if _fallos > 0 else 0)
