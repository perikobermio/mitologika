class_name ControladorRayo
extends ControladorMagia
## Rayo mágico del artzai: se carga manteniendo el botón de magia, sale tras el
## retardo de carga (un toque corto lo cancela sin gastar), se apunta de forma
## continua, se curva hacia el enemigo más cercano (imán) y daña a intervalos
## mientras se mantiene. El artzai irradia un aura mientras dura.
##
## Los parámetros del rayo se configuran en la raíz (grupo Rayo del Jugador),
## que a su vez los copia de la primera DefinicionMagia.

const RAYO := preload("res://scripts/rayo.gd")
const AURA := preload("res://shaders/aura.gdshader")

var rayos_fuera := false
var rayo_mira := PI
var cast_movil := false
var t_lanzando := 0.0
var t_dano_rayo := 0.0
var rayos: Array[Node2D] = []
var rayo_principal: Node2D = null
var _chispa_t := 0.0
var _tw_aura: Tween
var aura: Node2D
var _aura_mat: ShaderMaterial
var _aura_luz: PointLight2D


func empezar(_indice := 0) -> void:
	var p = personaje
	var d: DefinicionMagia = p._magia_por_indice(0)
	if d:
		def = d
	var stats: ControladorEstadisticas = p.estadisticas
	var coste: float = d.coste if d else (stats.estado.coste_rayo if stats.estado else 10.0)
	# Solo se comprueba: el coste se paga cuando la carga pasa a ataque.
	if not stats.tiene_magia(coste):
		return   # sin magia suficiente: la barra parpadea
	if not p.estados.cambiar("magia"):
		return
	activa = true
	t_lanzando = 0.0
	t_dano_rayo = 0.0
	# Como al empezar cualquier acción, apunta al instante hacia donde se pide.
	p.movimiento.encarar_deseada()
	var anim: ControladorAnimacion = p.animacion
	var mira: float = p.movimiento.mira
	var en_movimiento: bool = p._leer_movimiento() != Vector2.ZERO
	if en_movimiento and anim.puede("cast_walk"):
		anim.poner("cast_walk")
		anim.orientar(mira)
		cast_movil = true
		rayos_fuera = false
	elif anim.puede("cast"):
		anim.poner("cast")
		anim.retener(p.pose_lanzar)   # brazo extendido mientras se mantenga
		anim.orientar(mira)
		cast_movil = false
		rayos_fuera = false
	else:
		anim.poner("idle")
		cast_movil = false
		rayos_fuera = false
	# el artzai irradia mientras carga
	aura.visible = true
	if _tw_aura:
		_tw_aura.kill()
	_tw_aura = p.create_tween()
	_tw_aura.tween_method(_brillo, float(_aura_mat.get_shader_parameter("intensidad")), 1.0, 0.12)


