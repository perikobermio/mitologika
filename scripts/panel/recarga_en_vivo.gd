class_name RecargaEnVivo
extends RefCounted
## Aplica en caliente un `.tres` recién guardado.
##
## Mantiene la **identidad** de los recursos que ya están en uso: en vez de
## sustituir `DefinicionPersonaje`/`DefinicionIA` por objetos nuevos, copia las
## propiedades del recurso recién cargado sobre el que tienen los personajes.
## Así los componentes que guardan referencias (cerebro, navegación, táctica,
## combate) ven los valores nuevos sin reconectar nada.
##
## También recarga en vivo los recursos de datos separados (`DefinicionAtaque`,
## `DefinicionClip`, `DefinicionCombo`, `DefinicionEsquiva`, `DefinicionZona`):
## actualiza los personajes que los usan y refresca el editor del modo debug.
## La definición es la fuente de verdad de zonas, daño, tiempos y marcas.
##
## Después refresca los personajes afectados: colisiones, cuerpo 3D, combos,
## cerebro y estadísticas. Los cambios de escala/radio de `AjustesEnemigo` se
## aplican a los enemigos en vivo.

const PROPIEDADES_IGNORADAS := [
	"script", "resource_path", "resource_name", "resource_local_to_scene",
	"resource_scene_unique_id",
]


## Huella del contenido actual de todos los `.tres` de una carpeta de
## definiciones. Sirve para detectar cambios guardados desde fuera del panel
## (Inspector de Godot, editor de texto) sin tener que reiniciar el juego.
static func huella_definiciones(base := "res://definiciones") -> Dictionary:
	var huellas := {}
	_recoger_huellas(base, huellas)
	return huellas


## Huella de un único recurso. Cadena vacía si no se puede leer.
static func huella_archivo(ruta: String) -> int:
	return hash(FileAccess.get_file_as_string(ruta))


static func _recoger_huellas(base: String, huellas: Dictionary) -> void:
	var dir := DirAccess.open(base)
	if dir == null:
		return
	for nombre in dir.get_files():
		if nombre.ends_with(".tres"):
			var ruta := base.path_join(nombre)
			huellas[ruta] = huella_archivo(ruta)
	for sub in dir.get_directories():
		_recoger_huellas(base.path_join(sub), huellas)


## Compara la carpeta de definiciones con `huellas` (que se actualiza al día),
## aplica en vivo cada `.tres` nuevo o modificado y devuelve las rutas
## recargadas. `aplicar()` conserva la identidad de los recursos en uso, así
## que el modo debug y los personajes ven los valores nuevos al instante.
static func recargar_cambios(arbol: SceneTree, huellas: Dictionary,
		base := "res://definiciones") -> Array[String]:
	var cambiados: Array[String] = []
	var actuales := huella_definiciones(base)
	for ruta in huellas.keys():
		if not actuales.has(ruta):
			huellas.erase(ruta)
	for ruta in actuales:
		var huella: int = int(actuales[ruta])
		if huellas.has(ruta) and int(huellas[ruta]) == huella:
			continue
		# Se marca vista incluso si `aplicar` falla (p. ej. un recurso ajeno o
		# todavía a medio escribir): si vuelve a cambiar, se reintentará.
		huellas[ruta] = huella
		if aplicar(arbol, ruta):
			cambiados.append(ruta)
	return cambiados


static func aplicar(arbol: SceneTree, ruta: String) -> bool:
	if arbol == null or not FileAccess.file_exists(ruta):
		return false
	var viejo = ResourceLoader.load(ruta)
	var nuevo = ResourceLoader.load(ruta, "", ResourceLoader.CACHE_MODE_IGNORE)
	if viejo == null or nuevo == null:
		return false
	if not (viejo is Resource) or not (nuevo is Resource):
		return false
	var s_viejo: Script = (viejo as Resource).get_script()
	var s_nuevo: Script = (nuevo as Resource).get_script()
	if s_viejo == null or s_nuevo == null or s_viejo.resource_path != s_nuevo.resource_path:
		return false
	_copiar(viejo as Resource, nuevo as Resource, {})
	var es_ia := viejo is DefinicionIA
	var es_personaje := viejo is DefinicionPersonaje
	var es_dato := _es_recurso_definicion(viejo as Resource)
	if not (es_ia or es_personaje or es_dato):
		return false
	for nodo in arbol.get_nodes_in_group("personajes"):
		var p := nodo as Personaje
		if p == null:
			continue
		if es_personaje and p.definicion == viejo:
			_refrescar_personaje(p)
		elif es_ia and p.definicion != null and p.definicion.ia == viejo:
			_refrescar_ia(p)
		elif es_dato and p.definicion != null \
				and _definicion_usa(p.definicion, viejo as Resource):
			_refrescar_personaje(p)
	if es_ia or es_personaje or es_dato:
		var modo := arbol.root.get_node_or_null("ModoDebug")
		if modo != null and modo.has_method("refrescar_definicion"):
			modo.call("refrescar_definicion")
	return true


