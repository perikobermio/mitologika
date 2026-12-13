class_name CapaNavegacion
extends RefCounted
## Capa de navegación 2D opcional para las escenas jugables.
##
## Las escenas (`plaza`, `nardiz`, `santa_eufemia`) se generan con el pipeline
## `tools/<escena>/`; editar a mano sus `.tscn` rompería la regeneración. En vez
## de eso, esta capa se resuelve en runtime la primera vez que un enemigo con
## IA necesita navegar:
##
## 1. Si la escena ya trae un `NavigationRegion2D`, se reutiliza.
## 2. Si existe `assets/scenes/<escena>/navegacion.png` (lo genera el pipeline
##    desde la máscara de suelo transitable), se construye el navmesh a partir
##    de ese mapa de distancias. Cada píxel vale la distancia en px al borde
##    bloqueado (0..63); las celdas cuya holgura no llega al radio real del
##    cuerpo del enemigo se descartan. Es la vía buena: refleja el suelo real y
##    respeta el tamaño de los pies, incluidos los enemigos grandes.
## 3. Si no hay máscara, se hornea un `NavigationPolygon` con el rectángulo del
##    `Fondo` y los `StaticBody2D` de `Capas.MUNDO` como obstáculos. Es el
##    fallback para pruebas y escenas antiguas: las paredes muy finas pueden
##    quedar fuera del horneado, así que el enemigo debe apoyarse además en la
##    detección de atasco y en `NavegacionEnemigo.evitar()`.
##
## La máscara se decodifica una sola vez por escena y los polígonos se cachean
## por radio, de modo que el coste de arranque es despreciable frente al
## horneado síncrono. No se toca el `.tscn`.

const NOMBRE := "NavegacionIA"
const META_INTENTADA := "navegacion_ia_intentada"
const META_RADIO := "navegacion_ia_radio"
const META_MASCARA := "navegacion_ia_mascara"
## Lado de celda con el que se muestrea la máscara. El navmesh queda en una
## rejilla de 4..12 px: suficiente para el path following y barato de generar.
const CELDA_MIN := 4.0
const CELDA_MAX := 12.0
## Radio máximo que tiene sentido pedir a la máscara (0..63 en el PNG).
const RADIO_MAX := 60.0

## Máscaras decodificadas por ruta: { "res://...": {w, h, dist} }.
static var _mascaras := {}
## Polígonos ya construidos: { "ruta|radio|celda": NavigationPolygon }.
static var _poligonos := {}


## Devuelve una región de navegación válida para `desde`. `radio_cuerpo` es el
## radio real de los pies en pantalla (el semieje horizontal del cuerpo); si es
## mayor que `radio_agente`, manda para no meter al enemigo por huecos que su
## cápsula no cabe. Si la región ya existe pero se creó con menos holgura, se
## reconstruye con la nueva.
static func asegurar(desde: Node, definicion: DefinicionMovimientoIA,
		radio_cuerpo := 0.0) -> NavigationRegion2D:
	var raiz := _raiz_escena(desde)
	if raiz == null:
		return null
	var def := definicion if definicion else DefinicionMovimientoIA.new()
	var radio := clampf(maxf(def.radio_agente, radio_cuerpo), 1.0, RADIO_MAX)
	var existente := _region_existente(raiz)
	if existente != null:
		var radio_prev: float = existente.get_meta(META_RADIO, 0.0)
		# Región creada por esta capa: si se pide más radio, se reconstruye.
		# Vale tanto para la máscara como para el horneado de respaldo, porque
		# un enemigo grande no debe reutilizar un navmesh demasiado estrecho.
		if existente.has_meta(META_RADIO) and radio > radio_prev + 0.5:
			var mejor := _poly_desde_mascara(raiz, radio, def)
			var de_mascara := mejor != null
			if mejor == null:
				var rect := _rect_fondo(raiz)
				if rect.size.x >= 32.0 and rect.size.y >= 32.0:
					mejor = _hornear(raiz, rect, def, radio)
			if mejor != null and mejor.get_polygon_count() > 0:
				existente.navigation_polygon = mejor
				existente.set_meta(META_RADIO, radio)
				existente.set_meta(META_MASCARA, de_mascara)
				var mapa_rebuild: RID = raiz.get_world_2d().navigation_map
				NavigationServer2D.map_force_update(mapa_rebuild)
		return existente

	var poly := _poly_desde_mascara(raiz, radio, def)
	var de_mascara := poly != null
	if poly == null:
		poly = _hornear_fallback(raiz, def, radio)
		if poly == null:
			return null

	var region := NavigationRegion2D.new()
	region.name = NOMBRE
	# El orden importa: la región debe estar en el árbol antes de asignar el
	# polígono para que el servidor de navegación lo suba al mapa del mundo.
	raiz.add_child(region)
	region.navigation_polygon = poly
	region.enabled = true
	region.set_meta(META_RADIO, radio)
	region.set_meta(META_MASCARA, de_mascara)
	var mapa: RID = raiz.get_world_2d().navigation_map
	NavigationServer2D.map_force_update(mapa)
	return region


