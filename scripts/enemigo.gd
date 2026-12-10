extends "res://scripts/personaje.gd"
class_name Enemigo
## Cerebro del enemigo: IA de persecución/deambulación y HUD propio. Usa la
## misma raíz Personaje (con sus componentes Movimiento, Combate, Estados...) y
## una DefinicionPersonaje, así que sus ataques, stats y movimiento son datos,
## no código duplicado.

@export_group("Combate")
## PS máximos. Si hay definición, manda la definición.
@export var ps_max := 100.0
## Daño de respaldo si la definición no trae ataque.
@export var danio := 12.0
## Distancia a la que empieza a atacar y a la que empieza a perseguir.
@export var distancia_ataque := 110.0
@export var distancia_persecucion := 300.0
## Tiempo entre ataques.
@export var cooldown_ataque := 2.6
## Maniquí: no inicia ataques (sí recibe daño y se gira). Con `estatico` ya no
## se mueve, así que se queda como muñeco de prácticas.
@export var atacar := true

@export_group("Sparring")
## Muñeco de entrenamiento: no se mueve, solo se gira hacia el héroe. Si
## `atacar` está activo, golpea a ritmo fijo cada `intervalo_estatico` segundos,
## esté donde esté el héroe; desactivado es un maniquí que solo recibe daño.
@export var estatico := false
@export var intervalo_estatico := 3.0

@export_group("Movimiento aleatorio")
## Tiempo mínimo y máximo, en segundos, antes de elegir otra dirección.
@export var pausa_min := 0.8
@export var pausa_max := 2.8
## Probabilidad de quedarse parado al tomar una decisión.
@export_range(0.0, 1.0) var probabilidad_parar := 0.25

var _muerto_enemigo := false
var _cooldown := 0.0
var _direccion := Vector2.ZERO
var _tiempo_decision := 0.0
## Tiempo hasta el próximo ataque en modo estático (corre siempre, también
## mientras ataca o está aturdido, para que el ritmo sea fijo).
var _t_estatico := 0.0
var _tw_flash: Tween

var _hud_capa: CanvasLayer
var _hud_raiz: Control
var _barra: ProgressBar
var _texto: Label

## Alias compatible con el código y tests anteriores que leían `_ps`.
var _ps: float:
	get:
		return vida
	set(valor):
		vida = clampf(valor, 0.0, vida_max)
		vida_cambiada.emit(vida, vida_max)


func _ready() -> void:
	if definicion == null:
		definicion = preload("res://definiciones/enemigo.tres")
	super._ready()
	# La definición manda sobre los PS, salvo que la escena fije un ps_max
	# distinto del valor por defecto (para enemigos más duros en un sitio).
	if definicion and is_equal_approx(ps_max, 100.0):
		ps_max = definicion.vida_base
	vida_max = ps_max
	vida = vida_max
	# Tinte rojizo para distinguirlo del héroe.
	if animacion.cuerpo:
		animacion.cuerpo.modulate = Color(1.0, 0.72, 0.72, 1.0)
	# Su cuerpo es el doble de grande: amplía también la colisión de los pies.
	var pies := get_node_or_null("Pies")
	if pies and pies.shape is CircleShape2D:
		pies.shape = pies.shape.duplicate()
		pies.shape.radius = 10.0
	_crear_hud()
	_actualizar_hud()
	_t_estatico = intervalo_estatico
	_tiempo_decision = randf_range(0.0, pausa_max)
	_elegir_direccion()
	vida_cambiada.connect(_al_cambiar_vida)


## El enemigo no usa el teclado.
func _configurar_control() -> void:
	pass


func _physics_process(delta: float) -> void:
	if estatico and not estados.muerto:
		_t_estatico -= delta
	super._physics_process(delta)


## La IA sustituye al control del jugador.
func _actualizar_control(delta: float) -> void:
	if estatico:
		_control_estatico()
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	var heroe := _heroe()
	if heroe and not heroe.get("_muerto"):
		var dist := global_position.distance_to(heroe.global_position)
		if atacar and dist <= distancia_ataque and _cooldown <= 0.0:
			_mirar_hacia(heroe.global_position)
			_cooldown = cooldown_ataque
			combate.empezar_ataque(1)
			return
		if dist <= distancia_persecucion:
			_mover_hacia(heroe.global_position)
			return
	_deambular(delta)


