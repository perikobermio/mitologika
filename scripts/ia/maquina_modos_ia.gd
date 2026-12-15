class_name MaquinaModosIA
extends RefCounted
## HFSM de alto nivel de la IA: qué quiere hacer el enemigo, no qué acción está
## ejecutando. Las transiciones las decide `CerebroIA` a partir de la percepción
## y la memoria; esta máquina solo guarda el modo y su reloj.
##
## `LEGADO` es el modo de compatibilidad: la lógica de `scripts/enemigo.gd`
## sigue mandando y esta máquina no cambia nada.

const DORMIDO := "dormido"
const PATRULLA := "patrulla"
const SOSPECHA := "sospecha"
const INVESTIGAR := "investigar"
const COMBATE := "combate"
## Vuelta a casa por leash, atasco o presupuesto de tiempo. Desde 8.2 tiene
## movimiento y recuperación reales; 8.1 lo dejó como placeholder.
const VOLVER := "volver"
## Huida por poca vida (8.4): se aleja del objetivo, se cura si puede y vuelve
## al combate al curarse o al agotar `huir_duracion`.
const HUIR := "huir"
## Compatibilidad con el cerebro antiguo.
const LEGADO := "legado"

var modo := LEGADO
## Segundos que lleva en el modo actual (para presupuestos y depuración).
var t_modo := 0.0


## Cambia de modo y reinicia su reloj. No valida transiciones: el cerebro es
## quien decide, con la percepción y la memoria delante.
func cambiar(nuevo: String) -> void:
	if nuevo == modo:
		return
	modo = nuevo
	t_modo = 0.0


## Avanza el reloj del modo. No decide ni ejecuta nada.
func actualizar(delta: float) -> void:
	t_modo += maxf(delta, 0.0)


func es_combate() -> bool:
	return modo == COMBATE


func es_legado() -> bool:
	return modo == LEGADO
