class_name DefinicionPersonaje
extends Resource
## Ficha completa de un personaje: movimiento, cuerpo, estadísticas, hitboxes
## del cuerpo, combo de ataques y magias. Un personaje nuevo se crea con un
## .tres de este tipo (o heredando de él) y una escena con el controlador.
## Cada `DefinicionAtaque` y su `DefinicionClip` viven en
## `definiciones/ataques/<personaje>/` y `definiciones/clips/<personaje>/`,
## igual para héroes y enemigos; como el ataque referencia el nombre lógico del
## clip (`animacion`), el mismo ataque se puede reutilizar con otro modelo que
## mapee esa animación en su `DefinicionCuerpo.animaciones_3d`.

@export var nombre := "personaje"
## Ficha de IA del personaje. Null = comportamiento heredado (compatibilidad).
@export var ia: DefinicionIA

@export_group("Grupos")
## Grupo al que se añade el personaje ("heroe", "enemigos"...).
@export var grupo_propio := ""
## Grupo al que pertenecen sus objetivos ("enemigos", "heroe"...).
@export var grupo_objetivos := "enemigos"

@export_group("Estadísticas")
@export var vida_base := 100.0
@export var magia_base := 100.0
@export var recarga_magia := 8.0
@export var espera_recarga := 1.2
@export var crecimiento_vida := 1.15
@export var crecimiento_magia := 1.2
@export var crecimiento_recarga := 1.1
## Stamina máxima a nivel 1, puntos que se recuperan por segundo y segundos sin
## gastar antes de que empiece la recarga. El máximo crece por nivel.
@export var stamina_base := 100.0
@export var recarga_stamina := 25.0
@export var espera_stamina := 0.8
@export var crecimiento_stamina := 1.1

@export_group("Cuerpo")
@export var movimiento: DefinicionMovimiento
@export var cuerpo: DefinicionCuerpo
## Hurtbox del cuerpo: dónde y con qué forma le entran los golpes.
@export var zona_cuerpo: DefinicionZona

@export_group("Sparring")
## Al morir revive a los `tiempo_revivir` segundos (salvo que la escena lo
## sobrescriba). Los enemigos permanentes lo dejan en false.
@export var sparring := false
@export var tiempo_revivir := 1.4

@export_group("Habilidades")
## Repertorio de ataques sueltos (un .tres de DefinicionAtaque cada uno). Para
## añadir un ataque: crear su .tres con sus fases, animación y daño, meterlo
## aquí y asignarle una entrada en el cerebro (el héroe: `Jugador.ENTRADAS_ATAQUE`).
@export var ataques: Array[DefinicionAtaque] = []
## Repertorio de esquivas (un .tres de DefinicionEsquiva cada una, en
## `definiciones/esquivas/<personaje>/`). Hoy, el paso rápido del héroe.
@export var esquivas: Array[DefinicionEsquiva] = []
## Combos con identidad propia (DefinicionCombo). Cada uno agrupa sus propios
## ataques y parámetros. Si hay varios, `combo_inicial` elige el de por defecto.
@export var combos: Array = []
## Id del combo que se usa por defecto (vacío = el primero de `combos`).
@export var combo_inicial := ""
## LEGADO: ataques sueltos de un personaje de un solo combo. Solo se usan si
## `combos` está vacío (por ejemplo, el enemigo).
@export var combo: Array = []
## Array de DefinicionMagia.
@export var magias: Array = []


## Combo por id (null si no existe).
func combo_por_id(id: String) -> DefinicionCombo:
	for c in combos:
		if c is DefinicionCombo and (c as DefinicionCombo).id == id:
			return c
	return null


## Ataque del repertorio por id (null si no existe).
func esquiva_por_id(id: String) -> DefinicionEsquiva:
	for e in esquivas:
		if e != null and e.id == id:
			return e
	return null


## Ataque del repertorio por id (ataques sueltos o de un combo; null si no existe).
func ataque_por_id(id: String) -> DefinicionAtaque:
	for a in ataques:
		if a != null and a.id == id:
			return a
	for a in todos_los_ataques():
		var atk := a as DefinicionAtaque
		if atk != null and atk.id == id:
			return atk
	return null


