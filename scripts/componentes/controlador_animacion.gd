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
	if nombre != "walk" and nombre != "run":
		_reiniciar_carrera()
	if _turno != "" and (not nombre in ["walk", "run"] or personaje._mirada_fija()):
		# Un cambio de velocidad puede hacer que la locomoción diga `walk`
		# durante un frame (p. ej. al invertir 180°); el giro no debe cortarse
		# por eso, solo al empezar una acción, parar o fijar objetivo.
		_terminar_turno()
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
const LOCOMOCION := ["walk", "walk_back", "walk_left", "walk_right", "block_walk", "run", "run_back", "run_left", "run_right", "cast_walk"]


## Variante de marcha según el movimiento respecto a la mirada. Con objetivo
## fijado el personaje mira siempre al enemigo; solo se cambia a `walk_back`/
## `run_back` cuando se aleja, para que el retroceso no parezca patinaje. De
## lado se usa el strafe correspondiente (andar o correr).
var _turno := ""
var _t_turno := 0.0
## Dirección de la entrada con la que empezó la carrera actual. Los giros se
## detectan comparando la entrada con esta referencia, no con el frame
## anterior: así un giro progresivo del stick también se acumula y se nota.
var _direccion_carrera := Vector2.ZERO
## ¿La carrera está en curso? (para fijar la referencia al arrancar).
var _corriendo := false
## Cambio acumulado de dirección que lanza un giro de carrera. ~30° para el
## cambio normal y ~120° para el giro de 180; por debajo se considera zigzag
## del stick y no se interrumpe la carrera.
const UMBRAL_GIRO := 0.5236
const UMBRAL_GIRO_180 := 2.0944


func _variante_locomocion(nombre: String) -> String:
	if nombre != "walk" and nombre != "run":
		return nombre
	if _turno != "":
		return _turno
	var input: Vector2 = personaje._leer_movimiento()
	var sin_entrada := input.length() < 0.1
	if nombre != "run" or sin_entrada:
		# Al andar, parar o soltar la dirección no hay referencia de carrera:
		# el próximo arranque fija una nueva.
		_reiniciar_carrera()
	elif personaje._mirada_fija():
		# Con objetivo fijado mandan los strafes: no se lanzan giros de carrera.
		# La referencia se mantiene al día por si se suelta el objetivo.
		_corriendo = true
		_direccion_carrera = input
	elif not _corriendo:
		# Arranque de carrera: la dirección actual es la referencia.
		_corriendo = true
		_direccion_carrera = input
	else:
		# Giro acumulado desde que empezó a correr (o desde el último giro).
		# La raíz no gira durante el clip; lo hace la animación.
		var cambio := absf(wrapf(
			ControladorMovimiento.angulo_de(input) - ControladorMovimiento.angulo_de(_direccion_carrera),
			-PI, PI))
		if cambio > UMBRAL_GIRO_180 and puede("run_turn_180"):
			_empezar_turno("run_turn_180")
			return _turno
		if cambio > UMBRAL_GIRO and puede("change_direction"):
			_empezar_turno("change_direction")
			return _turno
	if sin_entrada:
		return nombre
	var rel := wrapf(ControladorMovimiento.angulo_de(input) - personaje.movimiento.mira, -PI, PI)
	return _variante_lado(nombre, input, rel)


## Elige el clip lateral o de retroceso para una dirección de entrada y un
## desvío `rel` respecto a la mirada.
func _variante_lado(nombre: String, input: Vector2, rel: float) -> String:
	if input.length() < 0.1:
		return nombre
	if absf(rel) > 2.356 and puede(nombre + "_back"):
		return nombre + "_back"
	if nombre == "walk":
		if rel > 0.785 and puede("walk_right"):
			return "walk_right"
		if rel < -0.785 and puede("walk_left"):
			return "walk_left"
	elif nombre == "run":
		# Con objetivo fijado, correr de lado usa el strafe de carrera real;
		# antes caía en el clip `run` de frente y los pies patinaban.
		if rel > 0.785 and puede("run_right"):
			return "run_right"
		if rel < -0.785 and puede("run_left"):
			return "run_left"
	return nombre


## Olvida la referencia de carrera (al parar, andar, cambiar de acción o acabar
## un giro).
func _reiniciar_carrera() -> void:
	_corriendo = false
	_direccion_carrera = Vector2.ZERO


## Empieza una transición de giro de carrera.
func _empezar_turno(nombre: String) -> void:
	_turno = nombre
	_t_turno = maxf(duracion(nombre), 0.1)
	personaje.movimiento.giro_bloqueado = true


## Termina el giro y alinea la raíz con la dirección deseada.
func _terminar_turno() -> void:
	if _turno == "":
		return
	_turno = ""
	_t_turno = 0.0
	personaje.movimiento.giro_bloqueado = false
	personaje.movimiento.encarar_deseada()
	_reiniciar_carrera()
## Límites del ritmo de locomoción (al arrancar y frenar no baja de aquí).
const RITMO_MIN := 0.2
const RITMO_MAX := 1.5


## Final del frame: el ciclo de andar/correr va al ritmo de la velocidad real
## (velocidad / velocidad de referencia de esa animación), así los pies no
## patinan durante la aceleración y el frenado. El resto, a ritmo normal.
func actualizar_ritmo() -> void:
	if _turno != "":
		_t_turno -= personaje.get_physics_process_delta_time()
		if _t_turno <= 0.0:
			_terminar_turno()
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
	var v: float = p.movimiento.velocidad.length()
	cuerpo.ajustar_ritmo(clampf(v / maxf(referencia, 1.0), RITMO_MIN, RITMO_MAX))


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
		# El clip de cambio de dirección dura ~2,2 s y se sentía lento; se
		# reproduce algo más rápido. `duracion()` ya divide por esta escala,
		# así que `_t_turno` usa la duración efectiva sin tocar más lógica.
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

	if p.definicion:
		for a in p.definicion.todos_los_ataques():
			var ataque := a as DefinicionAtaque
			if ataque:
				cuerpo.velocidades[ataque.animacion] = \
					ataque.velocidad_animacion * p.multiplicador_velocidad_ataque
	else:
		cuerpo.velocidades["attack"] = p.velocidad_anim_ataque * p.multiplicador_velocidad_ataque
		cuerpo.velocidades["attack2"] = p.velocidad_anim_ataque * 0.8 * p.multiplicador_velocidad_ataque
		cuerpo.velocidades["attack3"] = p.velocidad_anim_ataque * 0.75 * p.multiplicador_velocidad_ataque
	cuerpo.material = sprite.material
	cuerpo.accion_terminada.connect(p._fin_accion)
	# Los enemigos conservan su ataque de siempre: animación natural y golpe por
	# retardo, sin fases de combo. El abade usa las fases sincronizadas.
	var con_fases: bool = not p.is_in_group("enemigos")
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