## Modo estático: quieto, de cara al héroe y un ataque cada
## `intervalo_estatico` segundos. Si al tocar está ocupado (aturdido por un
## parry, golpeado...), ataca en cuanto queda libre y el ritmo sigue desde ahí.
func _control_estatico() -> void:
	var heroe := _heroe()
	if heroe:
		_mirar_hacia(heroe.global_position)
	movimiento.mover(Vector2.ZERO, false)
	estados.poner_locomocion(movimiento.locomocion())
	if _t_estatico > 0.0 or heroe == null or heroe.get("_muerto"):
		return
	_t_estatico = intervalo_estatico
	if not atacar:
		return
	combate.empezar_ataque(1)


## El daño del enemigo lo gestiona su propia vida/HUD, no el Estado global.
func _al_recibir_dano(_cantidad: float) -> void:
	pass


func _heroe() -> Node2D:
	return get_tree().get_first_node_in_group("heroe") as Node2D


func _mirar_hacia(pos: Vector2) -> void:
	if global_position.distance_to(pos) < 1.0:
		return
	movimiento.mirar_hacia(pos)


## Avanza en línea recta (vista en pantalla) hacia un punto del mundo.
func _mover_hacia(pos: Vector2) -> void:
	var dir := Vector2.ZERO
	if global_position.distance_to(pos) >= 1.0:
		_mirar_hacia(pos)
		dir = movimiento.direccion_hacia(pos).normalized()
	movimiento.mover(dir, false)
	estados.poner_locomocion(movimiento.locomocion())


func _deambular(delta: float) -> void:
	_tiempo_decision -= delta
	if _tiempo_decision <= 0.0:
		_elegir_direccion()
	movimiento.mirar_entrada(_direccion)
	movimiento.mover(_direccion, false)
	estados.poner_locomocion(movimiento.locomocion())


func _elegir_direccion() -> void:
	_tiempo_decision = randf_range(pausa_min, pausa_max)
	if randf() < probabilidad_parar:
		_direccion = Vector2.ZERO
	else:
		var angulo := randf() * TAU
		_direccion = Vector2(cos(angulo), sin(angulo))


## Golpe recibido: baja PS, parpadea y, si llega a 0, muere. En sparring la
## muerte es temporal: reproduce el move de muerte y luego revive.
func recibir_golpe(cantidad: float, atacante: Node = null) -> void:
	if _muerto_enemigo or estados.muerto:
		return
	super.recibir_golpe(cantidad, atacante)
	_parpadear()
	if vida <= 0.0:
		if sparring:
			_morir_sparring()
		else:
			_morir()


func _al_revivir() -> void:
	_muerto_enemigo = false
	_cooldown = cooldown_ataque
	_tiempo_decision = randf_range(0.0, pausa_max)
	_elegir_direccion()


func _al_cambiar_vida(_actual: float, _maxima: float) -> void:
	_actualizar_hud()


func _parpadear() -> void:
	if _tw_flash and _tw_flash.is_valid():
		_tw_flash.kill()
	animacion.visual.modulate = Color(1.0, 0.12, 0.12, 1.0)
	_tw_flash = create_tween()
	_tw_flash.tween_property(animacion.visual, "modulate", Color.WHITE, 0.25)


## Aturdido por un parry: se queda sin control y con un tinte amarillo.
func aturdir(tiempo: float) -> void:
	super.aturdir(tiempo)
	if _tw_flash and _tw_flash.is_valid():
		_tw_flash.kill()
	animacion.visual.modulate = Color(1.0, 0.95, 0.35, 1.0)
	_tw_flash = create_tween()
	_tw_flash.tween_property(animacion.visual, "modulate", Color.WHITE, maxf(tiempo, 0.45))


func _morir() -> void:
	if _muerto_enemigo:
		return
	_muerto_enemigo = true
	estados.morir()
	animacion.poner("die")
	_desactivar_pies(true)
	velocity = Vector2.ZERO
	_texto.text = "PS 0/%d" % roundi(vida_max)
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
	_barra.max_value = vida_max
	_barra.value = vida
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
		_barra.max_value = vida_max
		_barra.value = vida
	if _texto:
		_texto.text = "PS %d/%d" % [roundi(vida), roundi(vida_max)]
