extends Sprite2D
## Cuerpo del artzai hecho con un modelo 3D: lo dibuja en un SubViewport con
## cámara ortográfica isométrica (2:1) y lo muestra como un sprite más, con
## los pies en el origen. Así sigue valiendo todo lo 2D: Y-sort, luces y
## CanvasModulate, sombras de las farolas, aura, oclusión de las casas...
##
## Animaciones: nombres lógicos ("idle", "walk", "run", "attack", "cast",
## "hurt", "die", "block", "roll", "item") traducidos a los del modelo con
## `animaciones`. Si no trae reposo, la pose de reposo del esqueleto (o, con
## `pose_reposo` >= 0, la de caminar congelada en ese segundo).
##
## Idle: si el modelo trae una acción llamada "idle" (o "Idle") y la
## definición no indica otra, se usa sola, en bucle y con mezcla, sin tocar
## código ni la definición. Basta con crearla en Blender y reexportar el .glb.
##
## Reproducción (roadmap, fase 2.3): un AnimationTree construido a partir de
## `animaciones` (ArbolAnimacion) en lugar de manejar el AnimationPlayer a
## mano. Cada cambio de animación es una transición con su propia mezcla
## (`mezclas`); el ritmo, la pose retenida, la pose de reposo y la posición
## del ataque por fases son parámetros del árbol. El árbol lo avanza este
## nodo en su _process, después de calcular todo lo del frame.

## Al acabar una animación que no va en bucle (nombre lógico).
signal accion_terminada(nombre: String)
## El bastón impacta (mitad del tramo de golpe de un ataque).
signal golpe_ataque
## Termina la parte de golpe del ataque: a partir de aquí sólo queda reponerse.
signal fin_golpe_ataque

## Estela que se revela detras de la punta del baston.
const ESTELA_SHADER := preload("res://shaders/estela.gdshader")
## Módulo del efecto de viento (trayectoria, malla y constantes).
const ESTELA_VIENTO := preload("res://scripts/efectos/estela_viento.gd")

## Tipo de estela elegido en la ficha del cuerpo (`DefinicionCuerpo.Estela`).
var tipo_estela := 0

## Escena del modelo (un .glb importado) con su AnimationPlayer.
var modelo: PackedScene
## Nombre lógico -> animación del modelo ("" = no la tiene).
var animaciones := {
	"idle": "", "walk": "Caminar", "run": "Correr", "attack": "Ataque_Espada",
	"attack2": "Ataque_Mandoble_Subida", "attack3": "Ataque_Mandoble_Bajada",
	"cast": "Lanzar_Magia", "hurt": "Recibir_Dano", "die": "Morir",
	"block": "Bloquear", "roll": "Esquivar_Rodando", "item": "Activar_Item",
}
## Segundo de la animación de caminar que hace de pose de reposo (< 0: la del esqueleto).
var pose_reposo := -1.0
## Píxeles de pantalla por metro del modelo (a escala 1 del artzai).
var px_por_metro := 25.5
## El viewport se dibuja a esta resolución extra y se reduce (más nítido).
var resolucion := 3.0
## Tamaño del encuadre en metros (cabe el modelo con el ataque extendido).
var encuadre := 7.0
## Elevación de la cámara: 30° da la proyección 2:1 de los escenarios.
var elevacion := 30.0
## Grados por segundo a los que se gira hacia la nueva dirección.
var giro := 900.0
## false: el giro lo calcula quien lo controla (ControladorMovimiento) y el
## modelo copia el ángulo de `orientar()` al instante.
var giro_propio := true
## Velocidad de cada animación (nombre lógico -> multiplicador; 1 si no está).
var velocidades := {}
## Tiempo de mezcla (s) al entrar en cada animación (nombre lógico). "*" es el
## valor por defecto. La definición del personaje puede cambiar cualquiera.
var mezclas := {
	"*": 0.08,
	"idle": 0.2, "walk": 0.15, "walk_back": 0.15, "walk_left": 0.15, "walk_right": 0.15, "crouch_walk": 0.15, "crouch_walk_back": 0.15, "crouch_walk_left": 0.15, "crouch_walk_right": 0.15, "defense_walk": 0.15, "defense_walk_back": 0.15, "defense_walk_left": 0.15, "defense_walk_right": 0.15, "run": 0.15, "run_back": 0.15, "run_fijado": 0.15, "run_back_fijado": 0.15, "cast_walk": 0.15,
	"attack": 0.05, "attack2": 0.05, "attack3": 0.05,
	"standing_melee_combo_attack_ver_3_1": 0.05,
	"standing_melee_combo_attack_ver_3_2": 0.05,
	"standing_melee_run_jump_attack": 0.05,
	"standing_melee_attack_backhand": 0.05,
	# Transiciones por pareja (origen>destino). Mandan sobre la clave del
	# destino. Las de locomoción se sincronizan de fase en `poner()`.
	"idle>walk": 0.2, "walk>idle": 0.2,
	"idle>run": 0.15, "run>idle": 0.2,
	"walk>run": 0.1, "run>walk": 0.15,
	"walk>walk_back": 0.12, "walk_back>walk": 0.12,
	"walk>walk_left": 0.12, "walk_left>walk": 0.12,
	"walk>walk_right": 0.12, "walk_right>walk": 0.12,
	"walk_left>walk_right": 0.1, "walk_right>walk_left": 0.1,
	"block>defense_walk": 0.1, "defense_walk>block": 0.1,
	"defense_walk>defense_walk_back": 0.15, "defense_walk_back>defense_walk": 0.15,
	"defense_walk_back>defense_walk_left": 0.1, "defense_walk_back>defense_walk_right": 0.1,
	"defense_walk_back>block": 0.1,
	"defense_walk_left>defense_walk_right": 0.1, "defense_walk_right>defense_walk_left": 0.1,
	# Cuclillas: entrada y salida del reposo/marcha, y pasos laterales.
	"idle>crouch_idle": 0.15, "crouch_idle>idle": 0.15,
	"walk>crouch_walk": 0.12, "crouch_walk>walk": 0.12,
	"crouch_walk>crouch_walk_back": 0.15, "crouch_walk_back>crouch_walk": 0.15,
	"crouch_walk_back>crouch_walk_left": 0.1, "crouch_walk_back>crouch_walk_right": 0.1,
	"crouch_walk_left>crouch_walk_right": 0.1, "crouch_walk_right>crouch_walk_left": 0.1,
	"crouch_walk>crouch_idle": 0.15, "crouch_idle>crouch_walk": 0.15,
	# Guardia sobre cuclillas: al salir de L1 se vuelve a la marcha agachada.
	"defense_walk>crouch_walk": 0.12, "crouch_walk>defense_walk": 0.12,
	# Idle ambiental: el reposo Unarmed entra y sale del `idle` con calma.
	"idle_unarmed": 0.25,
	"idle>idle_unarmed": 0.25, "idle_unarmed>idle": 0.25,
	"block>levantarse": 0.1, "levantarse>idle": 0.15,
	"attack>idle": 0.15, "attack2>idle": 0.15, "attack3>idle": 0.15,
	"standing_melee_combo_attack_ver_3_1>idle": 0.15,
	"standing_melee_combo_attack_ver_3_2>idle": 0.15,
	"standing_melee_run_jump_attack>idle": 0.15,
	"standing_melee_attack_backhand>idle": 0.15,
	"estocada>idle": 0.15,
	"attack>attack2": 0.05, "attack2>attack3": 0.05,
	"standing_melee_combo_attack_ver_3_1>standing_melee_combo_attack_ver_3_2": 0.05,
	"standing_melee_combo_attack_ver_3_2>standing_melee_run_jump_attack": 0.05,
	"attack2>attack3_simple": 0.05, "attack3_simple>idle": 0.1,
	"roll>idle": 0.1, "roll>walk": 0.1,
	"hurt>idle": 0.1, "block>idle": 0.15, "levantarse": 0.1,
}
## Animaciones lógicas cuyo ritmo sigue a la velocidad real (ajustar_ritmo).
const CON_RITMO := ["walk", "walk_back", "walk_left", "walk_right", "crouch_walk", "crouch_walk_back", "crouch_walk_left", "crouch_walk_right", "defense_walk", "defense_walk_back", "defense_walk_left", "defense_walk_right", "run", "run_back", "run_fijado", "run_back_fijado", "cast_walk"]
## Reproduce los ataques por fases (carga/golpe/reposo). El héroe lo usa; los
## enemigos lo desactivan para conservar su animación de ataque de siempre.
var usar_fases_ataque := true