## Mientras se mantiene el botón (o hasta la duración mínima): se puede andar
## y apuntar; los rayos de antes se apagan y salen otros hacia donde apunta.
func seguir(delta: float) -> void:
	var p = personaje
	var mov: ControladorMovimiento = p.movimiento
	var anim: ControladorAnimacion = p.animacion
	var objetivo: ControladorObjetivo = p.objetivo
	t_lanzando += delta
	var input: Vector2 = p._leer_movimiento()
	var en_movimiento := input != Vector2.ZERO
	# Alterna entre la pose de casteo quieto y el ciclo de andar lanzando.
	if en_movimiento != cast_movil:
		if en_movimiento and anim.puede("cast_walk"):
			anim.poner("cast_walk")
			cast_movil = true
		elif not en_movimiento and anim.puede("cast"):
			anim.poner("cast")
			anim.retener(p.pose_lanzar)
			cast_movil = false
	# Mientras lanza también se mueve (a velocidad de caminar, con inercia).
	mov.andar(input, p.walk_speed)

	if not rayos_fuera:
		# Si se suelta antes de completar la carga, no se lanza ni se gasta.
		if not p._mantiene_magia():
			cancelar()
			return
		if t_lanzando < p.retardo_rayo:
			return
		if not _pagar_coste():
			cancelar()
			return
		_lanzar_rayos()
		rayos_fuera = true
		t_lanzando = 0.0   # desde aquí cuentan la duración mínima y el gasto
		t_dano_rayo = 0.0
		_dano_rayo()
	elif (objetivo.activo() or input != Vector2.ZERO) and absf(wrapf(mov.mira - rayo_mira, -PI, PI)) > 0.08:
		# El apuntado es continuo: al cambiar de ángulo se renuevan los rayos.
		# Con objetivo fijado también se renuevan si el enemigo se mueve.
		soltar_rayos(p.retirada_al_girar)
		_lanzar_rayos()
	# El rayo grande se curva hacia el enemigo más cercano dentro del imán.
	_imantar_rayo()
	# Daño del rayo mientras se mantiene la invocación.
	t_dano_rayo += delta
	if t_dano_rayo >= p.intervalo_dano_rayo:
		t_dano_rayo = 0.0
		_dano_rayo()
	_chispa_t += delta * p.chispas_por_segundo
	while _chispa_t >= 1.0:
		_chispa_t -= 1.0
		_lanzar_chispa()
	if t_lanzando >= p.duracion_min_rayo and not p._mantiene_magia():
		terminar()
		return
	var estado: Node = p.estadisticas.estado
	if estado and t_lanzando > p.rayo_tiempo_incluido and not estado.consumir_magia(estado.coste_rayo_por_segundo * delta):
		terminar()   # se acabó la magia


func terminar() -> void:
	var p = personaje
	var estaba_movil := cast_movil
	activa = false
	cast_movil = false
	t_dano_rayo = 0.0
	soltar_rayos()
	# La pose de invocación quieta solo se remata si no nos estábamos moviendo.
	if not estaba_movil and p.animacion.puede("cast"):
		p.estados.cambiar("cast")    # termina la animación (baja el brazo) antes de moverse
		p.animacion.poner("cast")
		p.animacion.liberar()
	elif p.estados.accion == "magia":
		p.estados.cambiar("")
	apagar_aura()


## Carga cancelada antes de pasar a ataque: no se gasta magia ni sale el rayo.
func cancelar() -> void:
	var p = personaje
	activa = false
	cast_movil = false
	t_lanzando = 0.0
	t_dano_rayo = 0.0
	rayos_fuera = false
	soltar_rayos()
	p.animacion.liberar()
	p.estados.accion = ""
	p.animacion.poner("idle")
	apagar_aura()


## Al revivir: sin rayos ni aura, todo a cero.
func reiniciar() -> void:
	activa = false
	cast_movil = false
	rayos_fuera = false
	t_lanzando = 0.0
	soltar_rayos()
	apagar_aura()


## Paga el coste inicial del rayo cuando la carga se completa.
func _pagar_coste() -> bool:
	var coste: float = def.coste if def else 10.0
	return personaje.estadisticas.pagar_magia(coste)


func apagar_aura() -> void:
	if aura == null:
		return
	if _tw_aura:
		_tw_aura.kill()
	_tw_aura = personaje.create_tween()
	_tw_aura.tween_method(_brillo, float(_aura_mat.get_shader_parameter("intensidad")), 0.0, 0.4)
	_tw_aura.tween_callback(func(): aura.visible = false)


func soltar_rayos(tiempo := -1.0) -> void:
	for r in rayos:
		if is_instance_valid(r):
			r.soltar(tiempo)
	rayos.clear()
	rayo_principal = null


## Radio aproximado del cuerpo del enemigo, en píxeles de pantalla.
func _radio_enemigo(enemigo: Node2D) -> float:
	var f: float = personaje.factor_perspectiva
	var fp = enemigo.get("factor_perspectiva")
	if fp != null:
		f = float(fp)
	return Personaje.ESTATURA * f * 0.30


