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

## Tinte azul de la ventana de parry: se multiplica por el color base del
## cuerpo (el rojizo de enemigo) y se restaura exacto al salir de la ventana.
## Las ventanas son cortas (0,04–0,08 s), así que la entrada es rápida y la
## salida algo más suave.
const TINTE_PARRY := Color(0.35, 0.65, 1.0, 1.0)
const FUNDIDO_ENTRADA_PARRY := 0.04
const FUNDIDO_SALIDA_PARRY := 0.1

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
## Señal visual de la ventana de parry de este enemigo: con `true` (y la ficha
## de IA también en `true`) el cuerpo se tiñe de azul mientras dura la ventana.
## Con `false` se apaga solo para esta instancia. La señal efectiva es la
## conjunción: ver `senal_parry_efectiva()`.
@export var senal_parry := true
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
## RNG propio de las decisiones de combate (variedad de ataques, cooldown,
## retardo y bloqueo). Se siembra con la semilla de la ficha para que los
## tests sean deterministas e independiente del RNG de patrulla.
var _rng_combate := RandomNumberGenerator.new()
var _direccion := Vector2.ZERO
var _tiempo_decision := 0.0
## Tiempo hasta el próximo ataque en modo estático (corre siempre, también
## mientras ataca o está aturdido, para que el ritmo sea fijo).
var _t_estatico := 0.0
var _tw_flash: Tween
## Modulate original del cuerpo (el rojizo de enemigo) y estado del tinte de
## parry. Se restaura exactamente a `_modulate_cuerpo_base` al salir.
var _modulate_cuerpo_base := Color.WHITE
var _tinte_parry_activo := false
var _tw_tinte_parry: Tween
## Reloj del resumen de depuración (máximo una impresión por segundo).
var _t_depuracion := 0.0

var _barra_mundo
## Cerebro de la IA nueva: percepción, memoria, modos, navegación y táctica.
## En 8.2 decide además el movimiento táctico; `_actualizar_control()` lo
## ejecuta con `ControladorMovimiento`.
var cerebro: CerebroIA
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
	# Los ajustes del arquetipo (`DefinicionIA.ajustes`) se aplican **antes** de
	# la definición de personaje: escala, radio de pies y distancias alimentan
	# el montaje del cuerpo, la colisión y el cerebro, y `_aplicar_definicion()`
	# los respeta como si fueran overrides de la escena.
	_aplicar_ajustes()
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
	# La definición manda sobre los PS, salvo que la escena fije un ps_max
	# distinto del valor por defecto (para enemigos más duros en un sitio).
	if definicion and is_equal_approx(ps_max, 100.0):
		ps_max = definicion.vida_base
	vida_max = ps_max
	vida = vida_max
	# Tinte rojizo para distinguirlo del héroe.
	if animacion.cuerpo:
		animacion.cuerpo.modulate = Color(1.0, 0.72, 0.72, 1.0)
		# Se guarda una vez: el tinte de parry debe restaurar este color exacto.
		_modulate_cuerpo_base = animacion.cuerpo.modulate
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


# ------------------------------------------------------- Ajustes por capas ----

## Copia los ajustes del arquetipo (`DefinicionIA.ajustes`) a los campos del
## nodo, pero **solo** cuando la instancia sigue en su valor por defecto. La
## precedencia es instancia > ficha > default, así que dos instancias del mismo
## enemigo pueden sobrescribir sus valores por separado desde la escena.
##
## Los campos numéricos de `AjustesEnemigo` usan 0 = "no declarado".
func _aplicar_ajustes() -> void:
	if definicion == null or definicion.ia == null:
		return
	var a: AjustesEnemigo = definicion.ia.ajustes
	if a == null:
		return
	# Aspecto: se aplican antes de montar el cuerpo y de crear la colisión.
	if a.escala > 0.0 and is_equal_approx(escala_heroe, 1.0):
		escala_heroe = a.escala
	if a.radio_pies > 0.0 and is_equal_approx(radio_pies, 7.0):
		radio_pies = a.radio_pies
	# Combate: distancias y ritmo del cerebro.
	if a.distancia_ataque > 0.0 \
			and is_equal_approx(distancia_ataque, DISTANCIA_ATAQUE):
		distancia_ataque = a.distancia_ataque
	if a.distancia_persecucion > 0.0 \
			and is_equal_approx(distancia_persecucion, DISTANCIA_PERSECUCION):
		distancia_persecucion = a.distancia_persecucion
	if a.cooldown_ataque > 0.0 \
			and is_equal_approx(cooldown_ataque, COOLDOWN_ATAQUE):
		cooldown_ataque = a.cooldown_ataque
	# Parry: la instancia (0 = sin declarar) manda sobre la ficha.
	if parry_inicio <= 0.0 and a.parry_inicio > 0.0:
		parry_inicio = a.parry_inicio
	if parry_duracion <= 0.0 and a.parry_duracion > 0.0:
		parry_duracion = a.parry_duracion


