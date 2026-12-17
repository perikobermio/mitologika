class_name DefinicionCombo
extends Resource
## Un combo con identidad propia: nombre, id y secuencia de ataques.
##
## Cada combo se parametriza por separado (daño, tiempos, zonas, animaciones y
## recuperación final). No comparte estado con los demás: el controlador de
## combate guarda el combo activo y lo usa para encadenar sus ataques. Se
## guarda en `definiciones/combos/<personaje>/` y sus ataques son
## `DefinicionAtaque` externos que también se pueden reutilizar en otros
## personajes o combos.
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
## Multiplicador de daño por golpe del combo (1.0 = sin cambio). Si falta una
## entrada, ese golpe usa 1.0. No afecta al daño de la onda expansiva.
@export var escala_dano: Array = []
## Recuperación final propia del combo, en segundos. -1 = la del personaje
## (`recuperacion_tras_combo`). Solo se usa en ataques sin ventanas estándar.
@export var recuperacion_final := -1.0
## Variante corta del tercer golpe (null = no hay): se usa cuando el tercer
## click no se mantiene lo suficiente. Comparte el índice 3, pero no la escala
## de daño ni la onda del remate mantenido.
@export var ataque_corto: DefinicionAtaque


## Total de golpes del combo.
func total() -> int:
	return ataques.size()


## Ataque 1..n (null si no existe).
func ataque(indice: int) -> DefinicionAtaque:
	if indice < 1 or indice > ataques.size():
		return null
	return ataques[indice - 1] as DefinicionAtaque


## ¿El combo declara una variante corta para el tercer golpe?
func tiene_ataque_corto() -> bool:
	return ataque_corto != null


## ¿Esta definición es la variante corta del combo?
func es_ataque_corto(def: DefinicionAtaque) -> bool:
	return def != null and ataque_corto != null and def == ataque_corto


## Multiplicador de daño del golpe 1..n (1.0 si no hay escala para ese golpe).
func multiplicador_dano(indice: int) -> float:
	if indice < 1 or indice > escala_dano.size():
		return 1.0
	var valor = escala_dano[indice - 1]
	return float(valor) if valor != null else 1.0
