extends "res://scripts/personaje.gd"
class_name Enemigo
## Cerebro del enemigo: IA de persecución/deambulación y barra de vida flotante
## en el mundo. Usa la misma raíz Personaje (con sus componentes Movimiento,
## Combate, Estados...) y una DefinicionPersonaje, así que sus ataques, stats y
## movimiento son datos, no código duplicado.

const BarraEnemigoScript := preload("res://scripts/hud/barra_enemigo.gd")

## Defaults de los ajustes por instancia. Se comparan contra estos valores para
## saber si la escena ha sobrescrito el campo: si no, mandan la ficha de IA y,
## si tampoco, estos mismos defaults.
const DISTANCIA_ATAQUE := 110.0
const DISTANCIA_PERSECUCION := 300.0
const COOLDOWN_ATAQUE := 2.6

@export_group("Combate")
## PS máximos. Si hay definición, manda la definición.
@export var ps_max := 100.0
## Daño de respaldo si la definición no trae ataque.
@export var danio := 12.0
## Distancia a la que empieza a atacar y a la que empieza a perseguir.
@export var distancia_ataque := DISTANCIA_ATAQUE
@export var distancia_persecucion := DISTANCIA_PERSECUCION
## Tiempo entre ataques.
@export var cooldown_ataque := COOLDOWN_ATAQUE
## Ventana de parry por defecto de este enemigo, en segundos desde el inicio de
## sus ataques: se aplica a los golpes que no declaren la suya. 0 = usar la
## ficha de IA (`AjustesEnemigo`) o el modo legado del ataque.
@export var parry_inicio := 0.0
@export var parry_duracion := 0.0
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
## Cooldown propio por ataque (`DefinicionAtaque.id` -> segundos restantes).
## Permite que un golpe rápido y uno pesado tengan cadencias distintas.
var _cooldowns_ataque := {}
## Último golpe elegido y retardo variable pendiente antes de atacar. El
## retardo (-1 = sin decidir) solo se sortea cuando el cooldown ya permite
## atacar, para que la decisión quede dentro del rango declarado por la ficha.
var _ultimo_ataque := 0
var _retardo_ataque := -1.0
## Guardia activa de la IA: `_mantiene_bloqueo()` la expone a `Personaje`, que
## es quien ejecuta el estado `block` y la salida. La duración y el cooldown
## salen de `DefinicionCombateIA`; aquí solo se cuenta el tiempo.
var _bloqueando := false
var _t_bloqueo := 0.0
var _cooldown_bloqueo := 0.0
## Protección breve tras un golpe: evita que el héroe encadene `hurt` y golpes
## sin que la IA pueda responder. Se agota sola; no es invulnerabilidad fija.
var _t_invulnerable := 0.0
## Esquiva reactiva: retardo pendiente, cooldown y petición tras un golpe.
var _t_reaccion_esquiva := -1.0
var _cooldown_esquiva := 0.0
var _esquiva_tras_golpe_pendiente := false
## Reacción al daño pendiente (8.4): "contraatacar", "bloquear", "retroceder" o
## "" (nada). Rodar usa `_esquiva_tras_golpe_pendiente`. Se ejecuta al quedar
## libre tras `reaccion_dano_retardo` y caduca a los `reaccion_dano_caducidad`.
var _reaccion_pendiente := ""
var _t_reaccion_dano := 0.0
var _t_caducidad_reaccion := 0.0
## Retroceso de reacción en curso (s restantes).
var _t_retroceso := 0.0
## Poise: daño acumulado sin interrumpir y reloj hasta vaciarlo.
var _poise_acumulado := 0.0
var _t_poise := 0.0
## El último golpe recibido no interrumpió (hiperarmadura o poise) y el que
## rompió la postura (aturde tras el daño).
var _ultimo_resistido := false
var _postura_rota := false
## Curación durante la huida: segundos quieto acumulados.
var _t_curacion := 0.0
## Último atacante que le quitó vida (para los refuerzos al morir).
var _ultimo_atacante: Node2D
## RNG propio de las decisiones de combate (variedad de ataques, cooldown,
## retardo y bloqueo). Se siembra con la semilla de la ficha para que los
## tests sean deterministas e independiente del RNG de patrulla.
var _rng_combate := RandomNumberGenerator.new()
var _direccion := Vector2.ZERO
var _tiempo_decision := 0.0
## Tiempo hasta el próximo ataque en modo estático (corre siempre, también
## mientras ataca o está aturdido, para que el ritmo sea fijo).
var _t_estatico := 0.0
## Modo debug (F2): el sparring estático rota todos sus ataques cada
## `intervalo_estatico`. `_indice_sparring_debug` apunta al siguiente golpe y
## `_t_sparring_debug` es el reloj hasta el próximo.
var _indice_sparring_debug := 0
var _t_sparring_debug := 0.0
var _sparring_debug_previo := false
var _tw_flash: Tween
## Reloj del resumen de depuración (máximo una impresión por segundo).
var _t_depuracion := 0.0

var _barra_mundo
## Cerebro de la IA nueva: percepción, memoria, modos, navegación y táctica.
## En 8.2 decide además el movimiento táctico; `_actualizar_control()` lo
## ejecuta con `ControladorMovimiento`. En 8.3 el selector de ataque por
## utilidad decide el golpe cuando la ficha trae perfiles.
var cerebro: CerebroIA
## Modo anterior para detectar la entrada en COMBATE y marcar la apertura
## (`PerfilAtaqueIA.solo_apertura`).
var _modo_ia_previo := MaquinaModosIA.LEGADO
## Verdadero hasta lanzar el primer ataque del encuentro actual.
var _en_apertura := true
## Plan de combo activo (`{}` = ninguno): perfil, pasos resueltos, paso actual,
## token reservado e intención en la pila del cerebro. Mientras está activo no
## se vuelve a puntuar: la pila espera al total de cada golpe.
var _plan_combo := {}
var _intencion_combo: IntencionIA
## Último resultado del plan de combo (`completado`/`cortado`) y su motivo
## (`completado`, `cortado`, `dano`, `aturdir`, `muerte`...), para depuración y tests.
var _ultimo_combo_resultado := ""
var _ultimo_combo_motivo := ""
## Dirección de suelo del último desplazamiento. La usan los clips de
## locomoción (walk_back/strafe) a través de `_movimiento_para_animacion()`.
var _entrada_animacion := Vector2.ZERO
## Patrulla: ruta en píxeles de pantalla relativa al hogar, índice, sentido y
## pausa pendiente. Se reinicia al revivir o al llegar a casa.
var _patrulla_iniciada := false
var _patrulla_puntos: Array[Vector2] = []
var _patrulla_indice := 0
var _patrulla_sentido := 1
var _patrulla_destino := Vector2.INF
var _t_pausa_patrulla := 0.0
var _rng_mov := RandomNumberGenerator.new()

## Alias compatible con el código y tests anteriores que leían `_ps`.
var _ps: float:
	get:
		return vida
	set(valor):
		vida = clampf(valor, 0.0, vida_max)
		vida_cambiada.emit(vida, vida_max)


func _ready() -> void:
	if definicion == null:
		# Warrok es la única ficha de enemigo/sparring del proyecto: mismo
		# cuerpo, combos, IA y clips de guardia. Cada instancia decide con sus
		# flags (`sparring`, `estatico`, `atacar`) si es maniquí o enemigo; la
		# escena puede sobrescribir `definicion` para variantes futuras.
		definicion = preload("res://definiciones/warrok.tres")
	# La definición (y los ajustes de su ficha de IA) se aplican dentro de
	# `super._ready()`, antes de montar el cuerpo y la colisión: ver
	# `_aplicar_definicion()`.
	super._ready()
	# El cerebro se crea después de aplicar la definición para poder leer su
	# ficha de IA. Con `DefinicionIA` arranca en PATRULLA; sin ella, en LEGADO.
	cerebro = CerebroIA.new()
	cerebro.configurar(self)
	# RNG propio y determinista para pausas y circuito de patrulla. Con
	# `semilla` 0 se usa el instance_id, único aunque todos se llamen «Enemigo».
	var semilla := 0
	if definicion and definicion.ia:
		semilla = definicion.ia.semilla
	if semilla == 0:
		semilla = absi(get_instance_id())
	_rng_mov.seed = semilla
	# El RNG de combate usa la misma semilla desplazada: mismas decisiones en
	# cada arranque, pero sin acoplar los sorteos de movimiento y ataque.
	_rng_combate.seed = semilla + 7919
	_reiniciar_patrulla()
	# Si el enemigo nació oculto en la escena, se queda como si no existiera:
	# sin HUD ni procesamiento, fuera de los grupos de objetivos y con el
	# cerebro ya creado pero congelado (no se actualiza nunca).
	if _oculto_inactivo:
		_aplicar_inactivo_oculto()
		return
	# Los PS ya quedaron resueltos por `_aplicar_definicion()` (ficha o
	# override explícito de la escena); aquí solo se conserva el tinte.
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
	_t_sparring_debug = intervalo_estatico
	_tiempo_decision = randf_range(0.0, pausa_max)
	_elegir_direccion()
	vida_cambiada.connect(_al_cambiar_vida)


## Un enemigo oculto tampoco conserva barra de vida ni destellos en pantalla.
func _aplicar_inactivo_oculto() -> void:
	super._aplicar_inactivo_oculto()
	if _barra_mundo and is_instance_valid(_barra_mundo):
		_barra_mundo.queue_free()
		_barra_mundo = null
	if _tw_flash and _tw_flash.is_valid():
		_tw_flash.kill()
		_tw_flash = null


## El enemigo no usa el teclado.
func _configurar_control() -> void:
	pass


# ------------------------------------------------------- Ajustes por capas ----

