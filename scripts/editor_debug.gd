class_name EditorDebug
extends RefCounted
## Filas editables del modo debug (F2) para el personaje seleccionado.
##
## Monta la lista de parámetros que el panel muestra y permite ajustarlos en
## vivo: los ajustes generales del personaje, el radio de su hurtbox, sus
## esquivas y todos los parámetros del ataque elegido (DefinicionAtaque, su
## DefinicionClip y su DefinicionZona). Un campo nuevo en cualquiera de esos
## recursos aparece solo, sin tocar el panel.
##
## Los cambios viven en memoria (no guardan los `.tres`); el radio de hurt de
## la instancia se aísla duplicando su DefinicionZona al primer cambio para no
## pisar la definición compartida.

## Parámetros generales del personaje editables en vivo. `paso` es el
## incremento normal (Mayús lo multiplica).
const AJUSTES := [
	{"clave": "walk_speed", "paso": 5.0, "min": 10.0, "max": 300.0, "dec": 0},
	{"clave": "multiplicador_correr", "paso": 0.05, "min": 1.0, "max": 4.0, "dec": 2, "unidad": "×"},
	{"clave": "giro", "paso": 30.0, "min": 90.0, "max": 2000.0, "dec": 0, "unidad": "°/s"},
]
## Paso, límites y decimales de las propiedades de DefinicionAtaque que no
## traen @export_range propio. Las que sí lo traen lo leen de su propiedad.
const REGLAS_ATAQUE := {
	"anticipacion": [0.01, 0.0, 3.0],
	"activo": [0.01, 0.0, 3.0],
	"recuperacion": [0.01, 0.0, 3.0],
	"dano": [1.0, 0.0, 999.0],
	"coste_stamina": [1.0, 0.0, 200.0],
	"onda_dano": [1.0, 0.0, 999.0],
	"onda_radio_mult": [0.05, 0.0, 10.0],
	"onda_duracion": [0.01, 0.0, 5.0],
	"retardo": [0.01, 0.0, 3.0],
	"ventana_golpe": [0.01, 0.0, 3.0],
	"duracion": [0.01, 0.0, 5.0],
	"velocidad_animacion": [0.05, 0.05, 5.0],
	"peso": [0.1, 0.0, 100.0],
	"prioridad": [1.0, 0.0, 99.0],
	"cooldown": [0.05, 0.0, 30.0],
	"giro_seguimiento": [5.0, -1.0, 2000.0],
	"giro_seguimiento_max": [5.0, -1.0, 2000.0],
	"telegrafia_momento": [0.01, 0.0, 3.0],
	"telegrafia_duracion": [0.01, 0.0, 3.0],
	# Campos de DefinicionZona (radio/ángulo de la hitbox de cada ataque).
	"radio": [5.0, 0.0, 600.0],
	"angulo": [0.05, 0.0, 3.1416],
}
## Unidades mostradas para las propiedades de ataque, clip y zona.
const UNIDADES_ATAQUE := {
	"velocidad": "×", "curva_carga": "×", "carga_umbral": "s",
	"carga_ventana_clip_inicio": "clip", "carga_ventana_escala": "×",
	"carga_ventana_duracion": "s", "carga_dano_max": "×",
	"avance": "px", "avance_inicio": "s", "avance_fin": "s",
	"onda_radio_mult": "×", "onda_duracion": "s",
	"velocidad_animacion": "×", "cooldown": "s",
	"giro_seguimiento": "°/s", "giro_seguimiento_max": "°/s",
	"telegrafia_momento": "s", "telegrafia_duracion": "s",
	"camara_lenta_duracion": "s", "camara_lenta_escala": "×",
	"barrido_inicio": "clip", "contacto": "clip", "barrido_fin": "clip",
	"estela_inicio": "clip", "estela_fin": "clip",
	"radio": "px", "angulo": "rad",
}

## Personaje cuyas filas se editan.
var personaje: Node
## Ataques del personaje (repertorio, combos y lista legada, sin duplicados).
var ataques: Array[DefinicionAtaque] = []
## Índice del ataque elegido en `ataques` (-1 si no tiene).
var indice_ataque := -1
## Filas editables actuales, en orden. Cada fila guarda su valor original.
var filas: Array[Dictionary] = []


func configurar(p: Node) -> void:
	personaje = p
	ataques.clear()
	indice_ataque = -1
	if p != null and is_instance_valid(p):
		var def: Variant = p.get("definicion")
		if def is DefinicionPersonaje:
			for a in def.todos_los_ataques():
				if a is DefinicionAtaque and not ataques.has(a):
					ataques.append(a)
		if not ataques.is_empty():
			indice_ataque = 0
	montar()


func ataque_actual() -> DefinicionAtaque:
	if indice_ataque < 0 or indice_ataque >= ataques.size():
		return null
	return ataques[indice_ataque]


