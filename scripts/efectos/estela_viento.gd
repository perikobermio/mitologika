class_name EstelaViento
extends RefCounted
## Estela de viento procedural de los ataques del héroe (Brute).
##
## Reúne todo lo que es específico del efecto: el muestreo de la trayectoria
## real del hacha, la detección del tramo de barrido, la proyección al plano de
## la cámara y la construcción de la malla de la cinta. El estado en vivo (nodo,
## material, revelado y rumbo) lo lleva `cuerpo_3d`; así el cuerpo del personaje
## no mezcla la lógica de combate con la geometría del efecto.
##
## La cinta sigue la punta del arma: se muestrea el clip entero, se mide la
## distancia de la punta al punto de contacto para separar el backswing del
## barrido real (o la velocidad como respaldo) y se remuestrea ese tramo. Cada
## vértice se proyecta al plano de la cámara para que el tajo se vea en las 8
## direcciones, y la cinta se traza perpendicular a la marcha de la punta.

## Abanico de respaldo si no se puede leer la trayectoria (sin esqueleto o sin
## clip de ataque). Ángulos en grados (0 = arriba, 90 = al frente, 180 = abajo).
const ARCOS := {
	"attack": [-105.0, 55.0],
	"attack2": [100.0, -80.0],
	"attack3": [-10.0, 180.0],
	# Mismos arcos para los clips de Brute con su nombre normalizado.
	"standing_melee_combo_attack_ver_3_1": [-105.0, 55.0],
	"standing_melee_combo_attack_ver_3_2": [100.0, -80.0],
	"standing_melee_run_jump_attack": [-10.0, 180.0],
	# Tercer golpe corto: golpe descendente de arriba abajo.
	"attack3_simple": [-10.0, 180.0],
	# Ataque cargado del héroe: revés amplio con giro que barre al frente.
	"standing_melee_attack_backhand": [-110.0, 55.0],
}
## Radios interior/exterior del abanico de respaldo (metros).
const RADIO_INT := 0.95
const RADIO_EXT := 2.6
## Segmentos del arco de respaldo.
const SEGMENTOS := 36
## Muestras de la trayectoria real del hacha. Con 24 la cinta queda lisa.
const MUESTRAS := 24
## Muestras del clip completo para localizar el barrido.
const MUESTRAS_CLIP := 60
## Fracción de la velocidad punta por debajo de la cual se considera que el
## arma ya no está en el golpe (solo para el respaldo por velocidad).
const UMBRAL_GOLPE := 0.30
## Ancho de la cinta de viento (metros), perpendicular a la trayectoria.
const ANCHO := 1.15
## Cola visible del viento (fracción del recorrido).
const COLA := 0.8
## Apagado corto de la cinta al terminar el barrido.
const FADE := 0.05


## Material compartido de la cinta de viento.
static func material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/viento.gdshader")
	mat.set_shader_parameter("progreso", 0.0)
	mat.set_shader_parameter("cola", COLA)
	mat.set_shader_parameter("intensidad", 0.0)
	mat.set_shader_parameter("color_interior", Color(0.74, 0.9, 1.0, 0.85))
	mat.set_shader_parameter("color_borde", Color(0.94, 0.99, 1.0, 0.0))
	return mat


## Trayectorias 3D de la punta del hacha por ataque, en espacio del modelo.
## Rellena `rangos` con el tramo [inicio, fin] de cada ataque (fracciones del
## clip) para que `cuerpo_3d` sepa cuándo revelar la cinta.
static func trayectorias(raiz_modelo: Node, raiz: Node3D, ap: AnimationPlayer,
		animaciones: Dictionary, fases: Dictionary, impactos: Dictionary,
		rangos: Dictionary, overrides: Dictionary = {}) -> Dictionary:
	if ap == null or raiz == null:
		return {}
	var sks := raiz_modelo.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return {}
	var sk := sks[0] as Skeleton3D
	var mano := indice_mano_arma(sk)
	if mano < 0:
		return {}
	var punta := punta_arma(raiz_modelo, sk, mano)
	if punta == Vector3.ZERO:
		return {}
	var datos := {}
	var anterior := ap.current_animation
	var pos := 0.0
	if anterior != "":
		pos = ap.current_animation_position
	for nombre in ARCOS:
		var anim_nombre := str(animaciones.get(nombre, ""))
		if anim_nombre == "" or not ap.has_animation(anim_nombre):
			continue
		var anim := ap.get_animation(anim_nombre)
		if anim == null or anim.length <= 0.0:
			continue
		var tramo: Array
		if overrides.has(nombre):
			tramo = overrides[nombre]
		else:
			tramo = _tramo_golpe(ap, raiz, sk, mano, punta, anim_nombre, anim,
				float(impactos.get(nombre, 0.5)))
		if tramo.is_empty():
			continue
		var ini := float(tramo[0])
		var fin := float(tramo[1])
		rangos[nombre] = [ini, fin]
		var puntos: Array = []
		for i in MUESTRAS:
			var u := float(i) / float(MUESTRAS - 1)
			puntos.append(_muestra_punta(ap, raiz, sk, mano, punta, anim_nombre, anim,
				lerpf(ini, fin, u)))
		datos[nombre] = puntos
	if anterior != "":
		ap.play(anterior)
		ap.seek(pos, true)
	else:
		ap.stop()
	return datos


