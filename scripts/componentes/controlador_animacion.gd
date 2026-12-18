class_name ControladorAnimacion
extends ComponentePersonaje
## Papel de AnimationTree + Skeleton3D del roadmap: representa lo que decide el
## resto del personaje, sin decidir nada por su cuenta.
##
## Monta el cuerpo dentro de VisualRoot (`Visual`): el modelo 3D (cuerpo_3d.gd,
## con su Skeleton3D y AnimationPlayer en un SubViewport) o, si no hay modelo,
## los sprites 2D de 8 direcciones. También gestiona la escala por perspectiva,
## la orientación continua y las poses retenidas (bloqueo, magia).

const DIRS: Array[String] = ["n", "ne", "e", "se", "s", "so", "o", "no"]
const ANIMS := {"idle": true, "walk": true, "attack": false}
const RECORTE := Rect2i(128, 96, 256, 208)
const PIES := Vector2(256, 264)
const CUERPO_3D := preload("res://scripts/cuerpo_3d.gd")

## VisualRoot del roadmap.
var visual: Node2D
## Sprites 2D (se ocultan si hay modelo 3D).
var sprite: AnimatedSprite2D
## Cuerpo con el modelo 3D (CharacterModel + Skeleton3D + AnimationPlayer).
var cuerpo: Sprite2D
## Escala base del cuerpo (sin el achatado de cubrirse).
var escala_cuerpo := Vector2.ONE
## Escala actual por perspectiva (la usa escena.gd para la caja de oclusión).
var factor_perspectiva := 1.0
## Escala de profundidad sin `escala_heroe`: la usan movimiento y distancias
## para que una misma acción cubra las mismas "alturas" de personaje.
var factor_profundidad := 1.0
var _alto_mundo := 576.0
## Idle ambiental activo: el clip `idle_unarmed` se mantiene en bucle hasta
## que una entrada, acción, daño u otro cambio lo corte.
var _ambiental := false
## Mezclas base del cuerpo 3D para reaplicar solo los overrides de la ficha.
var _mezclas_base_cuerpo := {}


func configurar(p) -> void:
	super.configurar(p)
	visual = p.get_node("Visual")
	sprite = p.get_node("Visual/Sprite")


## Crea el cuerpo (modelo 3D o sprites), pone la animación de reposo y calcula
## la escala inicial por perspectiva.
func montar() -> void:
	var p = personaje
	if p.modelo_3d:
		_crear_cuerpo_3d()
	elif p.ruta_sprites != "":
		_build_frames()
		sprite.centered = false
		sprite.offset = Vector2(RECORTE.position) - PIES
		sprite.animation_finished.connect(func(): p._fin_accion(p._accion))
	else:
		push_warning("%s no tiene modelo 3D ni ruta de sprites" % p.name)
	poner("idle")
	_alto_mundo = _alto_del_mundo()
	factor_profundidad = _escala_para(p.global_position.y) if p.usar_perspectiva else 1.0
	factor_perspectiva = factor_profundidad * p.escala_heroe
	visual.scale = Vector2.ONE * factor_perspectiva


## Pone una animación (nombre lógico) mirando a la dirección actual.
func poner(nombre: String, al_instante := false) -> void:
	# Idle ambiental: mientras el reposo Unarmed está activo, `poner("idle")`
	# (lo llama la locomoción cada frame) no lo pisa. Cualquier otra animación
	# sí lo cancela.
	if _ambiental:
		if nombre == "idle":
			return
		if nombre != "idle_unarmed":
			_ambiental = false
	# Agachado: idle y walk/run se representan con los clips de cuclillas. La
	# dirección (atrás/lados) la resuelve `_variante_locomocion`.
	if personaje.agachado:
		if nombre == "idle" and puede("crouch_idle"):
			nombre = "crouch_idle"
		elif nombre in ["walk", "run"] and puede("crouch_walk"):
			nombre = "crouch_walk"
	var mov: ControladorMovimiento = personaje.movimiento
	if cuerpo:
		var variante := _variante_locomocion(nombre)
		cuerpo.poner(variante, mov.dir, al_instante)
		# El modelo 3D no está limitado a 8 direcciones: tras elegir la
		# animación se orienta al ángulo continuo de la mirada.
		cuerpo.orientar(mov.mira)
	else:
		if not nombre in ANIMS:
			nombre = "walk" if nombre == "run" else "idle"
		var clip := nombre + "_" + DIRS[mov.dir]
		# Un personaje oculto en la escena no monta cuerpo 3D ni sprites; si
		# alguna herramienta/tests le piden una animación, no hay nada que
		# reproducir y no debe escupir errores de AnimationPlayer.
		if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(clip):
			return
		sprite.play(clip)


