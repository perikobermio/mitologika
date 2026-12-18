extends SceneTree
## Lobo Negro: ficha de enemigo, modelo 3D con esqueleto, animaciones
## `Idle` / `Correr` / `Morder`, mordisco con ventana de parry y escena lista
## para instanciar como enemigo.

var fallos := 0


func _initialize() -> void:
	var def := load("res://definiciones/lobo.tres") as DefinicionPersonaje
	_check(def != null, "carga definiciones/lobo.tres")
	if def == null:
		_finalizar()
		return
	_check(def.nombre == "lobo", "la ficha se llama lobo")
	_check(def.grupo_propio == "enemigos" and def.grupo_objetivos == "heroe",
		"es enemigo del héroe")
	_check(def.cuerpo != null and def.cuerpo.modelo_3d != null,
		"declara el modelo lobo_negro.glb")
	_check(def.cuerpo != null and def.cuerpo.usar_fases_ataque,
		"usa fases de ataque por contacto real")
	_check(def.cuerpo != null and def.cuerpo.estela == DefinicionCuerpo.Estela.NINGUNA,
		"sin arma no dibuja estela de viento")
	var ia := def.ia
	_check(ia != null and ia.id == "enemy/weak_fast_1",
		"declara su propia ficha de IA enemy/weak_fast_1")
	_check(ia != null and ia.resource_path == "res://definiciones/ia/enemy/weak_fast_1.tres",
		"la IA vive en definiciones/ia/enemy/weak_fast_1.tres")
	if ia:
		_check(ia.combate != null and ia.combate.perfiles.size() == 1,
			"la IA tiene un perfil de ataque: el mordisco")
		_check(ia.movimiento != null and ia.movimiento.correr_patrulla == false,
			"patrulla andando y persigue corriendo")
		_check(ia.combate != null and ia.combate.correr_persecucion,
			"persigue corriendo para acercarse rápido")
		_check(ia.combate != null and not ia.combate.puede_bloquear
			and is_zero_approx(ia.combate.probabilidad_esquiva)
			and is_zero_approx(ia.combate.bloqueo_probabilidad),
			"bestia sin guardia ni esquiva reactiva")
		_check(ia.combate != null and ia.combate.strafe
			and ia.combate.strafe_duracion > 0.0 and ia.combate.strafe_pausa > 0.0
			and ia.combate.strafe_rapidez <= 0.3,
			"strafe intermitente y muy lento (%.2f de velocidad)" % ia.combate.strafe_rapidez)
		_check(ia.combate != null and ia.combate.grupo_activo
			and ia.combate.max_atacantes == 1 and ia.combate.flanquear_por_detras,
			"manada coordinada: un atacante y flanqueo por detrás")
		_check(ia.ajustes != null and ia.ajustes.escala > 0.0,
			"la escala del arquetipo está declarada")
	var combo := def.combo_por_defecto()
	_check(combo != null and combo.id == "mordisco_lobo" and combo.total() == 1,
		"el combo por defecto es un único mordisco")
	if combo:
		var atk := combo.ataque(1)
		_check(atk != null and atk.id == "ataque_mordisco", "el golpe es ataque_mordisco")
		if atk:
			_check(atk.nombre != "", "el mordisco tiene nombre visible")
			_check(atk.clip != null and atk.clip.animacion == "ataque_mordisco",
				"el mordisco tiene su DefinicionClip")
			_check(atk.parryable and atk.ventana_parry >= 0.12 and atk.ventana_parry <= 0.15,
				"mordisco parryable con ventana legible")
			_check(atk.anticipacion_efectiva() >= 0.35,
				"el mordisco se telegrafía (%.2f s)" % atk.anticipacion_efectiva())
			_check(atk.zona != null and atk.zona.forma == DefinicionZona.Forma.CONO
				and atk.zona.radio > 0.0, "zona de mordisco en cono")

	var escena := load("res://scenes/lobo.tscn") as PackedScene
	_check(escena != null, "carga scenes/lobo.tscn")
	if escena == null:
		_finalizar()
		return
	var lobo: Node = escena.instantiate()
	root.add_child(lobo)
	for i in 8:
		await process_frame
	_check(lobo is CharacterBody2D, "la escena monta un CharacterBody2D con IA")
	_check(lobo.get("definicion") == def, "la escena usa la ficha del lobo")
	_check(not bool(lobo.get("sparring")) and not bool(lobo.get("estatico")),
		"nace como enemigo móvil, no como sparring")
	_check(lobo.is_in_group("enemigos"), "termina en el grupo enemigos")
	_check(is_equal_approx(float(lobo.get("vida_max")), def.vida_base),
		"la vida sale de la ficha")
	_check(lobo.cerebro != null and not lobo.cerebro.usando_legado(),
		"tiene cerebro de IA con definición")
	var animacion = lobo.get("animacion")
	var cuerpo = animacion.get("cuerpo") if animacion else null
	_check(cuerpo != null, "el cuerpo 3D se monta en la escena")
	if cuerpo:
		var ap = cuerpo.get("_ap")
		_check(ap != null, "el modelo trae AnimationPlayer")
		if ap:
			var nombres: PackedStringArray = ap.get_animation_list()
			for clip in ["Idle", "Correr", "Morder", "Recibir_Dano", "Morir"]:
				_check(nombres.has(clip), "el GLB contiene el clip %s" % clip)
				if nombres.has(clip):
					var a = ap.get_animation(clip)
					_check(a != null and a.length > 0.0, "el clip %s tiene duración" % clip)
			if nombres.has("Correr"):
				_check(ap.get_animation("Correr").loop_mode == Animation.LOOP_LINEAR,
					"Correr está marcada en bucle")
			if nombres.has("Idle"):
				_check(ap.get_animation("Idle").loop_mode == Animation.LOOP_LINEAR,
					"Idle está marcada en bucle")
			if nombres.has("Morder"):
				_check(ap.get_animation("Morder").loop_mode == Animation.LOOP_NONE,
					"Morder no está marcada en bucle")
			# Las pistas deben tener movimiento real, no un fotograma constante.
			for clip in ["Correr", "Idle", "Morder"]:
				if not nombres.has(clip):
					continue
				var anim_clip: Animation = ap.get_animation(clip)
				var hueso := "front_upper.L" if clip == "Correr" else ("chest" if clip == "Idle" else "jaw")
				var pista := anim_clip.find_track("Rig/Skeleton3D:%s" % hueso,
					Animation.TYPE_ROTATION_3D)
				_check(pista >= 0 and anim_clip.track_get_key_count(pista) > 1,
					"%s anima de verdad el hueso %s (%d claves)" % [clip, hueso,
						anim_clip.track_get_key_count(pista) if pista >= 0 else 0])
			# El mordisco avanza el cuerpo hacia delante y lo devuelve al punto de partida.
			if nombres.has("Morder"):
				var anim_morder: Animation = ap.get_animation("Morder")
				var pista_raiz := anim_morder.find_track("Rig/Skeleton3D:root",
					Animation.TYPE_POSITION_3D)
				_check(pista_raiz >= 0 and anim_morder.track_get_key_count(pista_raiz) > 2,
					"Morder desplaza la raíz (track de posición)")
				if pista_raiz >= 0 and anim_morder.track_get_key_count(pista_raiz) > 2:
					var n_claves := anim_morder.track_get_key_count(pista_raiz)
					var inicio: Vector3 = anim_morder.track_get_key_value(pista_raiz, 0)
					var fin: Vector3 = anim_morder.track_get_key_value(pista_raiz, n_claves - 1)
					var max_avance := 0.0
					var max_salto := 0.0
					for i in n_claves:
						var p: Vector3 = anim_morder.track_get_key_value(pista_raiz, i)
						max_avance = maxf(max_avance,
							Vector2(p.x - inicio.x, p.z - inicio.z).length())
						max_salto = maxf(max_salto, p.y - inicio.y)
					_check(inicio.distance_to(fin) < 0.01,
						"Morder vuelve a la posición inicial (%.3f m de desvío)" % inicio.distance_to(fin))
					_check(max_avance > 2.5,
						"Morder se lanza hacia delante (%.2f m de avance máximo)" % max_avance)
					_check(max_salto > 0.4,
						"Morder pega un salto (%.2f m de altura máxima)" % max_salto)
			_check(str(cuerpo.get("animaciones").get("idle", "")) == "Idle",
				"idle se mapea a Idle")
			_check(str(cuerpo.get("animaciones").get("run", "")) == "Correr",
				"run se mapea a Correr")
			_check(str(cuerpo.get("animaciones").get("ataque_mordisco", "")) == "Morder",
				"ataque_mordisco se mapea a Morder")
			_check(str(cuerpo.get("animaciones").get("hurt", "")) == "Recibir_Dano",
				"hurt se mapea a Recibir_Dano")
			_check(str(cuerpo.get("animaciones").get("die", "")) == "Morir",
				"die se mapea a Morir")
			_check(bool(cuerpo.call("tiene", "idle"))
				and bool(cuerpo.call("tiene", "run"))
				and bool(cuerpo.call("tiene", "ataque_mordisco"))
				and bool(cuerpo.call("tiene", "hurt"))
				and bool(cuerpo.call("tiene", "die")),
				"el cuerpo reconoce idle, run, ataque_mordisco, hurt y die")
		_check(cuerpo.get("usar_fases_ataque"), "el cuerpo golpea con fases")
		var fases: Dictionary = lobo.get("fases_golpe")
		var impactos: Dictionary = lobo.get("impactos_golpe")
		var tramo: Array = fases.get("ataque_mordisco", [])
		var impacto := float(impactos.get("ataque_mordisco", -1.0))
		_check(tramo.size() == 2 and impacto > 0.0 and impacto < 1.0,
			"hay tramo e impacto para ataque_mordisco (%.3f)" % impacto)
		if tramo.size() == 2:
			_check(impacto >= float(tramo[0]) and impacto <= float(tramo[1]),
				"el contacto cae dentro del barrido")
	if cuerpo and lobo.cerebro != null:
		# Comprueba que el cerebro puede pedir el mordisco y que el cuerpo lo reproduce.
		lobo.cerebro.modos.cambiar(MaquinaModosIA.COMBATE)
		lobo.set("_cooldown", 0.0)
		var ok: bool = lobo.combate.empezar_ataque(1)
		_check(ok, "el lobo puede iniciar el mordisco")
		if ok:
			_check(lobo.estados.accion == "attack", "el estado de acción es attack")
			_check(cuerpo.call("animacion_actual") == "ataque_mordisco",
				"la animación lógica activa es ataque_mordisco")
	lobo.queue_free()
	await process_frame
	_finalizar()


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("OK: ", mensaje)
	else:
		fallos += 1
		print("FALLO: ", mensaje)


func _finalizar() -> void:
	print("lobo: fallos=%d" % fallos)
	quit(1 if fallos > 0 else 0)