var _vp: SubViewport
var _cam: Camera3D
var _raiz: Node3D
var _ap: AnimationPlayer
## Árbol de animación y sus entradas {entrada: animación del modelo}.
var _arbol: AnimationTree
var _entradas := {}
## Entrada activa del árbol, su escala base (velocidad de la animación) y el
## ritmo de locomoción que se le aplica encima.
var _entrada := ""
## Altura de la cabeza del modelo en unidades 3D (-1 = sin medir).
var _altura_cabeza := -1.0
var _escala := 1.0
var _ritmo := 1.0
## La animación en curso está congelada en `_retener`.
var _retenida := false
## Ya se avisó del fin de la animación en curso (o va en bucle).
var _fin_avisado := true
## Estela del primer ataque: la malla que trae el modelo, tal cual.
var _estela: Node3D
var _estela_mat: ShaderMaterial
## Estela recta y estrecha para la estocada.
var _estela_estocada: MeshInstance3D
## Estelas de los mandobles verticales: la misma rejilla (UV y colores) de la
## malla original, recolocada sobre el arco de cada mandoble.
var _estela_vert: MeshInstance3D
var _estela_verts := {}
## La estela que se está dibujando en este momento (original o de mandoble).
var _estela_actual: MeshInstance3D
## Tramo del clip [inicio, fin] que cubre la estela de cada ataque, para que
## `progreso` avance al ritmo real del hacha.
var _estela_rangos := {}
## Overrides por animación: `DefinicionClip.estela_inicio/fin` (o los del ataque sin clip).
## La clave es el nombre lógico del ataque ("attack", "attack2"...).
var rangos_estela := {}
## Trayectoria 3D de la punta del hacha por ataque, en espacio del modelo.
## La malla de viento se reconstruye para el rumbo actual a partir de ella.
var _estela_trayectorias := {}
## Rumbo (yaw) con el que se construyó la malla actual de cada ataque.
var _estela_yaw := {}
## La estela visible ahora se construyó con una trayectoria (no con el abanico
## de respaldo): se proyecta al rumbo actual y no se espeja a mano.
var _estela_trayectoria_actual := false
## Tiempo restante del apagado de la estela de trayectoria tras el golpe.
var _estela_linger := 0.0
## Tiempo que la estela tarda en apagarse tras el golpe.
const ESTELA_LINGER := 0.22
## Un ataque dura 1 s y se divide en carga + golpe + reposo. En la animación
## del modelo, el tramo [inicio, fin] (fracciones de su duración) es el golpe:
## se reproduce a la velocidad de siempre. El tiempo restante se reparte entre
## una carga más lenta (antes) y un reposo más lento (después).
## Duración base de la fase de ataque (la ajusta el personaje desde el
## inspector). La carga recortada del primer golpe puede acortarla.
var duracion_ataque := 1.0
## Impacto en segundos desde que empieza el ataque. 0 = calculado con
## `impactos_golpe` (fracción del clip). Si es mayor, alarga la carga para que
## el arma golpee justo en ese instante.
var retardo_impacto := 0.0
## Modelo estándar por ventanas (segundos): si está activo, estas mandan sobre
## las fracciones del clip y la animación se retima para encajar.
var usar_ventanas := false
var anticipacion := 0.0
var activo := 0.0
var recuperacion := 0.0
## Tramo [inicio, fin] del clip que ocupa el golpe. Lo fija el personaje desde
## el inspector (`Personaje.fases_golpe`).
var fases_golpe := {
	"attack": [0.30, 0.44],
	"attack_fbx": [0.30, 0.44],
	"attack2": [0.29, 0.38],
	"attack3": [0.33, 0.43],
	"attack3_simple": [0.34, 0.43],
	"estocada": [0.25, 0.35],
	# Clips de ataque de Brute con su nombre normalizado (ver clips/artzai).
	"standing_melee_combo_attack_ver_3_1": [0.30, 0.44],
	"standing_melee_combo_attack_ver_3_2": [0.31, 0.62],
	"standing_melee_run_jump_attack": [0.33, 0.43],
	"standing_melee_attack_backhand": [0.30, 0.44],
}
## Fracción del tiempo que no es golpe dedicada a la carga (el resto, al reposo).
var fraccion_carga := 0.5
## Curva visual de la carga: >1 ralentiza el comienzo y acelera antes del
## contacto sin mover el instante del impacto.
var curva_carga := 1.0
## El ataque en curso muestra su estela de viento. Lo fija el combate desde
## `DefinicionAtaque.estela` al empezar cada golpe.
var estela_activa := true
## Ventana de cámara lenta del ataque cargado. La fija el combate al empezar el
## golpe desde la DefinicionAtaque: fracción del clip donde entra, escala de
## velocidad de la animación durante la ventana y duración real en segundos
## (parámetros independientes). La animación avanza ralentizada, no se congela.
var usar_ventana_carga := false
var carga_ventana_clip_inicio := 0.0
var carga_ventana_escala := 1.0
var duracion_ventana_carga := 0.0
## Multiplicador de la carga por ataque. El primer golpe puede arrancar antes.
var carga_ataque := {
	"attack": 0.5,
	"attack2": 1.0,
	"attack3": 1.0,
}
## Golpes que conservan una fase de reposo al final. Los demás terminan con un
## seguimiento rápido del golpe y devuelven el control de inmediato.
var reposo_ataque := {
	"attack": false,
	"attack2": false,
	"attack3": true,
}
## Golpe al que se le fuerza una fase de reposo (el ataque tras la voltereta).
var reposo_forzado := ""
## Animación del modelo que sustituye a la lógica del golpe (la estocada).
var animacion_forzada := ""
## Momento del impacto dentro de la animación (fracción de su duración). Lo
## fija el personaje desde el inspector (`Personaje.impactos_golpe`).
var impactos_golpe := {
	"attack": 0.40,
	"attack_fbx": 0.40,
	"attack2": 0.33,
	"attack3": 0.37,
	"attack3_simple": 0.39,
	"estocada": 0.30,
	# Clips de ataque de Brute con su nombre normalizado (ver clips/artzai).
	"standing_melee_combo_attack_ver_3_1": 0.40,
	"standing_melee_combo_attack_ver_3_2": 0.46,
	"standing_melee_run_jump_attack": 0.37,
	"standing_melee_attack_backhand": 0.39,
}
## Centro del abanico vertical (hombro derecho del modelo) y radios. El abanico
## se dibuja en el plano de la pantalla, así que su radio es el que se ve.
const ESTELA_PIVOTE := Vector3(-0.24, 1.41, 0.02)
## Los mandobles 2 y 3 reutilizan la rejilla de la estela original. Estos radios
## reproducen su alcance visual (la original llega a ~241 px de vértice desde
## los pies): así los tres ataques se ven igual de largos, no sólo golpean igual.
const ESTELA_RADIO_INT := 1.52
const ESTELA_RADIO_EXT := 2.26
## Arco de cada mandoble en grados (0 = arriba, 90 = al frente, 180 = abajo).
const ESTELA_ARCOS := {
	"attack2": [172.0, 8.0],
	"attack3": [-8.0, 178.0],
}

## Estela de viento procedural: ver `scripts/efectos/estela_viento.gd`.

