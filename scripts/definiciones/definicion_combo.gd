class_name DefinicionCombo
extends Resource
## Un combo con identidad propia: nombre, id y secuencia de ataques.
##
## Cada combo se parametriza por separado (daño, tiempos, zonas, animaciones y
## recuperación final). No comparte estado con los demás: el controlador de
## combate guarda el combo activo y lo usa para encadenar sus ataques.
##
## El campo `entrada` queda preparado para que cada combo pueda lanzarse desde
## una acción distinta; de momento el jugador usa la acción de ataque estándar
## y `ControladorCombate.empezar_combo(id)`.

## Identificador estable para seleccionar el combo por código.
@export var id := "combo"
## Nombre visible (depuración, HUD, herramientas).
@export var nombre := "Combo"
## Acción de entrada asociada ("atacar", "atacar_fuerte"...). Vacío = estándar.
@export var entrada := ""
## Array de DefinicionAtaque en orden de encadenado.
@export var ataques: Array = []
## Recuperación final propia del combo, en segundos. -1 = la del personaje
## (`recuperacion_tras_combo`). Solo se usa en ataques sin ventanas estándar.
@export var recuperacion_final := -1.0


## Total de golpes del combo.
func total() -> int:
	return ataques.size()


## Ataque 1..n (null si no existe).
func ataque(indice: int) -> DefinicionAtaque:
	if indice < 1 or indice > ataques.size():
		return null
	return ataques[indice - 1] as DefinicionAtaque
