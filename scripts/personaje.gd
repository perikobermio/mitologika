extends CharacterBody2D
class_name Personaje
## Raíz común de todos los personajes, organizada según el punto 2 del roadmap
## de combate (arquitectura por componentes):
##
##   Personaje (CharacterBody2D)        ← raíz; Jugador/Enemigo ponen el "cerebro"
##   ├── Pies (CollisionShape2D)        ← CollisionShape: colisión con el mundo
##   ├── Visual (Node2D)                ← VisualRoot
##   │   └── Cuerpo3D                   ← CharacterModel + Skeleton3D + AnimationPlayer
##   ├── Animacion                      ← AnimationTree: representa lo que se decide
##   ├── Movimiento                     ← MovementController
##   ├── Estados                        ← StateMachine (locomoción + acción)
##   ├── Combate                        ← CombatController (ataques, combos, daño)
##   ├── Defensa                        ← DefenseController (bloqueo, parry, esquiva)
##   ├── Objetivo                       ← TargetController (fijado)
##   ├── Estadisticas                   ← StatsController (vida, magia)
##   ├── Magia                          ← magias (ControladorMagia / ControladorRayo)
##   ├── Buffer                         ← BufferEntrada: pulsaciones pendientes
##   ├── Hitbox                         ← zona que produce daño
##   ├── Hurtbox                        ← zona que recibe daño
##   └── DetectorObjetivos              ← TargetDetector
##
## Cada componente tiene una responsabilidad. La raíz:
## - guarda la configuración del personaje (exports y DefinicionPersonaje);
## - crea los componentes que falten en la escena;
## - los llama en un orden fijo cada frame (_physics_process);
## - ofrece los hooks que implementa el cerebro: Jugador (entrada) o Enemigo (IA).
##
## Los nombres antiguos (`_accion`, `_mira`, `vida`, `_empezar_ataque`...) se
## mantienen como fachada hacia los componentes, para no romper escenas, scripts
## externos ni tests.

signal vida_cambiada(actual: float, maxima: float)
signal magia_cambiada(actual: float, maxima: float)
signal danado(cantidad: float)
signal murio

const VELOCIDAD_BASE := 110.0
## Estatura del personaje en píxeles a escala 1 (caja de oclusión y efectos).
const ESTATURA := 46.0

@export_group("Definición")
## Ficha del personaje: movimiento, cuerpo, stats, combo y magias.
@export var definicion: DefinicionPersonaje

@export_group("Modelo 3D")
## Modelo del personaje (.glb). Vacío: usa los sprites de `ruta_sprites`.
@export var modelo_3d: PackedScene
## Nombre lógico -> animación del modelo ("" si no la tiene).
@export var animaciones_3d := {
	"idle": "", "walk": "Caminar", "run": "Correr", "attack": "Ataque_Espada",
	"attack2": "Ataque_Mandoble_Subida", "attack3": "Ataque_Mandoble_Bajada",
	"cast": "Lanzar_Magia", "hurt": "Recibir_Dano", "die": "Morir",
	"block": "Bloquear", "roll": "Esquivar_Rodando", "item": "Activar_Item",
}
@export var pose_reposo := -1.0
## Píxeles de pantalla por metro del modelo (a escala 1).
@export var px_por_metro := 25.5
## El viewport del cuerpo 3D se dibuja a esta resolución extra.
@export var resolucion := 3.0
@export var encuadre := 7.0
@export var elevacion := 30.0
@export var giro := 900.0
## Mezclas de animación que cambian respecto a las de serie (ver DefinicionCuerpo).
@export var mezclas_animacion := {}
## Plantilla de sprites 2D: (animación, animación, dirección).
@export var ruta_sprites := "res://assets/characters/ARTZAI/%s/ARTZAI_%s_%s"

@export_group("Movimiento")
## Velocidad de caminar en píxeles por segundo.
@export var walk_speed := VELOCIDAD_BASE
## Al correr, la velocidad se multiplica por esto.
@export var multiplicador_correr := 1.9
## Velocidad agachado, como fracción de `walk_speed`. Agachado no se corre.
@export_range(0.0, 1.0) var multiplicador_agachado := 0.45
## Multiplicadores de velocidad de las animaciones del modelo.
@export var velocidad_anim_caminar := 1.0
@export var velocidad_anim_correr := 1.0
## Distancia que debe cubrir la voltereta sobre el suelo (px). La velocidad se
## deriva de ella y de la duración real del clip en
## `ControladorDefensa.empezar_esquiva()`. En pantalla, el eje vertical se ve
## a la mitad por la proyección isométrica.
@export var distancia_voltereta := 90.0
## Velocidad de la voltereta en curso (la calcula Defensa; no se edita).
var velocidad_voltereta := 0.0
@export var velocidad_anim_esquivar := 1.0
## Segundos para pasar de parado a la velocidad máxima (0 = instantáneo).
@export var tiempo_aceleracion := 0.1
## Segundos para pararse, bajar de velocidad o invertir el sentido.
@export var tiempo_frenado := 0.07

## Agachado persistente (lo alterna el Jugador con `agacharse`). No cambia la
## postura de la guardia: ControladorDefensa sigue mandando mientras L1 esté
## pulsado y, al soltar, se vuelve a este estado.
var agachado := false

@export_group("Colisión")
## Radio de los pies sobre el suelo (px, antes de `escala_heroe`). En pantalla
## es una elipse 2:1: este radio a lo ancho y la mitad a lo alto.
@export var radio_pies := 7.0
@export var invulnerable_rodando := true

@export_group("Defensa")
## Fracción del daño que se para bloqueando (1 = todo).
@export_range(0.0, 1.0) var reduccion_bloqueo := 0.8
## Arco frontal que protege la guardia, en grados centrado en la mirada
## (180 = media vuelta delantera; 360 = omnidireccional). Un golpe que llega
## por fuera del arco no se amortigua, no cuesta stamina y rompe la guardia.
@export_range(90.0, 360.0, 5.0) var arco_bloqueo := 180.0
## Velocidad al andar cubierto, como fracción de la velocidad normal.
@export_range(0.0, 1.0) var multiplicador_bloqueo := 0.45
## Segundo de la animación de bloqueo en el que se queda con la espada en alto.
@export var pose_bloqueo := 0.35
## Segundo de la animación de magia en el que se congela la pose.
@export var pose_lanzar := 0.55
## Duración total de la acción de parry y de la poción.
@export var duracion_parry := 0.45
@export var duracion_pocima := 2.0
## Ventana, en segundos desde que se pulsa, en la que el parry anula el golpe.
@export var parry_ventana_inicio := 0.06
@export var parry_ventana_fin := 0.24
## Tiempo que queda aturdido el atacante al acertar el parry.
@export var parry_aturdimiento := 2.2
## Tiempo mínimo sin guardia tras soltarla antes de que una nueva pulsación de
## bloqueo pueda abrir la ventana de bloqueo perfecto. El bloqueo normal
## sigue disponible al instante; solo evita encadenar pulsaciones buscando la
## ventana perfecta.
@export var bloqueo_perfecto_rearme := 0.18
## Retroceso al bloquear un golpe.
@export var retroceso_bloqueo := 140.0
@export var duracion_retroceso := 0.18
## Stamina que cuesta defender un impacto, un parry acertado o una voltereta.
## Sin stamina para el bloqueo, la guardia se rompe y el daño pasa entero.
@export var coste_bloqueo := 10.0
@export var coste_parry := 8.0
@export var coste_voltereta := 25.0

