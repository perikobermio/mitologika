class_name Capas
## Capas de colisión 2D del juego (roadmap, fase 1.4). Los nombres están
## también en Proyecto > Configuración > Nombres de capas > Física 2D.
##
## - MUNDO: muros y objetos estáticos de cada escena. Bloquean a todos y son
##   lo único que corta los rayos de visión y de la onda.
## - HEROE: los pies del héroe.
## - ENEMIGOS: los pies de enemigos y demás personajes.
## - ZONAS: áreas de entrada y salida de escena (solo detectan al héroe).
##
## Héroe y enemigos chocan entre sí también al rodar: no se atraviesan.

const MUNDO := 1 << 0
const HEROE := 1 << 1
const ENEMIGOS := 1 << 2
const ZONAS := 1 << 3
