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
## Maniquí: no inicia ataques (sí percibe, se gira y reacciona al daño). Con
## `estatico` y `DefinicionIA` la IA decide el giro y el ataque; con el cerebro
## legado se conserva el muñeco de prácticas.
@export var atacar := true

@export_group("Sparring")
## Muñeco de entrenamiento: no se desplaza. Con `DefinicionIA` conserva la
## percepción, la memoria y la selección de ataques; solo omite la traslación.
## Sin ficha de IA mantiene el contrato antiguo: quieto, de cara al héroe y con
## un ataque fijo cada `intervalo_estatico` si `atacar` está activo.
@export var estatico := false
## Ritmo del maniquí **sin IA**. Con `DefinicionIA` no se usa: mandan la
## percepción, `distancia_ataque` y `cooldown_ataque`. Se conserva como
## fallback legado para no romper escenas ni tests antiguos.
@export var intervalo_estatico := 3.0

@export_group("Movimiento aleatorio")
## Tiempo mínimo y máximo, en segundos, antes de elegir otra dirección.
@export var pausa_min := 0.8
@export var pausa_max := 2.8
## Probabilidad de quedarse parado al tomar una decisión.
@export_range(0.0, 1.0) var probabilidad_parar := 0.25

@export_group("Depuración")
## Imprime el resumen de la IA una vez por segundo. Apagado por defecto.
@export var depurar_ia := false

var _muerto_enemigo := false
var _cooldown := 0.0
var _direccion := Vector2.ZERO
var _tiempo_decision := 0.0
## Tiempo hasta el próximo ataque en modo estático (corre siempre, también
## mientras ataca o está aturdido, para que el ritmo sea fijo).
var _t_estatico := 0.0
var _tw_flash: Tween
## Reloj del resumen de depuración (máximo una impresión por segundo).
var _t_depuracion := 0.0

var _barra_mundo
## Cerebro de la IA nueva: percepción, memoria y modos. En 8.1 decide el modo,
## pero el movimiento y el ataque los ejecuta `_actualizar_control()`.
var cerebro: CerebroIA

## Alias compatible con el código y tests anteriores que leían `_ps`.
var _ps: float:
	get:
		return vida
	set(valor):
		vida = clampf(valor, 0.0, vida_max)
		vida_cambiada.emit(vida, vida_max)


func _ready() -> void:
	if definicion == null:
		# El maniquí de la plaza reutiliza la ficha del héroe (mismo cuerpo,
		# animaciones y combo) para poder probar la IA con su moveset. Los
		# enemigos normales conservan la ficha genérica del pastor.
		definicion = preload("res://definiciones/sparring.tres") if sparring \
			else preload("res://definiciones/enemigo.tres")
	super._ready()
	# El cerebro se crea después de aplicar la definición para poder leer su
	# ficha de IA. Con `DefinicionIA` arranca en PATRULLA; sin ella, en LEGADO.
	cerebro = CerebroIA.new()
	cerebro.configurar(self)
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
	# El ritmo fijo solo existe en el maniquí sin IA (fallback legado).
	if estatico and not estados.muerto and not _ia_activa():
		_t_estatico -= delta
	# La percepción y la memoria van cada frame de física, también mientras el
	# personaje ataca o está herido: si solo se actualizaran al quedar libre, el
	# enemigo sería ciego durante sus propias acciones. El maniquí estático con
	# IA también percibe; solo omite la traslación. Los muertos no gastan IA.
	if cerebro and not estados.muerto:
		cerebro.actualizar(delta)
	super._physics_process(delta)
	if depurar_ia:
		_t_depuracion -= delta
		if _t_depuracion <= 0.0:
			_t_depuracion = 1.0
			print(DepuracionIA.resumen(cerebro))