## Enemigo más pegado al haz que esté dentro del radio del imán (o null).
func _enemigo_iman() -> Node2D:
	var p = personaje
	# Con objetivo fijado, el rayo va directamente a él.
	if p.objetivo.activo():
		return p.objetivo.objetivo
	var dir := ControladorMovimiento.direccion_pantalla(p.movimiento.mira)
	if dir.length() < 0.001:
		return null
	var dir_n := dir.normalized()
	var perp := Vector2(-dir_n.y, dir_n.x)
	var alcance: float = p.alcance_rayo * Personaje.ESTATURA * p.factor_perspectiva * dir.length()
	var mejor: Node2D = null
	var mejor_lateral := INF
	var mejor_avance := INF
	for enemigo in p.get_tree().get_nodes_in_group("enemigos"):
		if not is_instance_valid(enemigo) or not (enemigo is Node2D):
			continue
		if enemigo.get("_muerto"):
			continue
		var candidato := enemigo as Node2D
		var v: Vector2 = candidato.global_position - p.global_position
		var avance := v.dot(dir_n)
		if avance < 0.0 or avance > alcance + 14.0:
			continue
		var radio: float = p.radio_iman * alcance + p.margen_radio_enemigo * _radio_enemigo(candidato)
		var lateral := absf(v.dot(perp))
		if lateral > radio:
			continue
		if lateral < mejor_lateral - 0.5 or (absf(lateral - mejor_lateral) <= 0.5 and avance < mejor_avance):
			mejor = candidato
			mejor_lateral = lateral
			mejor_avance = avance
	return mejor


## Curva el rayo principal para que pase por el enemigo más cercano que esté
## dentro del radio del imán. Si no hay ninguno, lo deja recto.
func _imantar_rayo() -> void:
	if not is_instance_valid(rayo_principal) or not rayos_fuera:
		return
	var p = personaje
	var rayo := rayo_principal
	var destino := _enemigo_iman()
	if destino:
		var f_obj: float = p.factor_perspectiva
		var fp = destino.get("factor_perspectiva")
		if fp != null:
			f_obj = float(fp)
		var centro := destino.global_position + Vector2(0.0, -Personaje.ESTATURA * 0.5 * f_obj)
		rayo.call("apuntar_a", rayo.to_local(centro), p.fraccion_curva)
	else:
		rayo.call("apuntar_a", Vector2(float(rayo.get("largo")), 0.0), p.fraccion_curva)


## Aplica el daño del rayo: cono frontal y corredor del imán.
func _dano_rayo() -> void:
	var p = personaje
	var dir := ControladorMovimiento.direccion_pantalla(p.movimiento.mira)
	if dir.length() < 0.001:
		return
	var alcance: float = p.alcance_rayo * Personaje.ESTATURA * p.factor_perspectiva * dir.length()
	var dir_n := dir.normalized()
	var perp := Vector2(-dir_n.y, dir_n.x)
	var cos_limite := cos(p.angulo_rayo)
	for enemigo in p.get_tree().get_nodes_in_group(p.grupo_objetivos):
		if not is_instance_valid(enemigo) or not (enemigo is Node2D):
			continue
		if enemigo.get("_muerto"):
			continue
		var candidato := enemigo as Node2D
		var v: Vector2 = candidato.global_position - p.global_position
		var dist := v.length()
		if dist < 1.0 or dist > alcance + 14.0:
			continue
		var avance := v.dot(dir_n)
		var radio: float = p.radio_iman * alcance + p.margen_radio_enemigo * _radio_enemigo(candidato)
		var en_cono := dir_n.dot(v / dist) >= cos_limite
		var en_iman := avance >= 0.0 and absf(v.dot(perp)) <= radio
		if not (en_cono or en_iman):
			continue
		if enemigo.has_method("recibir_golpe"):
			# El héroe es el atacante: el rayo también confirma objetivo y
			# despierta la IA, igual que un golpe cuerpo a cuerpo.
			enemigo.recibir_golpe(p.dano_rayo, p)