## Entra en el idle ambiental: reproduce `idle_unarmed` en bucle y lo mantiene
## hasta que `detener_reposo()` o una animación distinta lo corten. Devuelve
## false si el modelo no trae el clip (el cerebro se queda en `idle`).
func empezar_reposo_ambiental() -> bool:
	if not puede("idle_unarmed"):
		return false
	poner("idle_unarmed")
	_ambiental = true
	return true


## Corta el idle ambiental en curso y vuelve al reposo que toque (con
## `idle` agachado se remapea a `crouch_idle`). Lo usan la entrada, el daño y
## el resto de interrupciones para no dejar el clip ambiental colgado.
func detener_reposo() -> void:
	if not _ambiental:
		return
	_ambiental = false
	poner("idle")


## ¿Está activo el idle ambiental? Evita re-dispararlo mientras dura.
func reposo_ambiental() -> bool:
	return _ambiental


## Animaciones de locomoción cuyo ritmo sigue a la velocidad real.
const LOCOMOCION := ["walk", "walk_back", "walk_left", "walk_right", "crouch_walk", "crouch_walk_back", "crouch_walk_left", "crouch_walk_right", "defense_walk", "defense_walk_back", "defense_walk_left", "defense_walk_right", "run", "run_back", "run_fijado", "run_back_fijado", "run_left", "run_right", "cast_walk"]


## Variante de marcha según el movimiento respecto a la mirada. Con objetivo
## fijado el personaje mira al enemigo y anda con `walk_back`/`walk_left`/
## `walk_right`. El héroe, mientras corre, usa la carrera normal (set Unarmed:
## `run`, `run_back`, `run_left`, `run_right`) encarando la dirección de avance
## y al dejar de correr vuelve a mirar al enemigo. Los giros de carrera
## (`change_direction`/`run_turn_180`) quedan desactivados.
func _variante_locomocion(nombre: String) -> String:
	if nombre not in ["walk", "run", "crouch_walk"]:
		return nombre
	var input: Vector2 = personaje._movimiento_para_animacion()
	if input.length() < 0.1:
		# Con el objetivo fijado, la carrera usa el set Standing aunque el
		# stick esté centrado (inercia al soltar). El héroe no: corre con el
		# set normal hacia donde avanza.
		if nombre == "run" and _foco_standing(nombre) and puede("run_fijado"):
			return "run_fijado"
		return nombre
	var rel := wrapf(ControladorMovimiento.angulo_de(input) - personaje.movimiento.mira, -PI, PI)
	return _variante_lado(nombre, input, rel)


## ¿Este clip de locomoción con objetivo fijado usa el set Standing mirando al
## enemigo? El héroe corriendo libre no: usa la carrera normal en su dirección
## de avance. El paso rápido (`paso`), aunque represente la marcha con `run`,
## conserva la mirada al enemigo y sus strafes laterales.
func _foco_standing(nombre: String) -> bool:
	return personaje._mirada_fija() \
		and not (nombre == "run" and personaje.estados.accion == "" \
			and personaje._corre_mirando_al_movimiento())


