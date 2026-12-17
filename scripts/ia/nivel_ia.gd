class_name NivelIA
extends RefCounted
## Nivel de inteligencia de un enemigo (1..20).
##
## El nivel vive en `DefinicionIA.nivel_ia` (parametrizable por arquetipo) y se
## traduce aquí en capacidades y en franjas legibles. La IA decide con
## `CerebroIA.nivel_ia`; los componentes consultan `permite(nivel, rasgo)` sin
## modificar la ficha compartida (los tests y el panel en vivo pueden seguir
## tocando `DefinicionIA`/`DefinicionCombateIA`).
##
## Franjas:
## - 1..3  Tonto: ataca directo, sin strafe, reacciones, combos ni grupo.
## - 4..7  Básico: spacing, strafe, combos cortos y reacciones al daño.
## - 8..12 Competente: combos completos, poder, esquiva reactiva y grupo.
## - 13..16 Veterano: emboscadas y combos de poder/emboscada.
## - 17..20 Maestro: todo desbloqueado; los perfiles pueden pedir hasta 20.

const MIN := 1
const MAX := 20
const DEFECTO := 10

const TONTO := "tonto"
const BASICO := "basico"
const COMPETENTE := "competente"
const VETERANO := "veterano"
const MAESTRO := "maestro"

## Franjas en orden creciente. `min`/`max` son inclusivos.
const FRANJAS := [
	{"id": TONTO, "nombre": "Tonto", "min": 1, "max": 3,
		"resumen": "Ataca directo: sin strafe, reacciones, combos ni grupo."},
	{"id": BASICO, "nombre": "Básico", "min": 4, "max": 7,
		"resumen": "Spacing, strafe, combos cortos y reacciones al daño."},
	{"id": COMPETENTE, "nombre": "Competente", "min": 8, "max": 12,
		"resumen": "Combos, ataques de poder, esquiva reactiva y grupo."},
	{"id": VETERANO, "nombre": "Veterano", "min": 13, "max": 16,
		"resumen": "Emboscadas y combos de poder/emboscada."},
	{"id": MAESTRO, "nombre": "Maestro", "min": 17, "max": 20,
		"resumen": "Todo desbloqueado; perfiles de nivel 17..20."},
]

## Rasgos que el nivel desbloquea. Los nombres son estables para tests,
## depuración y perfiles.
const ESTRAFE := "estrafe"
const RETROCESO := "retroceso"
const SEPARACION := "separacion"
const REACCION_DANO := "reaccion_dano"
const BLOQUEO := "bloqueo"
const ESQUIVA_REACTIVA := "esquiva_reactiva"
const COMBOS := "combos"
const GRUPO := "grupo"
const SEGUIMIENTO := "seguimiento"
const SUPERVIVENCIA := "supervivencia"
const REFUERZOS := "refuerzos"
const EMBOSCADA := "emboscada"
const ATAQUE_PODER := "ataque_poder"

## Nivel mínimo para cada rasgo. Por debajo, el componente se comporta como si
## la opción de la ficha no existiera (sin mutar la ficha).
const MINIMOS := {
	ESTRAFE: 4,
	RETROCESO: 4,
	SEPARACION: 4,
	REACCION_DANO: 4,
	BLOQUEO: 4,
	SUPERVIVENCIA: 4,
	SEGUIMIENTO: 4,
	COMBOS: 6,
	ESQUIVA_REACTIVA: 8,
	GRUPO: 8,
	REFUERZOS: 8,
	ATAQUE_PODER: 8,
	EMBOSCADA: 13,
}


## Acota cualquier valor a 1..20.
static func normalizar(nivel: int) -> int:
	return clampi(nivel, MIN, MAX)


## ¿El nivel `nivel` tiene desbloqueado el rasgo `rasgo`?
static func permite(nivel: int, rasgo: String) -> bool:
	return normalizar(nivel) >= int(MINIMOS.get(rasgo, MIN))


## Nivel mínimo que desbloquea `rasgo` (1 si es desconocido).
static func minimo_para(rasgo: String) -> int:
	return int(MINIMOS.get(rasgo, MIN))


## Franja (diccionario de `FRANJAS`) a la que pertenece `nivel`.
static func franja(nivel: int) -> Dictionary:
	var n := normalizar(nivel)
	for f in FRANJAS:
		if n >= int(f["min"]) and n <= int(f["max"]):
			return f
	return FRANJAS[FRANJAS.size() - 1]


static func id_franja(nivel: int) -> String:
	return str(franja(nivel).get("id", TONTO))


static func nombre_franja(nivel: int) -> String:
	return str(franja(nivel).get("nombre", "Tonto"))


## Texto corto para depuración: "10/20 (competente)".
static func resumen(nivel: int) -> String:
	var n := normalizar(nivel)
	return "%d/%d (%s)" % [n, MAX, id_franja(n)]


## Lista de rasgos desbloqueados por `nivel`, en orden de `MINIMOS`.
static func rasgos(nivel: int) -> Array[String]:
	var lista: Array[String] = []
	for rasgo in MINIMOS.keys():
		if permite(nivel, String(rasgo)):
			lista.append(String(rasgo))
	return lista
