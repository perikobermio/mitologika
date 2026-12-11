class_name DefinicionIA
extends Resource
## Ficha de IA de un arquetipo de enemigo. Es el punto de entrada de los datos:
## un enemigo nuevo se define con un `.tres` de este tipo y sus subrecursos.
##
## En la fase 8.0 solo existen la percepción y los metadatos. Los subrecursos de
## combate, movimiento, grupo y jefe se añadirán en sus fases correspondientes
## para no crear recursos vacíos que luego cambien de forma.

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
## Color del overlay de depuración del arquetipo.
@export var depuracion_color := Color.CYAN

# TODO(IA 8.3): @export var combate: DefinicionCombateIA
#   Spacing, reacciones, poise, huida y perfiles de ataque.
# TODO(IA 8.2): @export var movimiento: DefinicionMovimientoIA
#   Navegación, patrullas, leash y strafe.
# TODO(IA 8.5): @export var grupo: DefinicionGrupoIA
#   Roles, tokens y anillos cerca/lejos.
# TODO(IA 8.6): @export var jefe: DefinicionJefeIA
#   Fases, arena y transiciones (null para enemigos normales).