## Elige el clip lateral o de retroceso para una dirección de entrada y un
## desvío `rel` respecto a la mirada.
##
## Carrera: el héroe sin objetivo (y también con objetivo fijado, porque
## encara la dirección de avance) usa los clips Unarmed (`run`, `run_back`,
## `run_left/right`). El resto con objetivo fijado usa los Standing
## (`run_fijado`, `run_back_fijado`) y, de lado, los strafes frontales
## `walk_left/right`: el cuerpo sigue mirando al enemigo mientras las piernas
## se desplazan de lado y `actualizar_ritmo()` las acelera a la carrera.
func _variante_lado(nombre: String, input: Vector2, rel: float) -> String:
	if input.length() < 0.1:
		return nombre
	var foco: bool = _foco_standing(nombre)
	if absf(rel) > 2.356:
		if nombre == "run":
			if foco:
				if puede("run_back_fijado"):
					return "run_back_fijado"
			elif puede("run_back"):
				return "run_back"
			return nombre
		if nombre == "crouch_walk":
			if puede("crouch_walk_back"):
				return "crouch_walk_back"
			return nombre
		if puede(nombre + "_back"):
			return nombre + "_back"
		return nombre
	if rel > 0.785:
		if nombre == "walk":
			if puede("walk_right"):
				return "walk_right"
		elif nombre == "crouch_walk":
			if puede("crouch_walk_right"):
				return "crouch_walk_right"
		elif nombre == "run":
			if foco:
				if puede("walk_right"):
					return "walk_right"
			elif puede("run_right"):
				return "run_right"
	elif rel < -0.785:
		if nombre == "walk":
			if puede("walk_left"):
				return "walk_left"
		elif nombre == "crouch_walk":
			if puede("crouch_walk_left"):
				return "crouch_walk_left"
		elif nombre == "run":
			if foco:
				if puede("walk_left"):
					return "walk_left"
			elif puede("run_left"):
				return "run_left"
	if nombre == "run" and foco and puede("run_fijado"):
		return "run_fijado"
	return nombre
## Límites del ritmo de locomoción (al arrancar y frenar no baja de aquí).
## El máximo de 2,4 cubre el ritmo de los strafes de la IA con clips de andar
## y, si una escena usa velocidad de pantalla uniforme, la compensación
## vertical.
const RITMO_MIN := 0.2
const RITMO_MAX := 2.4


## Final del frame: el ciclo de andar/correr va al ritmo de la velocidad real
## (velocidad / velocidad de referencia de esa animación), así los pies no
## patinan durante la aceleración y el frenado. El resto, a ritmo normal.
##
## `velocidad` está en píxeles de pantalla, pero la animación avanza sobre el
## suelo. La proyección aplasta la vertical (ISO = 0,5), así que hay que llevar
## la velocidad a suelo antes de compararla con la referencia. Con velocidad
## uniforme sobre el suelo el cociente queda en ~1 en todas las direcciones;
## con velocidad de pantalla uniforme, subir/bajar cicla el doble para que los
## pies no patinen, porque recorre el doble de suelo.
func actualizar_ritmo() -> void:
	if cuerpo == null:
		return
	var p = personaje
	var anim: String = cuerpo.animacion_actual()
	if not anim in LOCOMOCION:
		cuerpo.ajustar_ritmo(1.0)
		return
	var referencia: float = p.walk_speed * factor_profundidad
	if anim in ["run", "run_back", "run_left", "run_right", "run_fijado", "run_back_fijado"]:
		referencia *= p.multiplicador_correr
	var vel: Vector2 = p.movimiento.velocidad
	var rapidez: float = vel.length()
	if rapidez > 0.001:
		# Longitud del vector de suelo equivalente (1 al este, 2 al norte,
		# ~1,26 con la diagonal del stick). Compensa dirección, no escala.
		rapidez *= ControladorMovimiento.pantalla_a_suelo(vel / rapidez).length()
	cuerpo.ajustar_ritmo(clampf(rapidez / maxf(referencia, 1.0), RITMO_MIN, RITMO_MAX))