## Tramo [inicio, fin] del clip que forma el barrido. Se toma el punto de
## contacto y se mide la distancia de la punta a él: el arma se aleja en el
## backswing, se acerca hasta el contacto y vuelve a alejarse en el
## seguimiento. El inicio es el último máximo local antes del contacto y el fin
## el primero después. Si no hay extremos claros, se usa el tramo de mayor
## velocidad como respaldo.
static func _tramo_golpe(ap: AnimationPlayer, raiz: Node3D, sk: Skeleton3D,
		mano: int, punta: Vector3, anim_nombre: String, anim: Animation,
		contacto_f: float) -> Array:
	var n := MUESTRAS_CLIP
	var posiciones: Array[Vector3] = []
	for i in n:
		posiciones.append(_muestra_punta(ap, raiz, sk, mano, punta, anim_nombre, anim,
			float(i) / float(n - 1)))
	var ci := clampi(roundi(contacto_f * float(n - 1)), 0, n - 1)
	var contacto := posiciones[ci]
	var distancias: Array[float] = []
	for p in posiciones:
		distancias.append(p.distance_to(contacto))
	var a := 0
	for i in range(ci - 1, 0, -1):
		if distancias[i] >= distancias[i - 1] and distancias[i] >= distancias[i + 1]:
			a = i
			break
	var b := n - 1
	for i in range(ci + 1, n - 1):
		if distancias[i] >= distancias[i - 1] and distancias[i] >= distancias[i + 1]:
			b = i
			break
	var paso := 1.0 / float(n - 1)
	if a == 0 and b == n - 1:
		# Respaldo: tramo continuo de mayor velocidad alrededor del pico.
		var velocidades: Array[float] = []
		var vmax := 0.0
		for i in n - 1:
			var v := posiciones[i].distance_to(posiciones[i + 1])
			velocidades.append(v)
			vmax = maxf(vmax, v)
		if vmax <= 0.0:
			return []
		var pico := 0
		for i in velocidades.size():
			if velocidades[i] > velocidades[pico]:
				pico = i
		var umbral := vmax * UMBRAL_GOLPE
		a = pico
		while a > 0 and velocidades[a - 1] >= umbral:
			a -= 1
		b = pico
		while b < velocidades.size() - 1 and velocidades[b + 1] >= umbral:
			b += 1
		return [clampf(float(a) * paso, 0.0, 0.98),
			clampf(float(b + 1) * paso, float(a) * paso + 0.01, 0.98)]
	return [clampf(float(a) * paso, 0.0, 0.98),
		clampf(float(b) * paso, float(a) * paso + 0.01, 0.98)]


## Posición de la punta del hacha en una fracción concreta del clip.
static func _muestra_punta(ap: AnimationPlayer, raiz: Node3D, sk: Skeleton3D,
		mano: int, punta: Vector3, anim_nombre: String, anim: Animation,
		f: float) -> Vector3:
	ap.play(anim_nombre)
	ap.seek(anim.length * f, true)
	sk.force_update_all_bone_transforms()
	var hueso := sk.global_transform * sk.get_bone_global_pose(mano)
	var bt: Transform3D = raiz.global_transform.affine_inverse() * hueso
	return bt * punta


## Hueso que sujeta el arma: el primer "Weapon"/"Arma" (la malla suele colgar
## de su padre, la mano) o, si no hay, la mano derecha.
static func indice_mano_arma(sk: Skeleton3D) -> int:
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if n.contains("weapon") or n.contains("arma"):
			var padre := sk.get_bone_parent(i)
			return padre if padre >= 0 else i
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if n.contains("righthand") or n.contains("hand_r"):
			return i
	return -1