@export_group("Combate")
## Parámetros de respaldo si el personaje no trae definición.
@export var alcance_golpe := 70.0
@export var danio_golpe := 25.0
@export var retardo_golpe := 0.16
## Semiángulo del cono de respaldo (radianes) si el personaje no trae ataque.
@export_range(0.0, PI, 0.01) var angulo_golpe := 1.7214
@export var multiplicador_radio_onda := 2.0
@export var danio_onda := 20.0
## Tiempo de recuperación expuesta tras el último golpe del combo (solo en
## ataques sin ventanas estándar). En el modelo estándar manda la recuperación
## de cada ataque.
@export var recuperacion_tras_combo := 1.0
## Multiplicador de la animación de ataque de los sprites.
@export_range(0.1, 5.0, 0.05) var attack_speed := 1.0
## Velocidad de la animación de ataque del modelo si no hay definición.
@export_range(0.1, 5.0, 0.05) var velocidad_anim_ataque := 1.0
## Grupo de nodos a los que dañan los ataques (normalmente "enemigos").
@export var grupo_objetivos := "enemigos"

@export_group("Entrada")
## Segundos que una pulsación queda en el buffer esperando a poder ejecutarse.
## 0 desactiva el buffer.
@export_range(0.0, 0.6, 0.01) var buffer_ventana := 0.18

@export_group("Ataques (tiempos)")
## Multiplica la velocidad de las animaciones de ataque del personaje.
@export_range(0.5, 3.0, 0.05) var multiplicador_velocidad_ataque := 1.0
## Factores de carga de cada golpe (menor = arranca antes).
@export_range(0.05, 1.0, 0.05) var carga_primer_ataque := 0.5
@export_range(0.05, 1.0, 0.05) var carga_segundo_ataque := 1.0
@export_range(0.05, 1.0, 0.05) var carga_tercer_ataque := 1.0
## Deja una fase de reposo al final del golpe. El héroe se queda quieto en ella.
@export var reposo_primer_ataque := false
@export var reposo_segundo_ataque := false
@export var reposo_tercer_ataque := true
## Duración base de la fase de ataque. La carga recortada del primer golpe
## puede acortarla.
@export var duracion_ataque := 1.0
## Fracción de la carga que ocupa el anticipo (el resto es reposo/seguimiento).
@export_range(0.05, 1.0, 0.05) var fraccion_carga := 0.5
## Duración de la ventana de daño tras el impacto. El golpe solo puede herir
## mientras dura; 0 la desactiva. Se puede afinar por ataque en su definición.
@export_range(0.0, 0.5, 0.01) var ventana_golpe := 0.08
## Tramo de la animación que barre el arma, por clip lógico [inicio, fin] en
## fracción del clip. Se usa para repartir carga, golpe y seguimiento.
@export var fases_golpe := {
	"attack": [0.30, 0.44],
	"attack_fbx": [0.30, 0.44],
	"attack2": [0.31, 0.62],
	"attack3": [0.33, 0.43],
	"attack3_simple": [0.34, 0.43],
	"estocada": [0.25, 0.35],
	# Clips de ataque de Brute con su nombre normalizado (ver clips/artzai).
	"standing_melee_combo_attack_ver_3_1": [0.30, 0.44],
	"standing_melee_combo_attack_ver_3_2": [0.31, 0.62],
	"standing_melee_run_jump_attack": [0.33, 0.43],
	"standing_melee_attack_backhand": [0.30, 0.44],
}
## Momento del impacto dentro del tramo de golpe, por clip lógico (fracción del
## clip). Es el instante en el que el arma alcanza al enemigo.
@export var impactos_golpe := {
	"attack": 0.40,
	"attack_fbx": 0.40,
	"attack2": 0.46,
	"attack3": 0.37,
	"attack3_simple": 0.39,
	"estocada": 0.30,
	# Clips de ataque de Brute con su nombre normalizado (ver clips/artzai).
	"standing_melee_combo_attack_ver_3_1": 0.40,
	"standing_melee_combo_attack_ver_3_2": 0.46,
	"standing_melee_run_jump_attack": 0.37,
	"standing_melee_attack_backhand": 0.39,
}

@export_group("Estadísticas")
@export var vida_max := 100.0
@export var magia_max := 100.0
@export var recarga_magia := 8.0
@export var espera_recarga := 1.2
## Stamina propia (enemigos y personajes nuevos); el héroe usa la del Estado.
@export var stamina_max := 100.0
@export var recarga_stamina := 25.0
@export var espera_stamina := 0.8

@export_group("Sparring")
## En sparring nadie muere de forma permanente: al llegar a 0 PS se reproduce
## la animación de muerte y después recupera toda la vida.
@export var sparring := false
## Segundos que permanece caído antes de volver a la vida.
@export var tiempo_revivir := 1.4

@export_group("Apariencia")
## Escala visual del personaje (1 = tamaño base).
@export var escala_heroe := 1.0

@export_group("Perspectiva")
@export var usar_perspectiva := false
@export var escala_lejos := 0.72
@export var escala_cerca := 1.05
@export_range(0.0, 1.0) var banda_lejos := 0.30
@export_range(0.0, 1.0) var banda_cerca := 0.95
@export var suavizado := 8.0

# ------------------------------------------------------------ Componentes ----

@onready var animacion: ControladorAnimacion = get_node_or_null("Animacion")
@onready var movimiento: ControladorMovimiento = get_node_or_null("Movimiento")
@onready var estados: MaquinaEstados = get_node_or_null("Estados")
@onready var combate: ControladorCombate = get_node_or_null("Combate")
@onready var defensa: ControladorDefensa = get_node_or_null("Defensa")
@onready var objetivo: ControladorObjetivo = get_node_or_null("Objetivo")
@onready var estadisticas: ControladorEstadisticas = get_node_or_null("Estadisticas")
@onready var hechizos: ControladorMagia = get_node_or_null("Magia")
@onready var hitbox: Hitbox = get_node_or_null("Hitbox")
@onready var hurtbox: Hurtbox = get_node_or_null("Hurtbox")
@onready var detector_objetivos: DetectorObjetivos = get_node_or_null("DetectorObjetivos")
@onready var buffer: BufferEntrada = get_node_or_null("Buffer")