## Baston: guardamos su transformacion de reposo para devolverlo tras el golpe.
var _staff: Node3D
var _staff_rest := Transform3D.IDENTITY
var _yaw := 0.0
var _yaw_obj := 0.0
var _anim := ""
var _retener := -1.0   # segundo en el que se congela la animación en curso
## Reloj del ataque por fases que se está reproduciendo ahora mismo.
var _ataque_nombre := ""
var _ataque_datos := {}
var _t_ataque := 0.0
var _golpe_avisado := false
var _fin_golpe_avisado := false
## Estado interno de la ventana de cámara lenta del ataque en curso.
## `_ventana_t_inicio` / `_ventana_clock_inicio` son el instante real y el reloj
## de ataque equivalentes al entrar en la ventana. `_ventana_salida_t < 0`
## mientras se mantiene la ventana; al soltar se guarda el instante y el reloj
## alcanzado para seguir a velocidad normal hasta el contacto.
var _ventana_carga_activa := false
var _ventana_t_inicio := 0.0
var _ventana_clock_inicio := 0.0
var _ventana_salida_t := -1.0
var _ventana_clock_salida := 0.0


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var lado := int(ceil(encuadre * px_por_metro * resolucion))
	_vp = SubViewport.new()
	_vp.size = Vector2i(lado, lado)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	var entorno := Environment.new()
	entorno.background_mode = Environment.BG_CLEAR_COLOR
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.45, 0.5, 0.65)
	entorno.ambient_light_energy = 0.15
	entorno.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = entorno
	_vp.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.light_energy = 0.35
	sol.rotation_degrees = Vector3(-50, 35, 0)
	_vp.add_child(sol)
	var relleno := DirectionalLight3D.new()
	relleno.light_energy = 0.08
	relleno.rotation_degrees = Vector3(-20, -140, 0)
	_vp.add_child(relleno)

	# cámara: mira al centro del cuerpo desde el "sur" de la pantalla
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = encuadre
	_cam.near = 0.05
	_cam.far = 50.0
	var centro := Vector3(0, encuadre * 0.4, 0)
	var e := deg_to_rad(elevacion)
	_cam.position = centro + Vector3(0, sin(e), cos(e)) * 10.0
	_vp.add_child(_cam)
	_cam.look_at(centro, Vector3.UP)

	_raiz = Node3D.new()
	_vp.add_child(_raiz)
	if modelo:
		var m := modelo.instantiate()
		_preparar_materiales(m)
		_raiz.add_child(m)
		var aps := m.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			_ap = aps[0]
			_detectar_idle()
			# Algunos modelos traen caminar/correr sin bucle: el héroe se pararía
			# en el último fotograma. Los ciclos siempre se repiten.
			for nombre in ["idle", "idle_unarmed", "walk", "walk_back", "walk_left", "walk_right", "crouch_idle", "crouch_walk", "crouch_walk_back", "crouch_walk_left", "crouch_walk_right", "defense_walk", "defense_walk_back", "defense_walk_left", "defense_walk_right", "block", "run", "run_back", "run_fijado", "run_back_fijado", "cast_walk"]:
				if tiene(nombre):
					_ap.get_animation(animaciones[nombre]).loop_mode = Animation.LOOP_LINEAR
		_preparar_estela(m)
		_staff = m.find_child("staff", true, false)
		if _staff:
			_staff_rest = _staff.transform
		_crear_ataques_combo()
		_crear_estocada()
		if _ap:
			var creado := ArbolAnimacion.crear(_ap, animaciones, pose_reposo)
			_arbol = creado[0]
			_entradas = creado[1]

	texture = _vp.get_texture()
	scale = Vector2.ONE / resolucion
	# los pies (origen del modelo) en el origen del sprite
	offset = -_cam.unproject_position(Vector3.ZERO)


## Algunos modelos pintan el color en los vértices en vez de en una textura.
## Godot no lo activa al importar: sin esto el cuerpo sale de un color plano.
func _preparar_materiales(raiz_modelo: Node) -> void:
	for mi in raiz_modelo.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			if arrays.size() <= Mesh.ARRAY_COLOR or arrays[Mesh.ARRAY_COLOR] == null:
				continue
			var mat: Material = mi.get_active_material(i)
			if mat is BaseMaterial3D:
				(mat as BaseMaterial3D).vertex_color_use_as_albedo = true


## Prepara la estela del ataque. Si el modelo trae la malla `Estela` (pastor)
## se usa la original; si no (Brute), se crea una estela de viento procedural
## solo para el héroe, con mallas de arco propias. En ambos casos el material
## vive en `_estela_mat` y lo enciende `_actualizar` durante la fase de golpe.
func _preparar_estela(raiz_modelo: Node) -> void:
	if tipo_estela == DefinicionCuerpo.Estela.NINGUNA:
		return
	_estela = raiz_modelo.find_child("Estela", true, false)
	var auto := tipo_estela == DefinicionCuerpo.Estela.AUTO
	var usa_modelo := tipo_estela == DefinicionCuerpo.Estela.MODELO \
		or (auto and _estela != null)
	if usa_modelo:
		if _estela == null:
			return
		var mi := _estela as MeshInstance3D
		if mi:
			var mat := ShaderMaterial.new()
			mat.shader = ESTELA_SHADER
			mat.set_shader_parameter("progreso", 0.0)
			mat.set_shader_parameter("cola", 0.72)
			mat.set_shader_parameter("intensidad", 0.0)
			mi.set_surface_override_material(0, mat)
			_estela_mat = mat
		_estela.visible = false
		_crear_estelas_verticales()
		_crear_estela_estocada()
		return
	if tipo_estela == DefinicionCuerpo.Estela.MODELO:
		return
	# Sin malla en el GLB: estela de viento procedural. Necesita fases de
	# ataque para saber cuándo revelarse; los enemigos de un solo golpe se
	# quedan sin ella salvo que usen la malla del modelo.
	if not usar_fases_ataque:
		return
	_estela_mat = ESTELA_VIENTO.material()
	_crear_estelas_viento(raiz_modelo)