## Vuelve a leer el personaje y sus recursos tras una recarga en vivo,
## conservando el ataque seleccionado (por ruta o id) si sigue existiendo.
func recargar() -> void:
	var anterior := ataque_actual()
	var ruta := anterior.resource_path if anterior != null else ""
	var id_anterior := anterior.id if anterior != null else ""
	configurar(personaje)
	if ruta == "" and id_anterior == "":
		return
	for i in ataques.size():
		if (ruta != "" and ataques[i].resource_path == ruta) \
				or (id_anterior != "" and ataques[i].id == id_anterior):
			indice_ataque = i
			montar()
			return


## Cambia el ataque elegido (índice modular). Devuelve true si cambió.
func seleccionar_ataque_indice(indice: int) -> bool:
	if ataques.is_empty():
		return false
	var i := wrapi(indice, 0, ataques.size())
	if i == indice_ataque:
		return false
	indice_ataque = i
	montar()
	return true


## Reconstruye las filas del personaje y del ataque elegido.
func montar() -> void:
	filas.clear()
	if personaje == null or not is_instance_valid(personaje):
		return
	var def: Variant = personaje.get("definicion")
	var archivo_def := ""
	if def is Resource:
		archivo_def = String((def as Resource).resource_path)

	# --- Hurtbox del cuerpo: su radio en vivo (2D en zona; 3D en radio_hurtbox).
	var h: Variant = personaje.get("hurtbox")
	var radio_3d: Variant = personaje.get("radio_hurtbox")
	if h != null and h.zona != null:
		filas.append({
			"clave": "hurt.radio", "nombre": "hurt · radio",
			"tipo": "numero", "paso": 1.0, "min": 0.0, "max": 500.0,
			"dec": 1, "unidad": "px", "archivo": archivo_def, "original": 0.0,
		})
	elif radio_3d != null:
		filas.append({
			"clave": "hurt.radio", "nombre": "hurt · radio",
			"tipo": "numero", "paso": 0.05, "min": 0.0, "max": 10.0,
			"dec": 2, "unidad": "m", "archivo": archivo_def, "original": 0.0,
		})

	# --- Ajustes generales del personaje (2D o 3D).
	if personaje.get("walk_speed") != null:
		for ajuste in AJUSTES:
			var fila: Dictionary = (ajuste as Dictionary).duplicate()
			fila["tipo"] = "numero"
			fila["nombre"] = String(fila.clave)
			fila["archivo"] = archivo_def
			fila["original"] = 0.0
			filas.append(fila)
	elif personaje.get("velocidad_caminar") != null:
		for datos in [
			{"clave": "velocidad_caminar", "paso": 0.1, "min": 0.5, "max": 20.0,
				"dec": 2, "unidad": "m/s"},
			{"clave": "velocidad_correr", "paso": 0.1, "min": 0.5, "max": 30.0,
				"dec": 2, "unidad": "m/s"},
			{"clave": "giro", "paso": 1.0, "min": 0.0, "max": 200.0,
				"dec": 0, "unidad": "°/s"},
		]:
			var fila3: Dictionary = (datos as Dictionary).duplicate()
			fila3["tipo"] = "numero"
			fila3["nombre"] = String(fila3.clave)
			fila3["archivo"] = archivo_def
			fila3["original"] = 0.0
			filas.append(fila3)

	# --- Esquivas del personaje.
	if def is DefinicionPersonaje:
		for e in def.esquivas:
			if e is DefinicionEsquiva:
				var esq := e as DefinicionEsquiva
				_agregar_filas_propiedades(esq, "esquiva.%s." % esq.id,
					String(esq.resource_path), null)

	# --- Ataque seleccionado: sus datos, su clip y su zona de golpe.
	var a := ataque_actual()
	if a != null:
		_agregar_filas_propiedades(a, "", String(a.resource_path), a)
		if a.clip != null:
			_agregar_filas_propiedades(a.clip, "clip.",
				String(a.clip.resource_path), a)
		if a.zona != null:
			_agregar_filas_propiedades(a.zona, "zona.",
				String(a.resource_path), a)

	for f in filas:
		f["original"] = _valor_fila(f)