## Duración efectiva de una animación lógica, en segundos.
func duracion(nombre: String) -> float:
	if cuerpo:
		return cuerpo.duracion(nombre)
	return 0.0


## ¿Hay animación para esto? (con sprites sólo atacar, andar y reposo)
func puede(nombre: String) -> bool:
	if cuerpo:
		return cuerpo.tiene(nombre)
	return nombre in ["attack", "walk", "idle"]


## Orienta el modelo 3D al ángulo continuo de la mirada.
func orientar(angulo: float) -> void:
	if cuerpo:
		cuerpo.orientar(angulo)


## Congela la animación en curso al llegar al segundo t.
func retener(t: float) -> void:
	if cuerpo:
		cuerpo.retener(t)


## Deja seguir la animación congelada hasta el final.
func liberar() -> void:
	if cuerpo:
		cuerpo.liberar()


## Achata un poco el cuerpo mientras se cubre, como si fuera agachado.
func agachar(activo: bool) -> void:
	if cuerpo == null:
		return
	cuerpo.scale = Vector2(escala_cuerpo.x, escala_cuerpo.y * (0.88 if activo else 1.0))


## Destello de color sobre todo el personaje que se apaga en `tiempo`.
func destello(color: Color, tiempo: float) -> void:
	visual.modulate = color
	var tw: Tween = personaje.create_tween()
	tw.tween_property(visual, "modulate", Color.WHITE, tiempo)


## Ajusta el tamaño del personaje a la profundidad del punto del suelo.
func actualizar_perspectiva(delta: float) -> void:
	var p = personaje
	var objetivo: float = _escala_para(p.global_position.y) if p.usar_perspectiva else 1.0
	factor_profundidad = lerpf(factor_profundidad, objetivo, 1.0 - exp(-p.suavizado * delta))
	factor_perspectiva = factor_profundidad * p.escala_heroe
	visual.scale = Vector2.ONE * factor_perspectiva


func _escala_para(y: float) -> float:
	var p = personaje
	var t := clampf(inverse_lerp(p.banda_lejos, p.banda_cerca, y / _alto_mundo), 0.0, 1.0)
	return lerpf(p.escala_lejos, p.escala_cerca, t)


## Alto del escenario: el del fondo, que ocupa todo el mundo jugable.
func _alto_del_mundo() -> float:
	var raiz: Node = personaje.get_tree().current_scene
	if raiz == null:
		raiz = personaje
		while raiz.get_parent() and raiz.get_parent() != personaje.get_tree().root:
			raiz = raiz.get_parent()
	var fondo: Sprite2D = raiz.get_node_or_null("Fondo") as Sprite2D
	if fondo and fondo.texture:
		return fondo.texture.get_height() * absf(fondo.global_scale.y)
	return float(ProjectSettings.get_setting("display/window/size/viewport_height", 756))


