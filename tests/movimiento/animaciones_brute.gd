extends SceneTree
## Animaciones de Brute: comprueba que el GLB contiene todos los clips del set
## (los 43 previos + los 31 nuevos horneados desde assets/moves/Brute y
## assets/source), que las claves lógicas están registradas en
## definiciones/artzai.tres, que scenes/artzai.tscn ya no duplica el mapa y que
## el héroe lo hereda completo en capas; además, que cada clip entra en el
## AnimationTree del héroe y se puede reproducir por su nombre lógico.

const CLIPS_ANTERIORES := [
	"attack3_simple", "block", "block_react", "cast", "cast_walk",
	"change_direction", "crouch_idle", "crouch_walk", "crouch_walk_back",
	"crouch_walk_left", "crouch_walk_right", "defense_walk",
	"defense_walk_back", "defense_walk_left", "defense_walk_right", "die",
	"die_back", "die_forward", "estocada", "hurt", "hurt_left", "hurt_right",
	"idle", "idle_unarmed", "item", "levantarse", "roll", "run", "run_back",
	"run_back_fijado", "run_fijado", "run_left", "run_right", "run_turn_180",
	"standing_melee_attack_backhand", "standing_melee_combo_attack_ver_3_1",
	"standing_melee_combo_attack_ver_3_2",
	"standing_melee_run_jump_attack", "walk", "walk_back", "walk_left",
	"walk_right", "walk_unarmed",
]

const CLIPS_NUEVOS := [
	"closing", "dodging", "hit_to_body", "injured_stumble_idle",
	"standing_2h_magic_attack_01", "standing_disarm_over_shoulder",
	"standing_disarm_underarm", "standing_idle_looking_ver_1",
	"standing_idle_looking_ver_2", "standing_jump",
	"standing_melee_attack_360_high", "standing_melee_attack_360_low",
	"standing_melee_attack_horizontal", "standing_melee_attack_kick_ver_2",
	"standing_melee_combo_attack_ver_1",
	"standing_melee_combo_attack_ver_1_1",
	"standing_melee_combo_attack_ver_2", "standing_taunt_chest_thump",
	"standing_turn_left_90", "standing_turn_right_90",
	"standing_walk_left", "standing_walk_right",
	"unarmed_equip_over_shoulder", "unarmed_equip_underarm",
	"unarmed_idle_looking_ver_1", "unarmed_idle_looking_ver_2",
	"unarmed_jump", "unarmed_jump_running", "unarmed_turn_left_90",
	"unarmed_turn_right_90", "unarmed_walk_back",
]

var fallos := 0