# ---------------------------------------------- Fachada de compatibilidad ----
# Nombres anteriores a la arquitectura por componentes. Los usan escenas,
# scripts externos (escena.gd, efectos/onda_expansiva.gd, marcador...) y los tests.

## Acción en curso ("" = libre). Ver MaquinaEstados.
var _accion: String:
	get: return estados.accion
	set(v): estados.accion = v
var _muerto: bool:
	get: return estados.muerto
	set(v): estados.muerto = v
var _aturdido: float:
	get: return estados.aturdido
	set(v): estados.aturdido = v
## Dirección cuantizada (0..7) y ángulo continuo de la mirada.
var _dir: int:
	get: return movimiento.dir
	set(v): movimiento.mirar_dir(v)
var _mira: float:
	get: return movimiento.mira
	set(v): movimiento.encarar(v)
var _ataque_actual: int:
	get: return combate.ataque_actual
	set(v): combate.ataque_actual = v
var _magia_activa: bool:
	get: return hechizos.activa
	set(v): hechizos.activa = v
## Salud y magia propias (el Jugador las refleja del Estado global).
var vida: float:
	get: return estadisticas.vida
	set(v): estadisticas.vida = v
var magia: float:
	get: return estadisticas.magia
	set(v): estadisticas.magia = v
## Stamina propia o reflejada del Estado global (el héroe).
var stamina: float:
	get: return estadisticas.stamina
	set(v): estadisticas.stamina = v
## Hurtbox del cuerpo, configurable por definición.
var zona_cuerpo: DefinicionZona:
	get: return hurtbox.zona if hurtbox else null
	set(v): hurtbox.zona = v
## Escala actual por perspectiva (la usa escena.gd para la caja de oclusión).
var factor_perspectiva: float:
	get: return animacion.factor_perspectiva if animacion else 1.0
	set(v): animacion.factor_perspectiva = v
## Escala de profundidad sin `escala_heroe` (movimiento y distancias).
var factor_profundidad: float:
	get: return animacion.factor_profundidad if animacion else 1.0


## Escala uniforme del nodo en la escena (`Node2D.scale`, el Scale del Inspector
## de la instancia en `arena.tscn`, `plaza.tscn`, etc.). Las zonas de golpe y
## hurt la multiplican junto con sus factores de perspectiva para crecer
## proporcionalmente con el personaje sin añadir parámetros nuevos. Usa la media
## de los ejes (el personaje se escala de forma uniforme); 1 para nodos que no
## son Node2D.
static func factor_escala_nodo(nodo: Node) -> float:
	if not (nodo is Node2D):
		return 1.0
	var n := nodo as Node2D
	var s: Vector2 = n.global_scale if n.is_inside_tree() else n.scale
	return maxf((absf(s.x) + absf(s.y)) * 0.5, 0.001)
## Nodos visuales.
var _visual: Node2D:
	get: return animacion.visual
var _sprite: AnimatedSprite2D:
	get: return animacion.sprite
var _cuerpo: Sprite2D:
	get: return animacion.cuerpo
## Dirección del último golpe recibido respecto a la mirada (radianes). La fija
## `recibir_golpe` para que `_reaccion_hurt` elija el lateral correcto.
var _hurt_direccion := 0.0
## Hubo un atacante con posición válida en el último golpe: permite elegir la
## muerte direccional. Si muere por otra causa, usa la muerte base.
var _golpe_con_direccion := false
## El golpe que se está recibiendo no interrumpe (hiperarmadura o poise): lo
## leen las reacciones al daño para no reproducir `hurt`.
var _resiste_golpe := false
## Modo capas de la definición (ver `_aplicar_definicion`) y campos que la
## escena escribe explícitamente para este nodo.
var _capas_definicion := false
var _sobrescritas := {}
## Valores de instancia puestos por código con `sobrescribir()` (spawners, tests).
var _sobrescritas_codigo := {}
## Campos que ya venían cambiados respecto al default del script antes de
## aplicar la definición (sets hechos por código antes de entrar al árbol).
var _sobrescritas_inferidas := {}
## Lo mismo para las dos propiedades exportadas del nodo hijo `Movimiento`.
var _sobrescritas_movimiento_inferidas := {}
var _sobrescritas_movimiento := {}
var _capas_leidas := false
## El nodo nació oculto en la escena (`visible = false` en él o en un ancestro):
## queda inerte como si no existiera (sin IA, física, colisiones, grupos ni HUD).
## Se puede consultar con `esta_oculto_inactivo()`.
var _oculto_inactivo := false
## Caché de `SceneState` por ruta de escena (se comparte entre instancias).
static var _estados_escena := {}
const PROPIEDADES_SISTEMA := [
	"script", "resource_path", "resource_name", "resource_local_to_scene",
	"resource_scene_unique_id",
]


func _ready() -> void:
	# Un personaje nacido oculto en la escena (visible = false en el nodo o en un
	# ancestro) se queda como si no existiera: no monta cuerpo 3D, no entra en
	# grupos, no colisiona, no ejecuta IA/física y no se le puede seleccionar ni
	# golpear. Se conservan sus componentes por si alguna herramienta/tests leen
	# sus datos, pero queda congelado e inerte.
	_oculto_inactivo = not is_visible_in_tree()
	_asegurar_componentes()
	if not _oculto_inactivo:
		add_to_group("personajes")
	_aplicar_definicion()
	if not _oculto_inactivo and definicion and definicion.grupo_propio != "":
		add_to_group(definicion.grupo_propio)
	_configurar_colisiones()
	hurtbox.asegurar_zona()
	estadisticas.llenar()
	estadisticas.vida_cambiada.connect(func(a: float, m: float): vida_cambiada.emit(a, m))
	estadisticas.magia_cambiada.connect(func(a: float, m: float): magia_cambiada.emit(a, m))
	estadisticas.danado.connect(func(c: float): danado.emit(c))
	danado.connect(_al_recibir_dano)
	_configurar_control()
	if not _oculto_inactivo:
		animacion.montar()
	# Al empezar cualquier acción la mirada completa el giro al instante.
	estados.accion_cambiada.connect(func(_anterior: String, nueva: String):
		if nueva != "":
			movimiento.encarar_deseada())
	if _oculto_inactivo:
		_aplicar_inactivo_oculto()


## ¿Este personaje quedó inactivo por estar oculto en la escena?
func esta_oculto_inactivo() -> bool:
	return _oculto_inactivo


