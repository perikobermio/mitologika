extends Node2D
## Onda de aire del tercer golpe: se abre desde los pies del artzai y se
## desvanece al llegar a `radio`. El propio anillo reparte el daño cuando su
## frente alcanza a cada enemigo.
##
## La onda se recorta contra el entorno: lanza rayos en todas las direcciones
## contra los cuerpos estáticos (Muros: casas, quiosco, objetos) y guarda hasta
## dónde puede llegar en cada ángulo. El shader usa ese perfil para detener la
## parte del anillo que choca con una casa u objeto. El daño usa el mismo
## criterio: no atraviesa paredes.
##
## Se dibuja achatada 2:1 para tumbarla sobre el suelo isométrico.

const SHADER := preload("res://shaders/onda.gdshader")
## Rayos del perfil radial que recorta la onda contra muros y objetos.
const RAYOS := 256

@export var radio := 140.0
@export var duracion := 0.90
@export var danio := 20.0
@export var grosor := 0.26
@export var color := Color(0.68, 0.9, 1.0, 1.0)
## Achatado isométrico del anillo (2:1).
@export var achatado := 0.5
## Grupo al que daña la onda. El héroe golpea a `enemigos` y el sparring a
## `heroe`; así la misma onda sirve para ambos y no hay daño cruzado.
@export var grupo_objetivos := "enemigos"
## Quién lanzó la onda. Se pasa como atacante para que el daño también fije
## objetivo y despierte a la IA (aggro), no solo reste PS.
var lanzador: Node
## Ataque que originó la onda (opcional): viaja a `recibir_golpe` para que la
## onda herede su ventana de parry o su condición de golpe de poder.
var ataque: DefinicionAtaque

var _mat: ShaderMaterial
## Enemigos que ya ha alcanzado el frente (para no repetir el daño).
var _golpeados := {}
## Límite normalizado del frente visual en cada ángulo (0..1).
var _limites_visual := PackedFloat32Array()
## Lo mismo para el daño, medido sobre un círculo de radio `radio` en el mundo.
var _limites_dano := PackedFloat32Array()
var _textura_limites: ImageTexture
var _limites_listos := false


func _ready() -> void:
	# A ras de suelo: va dentro de Mundo, antes que los personajes, para que
	# estos se dibujen por encima cuando les pasa por delante.
	z_index = 0
	scale = Vector2(1.0, achatado)
	_limites_visual.resize(RAYOS)
	_limites_dano.resize(RAYOS)
	_limites_visual.fill(1.0)
	_limites_dano.fill(1.0)
	_textura_limites = _textura_de(_limites_visual)
	var rect := ColorRect.new()
	rect.size = Vector2(radio * 2.0, radio * 2.0)
	rect.position = -rect.size * 0.5
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("color", color)
	_mat.set_shader_parameter("grosor", grosor)
	_mat.set_shader_parameter("semilla", randf() * 100.0)
	_mat.set_shader_parameter("progreso", 0.0)
	_mat.set_shader_parameter("limites", _textura_limites)
	rect.material = _mat
	add_child(rect)
	_crear_luz()
	var tw := create_tween()
	tw.tween_method(_avanzar, 0.0, 1.0, duracion)
	tw.tween_callback(queue_free)
	# El estado de física solo es válido dentro de _physics_process.
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if _limites_listos:
		set_physics_process(false)
		return
	_calcular_limites()
	_limites_listos = true
	set_physics_process(false)