## La IA sustituye al control del jugador.
func _actualizar_control(delta: float) -> void:
	# Sin IA, el maniquí estático conserva su comportamiento antiguo: quieto,
	# de cara al héroe y con el ritmo fijo opcional.
	if estatico and not _ia_activa():
		_control_estatico()
		return
	# Sin ficha de IA (o con el modo forzado a LEGADO) manda el cerebro antiguo.
	if cerebro == null or cerebro.usando_legado():
		_control_legado(delta)
		return
	match cerebro.modos.modo:
		MaquinaModosIA.DORMIDO:
			_quieto()
		MaquinaModosIA.PATRULLA:
			_deambular(delta)
		MaquinaModosIA.VOLVER:
			# Placeholder de 8.1: el leash real con ruta llega en 8.2.
			_deambular(delta)
		MaquinaModosIA.SOSPECHA:
			_sospechar()
		MaquinaModosIA.INVESTIGAR:
			_investigar()
		MaquinaModosIA.COMBATE:
			_combatir(delta)
		_:
			_control_legado(delta)


## Cerebro antiguo: perseguir en línea recta, atacar por distancia/cooldown y
## deambular. Se conserva intacto para enemigos sin `DefinicionIA`.
func _control_legado(delta: float) -> void:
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


## Modo DORMIDO: quieto y en idle, a la espera de un estímulo.
func _quieto() -> void:
	movimiento.mover(Vector2.ZERO, false)
	estados.poner_locomocion(movimiento.locomocion())


## Modo SOSPECHA: quieto, mirando al último estímulo o a la última posición
## conocida. No ataca: solo la vista o el daño confirman un objetivo.
func _sospechar() -> void:
	if cerebro.memoria.tiene_rastro:
		var pos := cerebro.memoria.ultima_pos
		if cerebro.memoria.estimulo_tipo != "":
			pos = cerebro.memoria.estimulo_pos
		_mirar_hacia(pos)
	_quieto()


## Modo INVESTIGAR: va a la última posición conocida y, al llegar, barre la
## mirada. El cerebro cierra el modo cuando se agota el presupuesto. El maniquí
## estático solo mira esa posición: no se desplaza.
func _investigar() -> void:
	var destino := cerebro.memoria.ultima_pos
	if estatico:
		_mirar_hacia(destino)
		_quieto()
		return
	if global_position.distance_to(destino) > 8.0:
		_mover_hacia(destino)
		return
	var angulo := wrapf(cerebro.modos.t_modo * 0.8, -PI, PI)
	movimiento.mirar_entrada(ControladorMovimiento.vector_de(angulo))
	_quieto()


