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
## Después refresca los personajes afectados: colisiones, cuerpo 3D, combos,
## cerebro y estadísticas. Los cambios de escala/radio de `AjustesEnemigo` se
## aplican a los enemigos en vivo.

const PROPIEDADES_IGNORADAS := [
	"script", "resource_path", "resource_name", "resource_local_to_scene",
	"resource_scene_unique_id",
]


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
	for nodo in arbol.get_nodes_in_group("personajes"):
		var p := nodo as Personaje
		if p == null:
			continue
		if es_personaje and p.definicion == viejo:
			_refrescar_personaje(p)
		elif es_ia and p.definicion != null and p.definicion.ia == viejo:
			_refrescar_ia(p)
	return es_ia or es_personaje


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
	# Ajustes del arquetipo (escala, radio, distancias, parry) antes de recolocar.
	if p is Enemigo:
		(p as Enemigo).aplicar_ajustes_en_vivo()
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
		elif p.animacion.cuerpo:
			p.animacion.cuerpo.animaciones = p.animaciones_3d
	if p.estadisticas:
		p.estadisticas.llenar()
		if ratio > 0.0:
			p.estadisticas.vida = maxf(p.vida_max * ratio, 1.0)
			p.estadisticas.vida_cambiada.emit(p.estadisticas.vida, p.vida_max)
	if p.has_method("_actualizar_hud"):
		p.call("_actualizar_hud")


static func _refrescar_ia(p: Personaje) -> void:
	if p is Enemigo:
		(p as Enemigo).aplicar_ajustes_en_vivo()
	p._configurar_colisiones()
	var cerebro: CerebroIA = p.get("cerebro") as CerebroIA
	if cerebro:
		cerebro.configurar(p)
	if p.combate:
		p.combate.reiniciar()
	if p.has_method("_actualizar_hud"):
		p.call("_actualizar_hud")