## Aplica al cuerpo 3D ya creado los parámetros dinámicos que pueden cambiar
## en caliente (velocidades, fases, mezclas, carga, estela) sin recrear el
## SubViewport ni el modelo.
func _aplicar_parametros_cuerpo() -> void:
	var p = personaje
	if cuerpo == null:
		return
	cuerpo.pose_reposo = p.pose_reposo
	cuerpo.px_por_metro = p.px_por_metro
	cuerpo.resolucion = p.resolucion
	cuerpo.encuadre = p.encuadre
	cuerpo.elevacion = p.elevacion
	cuerpo.giro = p.giro
	cuerpo.giro_propio = false   # el giro lo lleva Movimiento
	if not _mezclas_base_cuerpo.is_empty():
		cuerpo.mezclas = _mezclas_base_cuerpo.duplicate(true)
	else:
		cuerpo.mezclas = cuerpo.mezclas.duplicate(true)
	for k in p.mezclas_animacion:
		cuerpo.mezclas[k] = float(p.mezclas_animacion[k])
	cuerpo.duracion_ataque = p.duracion_ataque
	cuerpo.fases_golpe = p.fases_golpe
	cuerpo.impactos_golpe = p.impactos_golpe
	cuerpo.fraccion_carga = p.fraccion_carga
	cuerpo.carga_ataque = {
		"attack": p.carga_primer_ataque,
		"attack2": p.carga_segundo_ataque,
		"attack3": p.carga_tercer_ataque,
	}
	cuerpo.reposo_ataque = {
		"attack": p.reposo_primer_ataque,
		"attack2": p.reposo_segundo_ataque,
		"attack3": p.reposo_tercer_ataque,
	}
	var base: float = Personaje.VELOCIDAD_BASE
	cuerpo.velocidades = {
		"walk": p.velocidad_anim_caminar * p.walk_speed / base,
		"run": p.velocidad_anim_correr * p.walk_speed / base,
		"cast_walk": p.velocidad_anim_caminar * p.walk_speed / base,
		"roll": p.velocidad_anim_esquivar,
	}
	if p.definicion and p.definicion.cuerpo:
		cuerpo.tipo_estela = int(p.definicion.cuerpo.estela)
	if str(p.animaciones_3d.get("walk_back", "")) != "":
		cuerpo.velocidades["walk_back"] = cuerpo.velocidades["walk"]
	if str(p.animaciones_3d.get("run_left", "")) != "":
		# Los strafes de carrera tienen zancada propia; se ajusta el ciclo para
		# que el pie no patine al correr de lado sin objetivo. Este clip
		# (Left Strafe) va naturalmente más rápido que `run`: se deja a ~0,62
		# de la carrera, igual que antes.
		cuerpo.velocidades["run_left"] = cuerpo.velocidades["run"] * 0.62
	if str(p.animaciones_3d.get("run_right", "")) != "":
		cuerpo.velocidades["run_right"] = cuerpo.velocidades["run"] * 0.62
	# Factores de ciclo de las dos carreras, medidos con la zancada real de
	# cada clip para que el pie no patine. La velocidad de juego es la misma
	# (walk_speed 75 × multiplicador_correr 1,9 = 142,5 px/s ≈ 5,59 m/s con
	# px_por_metro 25,5). La base de `cuerpo.velocidades` ya aplica
	# walk_speed / 110 = 0,682, así que la referencia de carrera es 1,670.
	#   run             Unarmed Run Forward: 2,507 m / 0,80 s = 3,134 m/s
	#                   → 5,59 / (3,134 × 1,670) ≈ 1,068
	#   run_back        Unarmed Run Back:    1,865 m / 0,77 s = 2,422 m/s
	#                   → 5,59 / (2,422 × 1,670) ≈ 1,381
	#   run_fijado      Standing Run Forward: 2,139 m / 0,73 s = 2,930 m/s
	#                   → 5,59 / (2,930 × 1,670) ≈ 1,142
	#   run_back_fijado Standing Run Back:    1,792 m / 0,80 s = 2,240 m/s
	#                   → 5,59 / (2,240 × 1,670) ≈ 1,494
	# Los dos últimos son los factores antiguos (run ×1,14 y run_back ×1,245
	# sobre el ×1,2 previo); quedan separados de los Unarmed.
	var carrera: float = cuerpo.velocidades["run"]
	if str(p.animaciones_3d.get("run", "")) != "":
		cuerpo.velocidades["run"] = carrera * 1.068
	if str(p.animaciones_3d.get("run_back", "")) != "":
		cuerpo.velocidades["run_back"] = carrera * 1.381
	if str(p.animaciones_3d.get("run_fijado", "")) != "":
		cuerpo.velocidades["run_fijado"] = carrera * 1.142
	if str(p.animaciones_3d.get("run_back_fijado", "")) != "":
		cuerpo.velocidades["run_back_fijado"] = carrera * 1.494
	if str(p.animaciones_3d.get("change_direction", "")) != "":
		# Clips reservados: hoy no se disparan automáticamente, pero quedan
		# mapeados y con su velocidad preparada para más adelante. `duracion()`
		# ya divide por esta escala.
		cuerpo.velocidades["change_direction"] = 1.4
	if str(p.animaciones_3d.get("run_turn_180", "")) != "":
		cuerpo.velocidades["run_turn_180"] = 1.0
	if str(p.animaciones_3d.get("walk_left", "")) != "":
		# Los strafes tienen zancada propia; se ajusta su ciclo a la zancada
		# del walk para que los pies no patinen al desplazarse de lado.
		cuerpo.velocidades["walk_left"] = cuerpo.velocidades["walk"] * 0.96
	if str(p.animaciones_3d.get("walk_right", "")) != "":
		cuerpo.velocidades["walk_right"] = cuerpo.velocidades["walk"] * 0.88
	if str(p.animaciones_3d.get("crouch_walk", "")) != "":
		# Cuclillas: la zancada agachada es más corta que la de andar, así que
		# el ciclo va más rápido. `actualizar_ritmo()` lo frena al 45 % de la
		# velocidad de andar, igual que antes con los clips `block_walk`.
		cuerpo.velocidades["crouch_walk"] = cuerpo.velocidades["walk"] * 0.816
	if str(p.animaciones_3d.get("crouch_walk_back", "")) != "":
		# Mismo ciclo que `crouch_walk` invertido: misma zancada y velocidad.
		cuerpo.velocidades["crouch_walk_back"] = cuerpo.velocidades["crouch_walk"]
	if str(p.animaciones_3d.get("crouch_walk_left", "")) != "":
		# Paso lateral agachado: 1,25 m en 1,27 s frente a los 1,37 m en 1,03 s
		# de `crouch_walk`. Al tener menos zancada por ciclo debe girar más
		# rápido para no patinar: 0,816 × (1,33 / 0,99) ≈ 1,10 del walk.
		cuerpo.velocidades["crouch_walk_left"] = cuerpo.velocidades["walk"] * 1.10
	if str(p.animaciones_3d.get("crouch_walk_right", "")) != "":
		# Misma cuenta con 1,16 m en 1,10 s: 0,816 × (1,33 / 1,05) ≈ 1,03.
		cuerpo.velocidades["crouch_walk_right"] = cuerpo.velocidades["walk"] * 1.03
	# Guardia con piernas de andar: mismo clip de piernas que walk/strafe, así
	# que hereda su velocidad. El ritmo de `actualizar_ritmo()` lo frena al
	# 45 % de la guardia, que es justo la velocidad con la que se mueve.
	if str(p.animaciones_3d.get("defense_walk", "")) != "":
		cuerpo.velocidades["defense_walk"] = cuerpo.velocidades["walk"]
	if str(p.animaciones_3d.get("defense_walk_back", "")) != "":
		cuerpo.velocidades["defense_walk_back"] = cuerpo.velocidades["walk_back"]
	if str(p.animaciones_3d.get("defense_walk_left", "")) != "":
		cuerpo.velocidades["defense_walk_left"] = cuerpo.velocidades["walk_left"]
	if str(p.animaciones_3d.get("defense_walk_right", "")) != "":
		cuerpo.velocidades["defense_walk_right"] = cuerpo.velocidades["walk_right"]

	var rangos_estela := {}
	if p.definicion:
		for a in p.definicion.todos_los_ataques():
			var ataque := a as DefinicionAtaque
			if ataque:
				cuerpo.velocidades[ataque.animacion] = \
					ataque.velocidad_animacion * p.multiplicador_velocidad_ataque
				var rango := ataque.rango_estela()
				if not rango.is_empty():
					rangos_estela[ataque.animacion] = rango
	else:
		cuerpo.velocidades["attack"] = p.velocidad_anim_ataque * p.multiplicador_velocidad_ataque
		cuerpo.velocidades["attack2"] = p.velocidad_anim_ataque * 0.8 * p.multiplicador_velocidad_ataque
		cuerpo.velocidades["attack3"] = p.velocidad_anim_ataque * 0.75 * p.multiplicador_velocidad_ataque
	cuerpo.rangos_estela = rangos_estela


