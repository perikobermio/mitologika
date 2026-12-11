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
		sprite.play(nombre + "_" + DIRS[mov.dir])


## Animaciones de locomoción cuyo ritmo sigue a la velocidad real.
const LOCOMOCION := ["walk", "walk_back", "walk_left", "walk_right", "block_walk", "block_walk_left", "block_walk_right", "run", "run_back", "run_left", "run_right", "cast_walk"]


## Variante de marcha según el movimiento respecto a la mirada. Con objetivo
## fijado el personaje mira siempre al enemigo; solo se cambia a `walk_back`/
## `run_back` cuando se aleja, para que el retroceso no parezca patinaje. De
## lado se usa el strafe correspondiente (andar o correr). Los giros de carrera
## (`change_direction`/`run_turn_180`) quedan desactivados de momento.
func _variante_locomocion(nombre: String) -> String:
	if nombre != "walk" and nombre != "run":
		return nombre
	var input: Vector2 = personaje._leer_movimiento()
	if input.length() < 0.1:
		return nombre
	var rel := wrapf(ControladorMovimiento.angulo_de(input) - personaje.movimiento.mira, -PI, PI)
	return _variante_lado(nombre, input, rel)


## Elige el clip lateral o de retroceso para una dirección de entrada y un
## desvío `rel` respecto a la mirada.
##
## Con objetivo fijado los clips nuevos de strafe (`run_left`/`run_right`,
## Left/Right Strafe) están autorados mirando hacia el movimiento: el torso
## queda girado ~±53° y, al encarar la raíz al enemigo, el héroe se ve de lado
## o de espaldas. No hay un offset de yaw limpio que arregle la mirada sin
## torcer también el paso lateral, así que con objetivo se reutilizan los
## strafes frontales (Great Sword Strafe: `walk_left`/`walk_right`). El ritmo
## de `actualizar_ritmo()` los acelera a la velocidad de carrera. Los clips
## nuevos quedan reservados para cuando no hay objetivo fijado.
func _variante_lado(nombre: String, input: Vector2, rel: float) -> String:
	if input.length() < 0.1:
		return nombre
	if absf(rel) > 2.356 and puede(nombre + "_back"):
		return nombre + "_back"
	var con_objetivo: bool = personaje._mirada_fija()
	if nombre == "walk":
		if rel > 0.785 and puede("walk_right"):
			return "walk_right"
		if rel < -0.785 and puede("walk_left"):
			return "walk_left"
	elif nombre == "run":
		if rel > 0.785:
			if con_objetivo and puede("walk_right"):
				return "walk_right"
			if not con_objetivo and puede("run_right"):
				return "run_right"
		if rel < -0.785:
			if con_objetivo and puede("walk_left"):
				return "walk_left"
			if not con_objetivo and puede("run_left"):
				return "run_left"
	return nombre
## Límites del ritmo de locomoción (al arrancar y frenar no baja de aquí).
## El máximo de 2,4 cubre el strafe de carrera con clips de andar y, si una
## escena usa velocidad de pantalla uniforme, la compensación vertical.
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
	if anim in ["run", "run_back", "run_left", "run_right"]:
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


## Cuerpo con el modelo 3D: sustituye al AnimatedSprite2D (que queda oculto).
func _crear_cuerpo_3d() -> void:
	var p = personaje
	cuerpo = CUERPO_3D.new()
	cuerpo.name = "Cuerpo3D"
	cuerpo.modelo = p.modelo_3d
	cuerpo.animaciones = p.animaciones_3d
	cuerpo.pose_reposo = p.pose_reposo
	cuerpo.px_por_metro = p.px_por_metro
	cuerpo.resolucion = p.resolucion
	cuerpo.encuadre = p.encuadre
	cuerpo.elevacion = p.elevacion
	cuerpo.giro = p.giro
	cuerpo.giro_propio = false   # el giro lo lleva Movimiento
	if not p.mezclas_animacion.is_empty():
		cuerpo.mezclas = cuerpo.mezclas.duplicate()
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
	if str(p.animaciones_3d.get("run_back", "")) != "":
		# El paso del run_back es más corto que el del run: se acelera algo.
		cuerpo.velocidades["run_back"] = cuerpo.velocidades["run"] * 1.2
	if str(p.animaciones_3d.get("run_left", "")) != "":
		# Los strafes de carrera tienen zancada propia; se ajusta el ciclo para
		# que el pie no patine al correr de lado con el objetivo fijado. Este
		# clip (Left Strafe) va naturalmente más rápido que `run`: a 0,85 los
		# pies iban demasiado deprisa, así que se baja a ~0,62 de la carrera.
		cuerpo.velocidades["run_left"] = cuerpo.velocidades["run"] * 0.62
	if str(p.animaciones_3d.get("run_right", "")) != "":
		cuerpo.velocidades["run_right"] = cuerpo.velocidades["run"] * 0.62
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
	if str(p.animaciones_3d.get("block_walk", "")) != "":
		# La zancada agachada es más corta que la de andar; a la velocidad de
		# guardia (45 %) el clip debe ir algo más lento que el walk.
		cuerpo.velocidades["block_walk"] = cuerpo.velocidades["walk"] * 0.816
	if str(p.animaciones_3d.get("block_walk_left", "")) != "":
		# Paso lateral agachado: 1,25 m en 1,27 s frente a los 1,37 m en 1,03 s
		# de `block_walk`. Al tener menos zancada por ciclo debe girar más
		# rápido para no patinar: 0,816 × (1,33 / 0,99) ≈ 1,10 del walk.
		cuerpo.velocidades["block_walk_left"] = cuerpo.velocidades["walk"] * 1.10
	if str(p.animaciones_3d.get("block_walk_right", "")) != "":
		# Misma cuenta con 1,16 m en 1,10 s: 0,816 × (1,33 / 1,05) ≈ 1,03.
		cuerpo.velocidades["block_walk_right"] = cuerpo.velocidades["walk"] * 1.03

	var rangos_estela := {}
	if p.definicion:
		for a in p.definicion.todos_los_ataques():
			var ataque := a as DefinicionAtaque
			if ataque:
				cuerpo.velocidades[ataque.animacion] = \
					ataque.velocidad_animacion * p.multiplicador_velocidad_ataque
				if ataque.estela_fin > ataque.estela_inicio and ataque.estela_fin > 0.0:
					rangos_estela[ataque.animacion] = [ataque.estela_inicio, ataque.estela_fin]
	else:
		cuerpo.velocidades["attack"] = p.velocidad_anim_ataque * p.multiplicador_velocidad_ataque
		cuerpo.velocidades["attack2"] = p.velocidad_anim_ataque * 0.8 * p.multiplicador_velocidad_ataque
		cuerpo.velocidades["attack3"] = p.velocidad_anim_ataque * 0.75 * p.multiplicador_velocidad_ataque
	cuerpo.rangos_estela = rangos_estela
	cuerpo.material = sprite.material
	cuerpo.accion_terminada.connect(p._fin_accion)
	# Las fases de ataque se deciden por datos, no por el flag de gameplay
	# `sparring`: un cuerpo con `usar_fases_ataque` golpea en el contacto real
	# del hacha y usa las ventanas de su DefinicionAtaque. El Abade y el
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
