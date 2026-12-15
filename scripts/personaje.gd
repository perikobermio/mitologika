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
## Caché del mapping de animaciones del héroe para el fallback de enemigos.
static var _animaciones_heroe_cache := {}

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
@export var ruta_sprites := "res://assets/characters/ABADEA/%s/ABADEA_%s_%s"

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


func _ready() -> void:
	_asegurar_componentes()
	add_to_group("personajes")
	_aplicar_definicion()
	if definicion and definicion.grupo_propio != "":
		add_to_group(definicion.grupo_propio)
	_configurar_colisiones()
	hurtbox.asegurar_zona()
	estadisticas.llenar()
	estadisticas.vida_cambiada.connect(func(a: float, m: float): vida_cambiada.emit(a, m))
	estadisticas.magia_cambiada.connect(func(a: float, m: float): magia_cambiada.emit(a, m))
	estadisticas.danado.connect(func(c: float): danado.emit(c))
	danado.connect(_al_recibir_dano)
	_configurar_control()
	animacion.montar()
	# Al empezar cualquier acción la mirada completa el giro al instante.
	estados.accion_cambiada.connect(func(_anterior: String, nueva: String):
		if nueva != "":
			movimiento.encarar_deseada())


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


## Copia los valores de la definición a los campos del nodo, pero respeta los
## ajustes que la escena haya escrito a mano. Como los exports ya tienen el
## valor de la escena al llegar a _ready, solo aplicamos la definición cuando el
## campo sigue en su valor por defecto. Así el abade de Santa Eufemia conserva
## su walk_speed 150 y la plaza su perspectiva, sin duplicar definiciones.
func _aplicar_definicion() -> void:
	if definicion == null:
		return
	if definicion.movimiento:
		var m := definicion.movimiento
		if is_equal_approx(walk_speed, VELOCIDAD_BASE):
			walk_speed = m.walk_speed
		if is_equal_approx(multiplicador_correr, 1.9):
			multiplicador_correr = m.multiplicador_correr
		if is_equal_approx(multiplicador_agachado, 0.45):
			multiplicador_agachado = m.multiplicador_agachado
		if is_equal_approx(velocidad_anim_caminar, 1.0):
			velocidad_anim_caminar = m.velocidad_anim_caminar
		if is_equal_approx(velocidad_anim_correr, 1.0):
			velocidad_anim_correr = m.velocidad_anim_correr
		if is_equal_approx(velocidad_anim_ataque, 1.0):
			velocidad_anim_ataque = m.velocidad_anim_ataque
		if is_equal_approx(velocidad_anim_esquivar, 1.0):
			velocidad_anim_esquivar = m.velocidad_anim_esquivar
		if is_equal_approx(distancia_voltereta, 90.0):
			distancia_voltereta = m.distancia_voltereta
		if is_equal_approx(tiempo_aceleracion, 0.1):
			tiempo_aceleracion = m.tiempo_aceleracion
		if is_equal_approx(tiempo_frenado, 0.07):
			tiempo_frenado = m.tiempo_frenado
		if is_equal_approx(radio_pies, 7.0):
			radio_pies = m.radio_pies
		invulnerable_rodando = m.invulnerable_rodando
		if is_equal_approx(reduccion_bloqueo, 0.8):
			reduccion_bloqueo = m.reduccion_bloqueo
		if is_equal_approx(arco_bloqueo, 180.0):
			arco_bloqueo = m.arco_bloqueo
		if is_equal_approx(multiplicador_bloqueo, 0.45):
			multiplicador_bloqueo = m.multiplicador_bloqueo
		if is_equal_approx(pose_bloqueo, 0.35):
			pose_bloqueo = m.pose_bloqueo
		if is_equal_approx(pose_lanzar, 0.55):
			pose_lanzar = m.pose_lanzar
		# Estos dos son específicos del bloqueo; la definición manda.
		retroceso_bloqueo = m.retroceso_bloqueo
		duracion_retroceso = m.duracion_retroceso
		coste_bloqueo = m.coste_bloqueo
		coste_parry = m.coste_parry
		coste_voltereta = m.coste_voltereta
		if is_equal_approx(escala_heroe, 1.0):
			escala_heroe = m.escala_heroe
		if not usar_perspectiva:
			usar_perspectiva = m.usar_perspectiva
		if is_equal_approx(escala_lejos, 0.72):
			escala_lejos = m.escala_lejos
		if is_equal_approx(escala_cerca, 1.05):
			escala_cerca = m.escala_cerca
		if is_equal_approx(banda_lejos, 0.30):
			banda_lejos = m.banda_lejos
		if is_equal_approx(banda_cerca, 0.95):
			banda_cerca = m.banda_cerca
		if is_equal_approx(suavizado, 8.0):
			suavizado = m.suavizado
	if definicion.cuerpo:
		# El cuerpo es identidad del personaje: la definición siempre manda, para
		# que una escena derivada no herede el modelo del abade por accidente.
		var c := definicion.cuerpo
		modelo_3d = c.modelo_3d
		animaciones_3d = _animaciones_con_fallback(c.animaciones_3d)
		pose_reposo = c.pose_reposo
		px_por_metro = c.px_por_metro
		resolucion = c.resolucion
		encuadre = c.encuadre
		elevacion = c.elevacion
		giro = c.giro
		if mezclas_animacion.is_empty():
			mezclas_animacion = c.mezclas_animacion
		ruta_sprites = c.ruta_sprites
	zona_cuerpo = definicion.zona_cuerpo
	if is_equal_approx(vida_max, 100.0):
		vida_max = definicion.vida_base
	if is_equal_approx(magia_max, 100.0):
		magia_max = definicion.magia_base
	if is_equal_approx(recarga_magia, 8.0):
		recarga_magia = definicion.recarga_magia
	if is_equal_approx(espera_recarga, 1.2):
		espera_recarga = definicion.espera_recarga
	if is_equal_approx(stamina_max, 100.0):
		stamina_max = definicion.stamina_base
	if is_equal_approx(recarga_stamina, 25.0):
		recarga_stamina = definicion.recarga_stamina
	if is_equal_approx(espera_stamina, 0.8):
		espera_stamina = definicion.espera_stamina
	if grupo_objetivos == "enemigos":
		grupo_objetivos = definicion.grupo_objetivos


