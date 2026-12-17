class_name DefinicionZona
extends Resource
## Forma de una zona de golpe (hitbox) o del cuerpo de un personaje (hurtbox).
## Las zonas se resuelven con datos, sin Area2D: cada ataque y cada personaje
## declaran su forma y el combate comprueba la intersección.

enum Forma { CIRCULO, CONO, RECTANGULO }

## Forma geométrica de la zona, expresada en el **plano del suelo** (misma
## unidad en X y en Y; en pantalla la Y se ve achatada por `ISO = 0.5`).
@export var forma: Forma = Forma.CIRCULO
## Radio del círculo o alcance máximo del cono, en píxeles de suelo. Un mismo
## radio cubre la misma distancia en todas las direcciones del suelo.
@export var radio := 10.0
## Semiángulo del cono en radianes en el plano del suelo (solo Forma.CONO).
@export var angulo := 1.72
## Ancho y alto del rectángulo en píxeles de suelo (solo Forma.RECTANGULO).
@export var tamano := Vector2(20.0, 20.0)
## Desplazamiento en el plano del suelo respecto a los pies del personaje. En el
## cuerpo sirve para desplazar el hurtbox; en un ataque, para adelantar la caja.
@export var desplazamiento := Vector2.ZERO
