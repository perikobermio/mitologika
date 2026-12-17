class_name DefinicionIA
extends Resource
## Ficha de IA de un arquetipo de enemigo. Es el punto de entrada de los datos:
## un enemigo nuevo se define con un `.tres` de este tipo y sus subrecursos.
##
## Desde 8.2 incluye percepción, movimiento táctico (navegación, patrulla,
## leash y strafe) y ajustes comunes. Combate avanzado, grupo y jefe se añaden
## en sus fases correspondientes.

enum Arquetipo { SOLDADO, BRUTO, ARQUERO, ESCUDERO, ELITE, JEFE }

## Identificador estable para depuración, tests y referencias entre datos.
@export var id := "enemigo"
## Nombre visible en herramientas y en el HUD de jefe.
@export var nombre := "Enemigo"
## Personalidad base del arquetipo. Sirve para presets y validaciones.
@export var arquetipo: Arquetipo = Arquetipo.SOLDADO
## Percepción del arquetipo. Si falta, `CerebroIA` usa una por defecto.
@export var percepcion: DefinicionPercepcion
## Semilla del RNG propio. 0 = desfase derivado de la instancia (cada enemigo
## tiene su fase); distinto de 0 = desfase determinista para tests.
@export var semilla := 0

@export_group("Nivel de IA")
## Nivel de inteligencia del arquetipo (1..20): 1 es un enemigo tonto que
## ataca sin más y 20 uno muy listo (emboscadas, ataques combinados, de poder y
## coordinación). Ver `NivelIA` para las franjas y rasgos desbloqueados.
@export_range(1, 20, 1) var nivel_ia := NivelIA.DEFECTO
## Color del overlay de depuración del arquetipo.
@export var depuracion_color := Color.CYAN

@export_group("Movimiento")
## Navegación, patrulla y leash. Si falta, se usan los valores por defecto de
## `DefinicionMovimientoIA` (steering con navmesh opcional).
@export var movimiento: DefinicionMovimientoIA

@export_group("Combate")
## Spacing, strafe, separación de aliados, selección de ataque con pesos,
## guardia, esquiva reactiva y coordinación de grupo. Si falta, se usan los
## valores por defecto de `DefinicionCombateIA`.
@export var combate: DefinicionCombateIA

@export_group("Ajustes del enemigo")
## Bloque de balance común a todos los enemigos (escala, huella, distancias,
## cooldown y ventana de parry por defecto). La instancia de escena manda sobre
## estos valores; los campos a 0 no sobrescriben nada.
@export var ajustes: AjustesEnemigo

# TODO(IA 8.5): @export var grupo: DefinicionGrupoIA
#   Roles, tokens y anillos cerca/lejos.
# TODO(IA 8.6): @export var jefe: DefinicionJefeIA
#   Fases, arena y transiciones (null para enemigos normales).