## Construye el navmesh desde la máscara de distancias de la escena. Devuelve
## null si no hay máscara, no se puede leer o no deja ninguna celda transitable.
static func _poly_desde_mascara(raiz: Node, radio: float,
		def: DefinicionMovimientoIA) -> NavigationPolygon:
	var ruta := _ruta_mascara(raiz)
	if ruta == "":
		return null
	var celda := clampf(def.celda_navegacion * 0.5, CELDA_MIN, CELDA_MAX)
	var clave := "%s|%.1f|%.1f" % [ruta, radio, celda]
	if _poligonos.has(clave):
		return _poligonos[clave]
	var mascara := _cargar_mascara(ruta)
	if mascara.is_empty():
		_poligonos[clave] = null
		return null
	var w: int = mascara["w"]
	var h: int = mascara["h"]
	var dist: PackedByteArray = mascara["dist"]
	var gw := int(ceil(float(w) / celda))
	var gh := int(ceil(float(h) / celda))
	# Una celda es transitable solo si sus esquinas y su centro tienen holgura
	# suficiente. Así el cuerpo no roza el borde del polígono.
	var libre := PackedByteArray()
	libre.resize(gw * gh)
	var muestras := [Vector2(0, 0), Vector2(0.5, 0), Vector2(1, 0),
		Vector2(0, 0.5), Vector2(0.5, 0.5), Vector2(1, 0.5),
		Vector2(0, 1), Vector2(0.5, 1), Vector2(1, 1)]
	# Un margen extra evita que la ruta quede pegada al borde: la cápsula real
	# tiene margen de seguridad, el path following recorta esquinas y el modelo
	# visible es algo más ancho que los pies. Así el enemigo no roza la fachada
	# al rodear una esquina.
	var holgura_min := radio + maxf(6.0, celda * 0.75)
	for gy in gh:
		for gx in gw:
			var holgura := 255
			for s in muestras:
				var px := int(clampf((gx + s.x) * celda, 0.0, float(w - 1)))
				var py := int(clampf((gy + s.y) * celda, 0.0, float(h - 1)))
				holgura = mini(holgura, dist[py * w + px])
			libre[gy * gw + gx] = 1 if float(holgura) >= holgura_min else 0

	var rects := _bloques_libres(libre, gw, gh)
	if rects.is_empty():
		_poligonos[clave] = null
		return null
	var poly := NavigationPolygon.new()
	# El tamaño de celda del polígono debe coincidir con el del mapa (1 px por
	# defecto). Los vértices ya van en coordenadas exactas de la rejilla, así
	# que no hace falta hornear nada más.
	poly.cell_size = 1.0
	var transform := _transformacion_mascara(raiz)
	var vertices := PackedVector2Array()
	var indices := {}
	var caras: Array[PackedInt32Array] = []
	for r in rects:
		var x0 := float(r.position.x) * celda
		var y0 := float(r.position.y) * celda
		var x1 := float(r.position.x + r.size.x) * celda
		var y1 := float(r.position.y + r.size.y) * celda
		var ids := PackedInt32Array()
		for p in [Vector2(x0, y0), Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, y0)]:
			var punto: Vector2 = transform * p
			var clave_v := Vector2i(roundi(punto.x), roundi(punto.y))
			var indice: int
			if indices.has(clave_v):
				indice = indices[clave_v]
			else:
				indice = vertices.size()
				indices[clave_v] = indice
				vertices.append(punto)
			ids.append(indice)
		caras.append(ids)
	# Los vértices deben existir antes de añadir las caras: `add_polygon()`
	# valida los índices contra la lista actual.
	poly.set_vertices(vertices)
	for ids in caras:
		poly.add_polygon(ids)
	_poligonos[clave] = poly
	return poly


## Agrupa las celdas libres en bloques de 2×2. Todos los bloques comparten
## aristas completas entre sí (no hay solapes parciales), que es lo que el
## servidor de navegación necesita para coser los polígonos: con rectángulos
## de anchos distintos, Godot deja el navmesh partido en islas y el enemigo no
## encuentra ruta. El bloque de 2 celdas (16 px) reduce el número de polígonos
## sin perder precisión para cuerpos grandes.
static func _bloques_libres(libre: PackedByteArray, gw: int, gh: int) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	var lado := 2
	var by := 0
	while by + lado <= gh:
		var bx := 0
		while bx + lado <= gw:
			var todo := true
			for yy in lado:
				for xx in lado:
					if libre[(by + yy) * gw + bx + xx] == 0:
						todo = false
						break
				if not todo:
					break
			if todo:
				rects.append(Rect2i(bx, by, lado, lado))
			bx += lado
		by += lado
	return rects