## Aplica la ficha de ajustes **en caliente**: a diferencia de `_aplicar_ajustes`,
## escribe los valores aunque la instancia ya no esté en su default. Se usa al
## guardar la ficha de IA desde el panel mientras el juego corre.
func aplicar_ajustes_en_vivo() -> void:
	if definicion == null or definicion.ia == null:
		return
	var a: AjustesEnemigo = definicion.ia.ajustes
	if a == null:
		return
	if a.escala > 0.0:
		escala_heroe = a.escala
	if a.radio_pies > 0.0:
		radio_pies = a.radio_pies
	if a.distancia_ataque > 0.0:
		distancia_ataque = a.distancia_ataque
	if a.distancia_persecucion > 0.0:
		distancia_persecucion = a.distancia_persecucion
	if a.cooldown_ataque > 0.0:
		cooldown_ataque = a.cooldown_ataque
	if a.parry_inicio > 0.0:
		parry_inicio = a.parry_inicio
	if a.parry_duracion > 0.0:
		parry_duracion = a.parry_duracion
	_configurar_colisiones()


## Ventana de parry por defecto del enemigo para sus ataques que no declaren la
## suya: `[inicio, duración]` en segundos desde el inicio del ataque. Ya lleva
## resuelta la precedencia instancia > ficha de IA.
func ventana_parry_defecto() -> Vector2:
	return Vector2(parry_inicio, parry_duracion)


## ¿Debe mostrarse la señal visual de la ventana de parry? La apagan la
## instancia (`senal_parry`) o el arquetipo (`AjustesEnemigo.senal_parry`):
## manda la conjunción, así que basta con que una de las dos esté a `false`.
func senal_parry_efectiva() -> bool:
	if not senal_parry:
		return false
	if definicion == null or definicion.ia == null:
		return true
	var ajustes: AjustesEnemigo = definicion.ia.ajustes
	return ajustes == null or ajustes.senal_parry


## Enciende (`true`) o apaga (`false`) el tinte azul de la ventana de parry.
## Lo llama `ControladorCombate` en las transiciones de la ventana resuelta:
## no decide nada de combate, solo representa el momento. El color base del
## cuerpo se guarda al montar y se restaura exacto al apagar; los fundidos solo
## suavizan la entrada y la salida.
func senal_parry_visual(activo: bool) -> void:
	if activo and not senal_parry_efectiva():
		activo = false
	if activo == _tinte_parry_activo:
		return
	var cuerpo := animacion.cuerpo
	if cuerpo == null:
		_tinte_parry_activo = false
		return
	if activo:
		_tinte_parry_activo = true
		_animar_tinte_parry(cuerpo, Color(
			_modulate_cuerpo_base.r * TINTE_PARRY.r,
			_modulate_cuerpo_base.g * TINTE_PARRY.g,
			_modulate_cuerpo_base.b * TINTE_PARRY.b,
			_modulate_cuerpo_base.a), FUNDIDO_ENTRADA_PARRY)
	else:
		_tinte_parry_activo = false
		_animar_tinte_parry(cuerpo, _modulate_cuerpo_base, FUNDIDO_SALIDA_PARRY)


func _animar_tinte_parry(cuerpo: Sprite2D, destino: Color, duracion: float) -> void:
	if _tw_tinte_parry and _tw_tinte_parry.is_valid():
		_tw_tinte_parry.kill()
	_tw_tinte_parry = create_tween()
	_tw_tinte_parry.tween_property(cuerpo, "modulate", destino, duracion)