## Estela de la estocada: una cinta fina y larga en el plano del suelo que se
## revela desde la mano hasta la punta. Reutiliza el material de la estela.
func _crear_estela_estocada() -> void:
	if _estela == null or _estela_mat == null or _raiz == null:
		return
	var verts := PackedVector3Array([
		Vector3(-0.32, 1.00, 0.20),
		Vector3(-0.10, 1.00, 2.80),
		Vector3(0.10, 1.00, 2.80),
		Vector3(0.32, 1.00, 0.20),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
	])
	var colores := PackedColorArray([
		Color(0.70, 0.88, 1.0, 1.0), Color(0.70, 0.88, 1.0, 1.0),
		Color(0.70, 0.88, 1.0, 1.0), Color(0.70, 0.88, 1.0, 1.0),
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colores
	arrays[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_estela_estocada = MeshInstance3D.new()
	_estela_estocada.name = "EstelaEstocada"
	_estela_estocada.mesh = malla
	_estela_estocada.material_override = _estela_mat
	_estela_estocada.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_estela_estocada.visible = false
	_raiz.add_child(_estela_estocada)


## Crea las estelas de los mandobles verticales reutilizando la rejilla de la
## malla original (UV, colores e índices) y llevando cada vértice a un abanico
## que sigue el arco del bastón en el plano del mandoble.
func _crear_estelas_verticales() -> void:
	if _estela == null or _estela_mat == null:
		return
	var mi := _estela as MeshInstance3D
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return
	var arr := mi.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	_estela_vert = MeshInstance3D.new()
	_estela_vert.name = "EstelaMandoble"
	_estela_vert.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_estela_vert.material_override = _estela_mat
	_estela_vert.visible = false
	_raiz.add_child(_estela_vert)
	for nombre in ESTELA_ARCOS:
		var arco: Array = ESTELA_ARCOS[nombre]
		var posiciones := PackedVector3Array()
		posiciones.resize(uvs.size())
		for i in uvs.size():
			var ang := deg_to_rad(lerpf(float(arco[0]), float(arco[1]), uvs[i].x))
			# en la malla original v=0 es el borde exterior y v=1 el interior.
			var radio := lerpf(ESTELA_RADIO_INT, ESTELA_RADIO_EXT, 1.0 - uvs[i].y)
			# Abanico en el plano de la pantalla (X-Y): el efecto se dibuja
			# siempre de cara a la cámara, como en un juego 2D.
			var dir := Vector3(sin(ang), cos(ang), 0.0)
			posiciones[i] = ESTELA_PIVOTE + dir * radio
		var arrays := arr.duplicate()
		arrays[Mesh.ARRAY_VERTEX] = posiciones
		var malla := ArrayMesh.new()
		malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_estela_verts[nombre] = malla


## Crea las tres mallas de viento de los ataques del héroe. Comparten un único
## Crea la malla de viento del héroe. La geometría y el muestreo viven en
## `EstelaViento`; aquí solo se monta el nodo y se guardan las mallas y rangos.
func _crear_estelas_viento(raiz_modelo: Node) -> void:
	if _estela_mat == null or _raiz == null:
		return
	_estela_vert = MeshInstance3D.new()
	_estela_vert.name = "EstelaViento"
	_estela_vert.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_estela_vert.material_override = _estela_mat
	_estela_vert.visible = false
	_raiz.add_child(_estela_vert)
	_estela_trayectorias = ESTELA_VIENTO.trayectorias(raiz_modelo, _raiz, _ap,
		animaciones, fases_golpe, impactos_golpe, _estela_rangos, rangos_estela)
	for nombre in ESTELA_VIENTO.ARCOS:
		if _estela_trayectorias.has(nombre):
			_estela_verts[nombre] = ESTELA_VIENTO.malla(
				_estela_trayectorias[nombre], _yaw, _cam)
			_estela_yaw[nombre] = _yaw
		else:
			_estela_verts[nombre] = ESTELA_VIENTO.malla_respaldo(nombre)
			var tramo: Array = fases_golpe.get(nombre, [0.0, 1.0])
			_estela_rangos[nombre] = [float(tramo[0]), float(tramo[1])]

## Deja lista la estela que corresponde a la acción (la original para el primer
## ataque) y reinicia su revelado.
func _usar_estela(nombre: String) -> void:
	var nodo: MeshInstance3D = null
	_estela_trayectoria_actual = false
	_estela_linger = 0.0
	if not estela_activa:
		# El ataque pide no tener estela (`DefinicionAtaque.estela = false`).
		pass
	elif animacion_forzada == "estocada" or nombre == "estocada":
		nodo = _estela_estocada
	elif nombre == "attack" and _estela != null and _nombre_animacion(nombre) == "attack":
		# La estela original es del barrido hecho a mano. El clip retargeteado
		# (attack_fbx) se prueba sin ella para ver solo el movimiento.
		nodo = _estela as MeshInstance3D
	elif _estela_verts.has(nombre):
		nodo = _estela_vert
		_estela_trayectoria_actual = _estela_trayectorias.has(nombre)
		if _estela_trayectoria_actual:
			# La trayectoria real se proyecta para el rumbo actual: así el
			# hachazo se ve bien mire hacia donde mire el héroe.
			var yaw_previo = _estela_yaw.get(nombre)
			if yaw_previo == null or absf(wrapf(_yaw - float(yaw_previo), -PI, PI)) > 0.02:
				_estela_verts[nombre] = ESTELA_VIENTO.malla(
					_estela_trayectorias[nombre], _yaw, _cam)
				_estela_yaw[nombre] = _yaw
		_estela_vert.mesh = _estela_verts[nombre]
	_estela_actual = nodo
	# Las estelas comparten material: solo puede verse la que toca.
	if _estela:
		_estela.visible = false
	if _estela_vert:
		_estela_vert.visible = false
	if _estela_estocada:
		_estela_estocada.visible = false
	if _estela_actual and _estela_mat:
		_estela_actual.visible = true
		_estela_mat.set_shader_parameter("progreso", 0.0)
		_estela_mat.set_shader_parameter("intensidad", 0.0)


## Calcula los tiempos de un ataque: duración del golpe (a la velocidad de
## siempre), reparto de la carga y el reposo, y momento del impacto. La carga
## recortada de un golpe (carga_primer_ataque) acorta el ataque; el reposo no
## se alarga para compensar. Sin reposo, el resto de la animación se reproduce
## como seguimiento rápido.
func _datos_de_ataque(nombre: String) -> Dictionary:
	var n := _nombre_animacion(nombre)
	if _ap == null or n == "" or not _ap.has_animation(n):
		return {}
	var anim := _ap.get_animation(n)
	# Las fases se buscan por la animación real (attack_fbx, estocada...), para
	# que un mismo ataque lógico pueda usar clips con golpes en sitios distintos.
	var tramo: Array = fases_golpe.get(n, fases_golpe.get(nombre, [0.0, 1.0]))
	var ini := float(tramo[0])
	var fin := float(tramo[1])
	# Modelo estándar: anticipación + activo + recuperación en segundos. El clip
	# se retima así: [0, contacto] dura la anticipación, [contacto, fin] el tramo
	# activo y [fin, len] la recuperación. El contacto es `impactos_golpe`
	# (fracción del clip), no el inicio del barrido: si no, el golpe entra
	# cuando el arma aún está cargando.
	if usar_ventanas:
		var activo_s := maxf(activo, 0.001)
		var rec := maxf(recuperacion, 0.0)
		var frac_contacto := float(impactos_golpe.get(
			n, impactos_golpe.get(nombre, (ini + fin) * 0.5)))
		var contacto := clampf(frac_contacto, ini, fin)
		return {
			"ini": ini, "fin": fin, "len": anim.length,
			"golpe": activo_s, "carga": maxf(anticipacion, 0.0), "reposo": 0.0,
			"seguimiento": rec, "total": maxf(anticipacion, 0.0) + activo_s + rec,
			"impacto": maxf(anticipacion, 0.0), "contacto": contacto, "explicito": true,
		}
	var vel := maxf(float(velocidades.get(nombre, 1.0)), 0.001)
	var golpe := maxf((fin - ini) * anim.length / vel, 0.001)
	var resto := maxf(duracion_ataque - golpe, 0.0)
	var carga_base := resto * fraccion_carga
	var carga := carga_base * float(carga_ataque.get(nombre, 1.0))
	var con_reposo := bool(reposo_ataque.get(nombre, true)) or nombre == reposo_forzado
	var reposo := (resto - carga_base) if con_reposo else 0.0
	var seguimiento := 0.0
	if not con_reposo:
		seguimiento = maxf((1.0 - fin) * anim.length / vel, 0.0)
	var total := carga + golpe + seguimiento + reposo
	var frac_impacto := float(impactos_golpe.get(n, impactos_golpe.get(nombre, (ini + fin) * 0.5)))
	var u := clampf((frac_impacto - ini) / maxf(fin - ini, 0.001), 0.0, 1.0)
	# Impacto en segundos: alarga o acorta la carga para que el arma golpee en
	# ese instante. `impactos_golpe` sigue mandando cuando el valor es 0.
	if retardo_impacto > 0.0:
		var nueva_carga := retardo_impacto - u * golpe
		if nueva_carga > carga:
			carga = nueva_carga
			if con_reposo:
				reposo = maxf(total - carga - golpe - seguimiento, 0.0)
			total = carga + golpe + seguimiento + reposo
		elif nueva_carga >= 0.0:
			carga = nueva_carga
			total = carga + golpe + seguimiento + reposo
	return {
		"ini": ini, "fin": fin, "len": anim.length,
		"golpe": golpe, "carga": carga, "reposo": reposo,
		"seguimiento": seguimiento, "total": total,
		"impacto": carga + u * golpe,
	}


## Tiempo (segundos desde el inicio del ataque) en que el arma contacta.
## Con ventana de carga abierta: durante la ventana el reloj avanza a
## `carga_ventana_escala`; si el clip llega al contacto antes de agotar
## `duracion_ventana_carga`, manda el contacto; si se agota antes, el cuerpo
## vuelve a velocidad normal desde el reloj alcanzado (y el combate libera el
## golpe al máximo). Si se soltó dentro, sigue a velocidad normal desde la
## salida. El resto de ataques devuelve el impacto de `_ataque_datos`.
func _tiempo_impacto_ataque() -> float:
	var d := _ataque_datos
	if d.is_empty():
		return 0.0
	if _ventana_carga_activa:
		var a := maxf(float(d.get("carga", 0.0)), 0.0)
		if _ventana_salida_t >= 0.0:
			return _ventana_salida_t + maxf(a - _ventana_clock_salida, 0.0)
		if carga_ventana_escala > 0.0:
			var t_contacto := _ventana_t_inicio \
				+ (a - _ventana_clock_inicio) / carga_ventana_escala
			var t_fin_ventana := _ventana_t_inicio \
				+ maxf(duracion_ventana_carga, 0.001)
			if t_contacto <= t_fin_ventana:
				return t_contacto
			var reloj_fin := minf(a, _ventana_clock_inicio \
				+ carga_ventana_escala * maxf(duracion_ventana_carga, 0.0))
			return t_fin_ventana + maxf(a - reloj_fin, 0.0)
	return float(d.get("impacto", 0.0))


## Tiempo en que termina la fase de golpe (impacto + tramo activo).
func _tiempo_fin_golpe_ataque() -> float:
	var golpe := maxf(float(_ataque_datos.get("golpe", 0.001)), 0.001)
	return _tiempo_impacto_ataque() + golpe


## Tiempo total del ataque en curso, incluida la ventana de cámara lenta si la
## hay y no se soltó antes.
func _tiempo_total_ataque() -> float:
	var d := _ataque_datos
	if d.is_empty():
		return 0.0
	if _ventana_carga_activa:
		return _tiempo_fin_golpe_ataque() + maxf(float(d.get("seguimiento", 0.0)), 0.0)
	return float(d.get("total", duracion_ataque))


## Posición de la animación (segundos) para un instante del ataque.
## La carga acelera hacia el golpe, el seguimiento remata y el reposo se frena.
func _posicion_ataque(t: float) -> float:
	var d := _ataque_datos
	if d.is_empty():
		return 0.0
	var carga := float(d["carga"])
	var golpe := float(d["golpe"])
	var largo := float(d["len"])
	# Las fases están en fracción del clip; el seek del AnimationTree va en
	# segundos. Sin multiplicar por `len`, un clip de 2,4 s buscaba el segundo
	# 0,40 (16,7 % del clip) en vez del 40 %: el golpe entraba en la carga.
	var ini := float(d["ini"]) * largo
	var fin := float(d["fin"]) * largo
	var explicito := bool(d.get("explicito", false))
	var contacto := float(d.get("contacto", d["ini"])) * largo
	if _ventana_carga_activa and explicito:
		var a := maxf(carga, 0.0)
		var k := maxf(curva_carga, 0.01)
		var t_impacto := _tiempo_impacto_ataque()
		var t_fin := _tiempo_fin_golpe_ataque()
		if t <= t_impacto:
			if a <= 0.0:
				return contacto
			var reloj := _clock_ventana(t)
			var u := clampf(reloj / a, 0.0, 1.0)
			return contacto * pow(u, k)
		if t <= t_fin:
			var u := clampf((t - t_impacto) / maxf(golpe, 0.001), 0.0, 1.0)
			return lerpf(contacto, fin, u)
		var rec := maxf(float(d.get("seguimiento", 0.0)), 0.0)
		if rec <= 0.0:
			return largo
		var u_rec := clampf((t - t_fin) / rec, 0.0, 1.0)
		return lerpf(fin, largo, u_rec)
	if t <= carga:
		if carga <= 0.0:
			return contacto if explicito else ini
		var u := t / carga
		if explicito:
			# Del inicio del clip al contacto visual, repartido en la anticipación.
			# La curva >1 deja el arranque más lento (carga visible) y recupera
			# antes del contacto, que sigue en el mismo instante.
			return lerpf(0.0, contacto, pow(clampf(u, 0.0, 1.0), maxf(curva_carga, 0.01)))
		return ini * u * u
	if t <= carga + golpe:
		var u := (t - carga) / maxf(golpe, 0.001)
		return lerpf(contacto if explicito else ini, fin, u)
	var t2 := t - carga - golpe
	var seguimiento := float(d.get("seguimiento", 0.0))
	if t2 <= seguimiento:
		var u := t2 / maxf(seguimiento, 0.001)
		return lerpf(fin, largo, u)
	var reposo := float(d["reposo"])
	if reposo <= 0.0:
		return largo
	var u := clampf((t2 - seguimiento) / reposo, 0.0, 1.0)
	return lerpf(fin, largo, 1.0 - (1.0 - u) * (1.0 - u))


## Reloj de ataque (segundos de preparación) en el instante real `t` con la
## ventana de cámara lenta activa: antes de la ventana es `t`, dentro avanza a
## `carga_ventana_escala` y tras soltar sigue a velocidad normal desde el reloj
## alcanzado. Nunca pasa del contacto (`carga`).
func _clock_ventana(t: float) -> float:
	var a := maxf(float(_ataque_datos.get("carga", 0.0)), 0.0)
	if t < _ventana_t_inicio:
		return minf(maxf(t, 0.0), a)
	var reloj := _ventana_clock_inicio
	if _ventana_salida_t >= 0.0 and t > _ventana_salida_t:
		reloj = _ventana_clock_salida + (t - _ventana_salida_t)
	else:
		reloj += carga_ventana_escala * (t - _ventana_t_inicio)
	return minf(maxf(reloj, 0.0), a)


## Arranca el reloj del ataque por fases (la animación la mueve _process).
func _empezar_reloj_ataque(nombre: String, origen := "") -> void:
	_ataque_nombre = nombre
	_ataque_datos = _datos_de_ataque(nombre)
	_t_ataque = 0.0
	_golpe_avisado = false
	_fin_golpe_avisado = false
	_ventana_carga_activa = false
	_ventana_salida_t = -1.0
	_ventana_clock_salida = 0.0
	_ventana_t_inicio = 0.0
	_ventana_clock_inicio = 0.0
	if usar_ventana_carga and bool(_ataque_datos.get("explicito", false)):
		var a := maxf(float(_ataque_datos.get("carga", 0.0)), 0.0)
		var contacto_frac := float(_ataque_datos.get("contacto", 0.0))
		var k := maxf(curva_carga, 0.01)
		if contacto_frac > 0.0:
			var f := clampf(carga_ventana_clip_inicio, 0.0, contacto_frac)
			_ventana_clock_inicio = a * pow(f / contacto_frac, 1.0 / k)
		_ventana_t_inicio = _ventana_clock_inicio
		_ventana_carga_activa = a > 0.0 and duracion_ventana_carga > 0.0 \
			and carga_ventana_escala > 0.0 and _ventana_clock_inicio < a
	_usar_estela(nombre)
	# La posición la marca el reloj cada frame (escala 0 + seek).
	_ir(ArbolAnimacion.entrada_de(_nombre_animacion(nombre)), _mezcla(nombre, origen), 0.0, 0.0)


## Reinicia el estado de la ventana de cámara lenta (al cortar o reiniciar el
## ataque). No toca el reloj general del ataque.
func reiniciar_ventana_carga() -> void:
	_ventana_carga_activa = false
	_ventana_salida_t = -1.0
	_ventana_clock_salida = 0.0
	_ventana_t_inicio = 0.0
	_ventana_clock_inicio = 0.0


## Suelta la ventana de cámara lenta del ataque cargado:
## - soltar antes de la ventana: el ataque sigue a velocidad normal sin ella.
## - soltar dentro (o liberación automática al agotar la duración): se guarda
##   el reloj de ataque alcanzado y se continúa a velocidad normal desde ahí
##   hasta el contacto, sin congelar ni cancelar. La duración y la escala de la
##   ventana son independientes; si el clip llegó al contacto antes de agotarla,
##   el impacto ya se ha emitido.
func soltar_carga_ataque(al_max := false) -> void:
	if not _ventana_carga_activa or _ventana_salida_t >= 0.0:
		return
	var d := _ataque_datos
	if d.is_empty():
		return
	var a := maxf(float(d.get("carga", 0.0)), 0.0)
	var t := _t_ataque
	if t < _ventana_t_inicio:
		# Soltó antes de entrar: el golpe sigue sin ventana de cámara lenta.
		_ventana_carga_activa = false
		_ventana_salida_t = -1.0
		return
	var transcurrido := t - _ventana_t_inicio
	if al_max:
		transcurrido = minf(transcurrido, maxf(duracion_ventana_carga, 0.0))
	_ventana_clock_salida = minf(a, _ventana_clock_inicio \
		+ carga_ventana_escala * maxf(transcurrido, 0.0))
	_ventana_salida_t = t


## Nombre real de la animación del modelo para un golpe lógico.
func _nombre_animacion(nombre: String) -> String:
	if animacion_forzada != "" and nombre in fases_golpe:
		return animacion_forzada
	return animaciones.get(nombre, "")


## Cierra el ataque actual y avisa a quien lo pedía.
func _terminar_reloj_ataque() -> void:
	if _ataque_nombre == "":
		return
	var logico := _ataque_nombre
	_ataque_nombre = ""
	_ataque_datos = {}
	_t_ataque = 0.0
	reiniciar_ventana_carga()
	_anim = ""
	if _estela_actual and _estela_mat:
		_estela_mat.set_shader_parameter("intensidad", 0.0)
		_estela_actual.visible = false
	accion_terminada.emit(logico)


## Crea los mandobles 2 (subida) y 3 (bajada hasta el suelo) si el modelo no
## los trae ya. Se añaden a la biblioteca del AnimationPlayer.
func _crear_ataques_combo() -> void:
	if _ap == null:
		return
	var lib := _ap.get_animation_library("")
	if lib == null:
		return
	var nombre2: String = animaciones.get("attack2", "")
	if nombre2 != "" and not _ap.has_animation(nombre2):
		lib.add_animation(nombre2, _anim_mandoble(true))
	var nombre3: String = animaciones.get("attack3", "")
	if nombre3 != "" and not _ap.has_animation(nombre3):
		lib.add_animation(nombre3, _anim_mandoble(false))


## Genera un mandoble vertical: barrido del brazo derecho en el plano sagital.
## subida = de abajo a arriba; si no, de arriba a abajo hasta el suelo.
func _anim_mandoble(subida: bool) -> Animation:
	var an := Animation.new()
	an.step = 1.0 / 30.0
	if subida:
		# Mandoble 2: se agacha y lleva el bastón atrás para subirlo en un arco
		# amplio que pasa por delante (a la altura del pecho) antes de acabar
		# encima de la cabeza. El bastón se desliza en la mano para que la punta
		# llegue tan lejos como en el primer ataque.
		an.length = 1.10
		_pista_rot(an, "world/root/hips", [
			[0.0, Vector3.ZERO], [0.20, Vector3(0, 0, -7)], [0.42, Vector3(0, 0, 9)],
			[0.64, Vector3(0, 0, 3)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest", [
			[0.0, Vector3.ZERO], [0.12, Vector3(10, -8, 0)], [0.22, Vector3(14, -10, 0)],
			[0.30, Vector3(0, 4, 0)], [0.40, Vector3(15, 12, 0)],
			[0.52, Vector3(18, 16, 0)], [0.72, Vector3(4, 8, 0)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR", [
			[0.0, Vector3.ZERO], [0.10, Vector3(-32, 10, 0)], [0.22, Vector3(-50, 14, 0)],
			[0.31, Vector3(-68, 8, 0)], [0.40, Vector3(-92, 2, 0)],
			[0.50, Vector3(-120, -4, 0)], [0.62, Vector3(-158, -10, 0)],
			[0.74, Vector3(-140, -6, 0)], [0.90, Vector3(-60, 0, 0)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR", [
			[0.0, Vector3.ZERO], [0.22, Vector3(16, 0, 0)], [0.38, Vector3(4, 0, 0)],
			[0.50, Vector3(-12, 0, 0)], [0.72, Vector3(0, 0, 0)], [1.10, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armL", [
			[0.0, Vector3.ZERO], [0.22, Vector3(16, 0, 0)],
			[0.44, Vector3(34, 0, 0)], [0.64, Vector3(20, 0, 0)], [1.10, Vector3.ZERO],
		])
		# El bastón se desliza en la mano durante el golpe (como en el ataque 1).
		_pista_pos(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3(0, -0.045, -0.23)], [0.22, Vector3(0, -0.045, -0.30)],
			[0.38, Vector3(0, -0.045, -0.78)], [0.48, Vector3(0, -0.045, -0.80)],
			[0.62, Vector3(0, -0.045, -0.60)], [0.86, Vector3(0, -0.045, -0.28)],
			[1.10, Vector3(0, -0.045, -0.23)],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3.ZERO], [0.22, Vector3(10, 0, 0)], [0.38, Vector3(-16, 0, 0)],
			[0.50, Vector3(-12, 0, 0)], [0.72, Vector3(4, 0, 0)], [1.10, Vector3.ZERO],
		])
	else:
		# Mandoble 3: sube el bastón sobre la cabeza y lo deja caer en diagonal
		# hasta clavarlo en el suelo, lo más lejos posible del cuerpo. El pecho
		# acompaña la bajada y el bastón se desliza en la mano para alcanzar la
		# misma distancia que el primer ataque.
		an.length = 1.40
		_pista_rot(an, "world/root/hips", [
			[0.0, Vector3.ZERO], [0.24, Vector3(0, 0, -9)], [0.48, Vector3(0, 0, 7)],
			[0.74, Vector3(0, 0, 3)], [1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest", [
			[0.0, Vector3.ZERO], [0.14, Vector3(-14, -7, 0)], [0.26, Vector3(-20, -9, 0)],
			[0.34, Vector3(8, 4, 0)], [0.44, Vector3(26, 10, 0)],
			[0.52, Vector3(34, 12, 0)], [0.64, Vector3(22, 8, 0)],
			[0.88, Vector3(8, 3, 0)], [1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR", [
			[0.0, Vector3.ZERO], [0.14, Vector3(-150, 8, 0)], [0.26, Vector3(-172, 6, 0)],
			[0.34, Vector3(-134, 0, 0)], [0.42, Vector3(-104, 0, 0)],
			[0.48, Vector3(-90, 0, 0)], [0.56, Vector3(-76, 0, 0)],
			[0.70, Vector3(-40, 0, 0)], [0.88, Vector3(-14, 0, 0)],
			[1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR", [
			[0.0, Vector3.ZERO], [0.14, Vector3(28, 0, 0)], [0.26, Vector3(20, 0, 0)],
			[0.44, Vector3(0, 0, 0)], [0.48, Vector3(-8, 0, 0)],
			[0.72, Vector3(4, 0, 0)], [1.40, Vector3.ZERO],
		])
		_pista_rot(an, "world/root/hips/chest/armL", [
			[0.0, Vector3.ZERO], [0.14, Vector3(40, 0, 0)], [0.36, Vector3(-14, 0, 0)],
			[0.50, Vector3(16, 0, 0)], [0.82, Vector3(8, 0, 0)], [1.40, Vector3.ZERO],
		])
		# El bastón se desliza en la mano para que la punta llegue lejos y al suelo.
		_pista_pos(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3(0, -0.045, -0.23)], [0.26, Vector3(0, -0.045, -0.30)],
			[0.36, Vector3(0, -0.045, -0.62)], [0.48, Vector3(0, -0.045, -0.80)],
			[0.56, Vector3(0, -0.045, -0.74)], [0.72, Vector3(0, -0.045, -0.48)],
			[0.94, Vector3(0, -0.045, -0.28)], [1.40, Vector3(0, -0.045, -0.23)],
		])
		_pista_rot(an, "world/root/hips/chest/armR/elbowR/staff", [
			[0.0, Vector3.ZERO], [0.26, Vector3.ZERO], [0.36, Vector3(-10, 0, 0)],
			[0.46, Vector3(-18, 0, 0)], [0.54, Vector3(-14, 0, 0)],
			[0.72, Vector3(-4, 0, 0)], [0.94, Vector3.ZERO], [1.40, Vector3.ZERO],
		])
	return an


## Crea la estocada si el modelo no la trae: un empuje recto del bastón hacia
## delante, más rápido y con menos arco que los mandobles.
func _crear_estocada() -> void:
	if _ap == null:
		return
	var lib := _ap.get_animation_library("")
	if lib == null:
		return
	# Solo el modelo con jerarquía del pastor (nodo `staff`) usa estas pistas.
	# Warrok no tiene `staff` y se quedaría con 7 pistas sin resolver.
	if not _ap.has_animation("estocada") and _staff != null:
		lib.add_animation("estocada", _anim_estocada())


func _anim_estocada() -> Animation:
	var an := Animation.new()
	an.step = 1.0 / 30.0
	an.length = 0.90
	# La cadera acompaña el empuje y el pecho se echa hacia delante.
	_pista_rot(an, "world/root/hips", [
		[0.0, Vector3.ZERO], [0.18, Vector3(0, 0, -6)], [0.38, Vector3(0, 0, 5)],
		[0.58, Vector3(0, 0, 2)], [0.90, Vector3.ZERO],
	])
	_pista_rot(an, "world/root/hips/chest", [
		[0.0, Vector3.ZERO], [0.16, Vector3(-10, -4, 0)], [0.32, Vector3(16, 4, 0)],
		[0.46, Vector3(20, 2, 0)], [0.62, Vector3(10, 0, 0)], [0.90, Vector3.ZERO],
	])
	# El brazo derecho pasa de atrás a extenderse recto hacia el frente.
	_pista_rot(an, "world/root/hips/chest/armR", [
		[0.0, Vector3.ZERO], [0.16, Vector3(-25, 8, 0)], [0.32, Vector3(-78, 0, 0)],
		[0.46, Vector3(-92, 0, 0)], [0.58, Vector3(-88, 0, 0)], [0.90, Vector3.ZERO],
	])
	_pista_rot(an, "world/root/hips/chest/armR/elbowR", [
		[0.0, Vector3.ZERO], [0.16, Vector3(18, 0, 0)], [0.32, Vector3(-6, 0, 0)],
		[0.46, Vector3(-12, 0, 0)], [0.90, Vector3.ZERO],
	])
	_pista_rot(an, "world/root/hips/chest/armL", [
		[0.0, Vector3.ZERO], [0.16, Vector3(18, 0, 0)], [0.36, Vector3(34, 0, 0)],
		[0.58, Vector3(12, 0, 0)], [0.90, Vector3.ZERO],
	])
	# El bastón se desliza en la mano y la punta sale muy adelante.
	_pista_pos(an, "world/root/hips/chest/armR/elbowR/staff", [
		[0.0, Vector3(0, -0.045, -0.23)], [0.16, Vector3(0, -0.045, -0.26)],
		[0.32, Vector3(0, -0.045, -0.78)], [0.46, Vector3(0, -0.045, -0.96)],
		[0.58, Vector3(0, -0.045, -0.92)], [0.90, Vector3(0, -0.045, -0.23)],
	])
	_pista_rot(an, "world/root/hips/chest/armR/elbowR/staff", [
		[0.0, Vector3.ZERO], [0.16, Vector3(8, 0, 0)], [0.32, Vector3(-8, 0, 0)],
		[0.46, Vector3(-12, 0, 0)], [0.58, Vector3(-6, 0, 0)], [0.90, Vector3.ZERO],
	])
	return an


func _pista_rot(an: Animation, ruta: String, claves: Array) -> void:
	var t := an.add_track(Animation.TYPE_ROTATION_3D)
	an.track_set_path(t, NodePath(ruta))
	for c in claves:
		var e: Vector3 = c[1]
		var q := Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
		an.track_insert_key(t, float(c[0]), q)


func _pista_pos(an: Animation, ruta: String, claves: Array) -> void:
	var t := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(t, NodePath(ruta))
	for c in claves:
		an.track_insert_key(t, float(c[0]), c[1])


func _process(delta: float) -> void:
	_actualizar(delta)
	if _arbol and _arbol.active:
		_arbol.advance(delta)
		_comprobar_fin()


## Todo lo del frame antes de avanzar el árbol: giro, pose retenida, reloj
## del ataque por fases y estelas.
func _actualizar(delta: float) -> void:
	var dif := wrapf(_yaw_obj - _yaw, -PI, PI)
	var paso := deg_to_rad(giro) * delta
	_yaw = _yaw_obj if absf(dif) <= paso else _yaw + signf(dif) * paso
	_raiz.rotation.y = _yaw
	# El abanico se queda de cara a la cámara (2.5D). La trayectoria real ya
	# está proyectada al rumbo actual, así que no se espeja; el abanico de
	# respaldo sí se refleja hacia el lado al que mira el artzai.
	if _estela_vert:
		_estela_vert.rotation.y = -_yaw
		if not _estela_trayectoria_actual:
			_estela_vert.scale.x = -1.0 if sin(_yaw) < -0.03 else 1.0
		else:
			_estela_vert.scale.x = 1.0
	if _arbol and _retener >= 0.0 and not _retenida and _entrada != "" \
			and _posicion() >= _retener:
		_retenida = true
		_aplicar_escala()
	if _ataque_nombre != "" and _ap:
		_t_ataque += delta
		if not _golpe_avisado and _t_ataque >= _tiempo_impacto_ataque():
			_golpe_avisado = true
			golpe_ataque.emit()
		if not _fin_golpe_avisado and _t_ataque >= _tiempo_fin_golpe_ataque():
			_fin_golpe_avisado = true
			fin_golpe_ataque.emit()
			# Puede haberse encadenado otro ataque: su reloj manda desde ya.
			return
		if _t_ataque >= _tiempo_total_ataque():
			_terminar_reloj_ataque()
		else:
			_buscar(_posicion_ataque(_t_ataque))
	# La estela de trayectoria se revela cuando el clip entra en el tramo de
	# golpe detectado (no en el backswing lento) y se apaga sola al terminarlo.
	if _ataque_nombre != "" and _estela_actual and _estela_mat:
		if _estela_trayectoria_actual and _estela_rangos.has(_ataque_nombre):
			_revelar_estela_trayectoria(delta)
		else:
			var t_impacto := _tiempo_impacto_ataque()
			var fin_golpe := _tiempo_fin_golpe_ataque()
			if _t_ataque <= fin_golpe:
				var p_tiempo := clampf((_t_ataque - t_impacto) / maxf(float(_ataque_datos.get("golpe", 0.001)), 0.001), 0.0, 1.0)
				var fuera := smoothstep(0.0, 0.05, p_tiempo)
				_estela_mat.set_shader_parameter("progreso", p_tiempo)
				_estela_mat.set_shader_parameter("intensidad", fuera)
				_estela_actual.visible = fuera > 0.01
			else:
				var q := clampf((_t_ataque - fin_golpe) / ESTELA_LINGER, 0.0, 1.0)
				_estela_mat.set_shader_parameter("progreso", 1.0)
				_estela_mat.set_shader_parameter("intensidad", 1.0 - q)
				_estela_actual.visible = q < 1.0
	elif _estela_actual and _estela_mat and _anim in fases_golpe and _ap:
		# Ataque sin fases (enemigos): la estela sigue la animación natural.
		var anim := _ap.get_animation(animaciones[_anim])
		if anim and anim.length > 0.0:
			var tramo: Array = fases_golpe[_anim]
			var f := _posicion() / anim.length
			var p := clampf((f - float(tramo[0])) / (float(tramo[1]) - float(tramo[0])), 0.0, 1.0)
			var fuera := smoothstep(0.0, 0.05, p) * (1.0 - smoothstep(0.92, 1.0, p))
			_estela_mat.set_shader_parameter("progreso", p)
			_estela_mat.set_shader_parameter("intensidad", fuera)
			_estela_actual.visible = fuera > 0.01


## Revela la estela de trayectoria mientras el clip recorre el barrido real
## (`_estela_rangos`: del fin del backswing al fin del golpe). Antes del inicio
## no se ve nada; dentro se revela con la posición del clip, así la punta sigue
## a la hoja; al pasar el final se apaga en `ESTELA_VIENTO.FADE`.
func _revelar_estela_trayectoria(delta: float) -> void:
	var rango: Array = _estela_rangos.get(_ataque_nombre, [])
	var anim_nombre := _nombre_animacion(_ataque_nombre)
	if rango.size() < 2 or anim_nombre == "" or _ap == null \
			or not _ap.has_animation(anim_nombre):
		_estela_mat.set_shader_parameter("intensidad", 0.0)
		_estela_actual.visible = false
		return
	var anim := _ap.get_animation(anim_nombre)
	if anim == null or anim.length <= 0.0:
		return
	var ini := float(rango[0])
	var fin := float(rango[1])
	var f := _posicion() / anim.length
	if f < ini:
		_estela_linger = 0.0
		_estela_mat.set_shader_parameter("intensidad", 0.0)
		_estela_actual.visible = false
		return
	if f <= fin:
		_estela_linger = ESTELA_VIENTO.FADE
		var p := clampf((f - ini) / maxf(fin - ini, 0.001), 0.0, 1.0)
		_estela_mat.set_shader_parameter("progreso", p)
		_estela_mat.set_shader_parameter("intensidad", 1.0)
		_estela_actual.visible = true
		return
	_estela_linger = maxf(_estela_linger - delta, 0.0)
	var q := 1.0 - _estela_linger / ESTELA_VIENTO.FADE
	_estela_mat.set_shader_parameter("progreso", 1.0)
	_estela_mat.set_shader_parameter("intensidad", 1.0 - q)
	_estela_actual.visible = q < 1.0


## Si la definición no asigna idle y el modelo trae una acción "idle" o
## "Idle", la usa.
func _detectar_idle() -> void:
	if str(animaciones.get("idle", "")) != "":
		return
	for candidato in ["idle", "Idle", "IDLE"]:
		if _ap.has_animation(candidato):
			animaciones = animaciones.duplicate()   # no tocar la definición
			animaciones["idle"] = candidato
			return


## Nombre lógico de la animación en curso ("" si ninguna).
func animacion_actual() -> String:
	return _anim


## Impacto calculado del ataque en curso (segundos desde que empezó), con el
## retiming del clip ya aplicado. Lo usa la ventana de parry para alinearse con
## el contacto real del hacha y no con la anticipación nominal. 0 = sin ataque.
func impacto_actual() -> float:
	if _ataque_datos.is_empty():
		return 0.0
	return _tiempo_impacto_ataque()


## Ritmo de reproducción extra (1 = normal). La locomoción lo ajusta a la
## velocidad real para que los pies no patinen al acelerar o frenar. Solo se
## aplica a las animaciones de CON_RITMO.
func ajustar_ritmo(f: float) -> void:
	if is_equal_approx(f, _ritmo):
		return
	_ritmo = f
	_aplicar_escala()


## Ritmo de locomoción actual (1 = normal).
func ritmo_actual() -> float:
	return _ritmo


## Entrada activa del árbol ("reposo" para la pose congelada).
func entrada_actual() -> String:
	return _entrada


## Punto sobre la cabeza del modelo, en coordenadas globales 2D: la parte más
## alta de sus mallas (pose de reposo) proyectada con la cámara del cuerpo.
## Sirve para colocar avisos sobre personajes de cualquier tamaño. Devuelve
## Vector2.INF si el modelo no tiene mallas.
func punto_cabeza() -> Vector2:
	if _altura_cabeza < 0.0:
		_altura_cabeza = _medir_altura()
	if _altura_cabeza <= 0.0 or _cam == null:
		return Vector2.INF
	var local := _cam.unproject_position(Vector3(0.0, _altura_cabeza, 0.0)) + offset
	return to_global(local)


## Altura (en unidades 3D, desde los pies) de lo más alto del modelo. Con
## esqueleto, el hueso más alto (en Mixamo, la punta de la cabeza): las mallas
## con skin traen su propia escala y su caja no sirve. Sin esqueleto (modelos
## por jerarquía de nodos), la caja de las mallas.
func _medir_altura() -> float:
	if _raiz == null:
		return 0.0
	var inversa := _raiz.global_transform.affine_inverse()
	var alto := 0.0
	for sk in _raiz.find_children("*", "Skeleton3D", true, false):
		var esqueleto := sk as Skeleton3D
		for b in esqueleto.get_bone_count():
			var pos: Vector3 = (inversa * esqueleto.global_transform * esqueleto.get_bone_global_rest(b)).origin
			alto = maxf(alto, pos.y)
	if alto > 0.0:
		return alto
	for mi in _raiz.find_children("*", "MeshInstance3D", true, false):
		var malla := mi as MeshInstance3D
		if not malla.visible or malla.skin != null:
			continue
		var caja: AABB = inversa * malla.global_transform * malla.get_aabb()
		alto = maxf(alto, caja.end.y)
	return alto


## Guarda una escena con el modelo y su árbol para verlo en el editor.
func exportar_arbol(ruta: String) -> int:
	if _arbol == null:
		return ERR_UNCONFIGURED
	return ArbolAnimacion.exportar(_arbol, _ap, modelo, ruta)


# ------------------------------------------------------- Árbol: control ----

## Tiempo de mezcla al entrar en una animación lógica. Si hay una clave
## `origen>destino`, manda sobre la clave del destino.
func _mezcla(nombre: String, origen := "") -> float:
	if origen != "":
		var par := origen + ">" + nombre
		if mezclas.has(par):
			return float(mezclas[par])
	return float(mezclas.get(nombre, mezclas.get("*", 0.08)))


## Pasa a la entrada del árbol con esta mezcla, velocidad y segundo de inicio.
func _ir(entrada: String, mezcla: float, escala: float, desde: float) -> void:
	if _arbol == null or not _entradas.has(entrada):
		return
	_arbol.active = true
	var trans := _arbol.tree_root.get_node("accion") as AnimationNodeTransition
	trans.xfade_time = mezcla
	_entrada = entrada
	_escala = escala
	_retenida = false
	_fin_avisado = false
	_buscar(desde)
	_aplicar_escala()
	_arbol.set("parameters/accion/transition_request", entrada)


## Salta la entrada activa a este segundo de su animación.
func _buscar(segundo: float) -> void:
	if _arbol and _entrada != "":
		_arbol.set("parameters/%s/seek/seek_request" % _entrada, segundo)


## Velocidad efectiva de la entrada activa: su escala, por el ritmo si es de
## locomoción, y 0 si está retenida.
func _aplicar_escala() -> void:
	if _arbol == null or _entrada == "":
		return
	var e := _escala
	if _anim in CON_RITMO:
		e *= _ritmo
	if _retenida:
		e = 0.0
	_arbol.set("parameters/%s/escala/scale" % _entrada, e)


## Segundo actual de la animación de la entrada activa.
func _posicion() -> float:
	if _arbol == null or _entrada == "":
		return 0.0
	return float(_arbol.get("parameters/%s/anim/current_position" % _entrada))


## Avisa una vez cuando una animación sin bucle llega al final (lo que antes
## era animation_finished del AnimationPlayer). Los ataques por fases los
## cierra su reloj; las retenidas no acaban hasta liberarlas.
func _comprobar_fin() -> void:
	if _fin_avisado or _anim == "" or _ataque_nombre != "" or _retenida:
		return
	var anim_modelo := str(_entradas.get(_entrada, ""))
	if anim_modelo == "" or _entrada == ArbolAnimacion.REPOSO:
		_fin_avisado = true
		return
	var anim := _ap.get_animation(anim_modelo)
	if anim == null or anim.loop_mode != Animation.LOOP_NONE:
		_fin_avisado = true
		return
	if _posicion() >= anim.length - 0.001:
		_fin_avisado = true
		var logico := _anim
		_anim = ""
		accion_terminada.emit(logico)


## Longitud del clip lógico en segundos (sin multiplicar por su velocidad).
func _longitud(nombre: String) -> float:
	var anim := str(animaciones.get(nombre, ""))
	if anim == "" or _ap == null or not _ap.has_animation(anim):
		return 0.0
	return _ap.get_animation(anim).length


## Fase normalizada (0..1) de la entrada activa; sirve para enlazar la
## locomoción sin reiniciar el ciclo.
func _fase_actual() -> float:
	if _ap == null or _entrada == "":
		return 0.0
	var anim_modelo := str(_entradas.get(_entrada, ""))
	if anim_modelo == "":
		return 0.0
	var anim := _ap.get_animation(anim_modelo)
	if anim == null or anim.length <= 0.0:
		return 0.0
	return clampf(_posicion() / anim.length, 0.0, 1.0)


## Duración efectiva de una animación lógica (clip / velocidad), en segundos.
func duracion(nombre: String) -> float:
	var l := _longitud(nombre)
	if l <= 0.0:
		return 0.0
	return l / maxf(float(velocidades.get(nombre, 1.0)), 0.001)


## ¿Tiene el modelo esta animación (nombre lógico)?
func tiene(nombre: String) -> bool:
	var n: String = animaciones.get(nombre, "")
	return _ap != null and n != "" and _ap.has_animation(n)


## Orienta el modelo a un ángulo continuo (radianes; 0 = norte, PI/2 = este),
## sin pasar por las 8 direcciones de las animaciones.
func orientar(angulo: float) -> void:
	_yaw_obj = atan2(sin(angulo), -cos(angulo))
	if not giro_propio:
		_yaw = _yaw_obj


## Pone la animación (nombre lógico) mirando a la dirección 0..7 (n, ne, e...).
func poner(nombre: String, dir: int, al_instante := false) -> void:
	# dirección de pantalla -> dirección sobre el suelo (pantalla arriba = -Z)
	var a := dir * PI / 4.0
	_yaw_obj = atan2(sin(a), -cos(a))
	if al_instante:
		_yaw = _yaw_obj
	if _ap == null:
		return
	if nombre == _anim:
		# Repetir el mismo ataque sin pasar por idle (combo reiniciado,
		# reenganche) debe reiniciar su reloj; si no, hereda el del golpe
		# anterior y el impacto sale antes de tiempo.
		if nombre in fases_golpe and tiene(nombre) and usar_fases_ataque:
			_empezar_reloj_ataque(nombre, nombre)
		return
	var anterior := _anim
	_anim = nombre
	_retener = -1.0
	# El ataque desplaza el baston en la mano: al volver a otra animacion,
	# lo devolvemos a su sitio (tambien si el ataque se interrumpe).
	if _staff and nombre != "attack":
		_staff.transform = _staff_rest
	var es_ataque := nombre in fases_golpe and tiene(nombre)
	if es_ataque and usar_fases_ataque:
		_empezar_reloj_ataque(nombre, anterior)
		return
	# Cualquier otra animación corta el ataque por fases.
	_ataque_nombre = ""
	_ataque_datos = {}
	_t_ataque = 0.0
	reiniciar_ventana_carga()
	if es_ataque:
		# Ataque sin fases (enemigos): estela sobre la animación natural.
		_usar_estela(nombre)
	elif _estela or _estela_vert or _estela_estocada:
		_estela_actual = null
		if _estela:
			_estela.visible = false
		if _estela_vert:
			_estela_vert.visible = false
		if _estela_estocada:
			_estela_estocada.visible = false
		if _estela_mat:
			_estela_mat.set_shader_parameter("intensidad", 0.0)
	if tiene(nombre):
		# La locomoción conserva la fase del ciclo al cambiar de clip (walk a
		# run, laterales, atrás...). Las acciones empiezan desde su inicio.
		var desde := 0.0
		if nombre in CON_RITMO and anterior in CON_RITMO:
			desde = _fase_actual() * _longitud(nombre)
		_ir(ArbolAnimacion.entrada_de(str(animaciones[nombre])), _mezcla(nombre, anterior),
			float(velocidades.get(nombre, 1.0)), desde)
	elif _entradas.has(ArbolAnimacion.REPOSO):
		# Sin animación propia: la pose de caminar congelada, con mezcla.
		_ir(ArbolAnimacion.REPOSO, _mezcla("idle", anterior), 0.0, pose_reposo)
	else:
		# Sin pose de reposo: el árbol se apaga y el modelo vuelve a su pose base.
		if _arbol:
			_arbol.active = false
		_entrada = ""
		for sk in _raiz.find_children("*", "Skeleton3D", true, false):
			sk.reset_bone_poses()


## Congela la animación en curso al llegar al segundo t (p. ej. el brazo
## extendido mientras se mantiene el rayo).
func retener(t: float) -> void:
	_retener = t


## Deja seguir la animación congelada hasta el final.
func liberar() -> void:
	_retener = -1.0
	if _retenida:
		_retenida = false
		_aplicar_escala()
