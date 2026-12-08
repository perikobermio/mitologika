class_name DefinicionZona
extends Resource
## Forma de una zona de golpe (hitbox) o del cuerpo de un personaje (hurtbox).
## Las zonas se resuelven con datos, sin Area2D: cada ataque y cada personaje
## declaran su forma y el combate comprueba la intersección.

enum Forma { CIRCULO, CONO, RECTANGULO }

## Forma geométrica de la zona.
@export var forma: Forma = Forma.CIRCULO
## Radio del círculo o alcance máximo del cono, en píxeles.
@export var radio := 10.0
## Semiángulo del cono en radianes (solo para Forma.CONO).
@export var angulo := 1.72
## Ancho y alto del rectángulo en píxeles (solo para Forma.RECTANGULO).
@export var tamano := Vector2(20.0, 20.0)
## Desplazamiento respecto a los pies del personaje. En el cuerpo sirve para
## subir el hurtbox al torso; en un ataque, para adelantar la hitbox.
@export var desplazamiento := Vector2.ZERO