func _physics_process(delta: float) -> void:
	# Cooldowns propios de cada ataque (los que declaran `DefinicionAtaque.cooldown`).
	for clave in _cooldowns_ataque.keys():
		_cooldowns_ataque[clave] = maxf(float(_cooldowns_ataque[clave]) - delta, 0.0)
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
			_patrullar(delta)
		MaquinaModosIA.VOLVER:
			_volver(delta)
		MaquinaModosIA.SOSPECHA:
			_sospechar()
		MaquinaModosIA.INVESTIGAR:
			_investigar(delta)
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
		# Sin token, se coloca en su slot angular alrededor del objetivo en
		# lugar de amontonarse o atacar a la vez. Con un solo enemigo siempre
		# hay token y no hay slot.
		if cerebro.coordinacion and not cerebro.coordinacion.tiene_token():
			_flanquear(delta, destino)
			return
		if atacar and _cooldown <= 0.0 and _hay_ataque_en_alcance(dist):
			# La ficha puede declarar un retardo corto antes de cada golpe:
			# rompe la cadencia mecánica sin alargar el cooldown de la ficha.
			if _retardo_ataque < 0.0:
				_retardo_ataque = _retardo_aleatorio()
			if _retardo_ataque > 0.0:
				_retardo_ataque = maxf(_retardo_ataque - delta, 0.0)
				_quieto()
				return
			_lanzar_ataque(dist)
			return
		# Mientras espera el próximo ataque puede cubrirse si el objetivo está
		# cerca. La decisión es probabilística y tiene su propio cooldown; el
		# estado `block` lo ejecuta `Personaje` con `ControladorDefensa`.
		if _intentar_bloquear(dist):
			return
	if estatico:
		_quieto()
		return
	cerebro.tactica.fijar_alcance(distancia_ataque)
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
	var rapidez := clampf(dir.length(), 0.35, 1.0)
	dir = dir.normalized()
	var correr: bool = cerebro.tactica.correr and animacion.puede("run")
	movimiento.mover(dir, correr, rapidez)
	if ve:
		_mirar_hacia(destino)
	_entrada_animacion = dir
	estados.poner_locomocion(movimiento.locomocion())


# ------------------------------------------------------- Defensa de la IA ----

## Elige y arranca un golpe del combo activo. Solo entran los ataques cuyo
## alcance real (`zona.radio`) llega a `dist`, cuyo clip existe en el cuerpo,
## que no estén en su cooldown propio y con `peso > 0`. Entre los válidos se
## usan `DefinicionCombateIA.ataques_pesos` × `DefinicionAtaque.peso`, con la
## prioridad más alta como filtro. Devuelve false si ninguno llega.
func _lanzar_ataque(dist: float) -> bool:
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
	if def != null and def.cooldown > 0.0:
		_cooldowns_ataque[def.id] = def.cooldown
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
	if global_position.distance_to(slot) > cerebro.def_movimiento.radio_llegada:
		_mover_hacia(slot, false, delta)
	else:
		_quieto()
	# `_mover_hacia` mira al punto de destino; en cobertura hay que mirar al
	# objetivo para que el golpe y el bloqueo sigan apuntando bien.
	_mirar_hacia(centro)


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
	super.recibir_golpe(cantidad, atacante, ataque)
	_parpadear()
	# Recibir daño confirma al atacante como objetivo y avisa a los aliados.
	# También en el sparring estático: la IA decide el modo y el personaje sigue
	# quieto. Sin IA (legado) el cerebro está en LEGADO y no hace nada.
	if cerebro:
		cerebro.recibir_dano(cantidad, atacante)
	var d := _def_combate()
	if d != null and not estatico and vida > 0.0 and vida < vida_antes:
		_t_invulnerable = maxf(d.invulnerabilidad_post_golpe, 0.0)
		if d.esquivar_tras_golpe > 0.0 \
				and _rng_combate.randf() < d.esquivar_tras_golpe:
			_esquiva_tras_golpe_pendiente = true
			_t_reaccion_esquiva = maxf(d.reaccion_esquiva, 0.0)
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
	# Por si revivió a mitad de un tinte de parry.
	senal_parry_visual(false)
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
	_ultimo_ataque = 0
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
	# El aturdimiento interrumpe el ataque: la señal de parry debe apagarse.
	senal_parry_visual(false)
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
	# Muerte: no puede quedar el cuerpo teñido de parry.
	senal_parry_visual(false)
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
