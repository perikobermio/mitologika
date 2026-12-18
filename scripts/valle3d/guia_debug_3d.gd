class_name GuiaDebug3D
extends Node3D
## Ayudas visuales del modo debug F2 en el valle 3D.
##
## Dibuja en el plano del suelo la hurtbox del personaje (rojo) y, si procede,
## la zona del ataque en curso o la vista previa del ataque elegido en el panel
## (naranja). Solo lee datos del personaje y de `ModoDebug`; no modifica daño,
## colisiones ni estado de combate.

const PIXELES_POR_METRO := 25.5
const PASOS := 40
const Y_SUELO := 0.04

const COLOR_HURT_RELLENO := Color(1.0, 0.08, 0.08, 0.18)
const COLOR_HURT_BORDE := Color(1.0, 0.14, 0.12, 0.9)
const COLOR_HURT_RELLENO_SEL := Color(1.0, 0.15, 0.1, 0.28)
const COLOR_HURT_BORDE_SEL := Color(1.0, 0.35, 0.2, 1.0)
const COLOR_ATAQUE_RELLENO := Color(1.0, 0.55, 0.12, 0.14)
const COLOR_ATAQUE_BORDE := Color(1.0, 0.66, 0.18, 0.9)
const COLOR_ATAQUE_RELLENO_ACT := Color(1.0, 0.45, 0.08, 0.3)
const COLOR_ATAQUE_BORDE_ACT := Color(1.0, 0.8, 0.22, 1.0)

var objetivo: Node3D
var mostrar_ataque := true
var _modo: Node
var _hurt_relleno: MeshInstance3D
var _hurt_borde: MeshInstance3D
var _ataque_relleno: MeshInstance3D
var _ataque_borde: MeshInstance3D
var _mat_hurt_relleno: StandardMaterial3D
var _mat_hurt_borde: StandardMaterial3D
var _mat_ataque_relleno: StandardMaterial3D
var _mat_ataque_borde: StandardMaterial3D


func configurar(p: Node3D, con_ataque := true) -> void:
	objetivo = p
	mostrar_ataque = con_ataque
	name = "GuiaDebug3D_%s" % String(p.name)


func _ready() -> void:
	_modo = get_node_or_null("/root/ModoDebug")
	if _modo != null:
		if _modo.has_signal("estado_cambiado"):
			_modo.connect("estado_cambiado", _al_cambiar_estado)
		if _modo.has_signal("seleccion_cambiada"):
			_modo.connect("seleccion_cambiada", _al_cambiar_estado)
		if _modo.has_signal("ataque_cambiado"):
			_modo.connect("ataque_cambiado", _al_cambiar_estado)
	_hurt_relleno = _crear_malla("HurtRelleno")
	_hurt_borde = _crear_malla("HurtBorde")
	_ataque_relleno = _crear_malla("AtaqueRelleno")
	_ataque_borde = _crear_malla("AtaqueBorde")
	_mat_hurt_relleno = _crear_material(Color(1, 0, 0, 0.2))
	_mat_hurt_borde = _crear_material(Color(1, 0.1, 0.1, 0.9))
	_mat_ataque_relleno = _crear_material(Color(1, 0.5, 0.1, 0.15))
	_mat_ataque_borde = _crear_material(Color(1, 0.6, 0.1, 0.9))
	_hurt_relleno.material_override = _mat_hurt_relleno
	_hurt_borde.material_override = _mat_hurt_borde
	_ataque_relleno.material_override = _mat_ataque_relleno
	_ataque_borde.material_override = _mat_ataque_borde
	_actualizar()


