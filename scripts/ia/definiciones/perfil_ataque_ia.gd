class_name PerfilAtaqueIA
extends Resource
## Perfil de un ataque para el selector por utilidad (fase IA 8.3, paso 4).
##
## Referencia un ataque real del `DefinicionPersonaje` (por `ataque_id` o por
## `combo_id` + `indice`) y añade las condiciones y curvas con las que
## `SelectorAtaque` decide si puede salir y con qué peso. Todas las distancias
## y ángulos de filtro están en píxeles de pantalla y grados de suelo.

## Id del `DefinicionAtaque` referenciado. Vacío = usar `combo_id` + `indice`.
@export var ataque_id := ""
## Combo al que pertenece. Vacío = combo por defecto del personaje.
@export var combo_id := ""
## Golpe 1..n dentro del combo (se usa si no hay `ataque_id`).
@export var indice := 1
## Índices siguientes del combo que se encadenan tras `indice` (vacío = ataque
## suelto). Se resuelven y encadenan en ese orden; por defecto siguen el
## siguiente índice del combo activo.
@export var cadena: Array[int] = []

@export_group("Filtros duros")
## Distancia mínima y máxima en píxeles de pantalla. El máximo efectivo nunca
## supera el radio real de la zona del ataque.
@export var rango_min := 0.0
@export var rango_max := 110.0
## Ángulo máximo en grados respecto a la mirada. Si el ataque es un cono, el
## máximo efectivo tampoco supera el semiángulo real de la zona.
@export var angulo_max := 60.0
## No puede salir si el objetivo está tras un muro/obstáculo estático.
@export var requiere_linea_vision := true
## Solo puede usarse como primer ataque del encuentro.
@export var solo_apertura := false
## Rol requerido ("atacante", "apoyo"...). Vacío = cualquiera.
@export var rol_requerido := ""
## Tokens de grupo que ocupa. Si `tokens_libres` del contexto no llega, se veta.
@export var coste_token := 1

@export_group("Puntuación")
## Peso inicial antes de aplicar las curvas.
@export var peso_base := 1.0
## Cómo cae el peso con la distancia (1 = en rango mínimo, 0 = en el máximo).
@export var curva_distancia: CurvaRespuesta
## Cómo cae el peso con el ángulo (1 = de frente, 0 = en el borde).
@export var curva_angulo: CurvaRespuesta
## Peso según la salud propia (0..1).
@export var curva_salud: CurvaRespuesta
## Peso según la salud del objetivo (0..1).
@export var curva_salud_objetivo: CurvaRespuesta
## Multiplicador por fase de jefe. Vacío = 1 en todas.
@export var peso_por_fase: Array[float] = []

@export_group("Cadencia")
## Segundos de cooldown propio tras usarlo. 0 = sin cooldown propio.
@export var cooldown := 2.0
## Variación ± del cooldown para no sincronizar ataques.
@export var cooldown_aleatorio := 0.4
## Máximo de usos consecutivos del mismo ataque. -1 = ilimitado; 0 = inválido.
@export var max_consecutivos := 2

@export_group("Condiciones del objetivo")
## Claves esperadas: `objetivo_curando`, `objetivo_bloqueando`,
## `objetivo_rodando`, `objetivo_atacando`, `objetivo_de_espaldas`. Cada
## entrada exige que el estado del objetivo coincida con su booleano.
@export var condiciones := {}
## Condiciones que deben cumplirse en cada eslabón para continuar la cadena
## (`cadena`). Si alguna falla, el combo corta al terminar el golpe en curso.
## Usa las mismas claves bool que `condiciones`.
@export var condiciones_continuar := {}

@export_group("Nivel de IA")
## Nivel mínimo (1..20) para que este perfil pueda elegirse. 1 = disponible
## para cualquier enemigo; valores altos lo reservan a IAs listas.
@export_range(1, 20, 1) var nivel_minimo := 1
## Emboscada: exige un objetivo de espaldas o la apertura del encuentro y que
## la IA tenga desbloqueada la capacidad `NivelIA.EMBOSCADA` (nivel 13+).
@export var es_emboscada := false
## Ataque de poder: requiere `NivelIA.ATAQUE_PODER` (nivel 8+). Marca el golpe
## como opción de castigo, no lo hace más fuerte por sí solo.
@export var es_poder := false

@export_group("Telegrafía y compromiso")
@export var telegrafia_color := Color(1.0, 0.9, 0.7)
@export var telegrafia_sonido: AudioStream
@export var interrumpible := true
# La hiperarmadura vive en `DefinicionAtaque.hiperarmadura` (es del golpe, no
# del perfil de selección).
## No se puede bloquear ni parar; se anuncia con más margen.
@export var es_agarre := false
## Requiere línea de visión y (cuando exista el director) token de rango.
@export var es_proyectil := false


func _init() -> void:
	if curva_distancia == null:
		curva_distancia = CurvaRespuesta.new()
	if curva_angulo == null:
		curva_angulo = CurvaRespuesta.new()
	if curva_salud == null:
		curva_salud = CurvaRespuesta.constante()
	if curva_salud_objetivo == null:
		curva_salud_objetivo = CurvaRespuesta.constante()


## Clave estable del perfil para cooldowns y consecutivos. Los perfiles con
## cadena incluyen sus índices para no chocar con el ataque suelto inicial.
func clave() -> String:
	var base := ataque_id if ataque_id != "" else (
		"%s:%d" % [combo_id, indice] if combo_id != "" else str(indice))
	if cadena.is_empty():
		return base
	var tramos: Array[String] = [base]
	for extra in cadena:
		tramos.append(str(extra))
	return ">".join(tramos)