func _initialize() -> void:
	var todos: Array = CLIPS_ANTERIORES + CLIPS_NUEVOS
	var en_glb := _clips_glb("res://assets/characters/brute/brute.glb")
	print("glb: clips=", en_glb.size(), " esperados=", todos.size(),
		" (esperado >= ", todos.size(), ")")
	for clip in todos:
		_check(en_glb.has(clip), "el GLB contiene %s" % clip)
	_check(en_glb.size() == todos.size(),
		"el GLB no trae clips inesperados (%d)" % en_glb.size())

	var def := load("res://definiciones/artzai.tres") as DefinicionPersonaje
	_check(def != null and def.cuerpo != null, "carga artzai.tres")
	var mapa_def: Dictionary = def.cuerpo.animaciones_3d if def and def.cuerpo else {}
	_check(_mapa_escena().is_empty(),
		"artzai.tscn ya no declara animaciones_3d (lo hereda de artzai.tres)")
	for clave in todos:
		_check(str(mapa_def.get(clave, "")) == clave,
			"artzai.tres mapea %s" % clave)
	for clave in mapa_def:
		_check(en_glb.has(str(mapa_def[clave])),
			"el clip mapeado %s existe en el GLB" % str(mapa_def[clave]))

	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node2D = escena.get_node("Mundo/Artzai")
	heroe.set_physics_process(false)
	var mapa_heroe: Dictionary = heroe.get("animaciones_3d")
	_check(mapa_heroe.size() == mapa_def.size(),
		"el héroe hereda el mapa completo de artzai.tres (%d/%d claves)"
		% [mapa_heroe.size(), mapa_def.size()])
	for clave in mapa_def:
		_check(str(mapa_heroe.get(clave, "")) == str(mapa_def[clave]),
			"el héroe hereda el clip %s" % clave)
	var animacion = heroe.get("animacion")
	var cuerpo = heroe.get("_cuerpo")
	_check(cuerpo != null, "el héroe monta el cuerpo 3D")
	if cuerpo == null:
		_finalizar()
		return
	var ap: AnimationPlayer = cuerpo.get("_ap")
	var entradas: Dictionary = cuerpo.get("_entradas")
	var arbol: AnimationTree = cuerpo.get("_arbol")
	_check(ap != null and arbol != null, "el cuerpo trae AnimationPlayer y árbol")
	if ap == null or arbol == null:
		_finalizar()
		return

	var faltan_tracks := 0
	for clip in todos:
		_check(ap.has_animation(clip), "el AnimationPlayer carga %s" % clip)
		if not ap.has_animation(clip):
			continue
		var anim := ap.get_animation(clip)
		_check(anim != null and anim.length > 0.0,
			"%s tiene duración" % clip)
		_check(anim.get_track_count() > 0, "%s tiene pistas" % clip)
		faltan_tracks += _tracks_faltantes(ap, anim)
		_check(bool(cuerpo.call("tiene", clip)),
			"cuerpo.tiene(%s)" % clip)
		_check(bool(animacion.call("puede", clip)),
			"animacion.puede(%s)" % clip)
		_check(entradas.has(ArbolAnimacion.entrada_de(clip)),
			"el árbol tiene la entrada %s" % ArbolAnimacion.entrada_de(clip))
		_check(cuerpo.call("_longitud", clip) > 0.0,
			"_longitud(%s) > 0" % clip)
	print("tracks faltantes: ", faltan_tracks, " (esperado 0)")
	_check(faltan_tracks == 0, "todas las pistas apuntan a nodos del modelo")

	# Cada clave lógica nueva se reproduce por su nombre en el árbol.
	var reproducidas := 0
	for clave in CLIPS_NUEVOS:
		animacion.call("poner", "idle", true)
		animacion.call("poner", clave, true)
		if str(cuerpo.call("entrada_actual")) == ArbolAnimacion.entrada_de(clave):
			reproducidas += 1
		else:
			_check(false, "%s no entra en el árbol (entrada=%s)"
				% [clave, cuerpo.call("entrada_actual")])
	print("nuevas reproducidas: ", reproducidas, "/", CLIPS_NUEVOS.size(),
		" (esperado ", CLIPS_NUEVOS.size(), ")")
	_check(reproducidas == CLIPS_NUEVOS.size(),
		"todas las claves nuevas se reproducen por su clave lógica")
	_finalizar()


func _check(ok: bool, mensaje: String) -> void:
	if not ok:
		fallos += 1
		print("FALLO: ", mensaje)


func _finalizar() -> void:
	print("animaciones_brute: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _clips_glb(ruta: String) -> Dictionary:
	var salida := {}
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return salida
	f.seek(12)
	var largo := f.get_32()
	f.get_32()
	var json: Variant = JSON.parse_string(f.get_buffer(largo).get_string_from_utf8())
	if json is Dictionary:
		var datos: Dictionary = json
		for a in datos.get("animations", []):
			salida[str(a.get("name", ""))] = true
	salida.erase("")
	return salida


func _mapa_escena() -> Dictionary:
	var packed := load("res://scenes/artzai.tscn") as PackedScene
	if packed == null:
		return {}
	var estado := packed.get_state()
	for j in estado.get_node_property_count(0):
		if estado.get_node_property_name(0, j) == &"animaciones_3d":
			var valor: Variant = estado.get_node_property_value(0, j)
			if valor is Dictionary:
				var mapa: Dictionary = valor
				return mapa
	return {}


func _tracks_faltantes(ap: AnimationPlayer, anim: Animation) -> int:
	var raiz: Node = ap.get_node_or_null(ap.root_node)
	if raiz == null:
		raiz = ap.get_parent()
	if raiz == null:
		return 0
	var faltan := 0
	var vistos := {}
	for i in anim.get_track_count():
		var ruta := String(anim.track_get_path(i))
		var nodo := ruta.get_slice(":", 0)
		if nodo == "" or vistos.has(nodo):
			continue
		vistos[nodo] = true
		if raiz.get_node_or_null(NodePath(nodo)) == null:
			faltan += 1
	return faltan
