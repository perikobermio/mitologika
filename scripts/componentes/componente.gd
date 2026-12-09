class_name ComponentePersonaje
extends Node
## Base de los controladores de un personaje (punto 2 del roadmap de combate).
##
## Cada componente tiene una sola responsabilidad (movimiento, estados, combate,
## defensa, objetivo, estadísticas, animación, magia...). La raíz del personaje
## (Personaje y sus controladores Jugador/Enemigo) los crea si faltan, les pasa
## una referencia a sí misma y los llama en un orden fijo cada frame. Por eso
## los componentes no usan su propio _physics_process: así el orden de
## ejecución es determinista y no depende del orden de los nodos en el árbol.
##
## La configuración (exports del inspector) sigue viviendo en la raíz del
## personaje y en su DefinicionPersonaje: los componentes la leen de ahí.

## Raíz del personaje al que pertenece este componente (un Personaje).
var personaje


## La raíz llama a esto antes que a nada (incluso antes de aplicar la definición).
func configurar(p) -> void:
	personaje = p
	set_process(false)
	set_physics_process(false)
