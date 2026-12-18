class_name DefinicionIA
extends Resource
## Ficha de IA de un enemigo. Es el punto de entrada de los datos: un enemigo
## nuevo se define con un `.tres` de este tipo y sus subrecursos.
##
## Cada `.tres` de `definiciones/ia/` es un nivel/conducta completa (por
## ejemplo `enemy/strong_slow_lv2.tres`): no guarda un nivel numérico de inteligencia, sino
## las capacidades y perfiles que ese nivel usa tal cual. Los enemigos eligen
## una ficha ya creada en `DefinicionPersonaje.ia`.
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

## Color del overlay de depuración de la ficha.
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

@export_group("Comportamiento")
## Interruptores de comportamiento heredados por el nodo `Enemigo` salvo que la
## instancia de escena los escriba explícitamente.
@export var atacar := true
## Muñeco quieto: la IA percibe y decide, pero no se desplaza.
@export var estatico := false
## Ritmo del maniquí sin `DefinicionIA` (fallback legado).
@export var intervalo_estatico := 3.0
## Movimiento aleatorio del cerebro legado: pausas y probabilidad de parar.
@export var pausa_min := 0.8
@export var pausa_max := 2.8
@export_range(0.0, 1.0) var probabilidad_parar := 0.25
## Imprime el resumen de la IA una vez por segundo.
@export var depurar_ia := false

# TODO(IA 8.5): @export var grupo: DefinicionGrupoIA
#   Roles, tokens y anillos cerca/lejos.
# TODO(IA 8.6): @export var jefe: DefinicionJefeIA
#   Fases, arena y transiciones (null para enemigos normales).