## Transformación de las coordenadas de la máscara (píxeles de textura) al
## espacio de la escena. Tiene en cuenta la posición, escala y `centered` del
## `Fondo`; en las escenas generadas es la identidad.
static func _transformacion_mascara(raiz: Node) -> Transform2D:
	var fondo := raiz.get_node_or_null("Fondo") as Sprite2D
	if fondo == null or not (raiz is Node2D):
		return Transform2D.IDENTITY
	var relativo := (raiz as Node2D).get_global_transform().affine_inverse() \
		* fondo.global_transform
	return relativo * Transform2D(0.0, fondo.get_rect().position)


## Ruta de la máscara a partir del archivo de la escena:
## `res://scenes/plaza.tscn` -> `res://assets/scenes/plaza/navegacion.png`.
static func _ruta_mascara(raiz: Node) -> String:
	var archivo := raiz.scene_file_path
	if archivo == "":
		return ""
	var nombre := archivo.get_file().get_basename()
	if nombre == "":
		return ""
	return "res://assets/scenes/%s/navegacion.png" % nombre


## Carga y decodifica la máscara una sola vez. El PNG guarda en el canal rojo
## la distancia en px (0..63) al borde bloqueado.
static func _cargar_mascara(ruta: String) -> Dictionary:
	if _mascaras.has(ruta):
		return _mascaras[ruta]
	var imagen: Image = null
	if ResourceLoader.exists(ruta):
		var tex := load(ruta) as Texture2D
		if tex != null:
			imagen = tex.get_image()
	if imagen == null and FileAccess.file_exists(ruta):
		imagen = Image.load_from_file(ProjectSettings.globalize_path(ruta))
	if imagen == null:
		_mascaras[ruta] = {}
		return {}
	imagen.convert(Image.FORMAT_L8)
	var w := imagen.get_width()
	var h := imagen.get_height()
	if w < 8 or h < 8:
		_mascaras[ruta] = {}
		return {}
	var dist := imagen.get_data()
	if dist.size() != w * h:
		# Respaldo por si el formato importado no fuese L8 directo.
		dist = PackedByteArray()
		dist.resize(w * h)
		for y in h:
			for x in w:
				dist[y * w + x] = int(round(imagen.get_pixel(x, y).r * 255.0))
	var datos := {"w": w, "h": h, "dist": dist}
	_mascaras[ruta] = datos
	return datos


## Fallback de horneado en runtime desde el `Fondo` y los colliders estáticos.
static func _hornear_fallback(raiz: Node, def: DefinicionMovimientoIA,
		radio := 0.0) -> NavigationPolygon:
	if raiz.has_meta(META_INTENTADA):
		return null
	raiz.set_meta(META_INTENTADA, true)
	var rect := _rect_fondo(raiz)
	if rect.size.x < 32.0 or rect.size.y < 32.0:
		return null
	var poly := _hornear(raiz, rect, def, radio)
	if poly == null or poly.get_polygon_count() == 0:
		return null
	return poly


## Rectángulo del `Fondo` en coordenadas de la escena. Vacío si no hay fondo.
static func _rect_fondo(raiz: Node) -> Rect2:
	var fondo := raiz.get_node_or_null("Fondo") as Sprite2D
	if fondo == null or fondo.texture == null:
		return Rect2()
	return fondo.get_global_transform() * fondo.get_rect()


## Hornea un `NavigationPolygon` con el rectángulo del fondo como transitable y
## los cuerpos estáticos de la escena como obstáculos. Devuelve null si no hay
## geometría utilizable. `radio` es el tamaño real del agente: no sirve el
## `radio_agente` genérico para un enemigo grande.
static func _hornear(raiz: Node, rect: Rect2, def: DefinicionMovimientoIA,
		radio := 0.0) -> NavigationPolygon:
	var poly := NavigationPolygon.new()
	poly.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	poly.parsed_collision_mask = Capas.MUNDO
	poly.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	poly.agent_radius = maxf(maxf(radio, def.radio_agente), 1.0)
	poly.cell_size = maxf(def.celda_navegacion, 1.0)
	poly.baking_rect = rect
	poly.add_outline(PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]))
	var datos := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(poly, datos, raiz)
	NavigationServer2D.bake_from_source_geometry_data(poly, datos)
	return poly


## Región ya presente en la escena (con el nombre de esta capa o cualquier otra).
static func _region_existente(raiz: Node) -> NavigationRegion2D:
	var propia := raiz.get_node_or_null(NOMBRE) as NavigationRegion2D
	if propia != null:
		return propia
	for nodo in raiz.find_children("*", "NavigationRegion2D", true, false):
		return nodo as NavigationRegion2D
	return null


## Raíz de la escena jugable: el ancestro más alto antes de la ventana/raíz del
## árbol. No depende de `current_scene`, que en los tests headless puede ser
## null aunque la escena esté montada.
static func _raiz_escena(desde: Node) -> Node:
	if desde == null or not desde.is_inside_tree():
		return null
	var actual := desde
	var arbol := desde.get_tree()
	while actual.get_parent() != null and actual.get_parent() != arbol.root:
		actual = actual.get_parent()
	return actual