## ¿La definición del personaje referencia `res` directa o indirectamente?
## Recorre todos los recursos de definición anidados (movimiento, cuerpo, zona,
## ataques, clips, combos, esquivas, magias, IA, ajustes, percepción, perfiles
## tácticos...), no una lista fija de tipos.
static func _definicion_usa(def: DefinicionPersonaje, res: Resource) -> bool:
	return _recurso_contiene(def, res, {})


static func _recurso_contiene(valor: Variant, res: Resource,
		vistos: Dictionary) -> bool:
	if valor == null:
		return false
	if valor is Array:
		for item in valor:
			if _recurso_contiene(item, res, vistos):
				return true
		return false
	if valor is Dictionary:
		for item in valor.values():
			if _recurso_contiene(item, res, vistos):
				return true
		return false
	if not (valor is Resource):
		return false
	if valor == res:
		return true
	var recurso := valor as Resource
	if not _es_recurso_definicion(recurso):
		return false
	var id := recurso.get_instance_id()
	if vistos.has(id):
		return false
	vistos[id] = true
	var script: Script = recurso.get_script()
	if script == null:
		return false
	for p in script.get_script_property_list():
		if (int(p.get("usage", 0)) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var nombre := String(p.get("name", ""))
		if nombre == "" or nombre in PROPIEDADES_IGNORADAS:
			continue
		if _recurso_contiene(recurso.get(nombre), res, vistos):
			return true
	return false


static func _es_recurso_definicion(res: Resource) -> bool:
	if res == null or res.get_script() == null:
		return false
	var ruta := String((res as Resource).get_script().resource_path)
	return ruta.begins_with("res://scripts/definiciones/") \
		or ruta.begins_with("res://scripts/ia/definiciones/")


## Copia las propiedades exportadas de `nuevo` sobre `viejo`. Los subrecursos
## del mismo tipo se copian recursivamente para conservar su identidad.
static func _copiar(viejo: Resource, nuevo: Resource, vistos: Dictionary) -> void:
	var clave := viejo.get_instance_id()
	if vistos.has(clave):
		return
	vistos[clave] = true
	for prop in nuevo.get_property_list():
		var nombre := str(prop.get("name", ""))
		if nombre == "" or nombre in PROPIEDADES_IGNORADAS:
			continue
		var uso := int(prop.get("usage", 0))
		if (uso & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var valor_viejo = viejo.get(nombre)
		var valor_nuevo = nuevo.get(nombre)
		if valor_viejo is Resource and valor_nuevo is Resource:
			var sv: Script = (valor_viejo as Resource).get_script()
			var sn: Script = (valor_nuevo as Resource).get_script()
			if sv != null and sn != null and sv.resource_path == sn.resource_path:
				_copiar(valor_viejo as Resource, valor_nuevo as Resource, vistos)
				continue
		viejo.set(nombre, valor_nuevo)


static func _refrescar_personaje(p: Personaje) -> void:
	var ratio := 1.0
	if p.vida_max > 0.0:
		ratio = clampf(p.vida / p.vida_max, 0.0, 1.0)
	var modelo_antes := ""
	if p.modelo_3d != null:
		modelo_antes = p.modelo_3d.resource_path
	var animaciones_antes: Dictionary = p.animaciones_3d.duplicate()
	p._aplicar_definicion()
	p._configurar_colisiones()
	if p.hurtbox:
		p.hurtbox.asegurar_zona()
	if p.estados:
		p.estados.forzar("")
	if p.combate:
		p.combate.reiniciar()
	var cerebro: CerebroIA = p.get("cerebro") as CerebroIA
	if cerebro:
		cerebro.configurar(p)
	if p.animacion:
		var modelo_despues := ""
		if p.modelo_3d != null:
			modelo_despues = p.modelo_3d.resource_path
		if modelo_antes != modelo_despues or animaciones_antes != p.animaciones_3d:
			p.animacion.montar()
		else:
			# El cuerpo y los sprites cacheados (velocidades, fases, mezclas,
			# carga, estela) se recalculan sin recrear el modelo.
			p.animacion.refrescar_parametros()
	if p.estadisticas:
		var estado = p.estadisticas.get("estado")
		if estado != null and estado.has_method("configurar"):
			# El héroe refleja sus máximos del autoload Estado: al cambiar la
			# ficha hay que reconfigurarlo antes de rellenar.
			estado.call("configurar", p.definicion)
		p.estadisticas.llenar()
		if ratio > 0.0:
			p.estadisticas.vida = maxf(p.vida_max * ratio, 1.0)
			p.estadisticas.vida_cambiada.emit(p.estadisticas.vida, p.vida_max)
	if p.has_method("_actualizar_hud"):
		p.call("_actualizar_hud")


static func _refrescar_ia(p: Personaje) -> void:
	p._aplicar_definicion()
	p._configurar_colisiones()
	if p.animacion:
		p.animacion.refrescar_parametros()
	var cerebro: CerebroIA = p.get("cerebro") as CerebroIA
	if cerebro:
		cerebro.configurar(p)
	if p.combate:
		p.combate.reiniciar()
	if p.has_method("_actualizar_hud"):
		p.call("_actualizar_hud")