## Añade una fila por cada variable exportada del recurso (DefinicionAtaque,
## DefinicionClip, DefinicionZona o DefinicionEsquiva). Las numéricas, bool y
## enum se editan; textos, vectores, colores y recursos se muestran solo
## lectura.
func _agregar_filas_propiedades(objeto: Resource, prefijo: String, archivo: String,
		ataque: DefinicionAtaque) -> void:
	# La lista del script conserva las propiedades ocultas por _validate_property
	# (p. ej. las de carga en un ataque no cargable): el debug debe mostrarlas.
	var propiedades: Array = objeto.get_property_list()
	if objeto.get_script() != null:
		propiedades = objeto.get_script().get_script_property_list()
	for p in propiedades:
		if not (int(p.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var prop := String(p.get("name", ""))
		if prop == "":
			continue
		var clave := prefijo + prop
		var nombre := clave
		if ataque != null:
			nombre = "%s · %s" % [ataque.id, clave]
		var fila := {
			"clave": clave, "propiedad": prop, "objeto": objeto, "ataque": ataque,
			"archivo": archivo, "nombre": nombre,
			"paso": 1.0, "min": 0.0, "max": 1.0, "dec": 0, "unidad": "",
			"original": 0.0,
		}
		var tipo := int(p.get("type", TYPE_NIL))
		var hint := int(p.get("hint", 0))
		if tipo == TYPE_BOOL:
			fila["tipo"] = "bool"
		elif hint == PROPERTY_HINT_ENUM:
			var ops: Array = Array(String(p.get("hint_string", "")).split(","))
			fila["tipo"] = "enum"
			fila["opciones"] = ops
			fila["max"] = float(maxi(ops.size() - 1, 0))
		elif tipo == TYPE_INT:
			fila["tipo"] = "entero"
			_aplicar_rango_ataque(fila, p, prop)
			fila["dec"] = 0
		elif tipo == TYPE_FLOAT:
			fila["tipo"] = "numero"
			_aplicar_rango_ataque(fila, p, prop)
			fila["dec"] = _decimales_paso(float(fila["paso"]))
		else:
			fila["tipo"] = "recurso" if tipo == TYPE_OBJECT else "texto"
			fila["solo_lectura"] = true
		filas.append(fila)


func _aplicar_rango_ataque(fila: Dictionary, p: Dictionary, prop: String) -> void:
	var res := {"paso": 0.01, "min": 0.0, "max": 1000.0}
	if int(p.get("hint", 0)) == PROPERTY_HINT_RANGE:
		var partes := String(p.get("hint_string", "")).split(",")
		if partes.size() >= 2:
			res["min"] = float(partes[0])
			res["max"] = float(partes[1])
		if partes.size() >= 3:
			res["paso"] = float(partes[2])
	if REGLAS_ATAQUE.has(prop):
		var r: Array = REGLAS_ATAQUE[prop]
		res["paso"] = float(r[0])
		res["min"] = float(r[1])
		res["max"] = float(r[2])
	fila["paso"] = float(res["paso"])
	fila["min"] = float(res["min"])
	fila["max"] = float(res["max"])
	fila["unidad"] = String(UNIDADES_ATAQUE.get(prop, ""))


func _decimales_paso(paso: float) -> int:
	if paso >= 1.0:
		return 0
	if paso >= 0.1:
		return 1
	if paso >= 0.01:
		return 2
	return 3


## Índice de la fila con esta clave (-1 si no está).
func indice_clave(clave: String) -> int:
	for i in filas.size():
		if String(filas[i].get("clave", "")) == clave:
			return i
	return -1


## Ajusta la fila `indice` un múltiplo de su paso. Devuelve false si es de
## solo lectura o no existe.
func cambiar_fila(indice: int, factor: float) -> bool:
	if indice < 0 or indice >= filas.size():
		return false
	var fila: Dictionary = filas[indice]
	if bool(fila.get("solo_lectura", false)):
		return false
	var valor: float = _valor_fila(fila) + factor * float(fila.paso)
	valor = clampf(valor, float(fila.get("min", -1e9)), float(fila.get("max", 1e9)))
	_poner_fila(fila, valor)
	return true


## Devuelve la fila `indice` a su valor original.
func restaurar_fila(indice: int) -> bool:
	if indice < 0 or indice >= filas.size():
		return false
	var fila: Dictionary = filas[indice]
	if bool(fila.get("solo_lectura", false)):
		return false
	_poner_fila(fila, float(fila.get("original", 0.0)))
	return true


func _valor_fila(fila: Dictionary) -> float:
	var obj = fila.get("objeto", fila.get("ataque"))
	if obj is Resource:
		var prop := String(fila.get("propiedad", fila.clave))
		var valor = obj.get(prop)
		match String(fila.get("tipo", "")):
			"enum":
				var ops: Array = fila.get("opciones", [])
				if typeof(valor) == TYPE_INT or typeof(valor) == TYPE_FLOAT:
					return float(int(round(float(valor))))
				return float(ops.find(str(valor)))
			"bool":
				return 1.0 if bool(valor) else 0.0
			"entero", "numero":
				return float(valor)
			"texto", "recurso":
				return 0.0
			_:
				if typeof(valor) == TYPE_BOOL:
					return 1.0 if bool(valor) else 0.0
				if typeof(valor) == TYPE_INT or typeof(valor) == TYPE_FLOAT:
					return float(valor)
				return 0.0
	match String(fila.clave):
		"hurt.radio":
			var h: Variant = personaje.get("hurtbox") if personaje != null else null
			if h != null and h.zona != null:
				return float(h.zona.radio)
			var r: Variant = personaje.get("radio_hurtbox") if personaje != null else null
			return float(r) if r != null else 0.0
		"walk_speed":
			return _prop_personaje("walk_speed", 0.0)
		"multiplicador_correr":
			return _prop_personaje("multiplicador_correr", 0.0)
		"velocidad_caminar":
			return _prop_personaje("velocidad_caminar", 0.0)
		"velocidad_correr":
			return _prop_personaje("velocidad_correr", 0.0)
		"giro":
			return _prop_personaje("giro", 0.0)
	return 0.0


func _poner_fila(fila: Dictionary, valor: float) -> void:
	var obj = fila.get("objeto", fila.get("ataque"))
	if obj is Resource:
		var prop := String(fila.get("propiedad", fila.clave))
		match String(fila.get("tipo", "")):
			"bool":
				obj.set(prop, valor >= 0.5)
				return
			"entero":
				obj.set(prop, int(round(valor)))
				return
			"enum":
				var ops: Array = fila.get("opciones", [])
				if ops.is_empty():
					return
				var idx := clampi(int(round(valor)), 0, ops.size() - 1)
				var actual = obj.get(prop)
				if typeof(actual) == TYPE_INT or typeof(actual) == TYPE_FLOAT:
					obj.set(prop, idx)
				else:
					obj.set(prop, String(ops[idx]))
				return
			"numero":
				obj.set(prop, valor)
				return
			"texto", "recurso":
				return
		# Filas antiguas sin tipo: se conserva el tipo del valor actual.
		var actual = obj.get(prop)
		if typeof(actual) == TYPE_BOOL:
			obj.set(prop, valor >= 0.5)
		elif typeof(actual) == TYPE_INT:
			obj.set(prop, int(round(valor)))
		else:
			obj.set(prop, valor)
		return
	match String(fila.clave):
		"hurt.radio":
			var h: Variant = personaje.get("hurtbox") if personaje != null else null
			if h != null and h.zona != null:
				var z := _zona_hurt_editable()
				if z != null:
					z.radio = valor
			elif personaje != null and personaje.get("radio_hurtbox") != null:
				personaje.set("radio_hurtbox", maxf(valor, 0.0))
		"walk_speed":
			_poner_personaje("walk_speed", valor)
		"multiplicador_correr":
			_poner_personaje("multiplicador_correr", valor)
		"velocidad_caminar":
			_poner_personaje("velocidad_caminar", valor)
		"velocidad_correr":
			_poner_personaje("velocidad_correr", valor)
		"giro":
			_poner_personaje("giro", valor)


## La zona de hurt del personaje, duplicada al primer cambio para no tocar la
## DefinicionZona compartida de la definición.
func _zona_hurt_editable() -> DefinicionZona:
	if personaje == null:
		return null
	var h: Variant = personaje.get("hurtbox")
	if h == null or h.zona == null:
		return null
	var zona: DefinicionZona = h.zona
	if _zona_compartida(personaje, zona):
		zona = zona.duplicate()
		if zona == null:
			return null
		h.zona = zona
	return zona


func _zona_compartida(p: Node, zona: DefinicionZona) -> bool:
	if zona.resource_path != "":
		return true
	var def: Variant = p.get("definicion")
	return def is DefinicionPersonaje and def.zona_cuerpo == zona


func _prop_personaje(prop: String, defecto: float) -> float:
	if personaje == null:
		return defecto
	var v: Variant = personaje.get(prop)
	return float(v) if v != null else defecto


func _poner_personaje(prop: String, valor: float) -> void:
	if personaje != null:
		personaje.set(prop, valor)


## Texto que se muestra para el valor de una fila (enum con su nombre,
## recursos con su ruta y textos tal cual).
func texto_valor_fila(fila: Dictionary) -> String:
	match String(fila.get("tipo", "")):
		"bool":
			return "1" if _valor_fila(fila) >= 0.5 else "0"
		"enum":
			var ops: Array = fila.get("opciones", [])
			if ops.is_empty():
				return "-"
			var idx := clampi(int(round(_valor_fila(fila))), 0, ops.size() - 1)
			return String(ops[idx])
		"texto", "recurso":
			var obj = fila.get("objeto", fila.get("ataque"))
			if not (obj is Resource):
				return "-"
			var valor = obj.get(String(fila.get("propiedad", fila.clave)))
			if valor is Resource:
				var ruta := String((valor as Resource).resource_path)
				return ruta if ruta != "" else "(subrecurso)"
			if valor == null:
				return "—"
			return str(valor)
	return String.num(_valor_fila(fila), int(fila.get("dec", 2)))
