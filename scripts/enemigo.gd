extends "res://scripts/personaje.gd"
class_name Enemigo
## Cerebro del enemigo: IA de persecución/deambulación y barra de vida flotante
## en el mundo. Usa la misma raíz Personaje (con sus componentes Movimiento,
## Combate, Estados...) y una DefinicionPersonaje, así que sus ataques, stats y
## movimiento son datos, no código duplicado.

const BarraEnemigoScript := preload("res://scripts/hud/barra_enemigo.gd")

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

var _barra_mundo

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
	_actualizar_hud()


func _al_cambiar_vida(_actual: float, _maxima: float) -> void:
	_actualizar_hud()


## El objetivo fijado pide que su barra se quede visible (target lock).
func mostrar_hud() -> void:
	if _barra_mundo and is_instance_valid(_barra_mundo):
		_barra_mundo.fijar_objetivo(true)


## Al soltar el fijado la barra vuelve a apagarse por su cuenta.
func ocultar_hud_fijado() -> void:
	if _barra_mundo and is_instance_valid(_barra_mundo):
		_barra_mundo.fijar_objetivo(false)


func _parpadear() -> void:
	if _tw_flash and _tw_flash.is_valid():
		_tw_flash.kill()
	animacion.visual.modulate = Color(1.0, 0.12, 0.12, 1.0)
	_tw_flash = create_tween()
	_tw_flash.tween_property(animacion.visual, "modulate", Color.WHITE, 0.25)


## Aturdido por un parry: se queda sin control y con un tinte amarillo.
func aturdir(tiempo: float) -> void:
	super.aturdir(tiempo)
	mostrar_hud()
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
	_actualizar_hud()
	await get_tree().create_timer(1.15).timeout
	if not is_instance_valid(self):
		return
	if _barra_mundo and is_instance_valid(_barra_mundo):
		_barra_mundo.queue_free()
		_barra_mundo = null
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	await tw.finished
	if is_instance_valid(self):
		queue_free()


# ----------------------------------------------------------------- HUD ----
func _crear_hud() -> void:
	_barra_mundo = BarraEnemigoScript.new()
	_barra_mundo.name = "BarraEnemigo"
	_barra_mundo.objetivo = self
	var raiz := get_tree().current_scene
	if raiz == null or raiz == self:
		raiz = get_parent() if get_parent() else get_tree().root
	# El enemigo suele nacer mientras la escena aún monta a sus hijos.
	raiz.add_child.call_deferred(_barra_mundo)
	_actualizar_hud.call_deferred()


func _actualizar_hud() -> void:
	if _barra_mundo and is_instance_valid(_barra_mundo):
		_barra_mundo.fijar(vida, vida_max)