## Rayo hacia donde apunta, sobre el plano del suelo (isométrico 2:1).
func _lanzar_rayos() -> void:
	var p = personaje
	var a: float = p.movimiento.mira
	rayo_mira = a
	var f: float = p.factor_perspectiva
	var estatura := Personaje.ESTATURA
	var suelo := ControladorMovimiento.direccion_pantalla(a)
	var rayo: Node2D = RAYO.new()
	rayo.largo = p.alcance_rayo * estatura * f * suelo.length()
	rayo.ancho = 30.0 * f
	rayo.ramas = 7
	rayo.margen = 2.2
	rayo.rotation = suelo.angle()
	rayo.position = Vector2(0, -estatura * 0.55 * f) + suelo.normalized() * 8.0 * f
	p.add_child(rayo)
	rayos.append(rayo)
	rayo_principal = rayo
	var n_suelo: int = p.rayos_suelo
	for k in n_suelo:
		var abre := 0.0 if n_suelo == 1 else lerpf(-0.35, 0.35, float(k) / (n_suelo - 1))
		var b := a + abre + randf_range(-0.08, 0.08)
		var dir_suelo := ControladorMovimiento.direccion_pantalla(b)
		var r: Node2D = RAYO.new()
		r.largo = p.alcance_rayo * estatura * f * dir_suelo.length() * randf_range(0.55, 0.8)
		r.ancho = 16.0 * f
		r.hilos = 1
		r.con_luz = false
		r.fuerza = 0.6
		r.t_avance = 0.18 + 0.06 * k
		r.rotation = dir_suelo.angle()
		r.position = Vector2(0, -1.0) + dir_suelo.normalized() * 4.0 * f
		p.add_child(r)
		p.move_child(r, 0)   # por debajo del artzai: van por el suelo
		rayos.append(r)


## Rayito corto que sale de un punto del cuerpo hacia fuera.
func _lanzar_chispa() -> void:
	var p = personaje
	var f: float = p.factor_perspectiva
	var desde := Vector2(randf_range(-9, 9), randf_range(-42, -6)) * f
	var centro := Vector2(0, -Personaje.ESTATURA * 0.5) * f
	var hacia := (desde - centro).normalized().rotated(randf_range(-0.6, 0.6))
	if hacia == Vector2.ZERO:
		hacia = Vector2.RIGHT.rotated(randf() * TAU)
	var c: Node2D = RAYO.new()
	c.largo = randf_range(18, 38) * f
	c.ancho = 12.0 * f
	c.hilos = 1 + randi() % 2
	c.ramas = 2
	c.margen = 2.0
	c.con_luz = false
	c.t_avance = 0.04
	c.duracion = randf_range(0.03, 0.09)
	c.t_retirada = 0.08
	c.rotation = hacia.angle()
	c.position = desde
	p.add_child(c)


## Copia del sprite con el shader de aura encima, y una luz en el pecho.
func crear_aura() -> void:
	var anim: ControladorAnimacion = personaje.animacion
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = AURA
	_aura_mat.set_shader_parameter("intensidad", 0.0)
	if anim.cuerpo:
		var s := Sprite2D.new()   # comparte la textura viva del viewport
		s.texture = anim.cuerpo.texture
		s.centered = false
		s.offset = anim.cuerpo.offset
		s.scale = anim.cuerpo.scale
		_aura_mat.set_shader_parameter("radio", 9.0 * 0.42 / anim.cuerpo.scale.x)
		aura = s
	else:
		var a := AnimatedSprite2D.new()
		a.sprite_frames = anim.sprite.sprite_frames
		a.centered = false
		a.offset = anim.sprite.offset
		a.scale = anim.sprite.scale
		a.speed_scale = 0.0
		aura = a
	aura.name = "Aura"
	aura.material = _aura_mat
	aura.visible = false
	anim.visual.add_child(aura)
	_aura_luz = PointLight2D.new()
	_aura_luz.texture = RAYO._textura_luz()
	_aura_luz.color = Color(0.45, 0.7, 1.0)
	_aura_luz.texture_scale = 0.45
	_aura_luz.position = Vector2(0, -Personaje.ESTATURA * 0.55)
	_aura_luz.energy = 0.0
	anim.visual.add_child(_aura_luz)


## Con sprites 2D, el aura copia el fotograma actual del cuerpo.
func actualizar_aura() -> void:
	if aura is AnimatedSprite2D and aura.visible:
		var sprite: AnimatedSprite2D = personaje.animacion.sprite
		aura.animation = sprite.animation
		aura.frame = sprite.frame


func _brillo(v: float) -> void:
	_aura_mat.set_shader_parameter("intensidad", v)
	_aura_luz.energy = 1.3 * v
