extends SceneTree
## Herencia por capas de todos los personajes (héroe y enemigos): una escena
## hereda los valores de su DefinicionPersonaje (incluidos movimiento, cuerpo,
## ataques, clips, esquivas y magias). Solo gana la escena si escribe ese campo
## explícitamente en la escena del personaje o en la que lo instancia. En los
## diccionarios (animaciones_3d, mezclas_animacion, fases_golpe,
## impactos_golpe) lo explícito de la escena pisa solo sus claves y el resto se
## hereda de la definición.

const RUTA_TMP := "user://capas_tmp.tscn"
const RUTA_TMP_HEROE := "user://capas_heroe_tmp.tscn"

var fallos := 0


func _initialize() -> void:
	var def: DefinicionPersonaje = load("res://definiciones/warrok.tres")
	var m := def.movimiento

	# Escena base sola: todo de la definición.
	var base: Node = load("res://scenes/warrok.tscn").instantiate()
	root.add_child(base)
	await process_frame
	_check(is_equal_approx(base.walk_speed, m.walk_speed),
		"base: walk_speed de la definición (%.0f)" % base.walk_speed)
	_check(is_equal_approx(base.multiplicador_correr, m.multiplicador_correr),
		"base: multiplicador_correr de la definición")
	_check(is_equal_approx(base.vida_max, def.vida_base), "base: vida de la definición")
	_check(is_equal_approx(base.escala_heroe, def.ia.ajustes.escala),
		"base: escala de la ficha de IA")
	_check(is_equal_approx(base.distancia_ataque, def.ia.ajustes.distancia_ataque),
		"base: distancia de ataque de la ficha de IA")
	_check(base.fases_golpe.get("ataque_manotazo") == def.ataque_por_id("ataque_manotazo").clip.tramo_golpe()
		and is_equal_approx(float(base.impactos_golpe.get("ataque_manotazo", -1.0)),
			def.ataque_por_id("ataque_manotazo").clip.contacto),
		"base: tramos e impacto de golpe derivados del clip del ataque")
	_check(not base.sobrescrito_en_escena(&"walk_speed"), "base: nada sobrescrito")
	base.queue_free()

	# Escena que instancia a Warrok y le cambia dos valores a mano.
	var escena := Node2D.new()
	escena.name = "EscenaCapas"
	var w: Node = load("res://scenes/warrok.tscn").instantiate()
	escena.add_child(w)
	w.owner = escena
	w.set("walk_speed", 55.0)
	w.set("ps_max", 999.0)
	var empaquetada := PackedScene.new()
	empaquetada.pack(escena)
	ResourceSaver.save(empaquetada, RUTA_TMP)
	escena.free()
	var cargada: Node = (load(RUTA_TMP) as PackedScene).instantiate()
	root.add_child(cargada)
	await process_frame
	var inst: Node = cargada.get_node("Warrok")
	_check(is_equal_approx(inst.walk_speed, 55.0),
		"instancia: walk_speed sobrescrito manda (%.0f)" % inst.walk_speed)
	_check(is_equal_approx(inst.vida_max, 999.0),
		"instancia: ps_max sobrescrito manda (%.0f)" % inst.vida_max)
	_check(is_equal_approx(inst.multiplicador_correr, m.multiplicador_correr),
		"instancia: lo no tocado sigue saliendo de la definición")
	_check(is_equal_approx(inst.escala_heroe, def.ia.ajustes.escala),
		"instancia: la escala sigue saliendo de la ficha de IA")

	# ---------------------------------------------------------- Héroe ----
	# El héroe usa el mismo modo capas: todo sale de definiciones/artzai.tres y
	# su escena ya no duplica parámetros.
	var def_h: DefinicionPersonaje = load("res://definiciones/artzai.tres")
	var hm := def_h.movimiento
	var hc := def_h.cuerpo
	var heroe: Node = load("res://scenes/artzai.tscn").instantiate()
	root.add_child(heroe)
	await process_frame
	_check(heroe.call("_usa_capas_definicion"), "el héroe usa el modo capas")
	_check(is_equal_approx(float(heroe.get("walk_speed")), hm.walk_speed)
		and is_equal_approx(float(heroe.get("walk_speed")), 75.0),
		"héroe: walk_speed de la definición (%.0f)" % heroe.get("walk_speed"))
	_check(is_equal_approx(float(heroe.get("velocidad_anim_caminar")), hm.velocidad_anim_caminar)
		and is_equal_approx(float(heroe.get("velocidad_anim_correr")), hm.velocidad_anim_correr)
		and is_equal_approx(float(heroe.get("velocidad_anim_ataque")), hm.velocidad_anim_ataque)
		and is_equal_approx(float(heroe.get("velocidad_anim_esquivar")), hm.velocidad_anim_esquivar),
		"héroe: velocidades de animación de la definición")
	_check(is_equal_approx(float(heroe.get("multiplicador_velocidad_ataque")),
			hm.multiplicador_velocidad_ataque)
		and is_equal_approx(float(heroe.get("duracion_ataque")), hm.duracion_ataque)
		and is_equal_approx(float(heroe.get("recuperacion_tras_combo")), hm.recuperacion_tras_combo)
		and is_equal_approx(float(heroe.get("carga_primer_ataque")), hm.carga_primer_ataque),
		"héroe: ajustes de ataque base de la definición (×%.2f)" % hm.multiplicador_velocidad_ataque)
	_check(is_equal_approx(float(heroe.get("pose_bloqueo")), hm.pose_bloqueo)
		and is_equal_approx(float(heroe.get("pose_lanzar")), hm.pose_lanzar)
		and is_equal_approx(float(heroe.get("pose_bloqueo")), 0.0)
		and is_equal_approx(float(heroe.get("pose_lanzar")), 0.9),
		"héroe: poses de bloqueo/lanzamiento migradas a la definición (%.1f/%.1f)"
			% [heroe.get("pose_bloqueo"), heroe.get("pose_lanzar")])
	_check(heroe.get("modelo_3d") == hc.modelo_3d,
		"héroe: modelo 3D de la definición de cuerpo")
	_check(not heroe.sobrescrito_en_escena(&"walk_speed")
		and not heroe.sobrescrito_en_escena(&"fases_golpe")
		and not heroe.sobrescrito_en_escena(&"animaciones_3d"),
		"héroe: scenes/artzai.tscn no declara parámetros heredados")

	# Mapeo de animaciones completo heredado (la escena ya no lo duplica).
	var anims: Dictionary = heroe.get("animaciones_3d")
	_check(anims.size() == hc.animaciones_3d.size() and anims == hc.animaciones_3d,
		"héroe: hereda animaciones_3d completo (%d clips)" % anims.size())

	# Mezclas de animación migradas a DefinicionCuerpo.
	var mezclas: Dictionary = heroe.get("mezclas_animacion")
	_check(mezclas == hc.mezclas_animacion
		and is_equal_approx(float(mezclas.get(
			"idle>standing_melee_combo_attack_ver_3_1", -1.0)), 0.1)
		and is_equal_approx(float(mezclas.get(
			"standing_melee_combo_attack_ver_3_1>idle", -1.0)), 0.25),
		"héroe: hereda mezclas_animacion de la definición (%d entradas)" % mezclas.size())

	# Marcas de golpe: de los clips de todos los ataques y de DefinicionCuerpo
	# para clips sin ataque.
	var fases: Dictionary = heroe.get("fases_golpe")
	var impactos: Dictionary = heroe.get("impactos_golpe")
	var clip_backhand := def_h.ataque_por_id("ataque_cargado").clip
	_check(fases.get("standing_melee_attack_backhand") == clip_backhand.tramo_golpe()
		and is_equal_approx(float(impactos.get("standing_melee_attack_backhand", -1.0)),
			clip_backhand.contacto),
		"héroe: marcas del clip del ataque cargado desde su DefinicionClip")
	_check(fases.get("standing_melee_combo_attack_ver_3_1") == [0.3, 0.44]
		and is_equal_approx(float(impactos.get("standing_melee_combo_attack_ver_3_1", -1.0)), 0.4)
		and fases.get("standing_melee_combo_attack_ver_3_2") == [0.31, 0.62]
		and is_equal_approx(float(impactos.get("standing_melee_combo_attack_ver_3_2", -1.0)), 0.46)
		and fases.get("standing_melee_run_jump_attack") == [0.33, 0.43]
		and is_equal_approx(float(impactos.get("standing_melee_run_jump_attack", -1.0)), 0.37)
		and fases.get("estocada") == [0.25, 0.35]
		and is_equal_approx(float(impactos.get("estocada", -1.0)), 0.3),
		"héroe: marcas derivadas de los clips de todos sus ataques")
	_check(fases.get("attack3_simple") == [0.34, 0.43]
		and is_equal_approx(float(impactos.get("attack3_simple", -1.0)), 0.39)
		and hc.fases_golpe.get("attack3_simple") == [0.34, 0.43],
		"héroe: conserva las marcas de DefinicionCuerpo para clips sin ataque")

	# Override explícito del héroe en una escena que lo instancia: lo escrito
	# manda en ese campo y los diccionarios se fusionan por claves.
	var escena_h := Node2D.new()
	escena_h.name = "EscenaCapasHeroe"
	var h: Node = load("res://scenes/artzai.tscn").instantiate()
	escena_h.add_child(h)
	h.owner = escena_h
	h.set("walk_speed", 150.0)
	h.set("fases_golpe", {"standing_melee_attack_backhand": [0.1, 0.2]})
	h.set("mezclas_animacion", {"idle>walk": 0.33})
	h.set("animaciones_3d", {"idle": "idle_unarmed"})
	var empaquetada_h := PackedScene.new()
	empaquetada_h.pack(escena_h)
	ResourceSaver.save(empaquetada_h, RUTA_TMP_HEROE)
	escena_h.free()
	var cargada_h: Node = (load(RUTA_TMP_HEROE) as PackedScene).instantiate()
	root.add_child(cargada_h)
	await process_frame
	var inst_h: Node = cargada_h.get_node("Artzai")
	_check(is_equal_approx(float(inst_h.get("walk_speed")), 150.0),
		"héroe instancia: walk_speed explícito manda (%.0f)" % inst_h.get("walk_speed"))
	_check(is_equal_approx(float(inst_h.get("multiplicador_velocidad_ataque")),
			hm.multiplicador_velocidad_ataque),
		"héroe instancia: lo no tocado sigue saliendo de la definición")
	var fases_i: Dictionary = inst_h.get("fases_golpe")
	_check(fases_i.get("standing_melee_attack_backhand") == [0.1, 0.2],
		"héroe instancia: la clave explícita de fases_golpe pisa la definición")
	_check(fases_i.get("standing_melee_combo_attack_ver_3_1") == [0.3, 0.44]
		and fases_i.get("attack3_simple") == [0.34, 0.43],
		"héroe instancia: el resto de claves de fases_golpe se hereda")
	var mezclas_i: Dictionary = inst_h.get("mezclas_animacion")
	_check(is_equal_approx(float(mezclas_i.get("idle>walk", -1.0)), 0.33)
		and is_equal_approx(float(mezclas_i.get(
			"idle>standing_melee_combo_attack_ver_3_1", -1.0)), 0.1),
		"héroe instancia: mezclas_animacion se fusiona (escena pisa su clave)")
	var anims_i: Dictionary = inst_h.get("animaciones_3d")
	_check(anims_i.size() == hc.animaciones_3d.size()
		and str(anims_i.get("idle", "")) == "idle_unarmed"
		and str(anims_i.get("walk", "")) == "walk",
		"héroe instancia: animaciones_3d se fusiona (escena pisa idle y hereda el resto)")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_TMP))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_TMP_HEROE))
	print("definicion_capas: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
