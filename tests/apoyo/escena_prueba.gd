class_name EscenaPrueba
## Apoyo de tests: lo que un test necesita lo crea él, no lo busca en una
## escena que puede cambiar. Así, si alguien quita o renombra un nodo de la
## escena jugable, los tests no se quedan colgados buscándolo.

const NOMBRE_WARROK := "WarrokPrueba"
const FICHA_WARROK := preload("res://definiciones/warrok.tres")
const FICHA_LOBO := preload("res://definiciones/lobo.tres")


## Enemigo 2D de componentes (CharacterBody2D con `Enemigo`, `Visual`, `Pies`
## y el cuerpo 3D de su ficha), construido en código: las escenas jugables
## `scenes/lobo.tscn` y `scenes/warrok.tscn` son ya personajes 3D.
static func enemigo_2d(definicion: DefinicionPersonaje = null,
		nombre := "EnemigoPrueba") -> Node2D:
	var e := Enemigo.new()
	e.name = nombre
	e.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if definicion != null:
		e.definicion = definicion
	var visual := Node2D.new()
	visual.name = "Visual"
	e.add_child(visual)
	var sombra_pies := Sprite2D.new()
	sombra_pies.name = "SombraPies"
	sombra_pies.scale = Vector2(0.7, 0.45)
	visual.add_child(sombra_pies)
	var sombras := Node2D.new()
	sombras.name = "Sombras"
	sombras.set_script(load("res://scripts/sombra_dinamica.gd"))
	visual.add_child(sombras)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.scale = Vector2(0.42, 0.42)
	visual.add_child(sprite)
	var pies := CollisionShape2D.new()
	pies.name = "Pies"
	var forma := CircleShape2D.new()
	forma.radius = 5.0
	pies.shape = forma
	e.add_child(pies)
	return e


static func warrok_2d(nombre := NOMBRE_WARROK) -> Node2D:
	return enemigo_2d(FICHA_WARROK, nombre)


static func lobo_2d(nombre := "LoboPrueba") -> Node2D:
	return enemigo_2d(FICHA_LOBO, nombre)


## Escena mínima para tests de mecánicas: fondo de 1344×756 (los límites de
## cámara), un `Mundo` con Y-sort, el héroe y un Warrok de sparring. No tiene
## muros ni obstáculos: cada test coloca a los personajes donde necesite.
static func escena_abierta() -> Node2D:
	var escena := Node2D.new()
	escena.name = "EscenaPrueba"
	var noche := CanvasModulate.new()
	noche.name = "Noche"
	noche.color = Color(0.38, 0.42, 0.56, 1)
	escena.add_child(noche)
	var fondo := Sprite2D.new()
	fondo.name = "Fondo"
	fondo.centered = false
	var textura := PlaceholderTexture2D.new()
	textura.size = Vector2(1344, 756)
	fondo.texture = textura
	escena.add_child(fondo)
	var mundo := Node2D.new()
	mundo.name = "Mundo"
	mundo.y_sort_enabled = true
	escena.add_child(mundo)
	var artzai: Node2D = load("res://scenes/artzai.tscn").instantiate()
	artzai.name = "Artzai"
	artzai.position = Vector2(359, 401)
	artzai.set("distancia_voltereta", 110.0)
	artzai.set("sparring", true)
	artzai.set("usar_perspectiva", true)
	mundo.add_child(artzai)
	var warrok: Node2D = warrok_2d("Warrok")
	warrok.position = Vector2(462, 584)
	warrok.set("sparring", true)
	mundo.add_child(warrok)
	return escena


## Warrok móvil (no sparring) para el test, dentro de `Mundo` (o de la raíz si
## la escena no tiene `Mundo`). Si ya se creó en esta escena, devuelve el mismo.
static func warrok_movil(escena: Node, pos := Vector2(900, 500)) -> Node2D:
	var mundo := escena.get_node_or_null("Mundo")
	if mundo == null:
		mundo = escena
	var existente := mundo.get_node_or_null(NOMBRE_WARROK) as Node2D
	if existente != null:
		return existente
	var w: Node2D = warrok_2d(NOMBRE_WARROK)
	w.set("sparring", false)
	w.global_position = pos
	mundo.add_child(w)
	return w

## Escena 2D equivalente a la antigua arena para tests de mecánicas 2D:
## héroe y Warrok visible/activo sin depender de `scenes/arena.tscn`.
static func arena_con_warrok() -> Node2D:
	var escena := escena_abierta()
	var w := escena.get_node_or_null("Mundo/Warrok") as Node2D
	if w != null:
		w.visible = true
		w.position = Vector2(780, 374)
	return escena