## Recalcula los parámetros derivados del cuerpo o de los sprites sin
## remontarlos (recarga en vivo de la definición).
func refrescar_parametros() -> void:
	var p = personaje
	if cuerpo != null:
		_aplicar_parametros_cuerpo()
		cuerpo.material = sprite.material
		var con_fases: bool = not p.is_in_group("enemigos") \
			or (p.definicion and p.definicion.cuerpo and p.definicion.cuerpo.usar_fases_ataque)
		cuerpo.usar_fases_ataque = con_fases
	elif p.ruta_sprites != "":
		_build_frames()
	factor_profundidad = _escala_para(p.global_position.y) if p.usar_perspectiva else 1.0
	factor_perspectiva = factor_profundidad * p.escala_heroe
	visual.scale = Vector2.ONE * factor_perspectiva


## Cuerpo con el modelo 3D: sustituye al AnimatedSprite2D (que queda oculto).
func _crear_cuerpo_3d() -> void:
	var p = personaje
	if is_instance_valid(cuerpo):
		cuerpo.queue_free()
		cuerpo = null
	cuerpo = CUERPO_3D.new()
	cuerpo.name = "Cuerpo3D"
	cuerpo.modelo = p.modelo_3d
	cuerpo.animaciones = p.animaciones_3d
	_mezclas_base_cuerpo = cuerpo.mezclas.duplicate(true)
	_aplicar_parametros_cuerpo()
	cuerpo.material = sprite.material
	cuerpo.accion_terminada.connect(p._fin_accion)
	# Las fases de ataque se deciden por datos, no por el flag de gameplay
	# `sparring`: un cuerpo con `usar_fases_ataque` golpea en el contacto real
	# del hacha y usa las ventanas de su DefinicionAtaque. El Artzai y el
	# sparring lo declaran en su ficha; el enemigo genérico conserva el ataque
	# por `anticipacion` con temporizador.
	var con_fases: bool = not p.is_in_group("enemigos") \
		or (p.definicion and p.definicion.cuerpo and p.definicion.cuerpo.usar_fases_ataque)
	cuerpo.usar_fases_ataque = con_fases
	if con_fases and cuerpo.has_signal("golpe_ataque") and cuerpo.has_signal("fin_golpe_ataque"):
		var combate: ControladorCombate = p.combate
		cuerpo.golpe_ataque.connect(p._al_golpear)
		cuerpo.fin_golpe_ataque.connect(combate.fin_golpe)
		combate.impacto_sincronizado = true
	sprite.visible = false
	visual.add_child(cuerpo)
	visual.move_child(cuerpo, sprite.get_index())
	visual.get_node("Sombras").fijar_sprite(cuerpo)
	escala_cuerpo = cuerpo.scale


func _build_frames() -> void:
	var p = personaje
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim in ANIMS:
		for dir in DIRS:
			var nombre: String = anim + "_" + dir
			var base: String = p.ruta_sprites % [anim, anim, dir]
			var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
			var hoja: Image = load(base + ".png").get_image()
			sf.add_animation(nombre)
			sf.set_animation_loop(nombre, ANIMS[anim])
			var fps: float = datos.meta.frameAnimations[0].fps
			if anim == "attack":
				fps *= p.attack_speed * p.multiplicador_velocidad_ataque
			elif anim == "walk":
				fps *= p.walk_speed / Personaje.VELOCIDAD_BASE
			sf.set_animation_speed(nombre, fps)
			for f in datos.frames:
				var r := Rect2i(int(f.frame.x), int(f.frame.y), int(f.frame.w), int(f.frame.h))
				var zona := Rect2i(r.position + RECORTE.position, RECORTE.size)
				sf.add_frame(nombre, ImageTexture.create_from_image(hoja.get_region(zona)))
	sprite.sprite_frames = sf