## Los enemigos heredan solo de su definición: los valores de personaje de la
## escena se ignoran salvo que la escena (o la instancia) los escriba a mano.
func _usa_capas_definicion() -> bool:
	return true


## Definición de personaje, su ficha de IA y, encima, los ajustes del
## arquetipo. Todo antes de montar el cuerpo y la colisión. La escena (o
## `sobrescribir()`) gana siempre que haya escrito ese campo explícitamente.
func _aplicar_definicion() -> void:
	super._aplicar_definicion()
	if definicion != null:
		# Los PS del nodo `Enemigo` son `ps_max`; `vida_base` de la ficha es su
		# fuente de verdad salvo override explícito.
		if not sobrescrito_en_escena(&"ps_max"):
			ps_max = definicion.vida_base
		if not sobrescrito_en_escena(&"vida_max"):
			vida_max = ps_max
	if definicion != null and definicion.ia != null:
		# Interruptores de conducta de la ficha de IA (atacar, estatico...).
		_aplicar_capa(definicion.ia)
	_aplicar_ajustes()


## Copia los ajustes del arquetipo (`DefinicionIA.ajustes`) a los campos del
## nodo salvo que la escena los escriba explícitamente: la precedencia es
## instancia > ficha, así que dos instancias del mismo enemigo pueden
## sobrescribir sus valores por separado desde la escena.
##
## Los campos numéricos de `AjustesEnemigo` usan 0 = "no declarado".
func _aplicar_ajustes() -> void:
	if definicion == null or definicion.ia == null:
		return
	var a: AjustesEnemigo = definicion.ia.ajustes
	if a == null:
		return
	_aplicar_capa(a, {"escala": &"escala_heroe"}, [], true)


## Aplica la ficha en caliente respetando los overrides de instancia: antes
## escribía a ciegas y pisaba lo que la escena había fijado. La usa el panel al
## guardar la ficha de IA mientras el juego corre.
func aplicar_ajustes_en_vivo() -> void:
	_aplicar_definicion()
	_configurar_colisiones()


## Ventana de parry por defecto del enemigo para sus ataques que no declaren la
## suya: `[inicio, duración]` en segundos desde el inicio del ataque. Ya lleva
## resuelta la precedencia instancia > ficha de IA.
func ventana_parry_defecto() -> Vector2:
	return Vector2(parry_inicio, parry_duracion)


func _physics_process(delta: float) -> void:
	# Cooldowns propios de cada ataque (los que declaran `DefinicionAtaque.cooldown`).
	for clave in _cooldowns_ataque.keys():
		_cooldowns_ataque[clave] = maxf(float(_cooldowns_ataque[clave]) - delta, 0.0)
	# Modo debug (F2): el sparring estático rota sus ataques con el ritmo fijo.
	var sparring_debug := _sparring_debug_activo()
	if sparring_debug and not _sparring_debug_previo:
		_t_sparring_debug = maxf(intervalo_estatico, 0.01)
		_indice_sparring_debug = 0
		_bloqueando = false
		_t_bloqueo = 0.0
		_retardo_ataque = -1.0
	_sparring_debug_previo = sparring_debug
	if sparring_debug and not estados.muerto:
		_t_sparring_debug -= delta
	# El ritmo fijo solo existe en el maniquí sin IA (fallback legado).
	if estatico and not estados.muerto and not _ia_activa():
		_t_estatico -= delta
	# La percepción y la memoria van cada frame de física, también mientras el
	# personaje ataca o está herido: si solo se actualizaran al quedar libre, el
	# enemigo sería ciego durante sus propias acciones. El maniquí estático con
	# IA también percibe; solo omite la traslación. Los muertos no gastan IA.
	# La guardia de la IA se cuenta siempre, también mientras el personaje está
	# ejecutando la acción `block` (en ese tramo no se llama a `_combatir`).
	_actualizar_bloqueo_ia(delta)
	if _t_poise > 0.0:
		_t_poise = maxf(_t_poise - delta, 0.0)
		if _t_poise <= 0.0:
			_poise_acumulado = 0.0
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
	# En modo debug, el sparring estático ignora la IA y alterna todos sus
	# ataques cada `intervalo_estatico` (3 s por defecto).
	if _sparring_debug_activo():
		_control_sparring_debug()
		return
	# La navegación puede haber encontrado un hueco libre muy cercano para
	# desencajarse. La IA decide el punto; aquí se ejecuta el desplazamiento
	# corto (nunca atraviesa muros: la navegación lo verificó con la cápsula).
	if cerebro and cerebro.navegacion:
		var libre := cerebro.navegacion.consumir_desatasco()
		if libre != Vector2.INF:
			global_position = libre
			velocity = Vector2.ZERO
			_entrada_animacion = Vector2.ZERO
	# El cerebro avisa una sola vez al llegar a casa: reinicia el cooldown de
	# ataque y el ritmo estático para que no salga «caliente» del leash.
	if cerebro and cerebro.consumir_volvio_a_casa():
		_cooldown = 0.0
		_t_estatico = intervalo_estatico
		_reiniciar_patrulla()
		# Al volver a casa no queda guardia ni retardo pendiente.
		_bloqueando = false
		_t_bloqueo = 0.0
		_cooldown_bloqueo = 0.0
		_retardo_ataque = -1.0
		_t_invulnerable = 0.0
		_t_reaccion_esquiva = -1.0
		_cooldown_esquiva = 0.0
		_esquiva_tras_golpe_pendiente = false
		_limpiar_reacciones()
		_descartar_plan_combo("volver", false)
		_cooldowns_ataque.clear()
		_en_apertura = true
		if cerebro.selector:
			cerebro.selector.reiniciar()
	# Sin IA, el maniquí estático conserva su comportamiento antiguo: quieto,
	# de cara al héroe y con el ritmo fijo opcional.
	if estatico and not _ia_activa():
		_control_estatico()
		return
	# Sin ficha de IA (o con el modo forzado a LEGADO) manda el cerebro antiguo.
	if cerebro == null or cerebro.usando_legado():
		_control_legado(delta)
		return
	_sincronizar_modo_ataque()
	_revisar_fin_combo()
	match cerebro.modos.modo:
		MaquinaModosIA.DORMIDO:
			_quieto()
		MaquinaModosIA.PATRULLA:
			_patrullar(delta)
		MaquinaModosIA.VOLVER:
			_volver(delta)
		MaquinaModosIA.SOSPECHA:
			_sospechar()
		MaquinaModosIA.INVESTIGAR:
			_investigar(delta)
		MaquinaModosIA.COMBATE:
			_combatir(delta)
		MaquinaModosIA.HUIR:
			_huir(delta)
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
	_entrada_animacion = Vector2.ZERO
	if cerebro and cerebro.navegacion:
		cerebro.navegacion.detener(0.0)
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
func _investigar(delta: float) -> void:
	var destino := cerebro.memoria.ultima_pos
	if estatico:
		_mirar_hacia(destino)
		_quieto()
		return
	if global_position.distance_to(destino) > cerebro.def_movimiento.radio_llegada:
		_mover_hacia(destino, false, delta)
		return
	var angulo := wrapf(cerebro.modos.t_modo * 0.8, -PI, PI)
	movimiento.mirar_entrada(ControladorMovimiento.vector_de(angulo))
	_quieto()