func _crear_malla(nombre: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = nombre
	m.mesh = ImmediateMesh.new()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _crear_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


func _al_cambiar_estado(_a = null, _b = null) -> void:
	_actualizar()


func _process(_delta: float) -> void:
	if _modo != null and bool(_modo.get("activo")):
		_actualizar()


func _actualizar() -> void:
	if objetivo == null or not is_instance_valid(objetivo) \
			or not (objetivo as Node3D).visible \
			or _modo == null or not bool(_modo.get("activo")):
		visible = false
		return
	visible = true
	_dibujar_hurt()
	_dibujar_ataque()


func _base() -> Vector3:
	return Vector3(objetivo.global_position.x, objetivo.global_position.y + Y_SUELO,
		objetivo.global_position.z)


func _radio_hurt() -> float:
	var radio: Variant = objetivo.get("radio_hurtbox")
	if radio != null:
		return maxf(float(radio), 0.0)
	var h: Variant = objetivo.get("hurtbox")
	if h != null and h.zona != null:
		return maxf(float(h.zona.radio) / PIXELES_POR_METRO, 0.0)
	return 0.0


func _dibujar_hurt() -> void:
	var radio := _radio_hurt()
	var seleccionado: bool = _modo.get("seleccionado") == objetivo
	_mat_hurt_relleno.albedo_color = COLOR_HURT_RELLENO_SEL if seleccionado \
		else COLOR_HURT_RELLENO
	_mat_hurt_borde.albedo_color = COLOR_HURT_BORDE_SEL if seleccionado \
		else COLOR_HURT_BORDE
	var centro := _base()
	var puntos := PackedVector3Array()
	if radio > 0.001:
		for i in PASOS:
			var a := TAU * float(i) / float(PASOS)
			puntos.append(centro + Vector3(cos(a) * radio, 0.0, sin(a) * radio))
	_pintar(_hurt_relleno, _hurt_borde, puntos)


func _dibujar_ataque() -> void:
	var visible_ataque := false
	var def: DefinicionAtaque = null
	var activo := false
	if mostrar_ataque and objetivo != null:
		var accion: Variant = objetivo.get("_accion")
		var def_actual: Variant = objetivo.get("_def_ataque")
		if accion != null and String(accion) in ["ataque", "carga"] \
				and def_actual is DefinicionAtaque:
			def = def_actual as DefinicionAtaque
			visible_ataque = true
			activo = true
		elif bool(_modo.get("ataque_fijado")) \
				and _modo.get("seleccionado") == objetivo:
			var elegido: Variant = _modo.call("ataque_actual")
			if elegido is DefinicionAtaque:
				def = elegido as DefinicionAtaque
				visible_ataque = true
	_mat_ataque_relleno.albedo_color = COLOR_ATAQUE_RELLENO_ACT if activo \
		else COLOR_ATAQUE_RELLENO
	_mat_ataque_borde.albedo_color = COLOR_ATAQUE_BORDE_ACT if activo \
		else COLOR_ATAQUE_BORDE
	if not visible_ataque or def == null or def.zona == null:
		_limpiar(_ataque_relleno)
		_limpiar(_ataque_borde)
		return
	var zona: DefinicionZona = def.zona
	var dir := Vector3(sin(objetivo.rotation.y), 0.0, cos(objetivo.rotation.y)).normalized()
	if objetivo.has_method("_direccion_mirada"):
		dir = (objetivo.call("_direccion_mirada") as Vector3).normalized()
	var centro := _base()
	var desplazamiento: Vector2 = zona.desplazamiento
	centro += Vector3(desplazamiento.x, 0.0, desplazamiento.y) / PIXELES_POR_METRO
	var radio := zona.radio / PIXELES_POR_METRO
	var puntos := PackedVector3Array()
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			if radio > 0.001:
				for i in PASOS:
					var a := TAU * float(i) / float(PASOS)
					puntos.append(centro + Vector3(cos(a) * radio, 0.0, sin(a) * radio))
		DefinicionZona.Forma.CONO:
			if radio > 0.001:
				var tangente := Vector3(-dir.z, 0.0, dir.x)
				puntos.append(centro)
				for i in range(PASOS + 1):
					var a := -zona.angulo + 2.0 * zona.angulo * float(i) / float(PASOS)
					puntos.append(centro + (dir * cos(a) + tangente * sin(a)) * radio)
		DefinicionZona.Forma.RECTANGULO:
			var hf := zona.tamano.x * 0.5 / PIXELES_POR_METRO
			var hr := zona.tamano.y * 0.5 / PIXELES_POR_METRO
			if hf > 0.001 and hr > 0.001:
				var derecha := Vector3(-dir.z, 0.0, dir.x)
				puntos.append(centro - dir * hf - derecha * hr)
				puntos.append(centro - dir * hf + derecha * hr)
				puntos.append(centro + dir * hf + derecha * hr)
				puntos.append(centro + dir * hf - derecha * hr)
	_pintar(_ataque_relleno, _ataque_borde, puntos)


func _limpiar(malla: MeshInstance3D) -> void:
	var im := malla.mesh as ImmediateMesh
	if im != null:
		im.clear_surfaces()


func _pintar(relleno: MeshInstance3D, borde: MeshInstance3D,
		puntos: PackedVector3Array) -> void:
	var im_r := relleno.mesh as ImmediateMesh
	var im_b := borde.mesh as ImmediateMesh
	im_r.clear_surfaces()
	im_b.clear_surfaces()
	if puntos.size() < 3:
		return
	im_r.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, puntos.size() - 1):
		im_r.surface_add_vertex(puntos[0])
		im_r.surface_add_vertex(puntos[i])
		im_r.surface_add_vertex(puntos[i + 1])
	im_r.surface_end()
	im_b.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in puntos.size():
		im_b.surface_add_vertex(puntos[i])
		im_b.surface_add_vertex(puntos[(i + 1) % puntos.size()])
	im_b.surface_end()