## Modo COMBATE: persecución y ataque de 8.1. Usa el objetivo de la memoria y,
## si no se ve, persigue la última posición conocida, nunca la posición real.
## El límite `distancia_persecucion` queda para el modo legado; el leash real
## llega en 8.2.
##
## IA pura: el giro y el ataque exigen ver al objetivo. El estático no se
## desplaza y, si lo pierde de vista, conserva la memoria pero no gira hacia una
## posición vieja.
func _combatir(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var objetivo := cerebro.memoria.objetivo
	if not is_instance_valid(objetivo) or bool(objetivo.get("_muerto")):
		_quieto()
		return
	var ve: bool = cerebro.percepcion.visto and cerebro.percepcion.objetivo == objetivo
	var destino := cerebro.memoria.ultima_pos
	if ve:
		destino = (objetivo as Node2D).global_position
	var dist := global_position.distance_to(destino)
	if ve:
		_mirar_hacia(destino)
		if atacar and dist <= distancia_ataque and _cooldown <= 0.0:
			_cooldown = cooldown_ataque
			combate.empezar_ataque(1)
			return
	if estatico:
		_quieto()
		return
	_mover_hacia(destino)


## Modo estático **sin IA** (fallback legado): quieto, de cara al héroe y un
## ataque cada `intervalo_estatico` segundos. Si al tocar está ocupado (aturdido
## por un parry, golpeado...), ataca en cuanto queda libre y el ritmo sigue
## desde ahí. Con `DefinicionIA` no se usa: el sparring pasa por los modos.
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
## El sparring reacciona también cuando el golpe le pilla en reposo: al ser una
## instancia del héroe debe reproducir `hurt` igual que él. Se limita a ese modo
## para no cambiar la reacción del enemigo genérico. Los golpes durante una
## acción ya los resuelve `Personaje.recibir_golpe()`; aquí solo queda el caso
## neutral, así que no hay doble reacción ni doble muerte.
func _al_recibir_dano(_cantidad: float) -> void:
	if sparring and vida > 0.0 and estados.accion == "":
		_reaccion_hurt()


func _heroe() -> Node2D:
	return get_tree().get_first_node_in_group("heroe") as Node2D


## ¿Manda la IA nueva? Cierto con `DefinicionIA` y un modo distinto de LEGADO.
func _ia_activa() -> bool:
	return cerebro != null and not cerebro.usando_legado()


## ¿Está alertado? Consulta de estado para el fijado de objetivo: permite
## adquirirlo aunque una pared tape su silueta, sin darle información que la IA
## no tenga ya. No ejecuta nada ni cambia de modo.
##
## - Vivo y sin morir.
## - Con IA nueva activa y en SOSPECHA, INVESTIGAR o COMBATE, o con la
##   consciencia en `sospecha_umbral` o más.
## - Sin `DefinicionIA` (LEGADO) siempre false: los enemigos antiguos conservan
##   el contrato de fijado por línea de visión.
func esta_alerta() -> bool:
	if _muerto_enemigo or vida <= 0.0:
		return false
	if estados == null or estados.muerto:
		return false
	if not _ia_activa():
		return false
	if cerebro.modos.modo in [
			MaquinaModosIA.SOSPECHA, MaquinaModosIA.INVESTIGAR,
			MaquinaModosIA.COMBATE]:
		return true
	if cerebro.percepcion == null:
		return false
	var umbral := 1.0
	if cerebro.percepcion.definicion:
		umbral = cerebro.percepcion.definicion.sospecha_umbral
	return cerebro.percepcion.consciencia >= umbral


func _mirar_hacia(pos: Vector2) -> void:
	if global_position.distance_to(pos) < 1.0:
		return
	movimiento.mirar_hacia(pos)


## Avanza en línea recta (vista en pantalla) hacia un punto del mundo. Un
## estático nunca se traslada: como mucho encara el destino que le haya dado su
## modo (red de seguridad; los modos ya lo filtran).
func _mover_hacia(pos: Vector2) -> void:
	if estatico:
		_mirar_hacia(pos)
		_quieto()
		return
	var dir := Vector2.ZERO
	if global_position.distance_to(pos) >= 1.0:
		_mirar_hacia(pos)
		dir = movimiento.direccion_hacia(pos).normalized()
	movimiento.mover(dir, false)
	estados.poner_locomocion(movimiento.locomocion())


func _deambular(delta: float) -> void:
	# Un estático no deambula ni gira al azar: mantiene su orientación hasta que
	# un estímulo o la vista se la cambien.
	if estatico:
		_quieto()
		return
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
func recibir_golpe(cantidad: float, atacante: Node = null,
		ataque: DefinicionAtaque = null) -> void:
	if _muerto_enemigo or estados.muerto:
		return
	super.recibir_golpe(cantidad, atacante, ataque)
	_parpadear()
	# Recibir daño confirma al atacante como objetivo y avisa a los aliados.
	# También en el sparring estático: la IA decide el modo y el personaje sigue
	# quieto. Sin IA (legado) el cerebro está en LEGADO y no hace nada.
	if cerebro:
		cerebro.recibir_dano(cantidad, atacante)
	if vida <= 0.0:
		if sparring:
			_morir_sparring()
		else:
			_morir()


## Alerta de un aliado: llega una última posición conocida y una fuerza de
## contagio. El cerebro decide si sospecha, investiga o conserva su objetivo.
## El sparring estático también la recibe; sigue quieto, pero puede girarse e
## investigar la posición alertada.
func recibir_alerta(pos: Vector2, objetivo: Node2D, fuerza: float, fuente: Node) -> void:
	if cerebro == null:
		return
	cerebro.recibir_alerta(pos, objetivo, fuerza, fuente)


func _al_revivir() -> void:
	_muerto_enemigo = false
	_cooldown = cooldown_ataque
	_tiempo_decision = randf_range(0.0, pausa_max)
	_elegir_direccion()
	# Tras morir y revivir no se conserva el combate anterior: la percepción y
	# la memoria empiezan limpias (importante para el sparring).
	if cerebro and not cerebro.usando_legado():
		cerebro.configurar(self)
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
