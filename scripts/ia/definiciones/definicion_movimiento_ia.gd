class_name DefinicionMovimientoIA
extends Resource
## Navegación, patrulla y leash de un arquetipo de enemigo (fase IA 8.2).
##
## Son datos puros: la lógica vive en `NavegacionEnemigo` y en `Enemigo`. Todas
## las distancias están en píxeles de pantalla, igual que las zonas de golpe y
## el resto de la simulación 2D. Los puntos de patrulla son desplazamientos
## respecto al hogar del enemigo, no coordenadas absolutas, para que el mismo
## arquetipo se pueda colocar en cualquier parte de una escena.

@export_group("Navegación")
## Usa `NavigationAgent2D` si hay una región de navegación (o se puede generar
## desde los muros estáticos). Si no, cae a steering directo con raycast.
@export var usar_navegacion := true
## Radio de navegación del navmesh (px). 0 = usa el radio real de los pies
## (`radio_pies × escala_heroe`). Se puede bajar un poco para que el cuerpo no
## exija huecos imposibles sin tocar la colisión ni la hurtbox.
@export var radio_navegacion := 0.0
## Segundos que dura la maniobra de escape local cuando se detecta un atasco,
## antes de volver a pedir ruta.
@export var duracion_escape := 0.45
## Segundos entre repaths. Evita pedir una ruta nueva en cada frame.
@export var repath_intervalo := 0.35
## Distancia máxima a la ruta antes de que el agente la invalide (px).
@export var path_max_distance := 48.0
## Radio del agente para el navmesh y el avoidance (px).
@export var radio_agente := 12.0
## Tamaño de celda del navmesh generado en runtime (px). Más grande = menos
## polígonos y horneado más rápido.
@export var celda_navegacion := 16.0
## Activa el avoidance RVO del `NavigationAgent2D` entre enemigos.
@export var avoidance := false
## Radio de avoidance (px). Solo se usa si `avoidance` está activo.
@export var radio_avoidance := 18.0
## Longitud del rayo de esquiva del fallback sin navmesh (px).
@export var rayo_esquiva := 34.0

@export_group("Atasco")
## Velocidad real (px/s) por debajo de la cual se considera que no avanza.
@export var velocidad_min_atasco := 8.0
## Segundos sin avanzar antes de forzar un repath.
@export var umbral_atasco := 0.8
## Repaths fallidos seguidos antes de darse por atascado.
@export var reintentos_atasco := 2
## Si persiste el atasco, el cerebro vuelve a casa (modo VOLVER).
@export var atasco_volver := true

@export_group("Patrulla")
## Ruta de patrulla como desplazamientos respecto al hogar. Vacía = se genera
## un circuito determinista con `patrulla_puntos_generados` y `patrulla_radio`.
@export var patrulla_puntos: Array[Vector2] = []
## Radio del circuito generado cuando no hay puntos (px de pantalla).
@export var patrulla_radio := 150.0
## Número de puntos del circuito generado.
@export_range(2, 12, 1) var patrulla_puntos_generados := 4
## Pausa entre puntos de patrulla (segundos).
@export var patrulla_pausa_min := 0.8
@export var patrulla_pausa_max := 2.5
## Al llegar a un extremo, recorre la ruta al revés.
@export var patrulla_ida_y_vuelta := true
## Corre durante la patrulla si el modelo tiene clip de carrera.
@export var correr_patrulla := false

@export_group("Leash")
## Distancia máxima al hogar antes de abandonar la persecución (px).
@export var leash_radio := 520.0
## Tiempo máximo acumulado en combate/investigación antes de volver a casa.
## 0 desactiva este límite.
@export var leash_tiempo := 18.0
## Distancia al hogar que cuenta como llegada (px).
@export var radio_llegada := 16.0
## Al llegar a casa recupera toda la vida y reinicia cooldowns.
@export var curar_al_volver := true