## Rayo desde el epicentro hasta el primer cuerpo estático. Devuelve la
## fracción del alcance a la que está el obstáculo (1 si no hay nada).
func _calcular_limites() -> void:
	var espacio := get_world_2d().direct_space_state
	var origen := global_position
	var excluir: Array[RID] = []
	var heroe := get_tree().get_first_node_in_group("heroe")
	if heroe is CollisionObject2D:
		excluir.append((heroe as CollisionObject2D).get_rid())
	for e in get_tree().get_nodes_in_group("enemigos"):
		if e is CollisionObject2D:
			excluir.append((e as CollisionObject2D).get_rid())
	for i in RAYOS:
		var a := -PI + (float(i) + 0.5) / float(RAYOS) * TAU
		# El perfil se indexa por ángulo del plano del suelo: el frente es un
		# círculo de radio `radio` en suelo, achatado en pantalla por ISO.
		var local := Vector2(cos(a), sin(a))
		var mundo_visual := Vector2(local.x, local.y * achatado)
		_limites_visual[i] = _rayo(espacio, origen, mundo_visual.normalized(),
			radio * mundo_visual.length(), excluir)
		var mundo_suelo := ControladorMovimiento.suelo_a_pantalla(local)
		_limites_dano[i] = _rayo(espacio, origen, mundo_suelo.normalized(),
			radio * mundo_suelo.length(), excluir)
	_textura_limites = _textura_de(_limites_visual)
	if _mat:
		_mat.set_shader_parameter("limites", _textura_limites)


func _rayo(espacio: PhysicsDirectSpaceState2D, origen: Vector2, dir: Vector2, largo: float, excluir: Array[RID]) -> float:
	if largo <= 0.001:
		return 0.0
	var q := PhysicsRayQueryParameters2D.create(origen, origen + dir * largo)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.collision_mask = Capas.MUNDO
	q.exclude = excluir
	var hit := espacio.intersect_ray(q)
	if hit.is_empty():
		return 1.0
	if not (hit.get("collider") is StaticBody2D):
		return 1.0
	return clampf(origen.distance_to(hit["position"]) / largo, 0.0, 1.0)


func _textura_de(limites: PackedFloat32Array) -> ImageTexture:
	var img := Image.create(RAYOS, 1, false, Image.FORMAT_RGBA8)
	for i in RAYOS:
		var v := limites[i]
		img.set_pixel(i, 0, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(img)


## Límite de daño en un ángulo del mundo, interpolando los rayos vecinos.
func _limite_dano(ang: float) -> float:
	var u := (ang + PI) / TAU * float(RAYOS)
	var i := int(floor(u))
	var f: float = u - floor(u)
	var a := _limites_dano[posmod(i, RAYOS)]
	var b := _limites_dano[posmod(i + 1, RAYOS)]
	return lerpf(a, b, f)


func _avanzar(p: float) -> void:
	_mat.set_shader_parameter("progreso", p)
	# El daño viaja con el frente: cada objetivo lo recibe al alcanzarlo, y solo
	# si el frente no se ha detenido antes en una pared u objeto.
	for objetivo in get_tree().get_nodes_in_group(grupo_objetivos):
		if not is_instance_valid(objetivo) or not (objetivo is Node2D):
			continue
		if _golpeados.has(objetivo) or objetivo.get("_muerto"):
			continue
		# La onda cubre el mismo radio de suelo en todas las direcciones;
		# la Y de pantalla se deshace con ISO antes de medir.
		var v: Vector2 = ControladorMovimiento.pantalla_a_suelo(
			(objetivo as Node2D).global_position - global_position)
		var d := v.length() / radio
		if d > p:
			continue
		if d > _limite_dano(atan2(v.y, v.x)):
			continue
		_golpeados[objetivo] = true
		if objetivo.has_method("recibir_golpe"):
			# El lanzador viaja como atacante: sin él el cerebro ignora el
			# impacto y el enemigo se retuerce sin fijar objetivo ni alertar.
			objetivo.recibir_golpe(danio, lanzador if is_instance_valid(lanzador) else null,
				ataque)


## Fogonazo de luz en el epicentro para dar peso al golpe.
func _crear_luz() -> void:
	var luz := PointLight2D.new()
	luz.texture = _textura_luz()
	luz.color = Color(0.55, 0.8, 1.0)
	luz.energy = 0.0
	luz.texture_scale = 1.1
	add_child(luz)
	var tw := create_tween()
	tw.tween_property(luz, "energy", 2.0, 0.08)
	tw.tween_property(luz, "energy", 0.0, duracion * 0.7)


static func _textura_luz() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.45, 0.45, 0.45, 1), Color(0, 0, 0, 1)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t
