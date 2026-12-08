class_name DefinicionPersonaje
extends Resource
## Ficha completa de un personaje: movimiento, cuerpo, estadísticas, hitboxes
## del cuerpo, combo de ataques y magias. Un personaje nuevo se crea con un
## .tres de este tipo (o heredando de él) y una escena con el controlador.

@export var nombre := "personaje"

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

@export_group("Cuerpo")
@export var movimiento: DefinicionMovimiento
@export var cuerpo: DefinicionCuerpo
## Hurtbox del cuerpo: dónde y con qué forma le entran los golpes.
@export var zona_cuerpo: DefinicionZona

@export_group("Habilidades")
## Array de DefinicionAtaque. El orden es el orden del combo.
@export var combo: Array = []
## Array de DefinicionMagia.
@export var magias: Array = []


## Ataque 1..n (null si no existe).
func ataque(indice: int) -> DefinicionAtaque:
	if indice < 1 or indice > combo.size():
		return null
	return combo[indice - 1] as DefinicionAtaque


## Magia 0..n-1 (null si no existe).
func magia(indice: int) -> DefinicionMagia:
	if indice < 0 or indice >= magias.size():
		return null
	return magias[indice] as DefinicionMagia


func total_combo() -> int:
	return combo.size()