## Modo COMBATE: spacing, selección de ataque, guardia, esquiva y coordinación
## de grupo. Usa el objetivo de la memoria y, si no se ve, se acerca a la última
## posición conocida, nunca a la real.
##
## El plan táctico decide acercarse, retroceder u orbitar con banda muerta.
## `NavegacionEnemigo` convierte el destino en una dirección (ruta o steering)
## y el movimiento la ejecuta. El estático no se desplaza; solo gira y golpea.
func _combatir(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_sincronizar_modo_ataque()
	_revisar_fin_combo()
	var objetivo := cerebro.memoria.objetivo
	if _esta_muerto(objetivo):
		_quieto()
		return
	var ve: bool = cerebro.percepcion.visto and cerebro.percepcion.objetivo == objetivo
	var destino := cerebro.memoria.ultima_pos
	if ve:
		destino = (objetivo as Node2D).global_position
	var dist := global_position.distance_to(destino)
	if ve:
		_mirar_hacia(destino)
		if cerebro.coordinacion:
			cerebro.coordinacion.actualizar(delta, objetivo as Node2D)
		# Esquiva reactiva: si el objetivo entra en ataque (o acabamos de
		# recibir un golpe), decide con retardo y cooldown. La ejecuta
		# `ControladorDefensa` con i-frames y desplazamiento corto.
		if _decidir_esquiva(delta, objetivo):
			return
		# Reacción al daño pendiente (bloquear, retroceder o contraatacar).
		if _atender_reaccion_dano(delta):
			return
		if _t_retroceso > 0.0 and not estatico:
			_t_retroceso = maxf(_t_retroceso - delta, 0.0)
			_retroceder(destino, delta)
			return
		if _debe_respirar():
			_quieto()
			return
		# Sin token, se coloca en su slot angular alrededor del objetivo en
		# lugar de amontonarse o atacar a la vez. Con un solo enemigo siempre
		# hay token y no hay slot.
		if cerebro.coordinacion and not cerebro.coordinacion.tiene_token():
			_flanquear(delta, destino)
			return
		if atacar and _cooldown <= 0.0 and not _combo_activo():
			# Con perfiles de utilidad el filtro duro lo decide el selector
			# (rango, ángulo, visión, stamina, cooldown, consecutivos, token y
			# condiciones). Sin perfiles se conserva la precomprobación legada.
			var puede_atacar := false
			if _usa_perfiles():
				var ctx := _contexto_ataque(dist, objetivo)
				puede_atacar = cerebro.selector.hay_opciones(ctx)
			else:
				puede_atacar = _hay_ataque_en_alcance(dist)
			if puede_atacar:
				# La ficha puede declarar un retardo corto antes de cada golpe:
				# rompe la cadencia mecánica sin alargar el cooldown de la ficha.
				if _retardo_ataque < 0.0:
					_retardo_ataque = _retardo_aleatorio()
				if _retardo_ataque > 0.0:
					_retardo_ataque = maxf(_retardo_ataque - delta, 0.0)
					_quieto()
					return
				_lanzar_ataque(dist, objetivo)
				return
		# Mientras espera el próximo ataque puede cubrirse si el objetivo está
		# cerca. La decisión es probabilística y tiene su propio cooldown; el
		# estado `block` lo ejecuta `Personaje` con `ControladorDefensa`.
		if _intentar_bloquear(dist):
			return
	if _debe_respirar():
		_quieto()
		return
	if estatico:
		_quieto()
		return
	cerebro.tactica.fijar_alcance(_alcance_ataque_real())
	cerebro.tactica.planear(delta, objetivo if ve else null, ve, destino)
	if not cerebro.tactica.moverse:
		_quieto()
		return
	var dir: Vector2 = cerebro.tactica.direccion
	if cerebro.tactica.usar_navegacion and cerebro.navegacion:
		dir = cerebro.navegacion.seguir(cerebro.tactica.destino, delta)
	elif cerebro.navegacion:
		# Strafe/retroceso: no hay ruta que repathear, pero el atasco persistente
		# también debe acabar en VOLVER.
		cerebro.navegacion.revisar_atasco(delta)
	if cerebro.navegacion:
		# La ruta y el strafe pueden apuntar a una esquina donde la cápsula no
		# cabe: se desvía el paso antes de mover para no clavarse.
		dir = cerebro.navegacion.evitar(dir)
	dir += cerebro.tactica.separacion
	if dir.length() < 0.01:
		_quieto()
		return
	# La separación puede aportar un vector menor que 1; se conserva como
	# multiplicador para no desplazarse a velocidad completa por un empuje
	# pequeño de un aliado.
	var rapidez := clampf(dir.length(), 0.35, 1.0) \
		* clampf(cerebro.tactica.rapidez_escala, 0.05, 1.0)
	dir = dir.normalized()
	var correr: bool = cerebro.tactica.correr and animacion.puede("run")
	movimiento.mover(dir, correr, rapidez)
	if ve:
		_mirar_hacia(destino)
	_entrada_animacion = dir
	estados.poner_locomocion(movimiento.locomocion())


# ------------------------------------------------------- Defensa de la IA ----

## Alcance real máximo de los ataques disponibles (radio de su zona, acotado
## por el perfil si lo hay). La táctica se acota a este alcance para que el
## enemigo no se quede orbitando fuera de su propio rango de golpe.
func _alcance_ataque_real() -> float:
	if _usa_perfiles() and cerebro != null and cerebro.selector != null:
		var alcance_perfiles: float = cerebro.selector.alcance_maximo()
		if alcance_perfiles > 0.0:
			return alcance_perfiles
	var maximo := 0.0
	if combate != null:
		for i in range(1, combate.total_combo() + 1):
			var def := combate.ataque_por_indice(i)
			if def != null and def.habilitado and def.zona != null \
					and def.zona.radio > maximo:
				maximo = def.zona.radio
	return maximo if maximo > 0.0 else distancia_ataque


## Elige y arranca un golpe del combo activo. Con perfiles de utilidad decide
## `SelectorAtaque`; sin ellos se conserva el sorteo legado: solo entran los
## ataques cuyo alcance real (`zona.radio`) llega a `dist`, cuyo clip existe en
## el cuerpo, que no estén en su cooldown propio y con `peso > 0`, usando
## `DefinicionCombateIA.ataques_pesos` × `DefinicionAtaque.peso` con la
## prioridad más alta como filtro. Devuelve false si ninguno llega.
func _lanzar_ataque(dist: float, objetivo: Node = null) -> bool:
	if _usa_perfiles():
		return _lanzar_ataque_utilidad(dist, objetivo)
	var indice := _elegir_ataque(dist)
	if indice <= 0:
		return false
	var def := combate.ataque_por_indice(indice)
	var ok := false
	if def != null:
		ok = combate.empezar_ataque_def(def, indice)
	if not ok:
		# Respaldo seguro: el primer golpe del combo.
		ok = combate.empezar_ataque(1)
		if ok:
			indice = 1
			def = combate.ataque_por_indice(1)
	if not ok:
		return false
	_cooldown = _cooldown_aleatorio()
	_retardo_ataque = -1.0
	_ultimo_ataque = indice
	if cerebro and cerebro.tactica:
		cerebro.tactica.reiniciar_strafe()
	if def != null and def.cooldown > 0.0:
		_cooldowns_ataque[def.id] = def.cooldown
	return true


## Camino de utilidad: el ataque se elige antes de arrancar y, si arranca, se
## compromete (cooldown, consecutivos, último y cooldown global en el selector).
## Si el perfil trae cadena, el plan de combo se apila en `cerebro.pila` y la
## pila espera al total de cada golpe; el token de grupo se reserva hasta el
## final, corte o interrupción.
func _lanzar_ataque_utilidad(dist: float, objetivo: Node) -> bool:
	if cerebro == null or cerebro.selector == null:
		return false
	# Un lanzamiento directo (tests o reemplazo) no debe dejar un plan viejo
	# ni una reserva de token colgando.
	if _combo_activo():
		_descartar_plan_combo("reemplazado", false)
	var ctx := _contexto_ataque(dist, objetivo)
	var eleccion := cerebro.selector.elegir_detalle(ctx)
	if eleccion.is_empty():
		return false
	var perfil: PerfilAtaqueIA = eleccion["perfil"]
	var def: DefinicionAtaque = eleccion.get("ataque")
	var indice := int(eleccion.get("indice", 1))
	var combo_id := String(eleccion.get("combo_id", perfil.combo_id))
	var secuencia: Array = eleccion.get("secuencia", [])
	if secuencia.is_empty():
		secuencia = [{"ataque": def, "indice": indice}]
	if combo_id != "" and combate.combo_actual_id() != combo_id:
		if not combate.seleccionar_combo(combo_id):
			return false
	if def == null:
		def = combate.ataque_por_indice(indice)
	if def == null:
		return false
	var es_combo := secuencia.size() > 1
	var token_reservado := false
	if es_combo and cerebro.coordinacion:
		if not cerebro.coordinacion.reservar_token():
			return false
		token_reservado = true
	if not combate.empezar_ataque_def(def, indice):
		if token_reservado:
			cerebro.coordinacion.liberar_token()
		return false
	_cooldown = _cooldown_aleatorio()
	_retardo_ataque = -1.0
	_ultimo_ataque = indice
	if cerebro.tactica:
		cerebro.tactica.reiniciar_strafe()
	if def.cooldown > 0.0:
		_cooldowns_ataque[def.id] = def.cooldown
	cerebro.selector.registrar_uso(perfil, def)
	_en_apertura = false
	if es_combo:
		_iniciar_plan_combo(perfil, secuencia, def, token_reservado)
	return true


func _combo_activo() -> bool:
	return not _plan_combo.is_empty()


func combo_en_curso() -> bool:
	return _combo_activo()


func plan_combo_actual() -> Dictionary:
	return _plan_combo


func ultimo_combo_resultado() -> String:
	return _ultimo_combo_resultado


func ultimo_combo_motivo() -> String:
	return _ultimo_combo_motivo


func _iniciar_plan_combo(perfil: PerfilAtaqueIA, secuencia: Array,
		ataque_inicial: DefinicionAtaque, token_reservado: bool) -> void:
	var pasos: Array[Dictionary] = []
	for paso in secuencia:
		if not (paso is Dictionary):
			continue
		pasos.append({
			"ataque": paso.get("ataque"),
			"indice": int(paso.get("indice", 1)),
		})
	if pasos.is_empty():
		if token_reservado and cerebro and cerebro.coordinacion:
			cerebro.coordinacion.liberar_token()
		return
	_plan_combo = {
		"perfil": perfil,
		"pasos": pasos,
		"paso_actual": 0,
		"indice_inicial": int(pasos[0]["indice"]),
		"ataque_inicial": ataque_inicial,
		"token_reservado": token_reservado,
		"ultimo_indice": combate.ataque_actual,
	}
	_intencion_combo = IntencionIA.new("combo", {})
	_intencion_combo.al_actualizar = Callable(self, "_actualizar_intencion_combo")
	_intencion_combo.al_interrumpir = Callable(self, "_interrumpir_intencion_combo")
	if cerebro.pila:
		cerebro.pila.apilar(_intencion_combo)


## Cierra el plan activo: suelta token, renueva cooldowns si toca y guarda el
## motivo. No toca la pila: quien llama decide si hace pop/retirar la intención.
func _cerrar_plan_combo(completado: bool, motivo: String,
		renovar_cooldowns := true) -> void:
	if _plan_combo.is_empty():
		return
	var plan := _plan_combo
	_plan_combo = {}
	_intencion_combo = null
	_ultimo_combo_resultado = "completado" if completado else "cortado"
	_ultimo_combo_motivo = motivo
	if renovar_cooldowns and cerebro and cerebro.selector:
		var perfil: PerfilAtaqueIA = plan.get("perfil")
		if perfil != null:
			cerebro.selector.renovar_cooldowns_tras_uso(perfil,
				plan.get("ataque_inicial"))
	if bool(plan.get("token_reservado", false)) and cerebro and cerebro.coordinacion:
		cerebro.coordinacion.liberar_token()
	if combate:
		combate.cola_ataque = false


## Cierra el plan y lo retira de la pila (fuera de un callback de pila).
func _descartar_plan_combo(motivo: String, renovar_cooldowns := false) -> void:
	var intencion := _intencion_combo
	_cerrar_plan_combo(false, motivo, renovar_cooldowns)
	if intencion != null and cerebro and cerebro.pila:
		cerebro.pila.retirar(intencion)


## Interrumpe el combo (daño, aturdimiento, muerte, parry, leash...). Propaga
## el evento por la pila y, si nadie lo consume, cierra el plan igualmente.
func _interrumpir_combo(evento: String) -> void:
	if _plan_combo.is_empty():
		return
	if cerebro and cerebro.pila and _intencion_combo:
		if cerebro.pila.interrumpir(evento, {}):
			return
	_descartar_plan_combo(evento, false)


func _interrumpir_intencion_combo(evento: String, _datos: Dictionary) -> bool:
	if _plan_combo.is_empty():
		return false
	if evento in ["dano", "aturdir", "muerte", "revivir", "volver", "reemplazado"]:
		_cerrar_plan_combo(false, evento, false)
		return true
	return false


## Callback de la pila: mantiene el plan al día sin volver a puntuar ataques.
## Espera a que el ataque en curso termine; si el objetivo muere, se pierde o
## el personaje se interrumpe, cierra el plan.
func _actualizar_intencion_combo(_delta: float) -> int:
	if _plan_combo.is_empty():
		return IntencionIA.Resultado.FALLO
	if estados == null or combate == null:
		_cerrar_plan_combo(false, "sin_estado", false)
		return IntencionIA.Resultado.FALLO
	if estados.muerto or estados.aturdido > 0.0:
		_cerrar_plan_combo(false, "interrumpido", false)
		return IntencionIA.Resultado.FALLO
	var accion := estados.accion
	if accion != "attack":
		if accion in ["hurt", "aturdir", "die", "roll", "parry", "pocima",
				"block", "magia", "cast", "levantarse"]:
			_cerrar_plan_combo(false, "interrumpido", false)
			return IntencionIA.Resultado.FALLO
		var pasos: Array = _plan_combo.get("pasos", [])
		var paso_actual := int(_plan_combo.get("paso_actual", 0))
		var completo := not pasos.is_empty() and paso_actual >= pasos.size() - 1
		_cerrar_plan_combo(completo, "completado" if completo else "cortado", true)
		return IntencionIA.Resultado.EXITO if completo else IntencionIA.Resultado.FALLO
	var indice_actual := combate.ataque_actual
	var paso := _paso_combo_para_indice(indice_actual)
	if paso < 0:
		_cerrar_plan_combo(false, "ataque_ajeno", false)
		return IntencionIA.Resultado.FALLO
	_plan_combo["paso_actual"] = paso
	_plan_combo["ultimo_indice"] = indice_actual
	_ultimo_ataque = indice_actual
	var pasos_plan: Array = _plan_combo.get("pasos", [])
	if paso < pasos_plan.size():
		var ataque_paso: DefinicionAtaque = pasos_plan[paso].get("ataque")
		if ataque_paso != null and ataque_paso.cooldown > 0.0:
			_cooldowns_ataque[ataque_paso.id] = maxf(
				float(_cooldowns_ataque.get(ataque_paso.id, 0.0)),
				ataque_paso.cooldown)
	if not _hay_siguiente_paso():
		combate.cola_ataque = false
	elif not _puede_continuar_combo():
		combate.cola_ataque = false
	return IntencionIA.Resultado.CONTINUAR


## Revisa un plan que terminó en el frame de `super._physics_process` (cuando
## el ataque final acaba) y lo cierra sin esperar al siguiente tick del cerebro.
func _revisar_fin_combo() -> void:
	if _plan_combo.is_empty():
		return
	if estados != null and estados.accion == "attack":
		return
	var intencion := _intencion_combo
	_actualizar_intencion_combo(0.0)
	if intencion != null and cerebro and cerebro.pila:
		cerebro.pila.retirar(intencion)


func _paso_combo_para_indice(indice: int) -> int:
	var pasos: Array = _plan_combo.get("pasos", [])
	for i in pasos.size():
		if int(pasos[i].get("indice", -1)) == indice:
			return i
	return -1


func _hay_siguiente_paso() -> bool:
	var pasos: Array = _plan_combo.get("pasos", [])
	return int(_plan_combo.get("paso_actual", 0)) + 1 < pasos.size()


## ¿Se puede encadenar el siguiente eslabón? Comprueba objetivo vivo y visible,
## rango/ángulo/visión del golpe siguiente, stamina, condiciones de
## continuación del perfil y max_consecutivos.
func _puede_continuar_combo() -> bool:
	if _plan_combo.is_empty():
		return false
	if cerebro == null or estados == null or combate == null:
		return false
	if estados.muerto or estados.aturdido > 0.0 or estados.accion != "attack":
		return false
	if cerebro.modos == null or cerebro.modos.modo != MaquinaModosIA.COMBATE:
		return false
	var indice_actual := combate.ataque_actual
	var paso := _paso_combo_para_indice(indice_actual)
	var pasos: Array = _plan_combo.get("pasos", [])
	if paso < 0 or paso + 1 >= pasos.size():
		return false
	var siguiente: Dictionary = pasos[paso + 1]
	var siguiente_def: DefinicionAtaque = siguiente.get("ataque")
	if siguiente_def == null:
		return false
	if animacion == null or not animacion.puede(siguiente_def.animacion):
		return false
	var perfil: PerfilAtaqueIA = _plan_combo.get("perfil")
	if perfil == null or perfil.max_consecutivos == 0:
		return false
	if perfil.max_consecutivos > 0 and cerebro.selector:
		var cons := int(cerebro.selector.consecutivos_actuales().get(
			perfil.clave(), 0))
		if cons > perfil.max_consecutivos:
			return false
	var obj = cerebro.memoria.objetivo if cerebro.memoria else null
	if _esta_muerto(obj):
		return false
	if not cerebro.percepcion.visto or cerebro.percepcion.objetivo != obj:
		return false
	if not (obj is Node2D):
		return false
	var objetivo_nodo := obj as Node2D
	var dist := global_position.distance_to(objetivo_nodo.global_position)
	var ctx := _contexto_ataque(dist, objetivo_nodo)
	return cerebro.selector.puede_ejecutar_ataque(siguiente_def, ctx,
		perfil.condiciones_continuar)


## Hook de `ControladorCombate.encolar_si_se_pide()`: la IA encadena solo los
## eslabones planificados que siguen siendo válidos; si no, limpia la cola para
## que el golpe actual termine sin encadenar.
func _quiere_encadenar_ataque() -> bool:
	if _plan_combo.is_empty():
		return false
	var ok := _puede_continuar_combo()
	if not ok and combate:
		combate.cola_ataque = false
	return ok


## Hook para `ControladorCombate`: con un plan de combo la IA espera al total
## del golpe en curso en vez de usar el adelanto del tercer golpe del héroe.
func _espera_total_ataque() -> bool:
	return _combo_activo()


## Hook para `ControladorCombate.terminar_golpe()`: índice del siguiente
## eslabón planificado (puede no ser `indice + 1`). Sin plan, el de por defecto.
func _siguiente_indice_encadenado(por_defecto: int) -> int:
	if _plan_combo.is_empty() or combate == null:
		return por_defecto
	var paso := _paso_combo_para_indice(combate.ataque_actual)
	var pasos: Array = _plan_combo.get("pasos", [])
	if paso >= 0 and paso + 1 < pasos.size():
		return int(pasos[paso + 1].get("indice", por_defecto))
	return por_defecto


func _usa_perfiles() -> bool:
	return cerebro != null and cerebro.selector != null \
		and cerebro.selector.tiene_perfiles()


## ¿Toca quedarse en idle tras un ataque o combo? Lo activa la ficha de combate
## (`respiro_tras_ataque`) y dura el cooldown restante. No se aplica a mitad de
## un combo ni a ataques sueltos de arquetipos que no declaran respiro.
func _debe_respirar() -> bool:
	var d := _def_combate()
	return d != null and d.respiro_tras_ataque and _cooldown > 0.0 \
		and not _combo_activo()


## Marca el inicio de un encuentro al entrar en COMBATE: permite los ataques
## `solo_apertura` hasta lanzar el primero.
func _sincronizar_modo_ataque() -> void:
	if cerebro == null or cerebro.modos == null:
		return
	var modo: String = cerebro.modos.modo
	if modo == _modo_ia_previo:
		return
	_modo_ia_previo = modo
	if modo == MaquinaModosIA.COMBATE:
		_en_apertura = true


## Contexto de decisión inmutable para `SelectorAtaque`. Todas las distancias
## son píxeles de pantalla y el ángulo es de suelo respecto a la mirada. La
## línea de visión se delega en `DetectorObjetivos` (raycast a `Capas.MUNDO`);
## el token, en la `CoordinacionGrupoIA` existente.
func _contexto_ataque(dist: float, objetivo: Node = null) -> Dictionary:
	var obj := objetivo
	if obj == null and cerebro and cerebro.memoria:
		obj = cerebro.memoria.objetivo
	var valido := is_instance_valid(obj) and obj is Node2D
	var angulo := 0.0
	var linea_vision := true
	if valido:
		var nodo_obj := obj as Node2D
		angulo = wrapf(movimiento.angulo_hacia(nodo_obj.global_position) \
			- movimiento.mira, -PI, PI)
		linea_vision = _linea_vision_ataque(nodo_obj)
	var accion_obj := ""
	var bloqueando := false
	var curando := false
	var atacando := false
	var rodando := false
	var de_espaldas := false
	var salud_objetivo := 1.0
	if valido:
		var est = obj.get("estados")
		if est != null:
			accion_obj = String(est.accion)
		bloqueando = accion_obj == "block"
		curando = accion_obj == "pocima"
		atacando = accion_obj == "attack"
		rodando = accion_obj == "roll"
		var mov_obj = obj.get("movimiento")
		if mov_obj != null:
			var hacia_mi: float = mov_obj.angulo_hacia(global_position)
			de_espaldas = absf(wrapf(hacia_mi - float(mov_obj.mira), -PI, PI)) \
				> PI * 0.75
		var vida_obj = obj.get("vida")
		var vida_max_obj = obj.get("vida_max")
		if vida_obj != null and vida_max_obj != null \
				and float(vida_max_obj) > 0.0:
			salud_objetivo = clampf(float(vida_obj) / float(vida_max_obj), 0.0, 1.0)
	var salud_propia := 0.0
	if vida_max > 0.0:
		salud_propia = clampf(vida / vida_max, 0.0, 1.0)
	var stamina_actual := 0.0
	var stamina_maxima := maxf(stamina_max, 1.0)
	if estadisticas:
		stamina_actual = estadisticas.stamina
	var tokens := 1
	if cerebro and cerebro.coordinacion:
		tokens = 1 if cerebro.coordinacion.tiene_token() else 0
	var cooldowns := _cooldowns_ataque.duplicate()
	var consecutivos := {}
	if cerebro and cerebro.selector:
		consecutivos = cerebro.selector.consecutivos_actuales()
	return {
		"distancia": dist,
		"angulo": angulo,
		"salud_propia": salud_propia,
		"salud_objetivo": salud_objetivo,
		"stamina_propia": clampf(stamina_actual / stamina_maxima, 0.0, 1.0),
		"stamina_actual": stamina_actual,
		"stamina_max": stamina_maxima,
		"objetivo_bloqueando": bloqueando,
		"objetivo_curando": curando,
		"objetivo_atacando": atacando,
		"objetivo_rodando": rodando,
		"objetivo_de_espaldas": de_espaldas,
		"fase": 1,
		"tokens_libres": tokens,
		"cooldowns": cooldowns,
		"consecutivos": consecutivos,
		"linea_vision": linea_vision,
		"apertura": _en_apertura,
		"rol": "atacante",
		"cooldown_global": _cooldown,
	}


func _linea_vision_ataque(objetivo: Node2D) -> bool:
	if objetivo == null or not is_instance_valid(objetivo):
		return true
	if detector_objetivos != null:
		return detector_objetivos.linea_vision(objetivo)
	return true


## ¿Hay algún ataque del combo que llegue a `dist` y pueda usarse ahora?
func _hay_ataque_en_alcance(dist: float) -> bool:
	return not _indices_validos(dist).is_empty()


## Índices 1..n del combo válidos para la distancia actual.
func _indices_validos(dist: float) -> Array:
	var validos: Array = []
	var total := combate.total_combo()
	var maxima := -999999
	for i in range(1, total + 1):
		var def := combate.ataque_por_indice(i)
		if def == null or def.peso <= 0.0:
			continue
		if float(_cooldowns_ataque.get(def.id, 0.0)) > 0.0:
			continue
		if not animacion.puede(def.animacion):
			continue
		var alcance := distancia_ataque
		if def.zona != null and def.zona.radio > 0.0:
			alcance = def.zona.radio
		if dist > alcance + 0.01:
			continue
		validos.append(i)
		maxima = maxi(maxima, def.prioridad)
	if maxima > -999999:
		var filtrados: Array = []
		for i in validos:
			var def := combate.ataque_por_indice(int(i))
			if def.prioridad == maxima:
				filtrados.append(i)
		return filtrados
	return validos


## Golpe 1..n elegido por pesos. Repite el sorteo una vez si sale el mismo que
## el anterior, para que la secuencia no sea una racha del mismo tipo.
func _elegir_ataque(dist: float) -> int:
	var validos := _indices_validos(dist)
	if validos.is_empty():
		return 0
	if validos.size() == 1:
		return int(validos[0])
	var d := _def_combate()
	var pesos: Array = d.ataques_pesos if d else []
	var suma := 0.0
	for i in validos:
		var def := combate.ataque_por_indice(int(i))
		suma += _peso_ataque(pesos, int(i)) * maxf(def.peso, 0.0)
	if suma <= 0.0:
		return int(validos[_rng_combate.randi_range(0, validos.size() - 1)])
	var indice := _por_peso_validos(pesos, validos, suma)
	if indice == _ultimo_ataque:
		var otro := _por_peso_validos(pesos, validos, suma)
		if otro != _ultimo_ataque:
			indice = otro
	return indice


## Peso de la ficha de combate para el golpe 1..n. Si no se declara, 1.
func _peso_ataque(pesos: Array, indice: int) -> float:
	var i := indice - 1
	if i >= 0 and i < pesos.size():
		return maxf(float(pesos[i]), 0.0)
	return 1.0


func _por_peso_validos(pesos: Array, validos: Array, suma: float) -> int:
	var r := _rng_combate.randf() * suma
	for i in validos:
		var def := combate.ataque_por_indice(int(i))
		r -= _peso_ataque(pesos, int(i)) * maxf(def.peso, 0.0)
		if r <= 0.0:
			return int(i)
	return int(validos[validos.size() - 1])


## Cooldown entre ataques: rango de la ficha o, si no se declara, el valor de
## compatibilidad `cooldown_ataque`.
func _cooldown_aleatorio() -> float:
	var d := _def_combate()
	if d == null or (d.cooldown_min <= 0.0 and d.cooldown_max <= 0.0):
		return cooldown_ataque
	var lo := maxf(d.cooldown_min, 0.0)
	var hi := maxf(d.cooldown_max, lo)
	return _rng_combate.randf_range(lo, hi)


## Retardo variable antes del golpe. 0 = sin retardo (no gasta sorteo).
func _retardo_aleatorio() -> float:
	var d := _def_combate()
	if d == null:
		return 0.0
	var lo := maxf(d.ataque_retardo_min, 0.0)
	var hi := maxf(d.ataque_retardo_max, lo)
	if hi <= 0.0:
		return 0.0
	return _rng_combate.randf_range(lo, hi)


## Decide si se cubre este frame. Solo mientras no puede atacar (`_cooldown`
## pendiente), con el objetivo dentro de `bloqueo_distancia`, la probabilidad
## de la ficha y su cooldown propio. Devuelve true si entra en `block`.
func _intentar_bloquear(dist: float) -> bool:
	if _bloqueando:
		return true
	# Los maniquíes estáticos de entrenamiento no se cubren: la guardia es una
	# reacción de la IA activa, no del sparring que sirve para medir daño.
	if estatico:
		return false
	var d := _def_combate()
	if d == null or not d.puede_bloquear or d.bloqueo_probabilidad <= 0.0:
		return false
	if _cooldown <= 0.0 or _cooldown_bloqueo > 0.0:
		return false
	if dist > d.bloqueo_distancia:
		return false
	if not animacion.puede("block") or not estados.puede("block"):
		return false
	if _rng_combate.randf() > d.bloqueo_probabilidad:
		return false
	return _empezar_bloqueo()


# ------------------------------------------------------------- Esquiva IA ----

## Decide y ejecuta la esquiva reactiva. Dos disparadores:
## - el objetivo entra en `attack` (se espera `reaccion_esquiva`);
## - acabamos de recibir un golpe (`esquivar_tras_golpe`, se decide al quedar
##   libre de `hurt`).
## Con cooldown y probabilidad; sin ellas, la IA no esquiva.
func _decidir_esquiva(delta: float, objetivo: Node) -> bool:
	var d := _def_combate()
	if d == null or d.probabilidad_esquiva <= 0.0:
		_esquiva_tras_golpe_pendiente = false
		return false
	# Igual que la guardia: un maniquí estático no se mueve ni esquiva.
	if estatico:
		return false
	if not is_instance_valid(objetivo) or not (objetivo is Personaje):
		_t_reaccion_esquiva = -1.0
		_esquiva_tras_golpe_pendiente = false
		return false
	# No merece la pena esquivar un ataque lanzado desde fuera del alcance de
	# combate: se guarda el cooldown para el golpe que sí puede alcanzar.
	if global_position.distance_to((objetivo as Node2D).global_position) \
			> maxf(distancia_ataque * 1.6, 200.0):
		return false
	var quiere := _esquiva_tras_golpe_pendiente
	if not quiere and _objetivo_atacando(objetivo):
		if _t_reaccion_esquiva < 0.0:
			_t_reaccion_esquiva = maxf(d.reaccion_esquiva, 0.0)
		quiere = true
	if not quiere:
		_t_reaccion_esquiva = -1.0
		return false
	if _t_reaccion_esquiva > 0.0:
		_t_reaccion_esquiva = maxf(_t_reaccion_esquiva - delta, 0.0)
		if _t_reaccion_esquiva > 0.0:
			return false
	if _cooldown_esquiva > 0.0:
		return false
	if _rng_combate.randf() > d.probabilidad_esquiva:
		_esquiva_tras_golpe_pendiente = false
		_t_reaccion_esquiva = -1.0
		return false
	if not _intentar_esquivar(objetivo):
		return false
	_esquiva_tras_golpe_pendiente = false
	_t_reaccion_esquiva = -1.0
	return true


## ¿El objetivo está en plena acción de ataque? Es la señal legible para que el
## enemigo reaccione sin leer `Input` ni conocer la intención futura. Se limita
## al anticipo + ventana activa: pasado el golpe, la reacción es
## `esquivar_tras_golpe`, no una esquiva tardía.
func _objetivo_atacando(objetivo: Node) -> bool:
	if not (objetivo is Personaje):
		return false
	var p := objetivo as Personaje
	if p.estados == null or p.estados.accion != "attack" or p.combate == null:
		return false
	if not p.combate.en_combo():
		return false
	var d := p.combate.ataque_def
	var fin := 1.0
	if d != null:
		fin = d.anticipacion_efectiva() + maxf(d.activo_efectivo(), 0.05)
	return p.combate.t_ataque <= fin


## Arranca la esquiva con el clip que toca según la dirección elegida. La
## voltereta existente se reutiliza: mismo estado `roll`, mismas i-frames y
## mismo desplazamiento; solo cambia el clip lógico.
func _intentar_esquivar(objetivo: Node) -> bool:
	var d := _def_combate()
	if d == null or not (objetivo is Node2D):
		return false
	var radial := ControladorMovimiento.pantalla_a_suelo(
		global_position - (objetivo as Node2D).global_position)
	if radial.length() < 0.01:
		radial = ControladorMovimiento.vector_de(0.0)
	radial = radial.normalized()
	# Mayoría lateral para salir del cono del ataque; a veces hacia atrás.
	var lado := 1.0 if _rng_combate.randf() < 0.5 else -1.0
	var dir := radial.rotated(lado * PI * 0.5)
	if _rng_combate.randf() < 0.25:
		dir = -radial
	var clip := _clip_esquiva(dir)
	if not animacion.puede(clip):
		return false
	defensa.empezar_esquiva(dir, clip)
	if estados.accion != "roll":
		return false
	_cooldown_esquiva = maxf(d.cooldown_esquiva, 0.0)
	_retardo_ataque = -1.0
	_bloqueando = false
	return true


## Clip de esquiva para una dirección de suelo respecto a la mirada actual.
## Cubre los cuatro clips del GLB: atrás, delante, izquierda y derecha.
func _clip_esquiva(dir: Vector2) -> String:
	if dir.length() < 0.01:
		return "dodge_back"
	var rel := wrapf(ControladorMovimiento.angulo_de(dir) - movimiento.mira, -PI, PI)
	if absf(rel) > 2.356:
		return "dodge_back"
	if absf(rel) < 0.785:
		return "dodge_forward"
	return "dodge_right" if rel > 0.0 else "dodge_left"


## Coloca al enemigo sin token en su slot angular alrededor del objetivo.
## Mantiene la mirada en el objetivo: el cuerpo se desplaza de lado sin perder
## la orientación de combate. Un estático solo gira y se queda.
func _flanquear(delta: float, centro: Vector2) -> void:
	if cerebro.coordinacion == null:
		_quieto()
		return
	var slot := cerebro.coordinacion.posicion_slot(centro)
	if global_position.distance_to(slot) <= cerebro.def_movimiento.radio_llegada:
		_quieto()
		_mirar_hacia(centro)
		return
	# Rodeo lento en strafe: tangente al anillo del objetivo + corrección radial,
	# a `strafe_rapidez` (muy por debajo de la marcha). Así la manada no sale
	# disparada a la espalda y el héroe tiene tiempo de replegarse o girarse.
	var dir := cerebro.tactica.direccion_flanqueo(centro, slot)
	if cerebro.navegacion:
		cerebro.navegacion.revisar_atasco(delta)
		dir = cerebro.navegacion.evitar(dir)
	dir += cerebro.tactica.empuje_separacion(delta)
	if dir.length() < 0.01:
		_quieto()
		_mirar_hacia(centro)
		return
	dir = dir.normalized()
	var rapidez := clampf(cerebro.def_combate.strafe_rapidez, 0.05, 1.0)
	movimiento.mover(dir, false, rapidez)
	_mirar_hacia(centro)
	_entrada_animacion = dir
	estados.poner_locomocion(movimiento.locomocion())


## Entra en `block` de forma comprometida. `Personaje` reproduce el clip (si el
## modelo lo tiene) y `ControladorDefensa` aplica reducción, arco y coste de
## stamina; aquí solo se fija la duración y el cooldown de la decisión.
func _empezar_bloqueo() -> bool:
	var d := _def_combate()
	_bloqueando = true
	_retardo_ataque = -1.0
	_t_bloqueo = maxf(d.bloqueo_duracion, 0.25) if d else 0.8
	_cooldown_bloqueo = maxf(d.bloqueo_cooldown, _t_bloqueo) if d else _t_bloqueo
	_empezar_accion("block")
	if estados.accion != "block":
		_bloqueando = false
		return false
	return true


## Cuenta la guardia, la invulnerabilidad post-golpe y los cooldowns de defensa.
## Al agotarse la duración de guardia se baja el flag: `ControladorDefensa` la
## saca del estado en el siguiente frame, sin que la IA toque `estados.accion`.
func _actualizar_bloqueo_ia(delta: float) -> void:
	_cooldown_bloqueo = maxf(_cooldown_bloqueo - delta, 0.0)
	_t_invulnerable = maxf(_t_invulnerable - delta, 0.0)
	_cooldown_esquiva = maxf(_cooldown_esquiva - delta, 0.0)
	if not _bloqueando:
		return
	# La guardia puede romperse por un golpe fuera del arco o por falta de
	# stamina: `ControladorDefensa` sale de `block` y el flag de la IA debe
	# acompañarlo para no quedar «bloqueando» sin acción.
	if estados.accion != "block":
		_bloqueando = false
		return
	_t_bloqueo = maxf(_t_bloqueo - delta, 0.0)
	if _t_bloqueo <= 0.0:
		_bloqueando = false


func _def_combate() -> DefinicionCombateIA:
	return cerebro.def_combate if cerebro else null


## La IA mantiene la guardia con un flag propio, sin simular teclas. Es la vía
## limpia que consulta `ControladorDefensa.seguir_bloqueo()`.
func _mantiene_bloqueo() -> bool:
	return _bloqueando


## La salida de la IA es directa: el clip `levantarse` es de un personaje que se
## incorpora desde el suelo y no encaja con bajar una guardia en pie.
func _salida_bloqueo_directa() -> bool:
	return true


## Modo VOLVER: camina al hogar por la ruta (o steering si no hay navmesh).
## El cerebro detecta la llegada, cura y reinicia; aquí solo se ejecuta el
## desplazamiento. Un estático ni se mueve.
func _volver(delta: float) -> void:
	if estatico:
		_quieto()
		return
	if global_position.distance_to(cerebro.hogar) <= cerebro.def_movimiento.radio_llegada:
		_quieto()
		return
	_mover_hacia(cerebro.hogar, false, delta)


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


## ¿Estamos en modo debug (F2)? Con el modo activo todos los enemigos visibles
## entran en modo sparring estático: ignoran su IA, se quedan quietos mirando al
## héroe y rotan sus ataques cada `intervalo_estatico`. Al salir del modo
## recuperan su comportamiento normal sin que se les hayan cambiado los flags
## `estatico`/`sparring` de la escena. Los ocultos siguen inertes.
func _sparring_debug_activo() -> bool:
	if _oculto_inactivo:
		return false
	var modo := get_node_or_null("/root/ModoDebug")
	return modo != null and bool(modo.get("activo"))


## Ataques que rota el sparring estático en modo debug: todos los del
## personaje (repertorio, combos y variante corta si existe), en orden.
func _ataques_sparring_debug() -> Array[DefinicionAtaque]:
	var lista: Array[DefinicionAtaque] = []
	if definicion != null:
		for a in definicion.todos_los_ataques():
			if a is DefinicionAtaque and (a as DefinicionAtaque).habilitado \
					and not lista.has(a):
				lista.append(a)
	if lista.is_empty() and combate != null:
		for i in range(1, combate.total_combo() + 1):
			var a := combate.ataque_por_indice(i)
			if a != null and a.habilitado and not lista.has(a):
				lista.append(a)
	return lista


## Ataque elegido explícitamente en el panel debug para este enemigo. Si lo
## hay, el sparring estático ejecuta siempre ese y no rota por la lista.
func _ataque_elegido_debug() -> DefinicionAtaque:
	var modo := get_node_or_null("/root/ModoDebug")
	if modo == null or not bool(modo.get("activo")):
		return null
	if modo.get("seleccionado") != self:
		return null
	if modo.get("ataque_fijado") != true:
		return null
	var elegido: Variant = modo.call("ataque_actual")
	if elegido is DefinicionAtaque and (elegido as DefinicionAtaque).habilitado:
		return elegido as DefinicionAtaque
	return null


## Lanza el siguiente ataque del ciclo (salta los que no se puedan arrancar) o,
## si hay uno elegido en el panel debug, siempre ese.
func _lanzar_siguiente_ataque_sparring_debug() -> bool:
	var lista := _ataques_sparring_debug()
	if lista.is_empty():
		return false
	var elegido := _ataque_elegido_debug()
	if elegido != null:
		var i_elegido := lista.find(elegido)
		if i_elegido < 0:
			return false
		_ultimo_ataque = i_elegido + 1
		if combate.empezar_ataque_def(elegido, i_elegido + 1):
			_indice_sparring_debug = (i_elegido + 1) % lista.size()
			return true
		return false
	for intento in lista.size():
		var i := _indice_sparring_debug % lista.size()
		_indice_sparring_debug = (i + 1) % lista.size()
		var def := lista[i]
		_ultimo_ataque = i + 1
		if combate.empezar_ataque_def(def, i + 1):
			return true
	return false


## Control del sparring estático en modo debug (lo usan todos los enemigos
## visibles mientras dura el modo): quieto, mirando al héroe y rotando todos sus
## ataques cada `intervalo_estatico` segundos.
func _control_sparring_debug() -> void:
	var heroe := _heroe()
	if heroe != null and not heroe.get("_muerto"):
		_mirar_hacia(heroe.global_position)
	_entrada_animacion = Vector2.ZERO
	movimiento.mover(Vector2.ZERO, false)
	estados.poner_locomocion(movimiento.locomocion())
	if not atacar or heroe == null or heroe.get("_muerto"):
		return
	if _t_sparring_debug > 0.0:
		return
	if _lanzar_siguiente_ataque_sparring_debug():
		_t_sparring_debug = maxf(intervalo_estatico, 0.01)


## El daño del enemigo lo gestiona su propia vida/HUD, no el Estado global.
## El sparring reacciona también cuando el golpe le pilla en reposo: al ser una
## instancia del héroe debe reproducir `hurt` igual que él. Se limita a ese modo
## para no cambiar la reacción del enemigo genérico. Los golpes durante una
## acción ya los resuelve `Personaje.recibir_golpe()`; aquí solo queda el caso
## neutral, así que no hay doble reacción ni doble muerte.
func _al_recibir_dano(_cantidad: float) -> void:
	if sparring and vida > 0.0 and estados.accion == "" and not _resiste_golpe:
		_reaccion_hurt()


func _heroe() -> Node2D:
	return get_tree().get_first_node_in_group("heroe") as Node2D


## Los enemigos anuncian sus golpes (destello sobre la cabeza).
func _muestra_telegrafia() -> bool:
	return true


## Compromiso del ataque: la ficha de combate del arquetipo.
func _ficha_combate_ia() -> DefinicionCombateIA:
	return _def_combate()


## El golpe corrige hacia el objetivo de la memoria (o el héroe, sin IA).
func _objetivo_ataque() -> Node2D:
	if cerebro and cerebro.memoria and is_instance_valid(cerebro.memoria.objetivo):
		return cerebro.memoria.objetivo
	return _heroe()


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


## Un objetivo sin la propiedad `_muerto` (pruebas, nodos simples) no está
## muerto: evita `bool(null)` sin obligar a todos los objetivos a ser Personaje.
func _esta_muerto(obj: Node) -> bool:
	if obj == null or not is_instance_valid(obj):
		return true
	var muerto = obj.get("_muerto")
	return muerto != null and bool(muerto)


func _mirar_hacia(pos: Vector2) -> void:
	if global_position.distance_to(pos) < 1.0:
		return
	movimiento.mirar_hacia(pos)


## Avanza hacia un punto del mundo. Con IA activa usa `NavegacionEnemigo`
## (ruta o steering); sin IA conserva la línea recta del cerebro legado. Un
## estático nunca se traslada: como mucho encara el destino.
func _mover_hacia(pos: Vector2, correr := false, delta := 0.0) -> void:
	if estatico:
		_mirar_hacia(pos)
		_quieto()
		return
	if delta <= 0.0:
		delta = get_physics_process_delta_time()
	var dir := Vector2.ZERO
	if _ia_activa() and cerebro.navegacion:
		dir = cerebro.navegacion.seguir(pos, delta)
		dir = cerebro.navegacion.evitar(dir)
	else:
		dir = movimiento.direccion_hacia(pos).normalized()
	if dir.length() < 0.01:
		_quieto()
		return
	_mirar_hacia(pos)
	movimiento.mover(dir, correr and animacion.puede("run"))
	_entrada_animacion = dir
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


## Modo PATRULLA: recorre la ruta del arquetipo con pausas e ida/vuelta. La
## ruta son desplazamientos respecto a `cerebro.hogar`; si la ficha no trae
## puntos, se genera un circuito determinista con `patrulla_radio`.
func _patrullar(delta: float) -> void:
	if estatico:
		_quieto()
		return
	if not _patrulla_iniciada:
		_reiniciar_patrulla()
	if _t_pausa_patrulla > 0.0:
		_t_pausa_patrulla -= delta
		_quieto()
		return
	var def: DefinicionMovimientoIA = cerebro.def_movimiento
	if _patrulla_destino == Vector2.INF:
		_reiniciar_patrulla()
		return
	if global_position.distance_to(_patrulla_destino) <= def.radio_llegada:
		_t_pausa_patrulla = _rng_mov.randf_range(
			def.patrulla_pausa_min, maxf(def.patrulla_pausa_max, def.patrulla_pausa_min))
		_avanzar_patrulla()
		_quieto()
		return
	_mover_hacia(_patrulla_destino, def.correr_patrulla, delta)


## Reinicia la ruta de patrulla al hogar actual. Se llama al crear el enemigo,
## al revivir y al volver del leash. No crea nodos ni recursos.
func _reiniciar_patrulla() -> void:
	_patrulla_iniciada = true
	_patrulla_puntos = _puntos_patrulla()
	_patrulla_indice = 0
	_patrulla_sentido = 1
	_t_pausa_patrulla = 0.0
	_patrulla_destino = _patrulla_puntos[0] if not _patrulla_puntos.is_empty() \
		else Vector2.INF


## Ruta en píxeles de pantalla: puntos autorados o circuito generado.
func _puntos_patrulla() -> Array[Vector2]:
	var puntos: Array[Vector2] = []
	if cerebro == null:
		return puntos
	var def: DefinicionMovimientoIA = cerebro.def_movimiento
	if not def.patrulla_puntos.is_empty():
		for p in def.patrulla_puntos:
			puntos.append(cerebro.hogar + p)
		return puntos
	if def.patrulla_radio <= 0.0:
		return puntos
	var n := maxi(def.patrulla_puntos_generados, 2)
	var desfase := _rng_mov.randf() * TAU
	for i in n:
		var angulo := desfase + TAU * float(i) / float(n)
		var suelo: Vector2 = ControladorMovimiento.vector_de(angulo) * def.patrulla_radio
		puntos.append(cerebro.hogar + ControladorMovimiento.suelo_a_pantalla(suelo))
	return puntos


## Pasa al siguiente punto. Con ida y vuelta invierte el sentido en los
## extremos; sin él, vuelve al primero en bucle.
func _avanzar_patrulla() -> void:
	if _patrulla_puntos.is_empty():
		_patrulla_destino = Vector2.INF
		return
	var n := _patrulla_puntos.size()
	if n == 1:
		_patrulla_indice = 0
	else:
		_patrulla_indice += _patrulla_sentido
		if _patrulla_indice >= n:
			if cerebro.def_movimiento.patrulla_ida_y_vuelta:
				_patrulla_sentido = -1
				_patrulla_indice = maxi(n - 2, 0)
			else:
				_patrulla_indice = 0
		elif _patrulla_indice < 0:
			if cerebro.def_movimiento.patrulla_ida_y_vuelta:
				_patrulla_sentido = 1
				_patrulla_indice = mini(1, n - 1)
			else:
				_patrulla_indice = n - 1
	_patrulla_destino = _patrulla_puntos[_patrulla_indice]


## Dirección que usan los clips de locomoción. La IA mueve de lado/atrás sin
## girar la mirada del objetivo; esto permite pedir walk_back/strafe solo si el
## modelo tiene el clip (el cuerpo comprueba `tiene()`).
func _movimiento_para_animacion() -> Vector2:
	return _entrada_animacion


## Golpe recibido: baja PS, parpadea y, si llega a 0, muere. En sparring la
## muerte es temporal: reproduce el move de muerte y luego revive.
func recibir_golpe(cantidad: float, atacante: Node = null,
		ataque: DefinicionAtaque = null) -> void:
	if _muerto_enemigo or estados.muerto:
		return
	# Ventana breve de protección: el héroe no puede encadenar `hurt` y golpes
	# sin que la IA tenga un frame para reaccionar. Se agota sola.
	if _t_invulnerable > 0.0:
		return
	var vida_antes := vida
	_ultimo_resistido = false
	_postura_rota = false
	super.recibir_golpe(cantidad, atacante, ataque)
	var danado := vida < vida_antes
	if danado and atacante is Node2D and is_instance_valid(atacante):
		_ultimo_atacante = atacante
	if vida <= 0.0:
		_interrumpir_combo("muerte")
	elif danado and not _ultimo_resistido:
		_interrumpir_combo("dano")
	if danado:
		# Un golpe corta la curación en curso de la huida.
		_t_curacion = 0.0
	_parpadear()
	# Recibir daño confirma al atacante como objetivo y avisa a los aliados.
	# También en el sparring estático: la IA decide el modo y el personaje sigue
	# quieto. Sin IA (legado) el cerebro está en LEGADO y no hace nada.
	if cerebro:
		cerebro.recibir_dano(cantidad, atacante)
	var d := _def_combate()
	if d != null and not estatico and vida > 0.0 and danado:
		_t_invulnerable = maxf(d.invulnerabilidad_post_golpe, 0.0)
		# Con hiperarmadura o poise aguantando no hay reacción: sigue a lo suyo.
		if not _ultimo_resistido and not _postura_rota:
			_elegir_reaccion_dano(d)
	# Postura rota: aturdido tras el parpadeo (el tinte amarillo manda).
	if _postura_rota and vida > 0.0 and d != null:
		aturdir(maxf(d.poise_aturdimiento, 0.0))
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
	_t_sparring_debug = intervalo_estatico
	_indice_sparring_debug = 0
	_sparring_debug_previo = false
	_cooldown = cooldown_ataque
	_tiempo_decision = randf_range(0.0, pausa_max)
	_elegir_direccion()
	_bloqueando = false
	_t_bloqueo = 0.0
	_cooldown_bloqueo = 0.0
	_retardo_ataque = -1.0
	_t_invulnerable = 0.0
	_t_reaccion_esquiva = -1.0
	_cooldown_esquiva = 0.0
	_esquiva_tras_golpe_pendiente = false
	_limpiar_reacciones()
	_ultimo_atacante = null
	_ultimo_ataque = 0
	_cooldowns_ataque.clear()
	_en_apertura = true
	_modo_ia_previo = MaquinaModosIA.LEGADO
	_descartar_plan_combo("revivir", false)
	# Tras morir y revivir no se conserva el combate anterior: la percepción y
	# la memoria empiezan limpias (importante para el sparring).
	if cerebro and not cerebro.usando_legado():
		cerebro.configurar(self)
	_entrada_animacion = Vector2.ZERO
	_reiniciar_patrulla()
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
	_interrumpir_combo("aturdir")
	# Aturdido no reacciona ni se cubre: pierde lo que tuviera pendiente.
	_limpiar_reacciones()
	_bloqueando = false
	mostrar_hud()
	if _tw_flash and _tw_flash.is_valid():
		_tw_flash.kill()
	animacion.visual.modulate = Color(1.0, 0.95, 0.35, 1.0)
	_tw_flash = create_tween()
	_tw_flash.tween_property(animacion.visual, "modulate", Color.WHITE, maxf(tiempo, 0.45))


## Muerte del sparring: igual que la del enemigo para la IA (suelta token,
## vacía intenciones, avisa y pide refuerzos), pero revive al cabo de un rato.
func _morir_sparring() -> void:
	if estados.muerto or estados.reviviendo:
		return
	_al_morir_ia()
	super._morir_sparring()


## Parte común de la muerte para la IA: corta el combo y suelta su token,
## vacía la pila, olvida reacciones, emite `murio` (el futuro director de 8.5
## lo escuchará) y, si el arquetipo lo permite, llama a los refuerzos.
func _al_morir_ia() -> void:
	_interrumpir_combo("muerte")
	_limpiar_reacciones()
	_bloqueando = false
	if cerebro:
		cerebro.al_morir()
	murio.emit()
	_pedir_refuerzos()


func _pedir_refuerzos() -> void:
	var d := _def_combate()
	if d == null or not d.pedir_refuerzos or not is_inside_tree():
		return
	var asesino: Node2D = _ultimo_atacante if is_instance_valid(_ultimo_atacante) else null
	var grupo := "enemigos"
	if definicion and definicion.grupo_propio != "":
		grupo = definicion.grupo_propio
	for e in get_tree().get_nodes_in_group(grupo):
		if e == self or not (e is Node2D) or not is_instance_valid(e):
			continue
		if global_position.distance_to((e as Node2D).global_position) > d.radio_refuerzos:
			continue
		var c = e.get("cerebro")
		if c != null and c.has_method("recibir_refuerzo"):
			c.recibir_refuerzo(global_position, asesino, self)


func _morir() -> void:
	if _muerto_enemigo:
		return
	_muerto_enemigo = true
	_al_morir_ia()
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


# --------------------------------------------------- Reacciones (8.4) ----

## Hiperarmadura del golpe en curso o poise del arquetipo. Con poise, cada
## golpe suma su daño; mientras no llegue a `poise` el golpe no interrumpe.
## Al llegar, la postura se rompe: el golpe sí interrumpe y aturde.
func _resiste_interrupcion(cantidad: float) -> bool:
	if super(cantidad):
		_ultimo_resistido = true
		return true
	var d := _def_combate()
	if d == null or d.poise <= 0.0:
		return false
	_t_poise = maxf(d.poise_reinicio, 0.0)
	_poise_acumulado += maxf(cantidad, 0.0)
	if _poise_acumulado >= d.poise:
		_poise_acumulado = 0.0
		_postura_rota = true
		return false
	_ultimo_resistido = true
	return true


## Poise acumulado (depuración y tests).
func poise_acumulado() -> float:
	return _poise_acumulado


## Reacción pendiente (depuración y tests).
func reaccion_pendiente() -> String:
	if _esquiva_tras_golpe_pendiente:
		return "rodar"
	return _reaccion_pendiente


## Sortea la reacción a un golpe con las probabilidades de la ficha. Rodar va
## primero para conservar la secuencia del RNG de `esquivar_tras_golpe`.
func _elegir_reaccion_dano(d: DefinicionCombateIA) -> void:
	_reaccion_pendiente = ""
	var p_rodar := clampf(d.esquivar_tras_golpe, 0.0, 1.0)
	var opciones := [
		["contraatacar", clampf(d.reaccion_contraatacar, 0.0, 1.0)],
		["bloquear", clampf(d.reaccion_bloquear, 0.0, 1.0)],
		["retroceder", clampf(d.reaccion_retroceder, 0.0, 1.0)],
	]
	var total := p_rodar
	for o in opciones:
		total += float(o[1])
	if total <= 0.0:
		return
	var r := _rng_combate.randf()
	if r < p_rodar:
		_esquiva_tras_golpe_pendiente = true
		_t_reaccion_esquiva = maxf(d.reaccion_esquiva, 0.0)
		return
	r -= p_rodar
	for o in opciones:
		if r < float(o[1]):
			_reaccion_pendiente = String(o[0])
			_t_reaccion_dano = maxf(d.reaccion_dano_retardo, 0.0)
			_t_caducidad_reaccion = maxf(d.reaccion_dano_caducidad, 0.05)
			return
		r -= float(o[1])


## Ejecuta la reacción pendiente cuando toca. Devuelve true si ocupa el frame.
## Contraatacar respeta el token de grupo: sin token espera hasta caducar.
func _atender_reaccion_dano(delta: float) -> bool:
	if _reaccion_pendiente == "":
		return false
	_t_caducidad_reaccion -= delta
	if _t_caducidad_reaccion <= 0.0 or estatico:
		_reaccion_pendiente = ""
		return false
	if _t_reaccion_dano > 0.0:
		_t_reaccion_dano = maxf(_t_reaccion_dano - delta, 0.0)
		if _t_reaccion_dano > 0.0:
			return false
	var d := _def_combate()
	match _reaccion_pendiente:
		"bloquear":
			_reaccion_pendiente = ""
			if animacion.puede("block") and estados.puede("block"):
				return _empezar_bloqueo()
		"retroceder":
			_reaccion_pendiente = ""
			_t_retroceso = maxf(d.reaccion_retroceso_duracion, 0.0) if d else 0.6
		"contraatacar":
			if cerebro.coordinacion and not cerebro.coordinacion.tiene_token():
				return false
			_reaccion_pendiente = ""
			# Sin esperar al cooldown ni al retardo: el bloque de ataque de
			# `_combatir` lo lanza en este mismo frame si hay golpe válido.
			_cooldown = 0.0
			_retardo_ataque = 0.0
		_:
			_reaccion_pendiente = ""
	return false


## Anda hacia atrás alejándose del objetivo sin dejar de mirarlo.
func _retroceder(objetivo_pos: Vector2, _delta: float) -> void:
	var dir := -movimiento.direccion_hacia(objetivo_pos)
	if dir.length() < 0.01:
		_quieto()
		return
	dir = dir.normalized()
	if cerebro and cerebro.navegacion:
		dir = cerebro.navegacion.evitar(dir)
	movimiento.mover(dir, false)
	_mirar_hacia(objetivo_pos)
	_entrada_animacion = dir
	estados.poner_locomocion(movimiento.locomocion())


func _limpiar_reacciones() -> void:
	_reaccion_pendiente = ""
	_t_reaccion_dano = 0.0
	_t_caducidad_reaccion = 0.0
	_t_retroceso = 0.0
	_esquiva_tras_golpe_pendiente = false
	_t_reaccion_esquiva = -1.0
	_poise_acumulado = 0.0
	_t_poise = 0.0
	_t_curacion = 0.0


# ------------------------------------------------------------- Huida (8.4) ----

## Modo HUIR: se aleja del objetivo corriendo hasta `huir_distancia`. Si le
## quedan curaciones y está a salvo (a `curar_distancia` o más), se queda quieto
## `curar_tiempo` y recupera `curar_cantidad`. El cerebro cierra la huida.
func _huir(delta: float) -> void:
	var d := _def_combate()
	var obj := cerebro.memoria.objetivo
	if estatico or d == null or _esta_muerto(obj):
		_quieto()
		return
	var ve: bool = cerebro.percepcion.visto and cerebro.percepcion.objetivo == obj
	var pos_obj := (obj as Node2D).global_position if ve else cerebro.memoria.ultima_pos
	var dist := global_position.distance_to(pos_obj)
	# A salvo = lejos del objetivo (o de su última posición si no lo ve): no
	# basta con perderlo de vista, que al darse la vuelta pasa enseguida.
	if cerebro.curas_restantes > 0 and vida < vida_max \
			and dist >= d.curar_distancia:
		_quieto()
		if ve:
			_mirar_hacia(pos_obj)
		_t_curacion += delta
		if _t_curacion >= maxf(d.curar_tiempo, 0.0):
			_t_curacion = 0.0
			if cerebro.consumir_cura():
				_curar(d.curar_cantidad * vida_max)
		return
	_t_curacion = 0.0
	if dist >= d.huir_distancia:
		_quieto()
		if ve:
			_mirar_hacia(pos_obj)
		return
	var lejos := pos_obj.direction_to(global_position)
	if lejos.length() < 0.01:
		lejos = Vector2.RIGHT
	_mover_hacia(global_position + lejos * 120.0, true, delta)


## Recupera vida con un destello verde (sin clip propio: no hay animación de
## curación en los modelos).
func _curar(cantidad: float) -> void:
	_ps = minf(vida + maxf(cantidad, 0.0), vida_max)
	if _tw_flash and _tw_flash.is_valid():
		_tw_flash.kill()
	animacion.visual.modulate = Color(0.45, 1.0, 0.5, 1.0)
	_tw_flash = create_tween()
	_tw_flash.tween_property(animacion.visual, "modulate", Color.WHITE, 0.5)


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