## Mapping de animaciones del personaje con fallback al héroe. Parte del
## mapping del enemigo (duplicado: nunca se muta el recurso original) y rellena
## las claves que falten o estén vacías con las de `definiciones/abade.tres`.
##
## IMPORTANTE: esto solo aporta el **nombre lógico** de la animación. El cuerpo
## 3D comprueba `tiene(clip)` contra el AnimationPlayer del GLB; si el modelo
## del enemigo no trae ese clip, `animacion.puede()` será false y la IA caerá a
## walk/idle. Para esqueletos distintos hay que retargetear los clips o usar el
## modelo Brute (lo que ya hace el sparring). No añade clips a los GLB.
func _animaciones_con_fallback(propio: Dictionary) -> Dictionary:
	var salida: Dictionary = propio.duplicate(true)
	if _animaciones_heroe_cache.is_empty():
		var ficha := load("res://definiciones/abade.tres") as DefinicionPersonaje
		if ficha and ficha.cuerpo:
			_animaciones_heroe_cache = ficha.cuerpo.animaciones_3d.duplicate(true)
	for clave in _animaciones_heroe_cache:
		var valor := str(_animaciones_heroe_cache[clave])
		if valor == "":
			continue
		if not salida.has(clave) or str(salida[clave]) == "":
			salida[clave] = valor
	return salida


# --------------------------------------------------------- Bucle del frame ----

## Orden fijo de los componentes en cada frame de física. Lo que ocurre antes
## tiene prioridad: muerte > aturdimiento > retroceso > magia > acción > control.
func _physics_process(delta: float) -> void:
	if buffer:
		buffer.actualizar(delta)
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


## ¿Sigue manteniendo la magia? (carga y duración del rayo).
func _mantiene_magia() -> bool:
	return false


## ¿La mirada está fijada a un objetivo?
func _mirada_fija() -> bool:
	return objetivo.activo()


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
		defensa.empezar_bloqueo()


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
	estadisticas.recibir_dano(defensa.amortiguar(cantidad, atacante))
	# Si el cerebro no reaccionó al daño (p. ej. el enemigo, que no tiene
	# reacción propia), corta igualmente la acción comprometida.
	if not _resiste_golpe \
			and estados.accion in ["attack", "recuperacion", "magia", "cast", "parry", "roll"]:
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