## Punto del arma más alejado de la mano, en espacio del hueso. Se busca en las
## mallas rígidas enlazadas a esa mano (el hacha de Brute lo está al 100 %).
static func punta_arma(raiz_modelo: Node, sk: Skeleton3D, mano: int) -> Vector3:
	var nombre_mano := sk.get_bone_name(mano)
	var mejor := 0.0
	var punta := Vector3.ZERO
	for nodo in raiz_modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := nodo as MeshInstance3D
		if mi == null or mi.skin == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var skin := mi.skin
		var bind := -1
		for b in skin.get_bind_count():
			if skin.get_bind_name(b) == nombre_mano or skin.get_bind_bone(b) == mano:
				bind = b
				break
		if bind < 0:
			continue
		var arrays := mi.mesh.surface_get_arrays(0)
		var huesos: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var pesos: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if huesos.is_empty() or pesos.is_empty() or huesos.size() != pesos.size():
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var rigida := not verts.is_empty()
		for v in verts.size():
			var peso := 0.0
			for k in 4:
				if huesos[v * 4 + k] == bind:
					peso += pesos[v * 4 + k]
			if peso < 0.999:
				rigida = false
				break
		if not rigida:
			continue
		var bp := skin.get_bind_pose(bind)
		for v in verts:
			var p: Vector3 = bp * v
			if p.length() > mejor:
				mejor = p.length()
				punta = p
	return punta


## Cinta de viento que sigue la trayectoria de la punta del arma. Gira la
## trayectoria 3D al rumbo `yaw`, la proyecta al plano de la cámara y traza una
## perpendicular a la marcha en cada muestra.
static func malla(puntos: Array, yaw: float, cam: Camera3D) -> ArrayMesh:
	var derecha := cam.global_transform.basis.x.normalized()
	var arriba := cam.global_transform.basis.y.normalized()
	var frente := cam.global_transform.basis.z.normalized() * 0.02
	var proyectados: Array = []
	for punto in puntos:
		var p: Vector3 = (punto as Vector3).rotated(Vector3.UP, yaw)
		proyectados.append(Vector2(p.dot(derecha), p.dot(arriba)))
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colores := PackedColorArray()
	var indices := PackedInt32Array()
	var n := proyectados.size()
	# Una cinta no debe ser más ancha que el recorrido: en un tajo corto una
	# franja de 1,15 m se plegaría sobre sí misma (lazo). Se limita al 55 %.
	var longitud := 0.0
	for i in n - 1:
		longitud += (proyectados[i] as Vector2).distance_to(proyectados[i + 1])
	var ancho := minf(ANCHO, longitud * 0.55)
	for i in n:
		var u := float(i) / float(n - 1)
		var p: Vector2 = proyectados[i]
		var antes: Vector2 = proyectados[maxi(i - 1, 0)]
		var despues: Vector2 = proyectados[mini(i + 1, n - 1)]
		var tangente := despues - antes
		tangente = tangente.normalized() if tangente.length() > 0.001 else Vector2.UP
		var normal := Vector2(-tangente.y, tangente.x)
		# La cinta se afina solo en los extremos; la punta revelada mantiene
		# todo su ancho.
		var cierre := smoothstep(0.0, 0.10, u) * smoothstep(0.0, 0.10, 1.0 - u)
		var semiancho := ancho * 0.5 * cierre * (1.0 + 0.10 * sin(u * PI * 5.0))
		var a := p - normal * semiancho
		var b := p + normal * semiancho
		verts.append(derecha * a.x + arriba * a.y + frente)
		verts.append(derecha * b.x + arriba * b.y + frente)
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
		colores.append(Color.WHITE)
		colores.append(Color.WHITE)
	for i in n - 1:
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	return _malla_de_vertices(verts, uvs, colores, indices)


## Abanico de respaldo (modelos sin esqueleto), en el plano de la pantalla.
static func malla_respaldo(nombre: String) -> ArrayMesh:
	var arco: Array = ARCOS[nombre]
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colores := PackedColorArray()
	var indices := PackedInt32Array()
	var fase := float(nombre.length()) * 0.7
	for i in SEGMENTOS + 1:
		var u := float(i) / float(SEGMENTOS)
		var ang := deg_to_rad(lerpf(float(arco[0]), float(arco[1]), u))
		var dir := Vector3(sin(ang), cos(ang), 0.0)
		var r_ext := RADIO_EXT * (1.0 + 0.07 * sin(u * PI * 5.0 + fase))
		var afinado := pow(sin(u * PI), 0.35)
		var r_int := lerpf(r_ext * 0.9, RADIO_INT * (1.0 + 0.05 * sin(u * PI * 4.0 + fase * 1.7 + 1.3)), afinado)
		verts.append(Vector3(-0.24, 1.41, 0.02) + dir * r_int)
		verts.append(Vector3(-0.24, 1.41, 0.02) + dir * r_ext)
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
		colores.append(Color.WHITE)
		colores.append(Color.WHITE)
	for i in SEGMENTOS:
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	return _malla_de_vertices(verts, uvs, colores, indices)


## Malla triangular a partir de los arrays preparados.
static func _malla_de_vertices(verts: PackedVector3Array, uvs: PackedVector2Array,
		colores: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colores
	arrays[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return malla
