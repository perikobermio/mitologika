class_name DefinicionClip
extends Resource
## Datos de una animación de ataque: qué clip es y en qué fotogramas pasa cada
## cosa. Se ajusta una vez por animación (al traerla de Blender) y la comparten
## todos los ataques que la usan: cada `DefinicionAtaque` apunta a su clip y
## solo decide sus tiempos, daño y propiedades.
##
## Todas las marcas van en fracciones 0..1 de la duración del clip. El ataque
## reparte el clip así: la preparación reproduce [0, contacto], el impacto
## [contacto, barrido_fin] y la recuperación [barrido_fin, 1].
##
## Un clip nuevo se crea con un .tres de este tipo en
## `definiciones/clips/<personaje>/`. El nombre lógico de `animacion` es el que
## enlaza con `DefinicionCuerpo.animaciones_3d` del personaje: dos modelos con
## el mismo nombre lógico pueden compartir el mismo `DefinicionAtaque`.

## Nombre lógico de la animación (para Artzai, el nombre normalizado en
## snake_case de su FBX, p. ej. "standing_melee_attack_backhand"). Tiene que
## existir en `animaciones_3d` de la definición del cuerpo del personaje.
@export var animacion := "attack"

@export_group("Marcas del golpe")
## Fotograma en que el arma empieza a barrer (fin del gesto de carga).
@export_range(0.0, 1.0, 0.01) var barrido_inicio := 0.3
## Fotograma en que el arma alcanza al objetivo. Cae entre el inicio y el fin
## del barrido; es el instante que el ataque coloca al acabar su preparación.
@export_range(0.0, 1.0, 0.01) var contacto := 0.4
## Fotograma en que termina el barrido.
@export_range(0.0, 1.0, 0.01) var barrido_fin := 0.44

@export_group("Estela")
## Tramo del clip donde se dibuja la estela de viento. 0 y 0 = automático (el
## efecto detecta el barrido real del arma). Que se vea o no lo decide cada
## ataque (`DefinicionAtaque.estela`).
@export_range(0.0, 1.0, 0.01) var estela_inicio := 0.0
@export_range(0.0, 1.0, 0.01) var estela_fin := 0.0


## Tramo del barrido `[inicio, fin]`, con el contacto siempre dentro.
func tramo_golpe() -> Array:
	return [minf(barrido_inicio, contacto), maxf(barrido_fin, contacto)]