## Deja al personaje completamente inerte por estar oculto en la escena: sin
## proceso (IA, física, animación, marcas), sin colisiones, sin grupos de
## objetivo/objetivos y sin HUD. Es idempotente: Enemigo lo vuelve a llamar tras
## crear su cerebro para asegurar que tampoco entra en el reparto de IA.
func _aplicar_inactivo_oculto() -> void:
	_oculto_inactivo = true
	process_mode = Node.PROCESS_MODE_DISABLED
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	if animacion != null and is_instance_valid(animacion.cuerpo):
		animacion.cuerpo.queue_free()
		animacion.cuerpo = null
	for shape in find_children("*", "CollisionShape2D", true, false):
		if shape is CollisionShape2D:
			(shape as CollisionShape2D).set_deferred("disabled", true)
	if is_inside_tree():
		for grupo in get_groups():
			remove_from_group(grupo)
	visible = false


## Si el nodo se oculta en caliente tras arrancar, también deja de existir.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready() \
			and not _oculto_inactivo and not is_visible_in_tree():
		_aplicar_inactivo_oculto()


## Capas de colisión según el grupo (Capas) y pies a la medida del personaje:
## una elipse 2:1 (el círculo del suelo visto en isométrico) de `radio_pies`
## por su escala. Cada personaje tiene su propia forma: la de la escena es un
## recurso compartido entre instancias.
func _configurar_colisiones() -> void:
	if is_in_group("heroe"):
		collision_layer = Capas.HEROE
		collision_mask = Capas.MUNDO | Capas.ENEMIGOS
	else:
		collision_layer = Capas.ENEMIGOS
		collision_mask = Capas.MUNDO | Capas.HEROE | Capas.ENEMIGOS
	var pies := get_node_or_null("Pies") as CollisionShape2D
	if pies == null:
		return
	var r := radio_pies * escala_heroe
	var forma := CapsuleShape2D.new()
	forma.radius = r * ControladorMovimiento.ISO   # semieje vertical
	forma.height = 2.0 * r
	pies.shape = forma
	pies.rotation = PI / 2.0   # la cápsula va a lo ancho


## Crea los componentes que no estén en la escena y los configura. Así una
## escena mínima (solo Visual/Sprite, Sombras y Pies) sigue funcionando.
func _asegurar_componentes() -> void:
	animacion = _componente("Animacion", ControladorAnimacion)
	movimiento = _componente("Movimiento", ControladorMovimiento)
	estados = _componente("Estados", MaquinaEstados)
	combate = _componente("Combate", ControladorCombate)
	defensa = _componente("Defensa", ControladorDefensa)
	objetivo = _componente("Objetivo", ControladorObjetivo)
	estadisticas = _componente("Estadisticas", ControladorEstadisticas)
	hechizos = _componente("Magia", _clase_magia())
	hitbox = _componente("Hitbox", Hitbox)
	hurtbox = _componente("Hurtbox", Hurtbox)
	detector_objetivos = _componente("DetectorObjetivos", DetectorObjetivos)
	buffer = _componente("Buffer", BufferEntrada)
	for c in [animacion, movimiento, estados, combate, defensa, objetivo,
			estadisticas, hechizos, hitbox, hurtbox, detector_objetivos, buffer]:
		c.configurar(self)


func _componente(nombre: String, clase) -> Node:
	var n := get_node_or_null(nombre)
	if n == null:
		n = clase.new()
		n.name = nombre
		add_child(n)
	return n


## Clase del componente de magia si la escena no trae uno. El Jugador usa el rayo.
func _clase_magia():
	return ControladorMagia


## Copia los valores de la definición a los campos del nodo.
##
## **Herencia por capas (todos los personajes, héroe incluido):** la definición
## manda en todo lo que declara. Solo gana la escena si escribe ese campo
## **explícitamente** en la escena del propio personaje (`scenes/artzai.tscn`,
## `scenes/warrok.tscn`) o en la que lo instancia (p. ej. `arena.tscn`). Los
## defaults del script no cuentan: no hay que repetir valores en la escena para
## que manden los de la ficha. Quitar el valor de la instancia en el inspector
## devuelve el control a la definición.
## - `scenes/artzai.tscn` ya no declara parámetros: todo sale de
##   `definiciones/artzai.tres` y sus recursos (`movimiento`, `cuerpo`,
##   ataques, clips, esquivas y magias). Solo conserva estructura y las
##   propiedades propias de los nodos hijos que no vienen de la ficha.
## - En diccionarios (`animaciones_3d`, `mezclas_animacion`, `fases_golpe`,
##   `impactos_golpe`) lo explícito en escena se fusiona sobre la definición:
##   pisa solo sus claves y el resto se hereda.
func _aplicar_definicion() -> void:
	if definicion == null:
		return
	_capas_definicion = _usa_capas_definicion()
	if _capas_definicion:
		_leer_sobrescritas()
	if definicion.movimiento:
		# Todos los campos exportados de DefinicionMovimiento que existan en
		# este nodo se copian solos: añadir un parámetro a la definición no
		# exige tocar esta función.
		_aplicar_capa(definicion.movimiento)
		_aplicar_capa_movimiento(definicion.movimiento)
	if definicion.cuerpo:
		var c := definicion.cuerpo
		_aplicar_capa(c, {}, ["fases_golpe", "impactos_golpe"])
		# Tramos y contactos de golpe por clip: base de DefinicionCuerpo para
		# clips sin ataque, encima las marcas de los clips de todos los ataques
		# del personaje y, por último, lo explícito de la escena (por clave).
		var fases: Dictionary = c.fases_golpe.duplicate(true)
		fases.merge(definicion.fases_golpe_desde_ataques(), true)
		_def_diccionario(&"fases_golpe", fases)
		var impactos: Dictionary = c.impactos_golpe.duplicate(true)
		impactos.merge(definicion.impactos_golpe_desde_ataques(), true)
		_def_diccionario(&"impactos_golpe", impactos)
	# Datos propios de la ficha: estadísticas base (con sus alias), grupo de
	# objetivos, sparring, etc. Todo campo exportado con el mismo nombre en
	# Personaje/Enemigo/Jugador entra por la capa genérica.
	_aplicar_capa(definicion, {
		"vida_base": &"vida_max",
		"magia_base": &"magia_max",
		"stamina_base": &"stamina_max",
	}, ["zona_cuerpo"])
	# La zona del cuerpo es identidad de la definición salvo override explícito
	# por código (`sobrescribir`); no está exportada en el nodo.
	if not _sobrescritas.has(&"zona_cuerpo"):
		set(&"zona_cuerpo", definicion.zona_cuerpo)


