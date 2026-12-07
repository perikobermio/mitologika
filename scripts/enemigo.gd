extends "res://scripts/player.gd"
## Enemigo del juego: una copia grande del héroe 3D con su propia salud,
## persecución, ataque y HUD independiente.
##
## No usa el Estado global del héroe: al recibir golpes baja su propia barra
## (la del HUD de enemigo) y, al llegar a 0, reproduce la animación "die" y
## desaparece. Cuando está cerca del héroe lo persigue y le devuelve golpes.

@export_group("Combate")
## PS máximos del enemigo.
@export var ps_max := 100.0
## Daño que hace cada uno de sus golpes al héroe.
@export var danio := 12.0
## Distancia a la que empieza a atacar y a la que empieza a perseguir.
@export var distancia_ataque := 110.0
@export var distancia_persecucion := 300.0
## Tiempo entre ataques.
@export var cooldown_ataque := 1.15
## Modo sparring: se queda quieto, no ataca y no pierde PS; sólo se marca en
## rojo cuando el héroe le golpea. Desactívalo para un enemigo de verdad.
@export var sparring := true

@export_group("Movimiento aleatorio")
## Tiempo mínimo y máximo, en segundos, antes de elegir otra dirección.
@export var pausa_min := 0.8
@export var pausa_max := 2.8
## Probabilidad de quedarse parado al tomar una decisión.
@export_range(0.0, 1.0) var probabilidad_parar := 0.25

var _ps := 100.0
var _muerto_enemigo := false
var _cooldown := 0.0
var _direccion := Vector2.ZERO
var _tiempo_decision := 0.0
var _tw_flash: Tween

var _hud_capa: CanvasLayer
var _hud_raiz: Control
var _barra: ProgressBar
var _texto: Label


func _ready() -> void:
	# Antes de super._ready() para que player.gd no nos meta en el grupo "heroe".
	add_to_group("enemigos")
	super._ready()
	# Tinte rojizo para distinguirlo del héroe.
	if _cuerpo:
		_cuerpo.modulate = Color(1.0, 0.72, 0.72, 1.0)
	# Su cuerpo es el doble de grande: amplía también la colisión de los pies.
	var pies := get_node_or_null("Pies")
	if pies and pies.shape is CircleShape2D:
		pies.shape = pies.shape.duplicate()
		pies.shape.radius = 10.0
	# Su ataque es más lento que el del héroe: el golpe llega más tarde.
	retardo_golpe = 0.30
	_ps = ps_max
	_crear_hud()
	_actualizar_hud()
	_tiempo_decision = randf_range(0.0, pausa_max)
	_elegir_direccion()


## El enemigo no usa el teclado (y no debe registrar los inputs del héroe).
func _add_inputs() -> void:
	pass


