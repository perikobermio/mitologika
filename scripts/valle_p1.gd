extends Node3D
## Escena jugable 3D del valle de p1 (baserri, cercado, río, puentes y caminos).
##
## El modelo llega desde Blender (`assets/scenes/valle_p1/valle_p1.glb`) con
## mallas proxy `COL_*` en la colección Colisiones. Al arrancar se convierten
## en StaticBody3D con colisión trimesh y se ocultan; los empties `RUTA_*` se
## recogen como puntos de referencia para colocar al héroe y para los tests.

@onready var mundo: Node3D = $Mundo
@onready var heroe: CharacterBody3D = $Heroe
@onready var camara: Camera3D = $Camara
@onready var _zona: Label = get_node_or_null("HUD/Zona")
@onready var _objetivo: Node3D = get_node_or_null("Objetivo3D")

const GUIA_DEBUG := preload("res://scripts/valle3d/guia_debug_3d.gd")
const TEXTURAS_VALLE := preload("res://scripts/valle3d/texturas_valle.gd")
const NOMBRES_RUTA := {
	"RUTA_Inicio": "Inicio · camino del baserri",
	"RUTA_Baserri_Principal": "Baserri principal",
	"RUTA_Puerta_Cercado": "Puerta del cercado",
	"RUTA_Cercado_Centro": "Cercado de ovejas",
	"RUTA_Puente_Principal": "Puente principal",
	"RUTA_Cruce_Central": "Cruce central de caminos",
	"RUTA_Baserri_Este": "Baserri del este",
	"RUTA_Baserri_Sur": "Baserri del sur",
	"RUTA_Puente_Secundario": "Puente secundario",
	"RUTA_Salida_Este": "Salida este",
	"RUTA_Salida_Sur": "Salida sur",
	"RUTA_Bosque_Entrada": "Entrada al bosque umbrío",
	"RUTA_Bosque_Bifurcacion": "Bifurcación del bosque",
	"RUTA_Sendero_Norte": "Sendero norte · bosque",
	"RUTA_Claro_Bosque": "Claro del bosque",
}

var puntos_ruta := {}
var colisiones: Array[StaticBody3D] = []
var _t_zona := 0.0
var _estado_hud: CanvasLayer
var _estado_hud_visible := true


func _ready() -> void:
	_mostrar_hud_combate()
	_recoger_rutas(mundo)
	_preparar_colisiones(mundo)
	TEXTURAS_VALLE.aplicar(mundo)
	_colocar_heroe_en_inicio()
	_colocar_objetivo()
	if camara.has_method("seguir"):
		camara.seguir(heroe)
	_actualizar_zona()
	# Guías del modo debug F2: hurtbox y zona del ataque en el plano del suelo.
	var guiados: Array = [heroe]
	for enemigo in get_tree().get_nodes_in_group("enemigos_3d"):
		if enemigo is Node3D and not guiados.has(enemigo):
			guiados.append(enemigo)
	for nodo in guiados:
		if nodo is Node3D:
			var guia := GUIA_DEBUG.new()
			guia.configurar(nodo as Node3D, true)
			add_child(guia)


func _exit_tree() -> void:
	if _estado_hud != null and is_instance_valid(_estado_hud):
		_estado_hud.visible = _estado_hud_visible


## El HUD global dibuja los recursos reales compartidos por Artzai.
func _mostrar_hud_combate() -> void:
	var nodo := get_node_or_null("/root/Estado")
	if nodo is CanvasLayer:
		_estado_hud = nodo as CanvasLayer
		_estado_hud_visible = _estado_hud.visible
		_estado_hud.visible = true


func _colocar_objetivo() -> void:
	if _objetivo == null:
		return
	var centro := punto_ruta("RUTA_Cercado_Centro")
	if centro == Vector3.INF:
		centro = punto_ruta("RUTA_Inicio") + Vector3(3.0, 0.0, 0.0)
	_objetivo.global_position = centro + Vector3(0.0, 0.5, 2.2)


func _process(delta: float) -> void:
	_t_zona -= delta
	if _t_zona <= 0.0:
		_t_zona = 0.2
		_actualizar_zona()


## Devuelve la posición global de un marcador `RUTA_*`, o Vector3.INF si no existe.
func punto_ruta(nombre: String) -> Vector3:
	if puntos_ruta.has(nombre):
		return (puntos_ruta[nombre] as Node3D).global_position
	return Vector3.INF


func _recoger_rutas(nodo: Node) -> void:
	if nodo is Node3D and String(nodo.name).begins_with("RUTA_"):
		puntos_ruta[String(nodo.name)] = nodo
	for hijo in nodo.get_children():
		_recoger_rutas(hijo)


func _colocar_heroe_en_inicio() -> void:
	var inicio := punto_ruta("RUTA_Inicio")
	if inicio == Vector3.INF:
		inicio = Vector3(-28.0, 2.1, 8.0)
	if heroe.has_method("establecer_inicio"):
		heroe.establecer_inicio(inicio)
	heroe.global_position = inicio + Vector3(0.0, 0.45, 0.0)
	heroe.velocity = Vector3.ZERO


func _preparar_colisiones(nodo: Node) -> void:
	if nodo is MeshInstance3D and String(nodo.name).begins_with("COL_"):
		_crear_colision(nodo as MeshInstance3D)
	for hijo in nodo.get_children():
		_preparar_colisiones(hijo)


func _crear_colision(malla_instancia: MeshInstance3D) -> void:
	var malla := malla_instancia.mesh
	if malla == null:
		return
	var forma := malla.create_trimesh_shape()
	if forma == null:
		return
	malla_instancia.visible = false
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Fisica"
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	cuerpo.set_meta("origen", String(malla_instancia.name))
	var colision := CollisionShape3D.new()
	colision.name = "Forma"
	colision.shape = forma
	cuerpo.add_child(colision)
	malla_instancia.add_child(cuerpo)
	colisiones.append(cuerpo)


func _actualizar_zona() -> void:
	if _zona == null or heroe == null:
		return
	var mejor := ""
	var mejor_dist := 6.0
	var pos := heroe.global_position
	for nombre in puntos_ruta:
		var nodo: Node3D = puntos_ruta[nombre]
		if not is_instance_valid(nodo):
			continue
		var dist := Vector2(pos.x - nodo.global_position.x, pos.z - nodo.global_position.z).length()
		if dist < mejor_dist:
			mejor_dist = dist
			mejor = nombre
	if mejor == "":
		_zona.text = "Valle del baserri"
	else:
		_zona.text = NOMBRES_RUTA.get(mejor, mejor)