## Combo que se usa por defecto: el de `combo_inicial` o el primero.
func combo_por_defecto() -> DefinicionCombo:
	if combos.is_empty():
		return null
	if combo_inicial != "":
		var elegido := combo_por_id(combo_inicial)
		if elegido:
			return elegido
	return combos[0] as DefinicionCombo


## Todos los ataques de todos los combos (y del legado si no hay combos),
## sin duplicados: una misma `DefinicionAtaque` puede estar en el repertorio
## suelto y en uno o varios combos. Lo usa el cuerpo 3D para registrar las
## velocidades y marcas de cada animación.
func todos_los_ataques() -> Array:
	var lista: Array = []
	for a in ataques:
		if a is DefinicionAtaque and not lista.has(a):
			lista.append(a)
	for c in combos:
		if c is DefinicionCombo:
			var combo := c as DefinicionCombo
			for a in combo.ataques:
				if a is DefinicionAtaque and not lista.has(a):
					lista.append(a)
			if combo.ataque_corto is DefinicionAtaque \
					and not lista.has(combo.ataque_corto):
				lista.append(combo.ataque_corto)
	if lista.is_empty():
		for a in combo:
			if a is DefinicionAtaque and not lista.has(a):
				lista.append(a)
	return lista


## Tramos de golpe `[barrido_inicio, barrido_fin]` derivados de los
## `DefinicionAtaque.clip` de todos los ataques del personaje (repertorio,
## combos y lista legada). El cuerpo combina esto con `DefinicionCuerpo` para
## los clips sin ataque; lo explícito en escena pisa solo sus claves.
func fases_golpe_desde_ataques() -> Dictionary:
	var mapa := {}
	for a in todos_los_ataques():
		var atk := a as DefinicionAtaque
		if atk == null or atk.clip == null:
			continue
		var nombre: String = str(atk.animacion)
		if nombre != "":
			mapa[nombre] = atk.clip.tramo_golpe()
	return mapa


## Contactos (`DefinicionClip.contacto`) de todos los ataques del personaje,
## derivados de sus clips. Misma fusión que `fases_golpe_desde_ataques()`.
func impactos_golpe_desde_ataques() -> Dictionary:
	var mapa := {}
	for a in todos_los_ataques():
		var atk := a as DefinicionAtaque
		if atk == null or atk.clip == null:
			continue
		var nombre: String = str(atk.animacion)
		if nombre != "":
			mapa[nombre] = atk.clip.contacto
	return mapa


## Ataque 1..n del combo por defecto (null si no existe). Sin combos, la lista
## legada `combo` y, si tampoco, el repertorio `ataques` en su orden.
func ataque(indice: int) -> DefinicionAtaque:
	var c := combo_por_defecto()
	if c:
		return c.ataque(indice)
	var lista: Array = combo if not combo.is_empty() else ataques
	if indice < 1 or indice > lista.size():
		return null
	return lista[indice - 1] as DefinicionAtaque


## Ataques que la IA puede elegir, con su índice dentro del combo por defecto o
## de la lista legada. Cada elemento es `{ "ataque": DefinicionAtaque,
## "indice": int }`.
func ataques_ia() -> Array:
	var lista: Array = []
	var c := combo_por_defecto()
	if c != null and c.total() > 0:
		for i in range(1, c.total() + 1):
			var a := c.ataque(i)
			if a != null:
				lista.append({"ataque": a, "indice": i})
		return lista
	for i in combo.size():
		var a := combo[i] as DefinicionAtaque
		if a != null:
			lista.append({"ataque": a, "indice": i + 1})
	return lista


## Magia 0..n-1 (null si no existe).
func magia(indice: int) -> DefinicionMagia:
	if indice < 0 or indice >= magias.size():
		return null
	return magias[indice] as DefinicionMagia


func total_combo() -> int:
	var c := combo_por_defecto()
	if c:
		return c.total()
	return combo.size()
