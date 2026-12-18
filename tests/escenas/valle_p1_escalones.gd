extends SceneTree
## El héroe 3D no se traba en escalones pequeños: sube un canto de 0,25 m
## caminando y sigue avanzando, pero un muro de 0,6 m lo sigue frenando.

const ALTURA_ESCALON := 0.25
const ALTURA_MURO := 0.6

var _fallos := 0


func _comprobar(nombre: String, ok: bool, detalle := "") -> void:
	var linea := ("OK: " if ok else "FALLO: ") + nombre
	if detalle != "":
		linea += " -> " + detalle
	print(linea)
	if not ok:
		_fallos += 1


func _initialize() -> void:
	var mundo := Node3D.new()
	mundo.name = "MundoEscalones"
	root.add_child(mundo)
	# Suelo continuo.
	_crear_caja(mundo, Vector3(0.0, -0.5, 0.0), Vector3(30.0, 1.0, 30.0))
	# Escalón pisable de 0,25 m (x de 2 a 4).
	_crear_caja(mundo, Vector3(3.0, ALTURA_ESCALON * 0.5, 0.0),
		Vector3(2.0, ALTURA_ESCALON, 4.0))
	# Muro de 0,6 m que no debe subirse (x de 8 a 10).
	_crear_caja(mundo, Vector3(9.0, ALTURA_MURO * 0.5, 0.0),
		Vector3(2.0, ALTURA_MURO, 4.0))

	var heroe := CharacterBody3D.new()
	heroe.name = "Heroe"
	heroe.collision_layer = 2
	heroe.collision_mask = 1
	heroe.floor_max_angle = 0.802851
	heroe.floor_snap_length = 0.6
	heroe.set_script(load("res://scripts/heroe_valle.gd"))
	var forma := CapsuleShape3D.new()
	forma.radius = 0.35
	forma.height = 1.9
	var colision := CollisionShape3D.new()
	colision.position = Vector3(0.0, 0.95, 0.0)
	colision.shape = forma
	heroe.add_child(colision)
	heroe.position = Vector3(0.4, 0.6, 0.0)
	mundo.add_child(heroe)
	for i in 30:
		await physics_frame
	_comprobar("el héroe se posa en el suelo", heroe.is_on_floor(),
		"pos=%s" % str(heroe.global_position))

	var max_y := heroe.global_position.y
	Input.action_press("ui_right")
	for i in 240:
		await physics_frame
		max_y = maxf(max_y, heroe.global_position.y)
	Input.action_release("ui_right")
	await physics_frame

	var pos := heroe.global_position
	_comprobar("sube el escalón de 0,25 m sin trabarse",
		max_y >= ALTURA_ESCALON + 0.02 and max_y <= 0.34,
		"altura máxima=%.2f m (esperado ~0.30)" % max_y)
	_comprobar("cruza el escalón y sigue avanzando",
		pos.x > 6.5, "x=%.2f m" % pos.x)
	_comprobar("el muro de 0,6 m lo detiene",
		pos.x < 8.0 and max_y <= 0.34,
		"x=%.2f m, altura máxima=%.2f m" % [pos.x, max_y])
	_comprobar("al final queda apoyado en el suelo",
		heroe.is_on_floor() and absf(pos.y) < 0.05,
		"pos=%s on_floor=%s" % [str(pos), str(heroe.is_on_floor())])

	print("valle_p1_escalones: ", "OK" if _fallos == 0 else "%d FALLO(S)" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _crear_caja(padre: Node, pos: Vector3, tam: Vector3) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	cuerpo.position = pos
	var forma := BoxShape3D.new()
	forma.size = tam
	var colision := CollisionShape3D.new()
	colision.shape = forma
	cuerpo.add_child(colision)
	padre.add_child(cuerpo)