## El Estado global es del héroe: el enemigo no reacciona a sus daños.
func _al_recibir_dano(_cantidad: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if usar_perspectiva:
		_actualizar_perspectiva(delta)

	if _muerto:
		velocity = Vector2.ZERO
		return

	# Sparring: se queda plantado y no ataca ni persigue.
	if sparring:
		velocity = Vector2.ZERO
		return

	_cooldown = maxf(_cooldown - delta, 0.0)

	if _accion == "attack":
		_t_ataque += delta
		if not _golpe_dado and _t_ataque >= retardo_golpe:
			_golpe_dado = true
			_golpear_heroe()
		velocity = Vector2.ZERO
		return

	if _accion != "":
		velocity = Vector2.ZERO
		return

	var heroe := _heroe()
	if heroe and not heroe.get("_muerto"):
		var dist := global_position.distance_to(heroe.global_position)
		if dist <= distancia_ataque and _cooldown <= 0.0:
			_mirar_hacia(heroe.global_position)
			_cooldown = cooldown_ataque
			_empezar_accion("attack")
			return
		if dist <= distancia_persecucion:
			_mover_hacia(heroe.global_position)
			return

	_deambular(delta)


## Héroe actual (el jugador). El enemigo está en "enemigos", no en "heroe".
func _heroe() -> Node2D:
	return get_tree().get_first_node_in_group("heroe") as Node2D


func _mirar_hacia(pos: Vector2) -> void:
	var dir := pos - global_position
	if dir.length() < 1.0:
		return
	_dir = _dir_de(dir)
	_mira = _angulo_de(dir)
	if _cuerpo:
		_cuerpo.orientar(_mira)


func _mover_hacia(pos: Vector2) -> void:
	var dir := (pos - global_position)
	if dir.length() < 1.0:
		velocity = Vector2.ZERO
		_anim("idle")
		return
	var input := dir.normalized()
	_mirar_hacia(pos)
	velocity = Vector2(input.x, input.y * 0.5).normalized() * walk_speed
	move_and_slide()
	_anim("walk")


func _deambular(delta: float) -> void:
	_tiempo_decision -= delta
	if _tiempo_decision <= 0.0:
		_elegir_direccion()

	if _direccion == Vector2.ZERO:
		velocity = Vector2.ZERO
		_anim("idle")
		return

	_dir = _dir_de(_direccion)
	_mira = _angulo_de(_direccion)
	velocity = Vector2(_direccion.x, _direccion.y * 0.5).normalized() * walk_speed
	move_and_slide()
	_anim("walk")
	if _cuerpo:
		_cuerpo.orientar(_mira)


func _elegir_direccion() -> void:
	_tiempo_decision = randf_range(pausa_min, pausa_max)
	if randf() < probabilidad_parar:
		_direccion = Vector2.ZERO
	else:
		var angulo := randf() * TAU
		_direccion = Vector2(cos(angulo), sin(angulo))


func _golpear_heroe() -> void:
	var heroe := _heroe()
	if heroe == null or heroe.get("_muerto"):
		return
	if global_position.distance_to(heroe.global_position) <= distancia_ataque + 15.0:
		if heroe.has_method("recibir_golpe"):
			heroe.recibir_golpe(danio)


## Golpe recibido del héroe: baja PS, parpadea y, si llega a 0, muere.
## En modo sparring sólo parpadea en rojo y no pierde PS.
func recibir_golpe(cantidad: float) -> void:
	if _muerto_enemigo or _muerto:
		return
	if sparring:
		_parpadear()
		return
	_ps = maxf(_ps - cantidad, 0.0)
	_actualizar_hud()
	_parpadear()
	if _ps <= 0.0:
		_morir()


func _parpadear() -> void:
	if _tw_flash and _tw_flash.is_valid():
		_tw_flash.kill()
	# Rojo intenso para que se note claramente que el golpe ha entrado.
	_visual.modulate = Color(1.0, 0.12, 0.12, 1.0)
	_tw_flash = create_tween()
	_tw_flash.tween_property(_visual, "modulate", Color.WHITE, 0.25)


func _morir() -> void:
	if _muerto_enemigo:
		return
	_muerto_enemigo = true
	_muerto = true
	_accion = "die"
	_anim("die")
	var pies := get_node_or_null("Pies")
	if pies:
		pies.set_deferred("disabled", true)
	velocity = Vector2.ZERO
	_texto.text = "PS 0/%d" % roundi(ps_max)

	await get_tree().create_timer(1.15).timeout
	if not is_instance_valid(self):
		return
	if _hud_raiz:
		_hud_raiz.visible = false
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	await tw.finished
	if is_instance_valid(self):
		queue_free()


# ----------------------------------------------------------------- HUD ----
func _crear_hud() -> void:
	_hud_capa = CanvasLayer.new()
	_hud_capa.layer = 9
	add_child(_hud_capa)

	_hud_raiz = Control.new()
	_hud_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := get_viewport().get_visible_rect().size
	_hud_raiz.position = Vector2(vp.x * 0.5 - 170.0, 14.0)
	_hud_raiz.size = Vector2(340, 66)
	_hud_capa.add_child(_hud_raiz)

	var panel := Panel.new()
	panel.size = Vector2(340, 66)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.06, 0.07, 0.1, 0.88)
	caja.border_color = Color(0.72, 0.66, 0.52)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", caja)
	_hud_raiz.add_child(panel)

	var titulo := Label.new()
	titulo.text = "SPARRING" if sparring else "ENEMIGO"
	titulo.position = Vector2(12, 6)
	titulo.add_theme_font_size_override("font_size", 14)
	titulo.add_theme_color_override("font_color", Color(0.95, 0.75, 0.55))
	_hud_raiz.add_child(titulo)

	_texto = Label.new()
	_texto.position = Vector2(200, 6)
	_texto.size = Vector2(128, 20)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_texto.add_theme_font_size_override("font_size", 14)
	_texto.add_theme_color_override("font_color", Color.WHITE)
	_hud_raiz.add_child(_texto)

	_barra = ProgressBar.new()
	_barra.position = Vector2(12, 34)
	_barra.size = Vector2(316, 20)
	_barra.show_percentage = false
	_barra.max_value = ps_max
	_barra.value = _ps
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.05, 0.05, 0.08, 0.95)
	fondo.border_color = Color(0.72, 0.66, 0.52, 0.9)
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(4)
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = Color(0.86, 0.16, 0.18)
	relleno.set_corner_radius_all(3)
	_barra.add_theme_stylebox_override("background", fondo)
	_barra.add_theme_stylebox_override("fill", relleno)
	_hud_raiz.add_child(_barra)


func _actualizar_hud() -> void:
	if _barra:
		_barra.max_value = ps_max
		_barra.value = _ps
	if _texto:
		_texto.text = "PS %d/%d" % [roundi(_ps), roundi(ps_max)]
