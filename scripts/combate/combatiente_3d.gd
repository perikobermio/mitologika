class_name Combatiente3D
extends CharacterBody3D
## Base de los personajes 3D. Solo cablea los componentes modulares:
## movimiento, estados, animación, combate y estadísticas. La entrada del
## jugador o la IA se implementan en las clases derivadas.

signal fallo_stamina

@export_group("Identidad")
@export var modelo: PackedScene
@export var es_jugador := false
@export var tinte := Color.WHITE

@export_group("Estadísticas")
@export var vida_max := 100.0
@export var stamina_max := 100.0
@export var stamina_regen := 30.0
@export var regen_espera := 0.70

@export_group("Movimiento")
@export var velocidad_caminar := 3.5
@export var velocidad_correr := 7.0
@export var aceleracion := 18.0
@export var frenado := 24.0
@export var gravedad := 20.0
@export var giro := 12.0

@export_group("Ataques")
@export var ataque_1: DatosAtaque
@export var ataque_2: DatosAtaque
@export var ataque_3: DatosAtaque

@export_group("Muerte")
@export var reaparecer := true
@export var tiempo_reaparicion := 2.0

@onready var visual: Node3D = $Visual
@onready var maquina: MaquinaEstados3D = $MaquinaEstados
@onready var movimiento: ControladorMovimiento3D = $ControladorMovimiento
@onready var combate: ControladorCombate3D = $ControladorCombate
@onready var animador: ControladorAnimacion3D = $AnimationTree
@onready var estela: ControladorEstela3D = $ControladorEstela
@onready var stats: Estadisticas3D = $Estadisticas
@onready var hitbox: Area3D = $Hitbox
@onready var hurtbox: Area3D = $Hurtbox
@onready var forma_hitbox: CollisionShape3D = $Hitbox/Forma

var _modelo: Node3D
var _t_hit := 0.0
var _muerto := false


func _ready() -> void:
	add_to_group("jugador" if es_jugador else "enemigo")
	stats.configurar(vida_max, stamina_max, stamina_regen, regen_espera)
	_instanciar_modelo()
	animador.configurar(_modelo, maquina)
	if _modelo:
		estela.configurar(_modelo, visual)
	var ataques: Array[DatosAtaque] = []
	for a in [ataque_1, ataque_2, ataque_3]:
		if a != null:
			ataques.append(a)
	var cam := get_viewport().get_camera_3d()
	combate.configurar(self, stats, maquina, animador, estela, hitbox, forma_hitbox, ataques)
	movimiento.configurar(self, maquina, cam, velocidad_caminar, velocidad_correr,
		aceleracion, frenado, gravedad, giro)
	stats.murio.connect(_al_morir)
	_configurar_control()


func _physics_process(delta: float) -> void:
	if _muerto:
		movimiento.detener(delta)
		return
	_control(delta)
	if _t_hit > 0.0:
		_t_hit = maxf(_t_hit - delta, 0.0)
		if _t_hit <= 0.0 and maquina.accion == MaquinaEstados3D.Accion.HIT:
			maquina.poner_accion(MaquinaEstados3D.Accion.NEUTRAL)
	combate.procesar(delta)
	if maquina.accion == MaquinaEstados3D.Accion.NEUTRAL:
		var v := movimiento.velocidad_actual()
		if v < 0.15:
			maquina.poner_locomocion(MaquinaEstados3D.Locomocion.IDLE)
		elif movimiento.esta_corriendo():
			maquina.poner_locomocion(MaquinaEstados3D.Locomocion.RUN)
		else:
			maquina.poner_locomocion(MaquinaEstados3D.Locomocion.WALK)


func recibir_golpe(cantidad: float, atacante: Node = null, datos: DatosAtaque = null) -> void:
	if _muerto:
		return
	combate.cancelar_ataque()
	_t_hit = datos.aturdimiento if datos else 0.35
	stats.recibir_dano(cantidad)
	if stats.esta_muerto():
		return
	maquina.poner_accion(MaquinaEstados3D.Accion.HIT)
	if atacante is Node3D:
		var dir := global_position - (atacante as Node3D).global_position
		movimiento.impulsar(dir, datos.retroceso if datos else 2.0)
	_al_recibir_golpe(atacante, datos)


func _al_conectar_golpe(_objetivo: Node, _datos: DatosAtaque) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.has_method("sacudir"):
		cam.call("sacudir", 0.35)


func _al_fallar_stamina() -> void:
	fallo_stamina.emit()


func _instanciar_modelo() -> void:
	if modelo == null:
		push_error("%s no tiene modelo 3D" % name)
		return
	_modelo = modelo.instantiate()
	visual.add_child(_modelo)
	_preparar_materiales(_modelo)
	# El GLB trae un abanico de estela pensado para el sistema anterior; en el
	# combate 3D se oculta hasta implementar el VFX de la fase correspondiente.
	var estela := _modelo.find_child("Estela", true, false)
	if estela:
		estela.visible = false
	if tinte != Color.WHITE:
		_tintar(_modelo, tinte)


## Algunos modelos pintan el color en los vértices en vez de una textura.
func _preparar_materiales(nodo: Node) -> void:
	for m in nodo.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(i)
			if arrays.size() <= Mesh.ARRAY_COLOR or arrays[Mesh.ARRAY_COLOR] == null:
				continue
			var mat := mi.get_active_material(i)
			if mat is BaseMaterial3D:
				var dup := (mat as BaseMaterial3D).duplicate()
				dup.vertex_color_use_as_albedo = true
				mi.set_surface_override_material(i, dup)


func _tintar(nodo: Node, color: Color) -> void:
	for m in nodo.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate()
				dup.albedo_color *= color
				mi.set_surface_override_material(i, dup)


func _al_morir() -> void:
	if _muerto:
		return
	_muerto = true
	combate.cancelar_ataque()
	maquina.poner_accion(MaquinaEstados3D.Accion.DEATH)
	hurtbox.set_deferred("monitorable", false)
	hitbox.set_deferred("monitoring", false)
	velocity.x = 0.0
	velocity.z = 0.0
	if not reaparecer:
		return
	await get_tree().create_timer(tiempo_reaparicion).timeout
	if not is_instance_valid(self):
		return
	stats.revivir()
	_muerto = false
	hurtbox.set_deferred("monitorable", true)
	maquina.poner_accion(MaquinaEstados3D.Accion.NEUTRAL)


## Configura la entrada (Jugador) o la IA (Enemigo).
func _configurar_control() -> void:
	pass


## Decide movimiento/ataque cada frame. Las clases derivadas lo sobrescriben.
func _control(_delta: float) -> void:
	pass


## Reacción extra al recibir daño (HUD, cámara, etc.).
func _al_recibir_golpe(_atacante: Node, _datos: DatosAtaque) -> void:
	pass