## Copia todas las propiedades exportadas de `fuente` sobre las propiedades
## exportadas de este nodo con el mismo nombre (o el alias indicado), salvo:
## - las que la escena/instancia o `sobrescribir()` fijaron explícitamente;
## - las de `PROPIEDADES_SISTEMA`;
## - en `AjustesEnemigo`, los números a 0 (significan «no declarado»).
## Los diccionarios se fusionan por claves en vez de sustituirse: la definición
## aporta la base y las claves explícitas de la escena pisan solo las suyas.
func _aplicar_capa(fuente: Object, alias: Dictionary = {}, omitir: Array = [],
		cero_no_declara := false) -> void:
	if fuente == null:
		return
	var s: Script = fuente.get_script()
	if s == null:
		return
	var destinos := _nombres_exportados()
	for p in s.get_script_property_list():
		if (int(p.get("usage", 0)) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var nombre := String(p.get("name", ""))
		if nombre == "" or nombre in PROPIEDADES_SISTEMA or omitir.has(nombre):
			continue
		var destino: StringName = alias.get(nombre, StringName(nombre))
		if not destinos.has(destino):
			continue
		var valor = fuente.get(nombre)
		if cero_no_declara and _es_cero(valor):
			continue
		if valor is Dictionary:
			_def_diccionario(destino, valor)
		else:
			_def_siempre(destino, valor)


func _aplicar_capa_movimiento(m: DefinicionMovimiento) -> void:
	if movimiento == null or m == null:
		return
	if not _sobrescritas_movimiento.has(&"velocidad_uniforme_suelo"):
		movimiento.set(&"velocidad_uniforme_suelo", m.velocidad_uniforme_suelo)
	if not _sobrescritas_movimiento.has(&"voltereta_uniforme_suelo"):
		movimiento.set(&"voltereta_uniforme_suelo", m.voltereta_uniforme_suelo)


func _nombres_exportados() -> Dictionary:
	var nombres := {}
	var s: Script = get_script()
	if s == null:
		return nombres
	for p in s.get_script_property_list():
		if (int(p.get("usage", 0)) & PROPERTY_USAGE_STORAGE) != 0:
			nombres[StringName(p.get("name", ""))] = true
	for ignorada in [&"script", &"definicion"]:
		nombres.erase(ignorada)
	return nombres


static func _es_cero(valor: Variant) -> bool:
	if typeof(valor) != TYPE_INT and typeof(valor) != TYPE_FLOAT:
		return false
	return is_zero_approx(float(valor))


static func _valores_iguales(a: Variant, b: Variant) -> bool:
	if (typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT) \
			and (typeof(b) == TYPE_INT or typeof(b) == TYPE_FLOAT):
		return is_equal_approx(float(a), float(b))
	return a == b


## Marca los campos que un nodo trae ya distintos de su default de script antes
## de la primera aplicación de la definición. Cubre los `set(...)` hechos por
## código (spawners, tests) antes de `add_child`, que no están en `SceneState`.
func _inferir_sobrescritas_codigo(objeto: Object, destino: Dictionary) -> void:
	var s: Script = objeto.get_script()
	if s == null:
		return
	for p in s.get_script_property_list():
		if (int(p.get("usage", 0)) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var nombre := StringName(p.get("name", ""))
		if String(nombre) in PROPIEDADES_SISTEMA or nombre == &"definicion":
			continue
		var actual = objeto.get(nombre)
		var defecto = s.get_property_default_value(nombre)
		if not _valores_iguales(actual, defecto):
			destino[nombre] = true


## ¿Este personaje usa el modo de capas (la definición manda salvo valores
## explícitos de la escena)? Lo usan todos los personajes, héroe incluido;
## `Enemigo` mantiene su override por compatibilidad.
func _usa_capas_definicion() -> bool:
	return true


## Valor de instancia puesto por código (antes de añadir el nodo al árbol):
## cuenta igual que uno escrito en la escena y la definición no lo pisa.
func sobrescribir(propiedad: StringName, valor: Variant) -> void:
	set(propiedad, valor)
	_sobrescritas_codigo[propiedad] = true
	_sobrescritas[propiedad] = true


## ¿La escena escribió este campo explícitamente? Solo tiene sentido en modo
## capas (fuera de él siempre es false).
func sobrescrito_en_escena(propiedad: StringName) -> bool:
	return _capas_definicion and _sobrescritas.has(propiedad)


## Campo gobernado por la definición con un default conocido. En capas, lo
## pone salvo que la escena lo sobrescriba; en legado, solo si el campo sigue
## en su valor por defecto.
func _def_valor(propiedad: StringName, valor: Variant, defecto: Variant) -> void:
	if _capas_definicion:
		if not _sobrescritas.has(propiedad):
			set(propiedad, valor)
		return
	var actual: Variant = get(propiedad)
	var igual: bool = is_equal_approx(float(actual), float(defecto)) \
		if typeof(defecto) == TYPE_FLOAT else actual == defecto
	if igual:
		set(propiedad, valor)


## Campo en el que la definición manda siempre (en capas, salvo que la escena
## lo sobrescriba explícitamente).
func _def_siempre(propiedad: StringName, valor: Variant) -> void:
	if _capas_definicion and _sobrescritas.has(propiedad):
		return
	set(propiedad, valor)


## Diccionario de la definición con fusión por claves: si la escena la declara
## explícitamente, sus claves pisan solo esas y el resto se hereda de la ficha.
func _def_diccionario(propiedad: StringName, base: Dictionary) -> void:
	if _capas_definicion:
		var resultado: Dictionary = base.duplicate(true)
		if _sobrescritas.has(propiedad):
			var propio: Variant = get(propiedad)
			if propio is Dictionary:
				resultado.merge(propio, true)
		set(propiedad, resultado)
		return
	# Legado (sin uso actual): solo rellena si el nodo no trae diccionario.
	var actual: Variant = get(propiedad)
	if actual is Dictionary and (actual as Dictionary).is_empty():
		set(propiedad, base.duplicate(true))


## Recoge los campos que la escena escribe explícitamente para este nodo: los
## de la raíz de su propia escena (`scene_file_path`, sin bajar a una escena
## de la que herede) y los que le pone la escena que lo instancia (`owner`),
## más los valores puestos por código antes de `_ready` y `sobrescribir()`.
func _leer_sobrescritas() -> void:
	if not _capas_leidas:
		_capas_leidas = true
		_inferir_sobrescritas_codigo(self, _sobrescritas_inferidas)
		if movimiento != null:
			_inferir_sobrescritas_codigo(movimiento,
				_sobrescritas_movimiento_inferidas)
	_sobrescritas.clear()
	_sobrescritas.merge(_sobrescritas_inferidas)
	_sobrescritas.merge(_sobrescritas_codigo)
	# La escena propia solo cuenta si se hizo para este script (p. ej.
	# `warrok.tscn` con `enemigo.gd`), no si es otra escena con el script cambiado.
	var propia := scene_file_path != "" and _escena_con_mi_script(scene_file_path)
	if propia:
		_anotar_propiedades_en(scene_file_path, ".", _sobrescritas)
	var instancia := owner != null and owner != self and owner.scene_file_path != ""
	if instancia:
		_anotar_propiedades_en(owner.scene_file_path,
			String(owner.get_path_to(self)), _sobrescritas)
	for ignorada in [&"script", &"definicion"]:
		_sobrescritas.erase(ignorada)

	# El componente Movimiento tiene sus propios exports (uniformidad de
	# velocidad y de voltereta): misma precedencia escena/instancia > definición.
	_sobrescritas_movimiento.clear()
	_sobrescritas_movimiento.merge(_sobrescritas_movimiento_inferidas)
	if movimiento != null:
		if propia:
			_anotar_propiedades_en(scene_file_path, "Movimiento",
				_sobrescritas_movimiento)
		if instancia:
			_anotar_propiedades_en(owner.scene_file_path,
				String(owner.get_path_to(self)).path_join("Movimiento"),
				_sobrescritas_movimiento)


func _escena_con_mi_script(ruta: String) -> bool:
	var estado := _estado_escena(ruta)
	if estado == null or estado.get_node_count() == 0:
		return false
	for j in estado.get_node_property_count(0):
		if estado.get_node_property_name(0, j) == &"script":
			return estado.get_node_property_value(0, j) == get_script()
	return false


func _anotar_propiedades_en(ruta: String, nodo: String, destino: Dictionary) -> void:
	var estado := _estado_escena(ruta)
	if estado == null:
		return
	var buscado := nodo.trim_prefix("./")
	for i in estado.get_node_count():
		# `SceneState` da las rutas como "." (raíz) o "./Mundo/Warrok".
		var ruta_nodo := String(estado.get_node_path(i))
		if ruta_nodo != "." and ruta_nodo.trim_prefix("./") != buscado:
			continue
		if ruta_nodo == "." and buscado != ".":
			continue
		for j in estado.get_node_property_count(i):
			destino[estado.get_node_property_name(i, j)] = true
		return


static func _estado_escena(ruta: String) -> SceneState:
	if _estados_escena.has(ruta):
		return _estados_escena[ruta]
	var escena := load(ruta) as PackedScene
	var estado: SceneState = escena.get_state() if escena else null
	_estados_escena[ruta] = estado
	return estado


# --------------------------------------------------------- Bucle del frame ----

## Orden fijo de los componentes en cada frame de física. Lo que ocurre antes
## tiene prioridad: muerte > aturdimiento > retroceso > magia > acción > control.
func _physics_process(delta: float) -> void:
	if buffer:
		buffer.actualizar(delta)
	defensa.actualizar(delta)
	animacion.actualizar_perspectiva(delta)
	movimiento.empezar_frame()
	movimiento.decidir_orientacion()
	_paso_logico(delta)
	movimiento.girar(delta)
	movimiento.terminar_frame()
	animacion.actualizar_ritmo()


## La lógica del frame, en orden fijo de prioridad.
func _paso_logico(delta: float) -> void:
	if estados.muerto:
		if buffer:
			buffer.limpiar()
		velocity = Vector2.ZERO
		return
	# Aturdido por un parry: no se mueve, no ataca y no lanza magia.
	if estados.seguir_aturdido(delta):
		return
	# Retroceso de un golpe bloqueado.
	if movimiento.seguir_retroceso(delta):
		return
	if hechizos.activa:
		hechizos.seguir(delta)
		return
	combate.encolar_si_se_pide()
	if estados.accion != "":
		_seguir_accion()
		# Si la acción acaba justo en este frame (p. ej. soltar cubrirse),
		# se procesa el control inmediatamente para poder atacar sin esperar.
		if estados.accion != "":
			return
	_actualizar_control(delta)


## Reparte el frame de la acción en curso al componente que la ejecuta.
func _seguir_accion() -> void:
	velocity = Vector2.ZERO
	match estados.accion:
		"attack":
			combate.seguir_ataque()
		"roll":
			defensa.seguir_esquiva()
		"paso":
			defensa.seguir_paso()
		"block":
			defensa.seguir_bloqueo()
		"recuperacion":
			combate.seguir_recuperacion()
		"parry":
			defensa.seguir_parry()
		"pocima":
			estadisticas.seguir_pocima()
		"levantarse":
			# Transición de guardia a de pie: se deja correr entera. Al acabar,
			# el cuerpo avisa por `accion_terminada` y `_fin_accion` vuelve a
			# neutral; daño, aturdimiento y muerte la interrumpen como siempre.
			pass


func _process(delta: float) -> void:
	estadisticas.actualizar(delta)


# ---------------------------------------------------- Hooks del "cerebro" ----
# Jugador (entrada) y Enemigo (IA) los sobrescriben.

## Hook de control: el Jugador añade inputs, el Enemigo se queda vacío.
func _configurar_control() -> void:
	pass


## Hook de control por frame cuando el personaje está libre.
func _actualizar_control(_delta: float) -> void:
	pass


## ¿Quiere encadenar el siguiente golpe del combo?
func _quiere_encadenar_ataque() -> bool:
	return false


## Ataque suelto pedido durante la recuperación del ataque actual que debe
## lanzarse en cuanto este termine (buffer de ataque del cerebro). "" = ninguno.
## La IA no lo usa.
func _ataque_buffer_pendiente() -> String:
	return ""


## Descarta la pulsación de ataque guardada en el buffer (la usa el combo al
## encadenar o una interrupción).
func _limpiar_ataque_buffer() -> void:
	pass


## ¿Se permite arrancar el tercer golpe del combo? La base sí: la IA y el
## sparring no cambian. El Jugador lo sobrescribe para exigir una pulsación
## prolongada del tercer click.
func _permite_tercer_golpe() -> bool:
	return true


## ¿El tercer click fue corto? La base no: la IA y el sparring mantienen su
## encadenado. El Jugador lo usa para meter `attack3_simple` durante la
## recuperación del segundo golpe, sin esperar al final, para dar flujo.
func _tercer_golpe_corto() -> bool:
	return false


## ¿Se puede mover durante este golpe? El jugador permite el primero.
func _permite_movimiento_ataque(_indice: int) -> bool:
	return false


## Ficha de combate de la IA (compromiso del ataque). La base no tiene.
func _ficha_combate_ia() -> DefinicionCombateIA:
	return null


## ¿Anuncia sus golpes con telegrafía? La base no (el héroe); los enemigos sí.
func _muestra_telegrafia() -> bool:
	return false


## Hacia quién corrige el golpe durante su seguimiento: el objetivo fijado.
func _objetivo_ataque() -> Node2D:
	return objetivo.objetivo if objetivo.activo() else null


## Dirección de movimiento deseada (pantalla). La base no tiene control.
func _leer_movimiento() -> Vector2:
	return Vector2.ZERO


## Dirección de desplazamiento que usan los clips de locomoción para elegir
## variantes (walk_back, walk_left/right, strafe...). La base coincide con la
## entrada; la IA la sobrescribe con su dirección táctica sin que la orientación
## del personaje tenga que girar hacia ella (el enemigo sigue mirando a su
## objetivo mientras se desplaza de lado).
func _movimiento_para_animacion() -> Vector2:
	return _leer_movimiento()


## ¿Pide parry ahora mismo? (desde el bloqueo; la IA no hace parry)
func _quiere_parry() -> bool:
	return false


## ¿Este personaje usa el bloqueo perfecto con el mismo botón de guardia?
## La base no (enemigos y personajes sin input); el Jugador lo activa.
func _usa_bloqueo_perfecto() -> bool:
	return false


## ¿La guardia que se está iniciando viene de una pulsación nueva del botón?
## La base sí; el Jugador lo limita al flanco de subida de `bloquear` para que
## mantenerlo (o retomar la guardia tras atacar) no renueve la ventana perfecta.
func _bloqueo_recien_pulsado() -> bool:
	return true


## ¿Pide correr ahora mismo? El Jugador mira la tecla; la IA no corre.
func _quiere_correr() -> bool:
	return false


## ¿Sigue manteniendo el bloqueo? El Jugador mira la tecla; el Enemigo devuelve
## el flag de su decisión de guardia.
func _mantiene_bloqueo() -> bool:
	return false


## ¿La salida del bloqueo debe ser directa, sin pasar por `levantarse`? La base
## no: el héroe conserva la transición de cuclillas a de pie. La IA lo activa
## porque su guardia es estacionaria y el clip de incorporarse no encaja.
func _salida_bloqueo_directa() -> bool:
	return false


## ¿Sigue manteniendo la carga del ataque cargado? La base no: un ataque
## cargable de la IA sale sin cargar. El Jugador mira el botón.
func _mantiene_carga() -> bool:
	return false


## ¿Sigue manteniendo la magia? (carga y duración del rayo).
func _mantiene_magia() -> bool:
	return false


## ¿La mirada está fijada a un objetivo?
func _mirada_fija() -> bool:
	return objetivo.activo()


## Corriendo, ¿encara la dirección de avance aunque haya objetivo fijado?
## El héroe sí (carrera normal en cualquier dirección y al dejar de correr
## vuelve a mirar al enemigo); la IA y el sparring conservan la mirada al
## objetivo también al correr.
func _corre_mirando_al_movimiento() -> bool:
	return false


## Efectos del lanzador al soltar una onda (temblor de cámara del jugador).
func _al_onda() -> void:
	pass


## Efectos al acertar un parry (temblor de cámara del jugador).
func _al_parry() -> void:
	pass


## Al terminar la poción. La base recupera toda la vida.
func _al_terminar_pocima() -> void:
	estadisticas.curar_todo(false)


## Para que el controlador restaure su propio estado al revivir en sparring.
func _al_revivir() -> void:
	pass


## Limpia los componentes de una acción que va a ser interrumpida. No cambia
## el estado ni la animación: eso lo decide el evento (daño, aturdimiento,
## muerte). `incluir_pocima` permite que la poción del héroe siga bebiendo.
func _cancelar_acciones(incluir_pocima := true, parar_movimiento := false) -> void:
	combate.reiniciar()
	hechizos.reiniciar()
	defensa.cancelar_parry()
	defensa.cancelar_paso()
	if incluir_pocima:
		estadisticas.cancelar_pocima()
	if parar_movimiento:
		movimiento.parar_retroceso()
	animacion.liberar()


## Reacción estándar a un golpe. Con `direccion` (ángulo del atacante respecto
## a la mirada) elige el clip lateral: `hurt_left` si viene de la izquierda,
## `hurt_right` si viene de la derecha y `hurt` de frente. El estado sigue
## siendo "hurt" en los tres casos.
func _reaccion_hurt(direccion := 0.0) -> void:
	animacion.agachar(false)
	var clip := "hurt"
	if direccion < -0.785 and animacion.puede("hurt_left"):
		clip = "hurt_left"
	elif direccion > 0.785 and animacion.puede("hurt_right"):
		clip = "hurt_right"
	if animacion.puede(clip):
		estados.accion = "hurt"
		animacion.poner(clip)
	else:
		estados.accion = ""
		animacion.poner("idle")


## Reacción común a perder vida. El Jugador y el Enemigo la adaptan.
func _al_recibir_dano(_cantidad: float) -> void:
	if vida <= 0.0:
		animacion.agachar(false)
		if sparring:
			_morir_sparring()
		else:
			_morir()
		return
	if estados.accion == "block" or _resiste_golpe:
		return
	if estados.accion == "pocima":
		estadisticas.cancelar_pocima()
	_reaccion_hurt(_hurt_direccion)


## Termina una animación con acción asociada (señal del cuerpo o los sprites).
func _fin_accion(nombre: String) -> void:
	if nombre == "die":
		return
	# Una señal antigua de la animación de bloqueo no debe cortar la acción
	# actual (por ejemplo, un ataque que empieza justo al soltar cubrirse).
	if nombre == "block" and estados.accion != "block":
		return
	var es_ataque := combate.en_combo()
	# Los laterales de daño comparten estado "hurt" con el clip frontal.
	var es_hurt := nombre in ["hurt", "hurt_left", "hurt_right"] and estados.accion == "hurt"
	# Las esquivas direccionales del enemigo comparten el estado `roll`.
	var es_esquiva := nombre in ["dodge_back", "dodge_forward", "dodge_left",
		"dodge_right"] and estados.accion == "roll"
	if not (nombre == estados.accion or es_hurt or es_esquiva or (es_ataque and estados.accion == "attack" and nombre == combate.ataque_def.animacion)):
		return
	if not es_ataque:
		estados.accion = ""
		combate.cola_ataque = false
		combate.ataque_actual = 0
		animacion.agachar(false)
		return
	combate.terminar_golpe()


# --------------------------------------------------------------- Acciones ----

## Acciones que paran al personaje hasta que acaba su animación. `clip` permite
## usar una animación distinta de la acción lógica (las esquivas direccionales
## del enemigo siguen siendo `roll`, pero reproducen `dodge_left/right/...`).
func _empezar_accion(nombre: String, clip := "") -> void:
	if nombre == "attack":
		combate.empezar_ataque(1)
		return
	var anim := clip if clip != "" else nombre
	if not animacion.puede(anim):
		return
	if not estados.cambiar(nombre):
		return
	combate.t_ataque = 0.0
	combate.golpe_dado = false
	animacion.poner(anim)
	if nombre == "block":
		defensa.empezar_bloqueo(_bloqueo_recien_pulsado())


## Arranca el golpe 1..n del combo (ver ControladorCombate.empezar_ataque).
## Devuelve false si no arranca (sin animación, transición rechazada o sin
## stamina para pagar su coste).
func _empezar_ataque(indice: int, forzar_reposo := false, anim := "") -> bool:
	return combate.empezar_ataque(indice, forzar_reposo, anim)


## Lanza un combo por id (vacío = el de por defecto).
func _empezar_combo(id := "") -> bool:
	return combate.empezar_combo(id)


## Selecciona un combo por id sin lanzarlo.
func _seleccionar_combo(id: String) -> bool:
	return combate.seleccionar_combo(id)


## El ataque impacta (lo llama el cuerpo 3D o el retardo del golpe).
func _al_golpear() -> void:
	combate.al_golpear()


## Reparte el ataque actual a los objetivos (sin onda ni efectos).
func _golpear() -> void:
	combate.golpear()


## Golpe recibido: parry, esquiva y bloqueo lo modifican; el resto baja la vida.
## `ataque` es la definición del golpe que impacta (opcional): de ella sale la
## ventana de parry propia de cada enemigo.
func recibir_golpe(cantidad: float, atacante: Node = null,
		ataque: DefinicionAtaque = null) -> void:
	if estados.muerto:
		return
	if defensa.intentar_parry(atacante, ataque):
		return
	if defensa.esquiva_golpe():
		return
	# Dirección del atacante respecto a la mirada: elige la reacción lateral y,
	# si el golpe es mortal, la muerte direccional.
	var direccion := 0.0
	_golpe_con_direccion = false
	if atacante is Node2D and is_instance_valid(atacante):
		var v: Vector2 = (atacante as Node2D).global_position - global_position
		if v.length() > 0.01:
			direccion = wrapf(ControladorMovimiento.angulo_de(v) - movimiento.mira, -PI, PI)
			_golpe_con_direccion = true
	_hurt_direccion = direccion
	# Hiperarmadura del golpe en curso (o poise del enemigo): el daño entra,
	# pero la acción no se corta ni hay `hurt`.
	_resiste_golpe = estados.accion != "block" and _resiste_interrupcion(cantidad)
	# El primer golpe que impacta corta la acción que el rival tuviera en curso:
	# ataque, magia, parry o poción (salvo el bloqueo, que absorbe). La poción
	# del héroe se decide en su _al_recibir_dano.
	if estados.accion != "block" and not _resiste_golpe:
		_cancelar_acciones(false)
	estadisticas.recibir_dano(defensa.amortiguar(cantidad, atacante, ataque))
	# Si el cerebro no reaccionó al daño (p. ej. el enemigo, que no tiene
	# reacción propia), corta igualmente la acción comprometida.
	if not _resiste_golpe \
			and estados.accion in ["attack", "recuperacion", "magia", "cast", "parry", "roll", "paso"]:
		_reaccion_hurt(direccion)
	_resiste_golpe = false


## ¿Este golpe recibido no interrumpe la acción? Por defecto, solo la
## hiperarmadura del ataque en curso (`DefinicionAtaque.hiperarmadura`). El
## enemigo añade el poise.
func _resiste_interrupcion(_cantidad: float) -> bool:
	return estados.accion == "attack" and combate.ataque_def != null \
		and combate.ataque_def.hiperarmadura


## Deja al personaje aturdido y sin control durante `tiempo` segundos.
func aturdir(tiempo: float) -> void:
	if estados.muerto:
		return
	_cancelar_acciones(true, true)
	estados.aturdir(tiempo)
	animacion.poner("hurt" if animacion.puede("hurt") else "idle")


## Clip de muerte según la dirección del último golpe: de frente cae hacia
## atrás (`die_back`), por la espalda cae hacia delante (`die_forward`) y el
## resto usa la muerte base (`die`). Sin atacante válido, siempre `die`.
func _clip_muerte() -> String:
	if _golpe_con_direccion:
		if absf(_hurt_direccion) < 0.785 and animacion.puede("die_back"):
			return "die_back"
		if absf(_hurt_direccion) > 2.356 and animacion.puede("die_forward"):
			return "die_forward"
	return "die"


func _morir() -> void:
	if estados.muerto:
		return
	_cancelar_acciones(true, true)
	estados.morir()
	animacion.poner(_clip_muerte())
	_desactivar_pies(true)
	velocity = Vector2.ZERO
	murio.emit()
	await get_tree().create_timer(1.15).timeout
	if is_instance_valid(self):
		queue_free()


## Muerte de sparring: reproduce la animación de muerte y, al cabo de
## `tiempo_revivir`, devuelve al personaje con toda la vida. No libera el nodo.
func _morir_sparring() -> void:
	if estados.muerto or estados.reviviendo:
		return
	_cancelar_acciones(true, true)
	estados.morir()
	estados.reviviendo = true
	estados.aturdido = 0.0
	animacion.poner(_clip_muerte())
	_desactivar_pies(true)
	velocity = Vector2.ZERO
	await get_tree().create_timer(tiempo_revivir).timeout
	if not is_instance_valid(self) or not estados.reviviendo:
		return
	_revivir()


## Vuelve a la vida en el sitio con la vida llena y el control libre.
func _revivir() -> void:
	_cancelar_acciones(true, true)
	estados.revivir()
	vida = vida_max
	vida_cambiada.emit(vida, vida_max)
	_desactivar_pies(false)
	animacion.visual.modulate = Color.WHITE
	animacion.poner("idle")
	_al_revivir()


func _desactivar_pies(desactivar: bool) -> void:
	var pies := get_node_or_null("Pies")
	if pies:
		if _oculto_inactivo:
			desactivar = true
		pies.set_deferred("disabled", desactivar)


# ------------------------------------------------------------------ Magia ----

## Magia 0..n-1 de la definición (null si no existe).
func _magia_por_indice(indice: int) -> DefinicionMagia:
	if definicion:
		return definicion.magia(indice)
	return null


## Gasta magia propia de golpe. Devuelve false (sin gastar) si no llega.
func gastar_magia(cantidad: float) -> bool:
	return estadisticas.gastar_magia(cantidad)


## Gasto continuo de magia propia. Devuelve false al agotarse.
func consumir_magia(cantidad: float) -> bool:
	return estadisticas.consumir_magia(cantidad)


# ------------------------------------------------------ Utilidades comunes ----

## Orienta al personaje (0 n ... 7 no) sin moverlo.
func mirar(dir: int) -> void:
	movimiento.mirar_dir(dir)
	if animacion.cuerpo or animacion.sprite.sprite_frames:
		animacion.poner("idle", true)


## Pone una animación (nombre lógico) mirando a la dirección actual.
func _anim(nombre: String, al_instante := false) -> void:
	animacion.poner(nombre, al_instante)


## ¿Hay animación para esto?
func _puede(nombre: String) -> bool:
	return animacion.puede(nombre)


## Movimiento común isométrico (la Y se reduce a la mitad).
func _mover(input: Vector2, correr: bool) -> void:
	movimiento.mover(input, correr)


func _angulo_de(input: Vector2) -> float:
	return ControladorMovimiento.angulo_de(input)


func _dir_de(input: Vector2) -> int:
	return ControladorMovimiento.dir_de(input)
