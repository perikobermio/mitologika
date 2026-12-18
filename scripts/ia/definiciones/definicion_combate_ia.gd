class_name DefinicionCombateIA
extends Resource
## Spacing, selección de ataques y guardia de un arquetipo de enemigo.
##
## La decisión de ataque usa pesos por golpe y un rango de cooldown/retardo para
## que la IA no repita siempre el mismo golpe al mismo ritmo. La guardia es
## probabilística y se ejecuta en el estado `block` de `Personaje`; aquí solo
## viven sus umbrales. Todas las distancias están en píxeles de pantalla. Las
## direcciones tácticas se calculan sobre el suelo para que la mirada y el
## movimiento no se deformen por `ISO`, pero la distancia que decide acercarse
## o retroceder es la de pantalla, la misma que usan las zonas de golpe.
##
## Los `DefinicionAtaque` siguen aportando telegrafía, zona y daño; esta ficha
## solo decide **cuál** de ellos sale y **cuándo**.

@export_group("Spacing")
## Distancia a la que el enemigo quiere quedarse del objetivo (px). Se recorta
## al alcance de ataque real del nodo para que el golpe pueda salir.
@export var distancia_preferida := 90.0
## Banda muerta alrededor de `distancia_preferida` (px). Dentro de ella no se
## acerca ni se aleja: evita la vibración acercarse/retroceder.
@export var banda_muerta := 14.0
## Si el objetivo se pega más que esto, el enemigo retrocede (px).
@export var distancia_retroceso := 55.0
## Activa el retroceso táctico cuando el objetivo está demasiado cerca. Si es
## `false`, el enemigo nunca retrocede: se queda en su sitio o ataca.
@export var retroceder_si_cerca := true
## Corre al acercarse si el modelo tiene clip de carrera; si no, anda.
@export var correr_persecucion := true
## Multiplicador de velocidad de los desplazamientos tácticos de acecho
## (acercarse y persecución ciega). 1 = normal; 0.25 = avance lento.
@export_range(0.05, 1.0, 0.05) var acecho_rapidez := 1.0

@export_group("Strafe")
## Orbita alrededor del objetivo cuando está dentro de la banda muerta.
@export var strafe := true
## Radio de órbita (px). 0 = usa `distancia_preferida`.
@export var strafe_radio := 0.0
## Segundos entre cambios de sentido del strafe.
@export var strafe_cambio := 1.6
## Peso del movimiento tangencial frente a la corrección radial (0..1). Más
## bajo = mucho menos strafe.
@export_range(0.0, 1.0, 0.05) var strafe_velocidad := 0.55
## Multiplicador de la velocidad real de desplazamiento mientras strafea
## (1 = velocidad normal de marcha; 0.25 = strafe muy lento).
@export_range(0.05, 1.0, 0.05) var strafe_rapidez := 1.0
## Duración de cada ráfaga de strafe (s). Si `strafe_duracion` o
## `strafe_pausa` son mayores que 0 el strafe deja de ser continuo: alterna
## una ráfaga de strafe con una pausa quieta en idle.
@export_range(0.0, 5.0, 0.05) var strafe_duracion := 0.0
## Pausa quieta entre ráfagas de strafe (s). 0 = sin pausa.
@export_range(0.0, 10.0, 0.05) var strafe_pausa := 0.0
## Duración de cada paso atrás táctico cuando el objetivo está demasiado cerca
## (s). Con 0 el retroceso es continuo mientras siga dentro del umbral.
@export_range(0.0, 5.0, 0.05) var retroceso_duracion := 0.0
## Pausa quieta en idle entre pasos atrás (s). 0 = sin pausa.
@export_range(0.0, 10.0, 0.05) var retroceso_pausa := 0.0
## Multiplicador de velocidad real al retroceder (1 = normal; <1 lento).
@export_range(0.05, 1.0, 0.05) var retroceso_rapidez := 1.0
## Distancia a la que los aliados se repelen (px). 0 desactiva la separación.
@export var separacion_aliados := 44.0
## Fuerza de la separación frente al movimiento táctico.
@export_range(0.0, 2.0, 0.05) var separacion_peso := 0.9

@export_group("Selección de ataque")
## Peso relativo de cada golpe del combo (1 = normal, 0 = nunca). Si la lista
## es más corta que `total_combo()`, los golpes sin peso valen 1. Con todos los
## pesos a 0 se elige uniformemente. Se respeta siempre `total_combo()`.
@export var ataques_pesos: Array[float] = [1.0, 1.0, 1.0]
## Cooldown entre ataques (s). Si ambos son 0 se usa el `cooldown_ataque` del
## nodo (compatibilidad); con `cooldown_max < cooldown_min` manda el mínimo.
@export var cooldown_min := 0.0
@export var cooldown_max := 0.0
## Retardo variable antes de cada golpe (s), dentro del cooldown. 0 = sin
## retardo. Rompe la cadencia sin alargar el cooldown declarado.
@export var ataque_retardo_min := 0.0
@export var ataque_retardo_max := 0.0

@export_group("Respiro")
## Tras terminar un ataque o combo, el enemigo permanece quieto en idle durante
## el cooldown restante antes de volver a acercarse o atacar. Desactivado por
## defecto para no cambiar el ritmo de los arquetipos existentes.
@export var respiro_tras_ataque := false

@export_group("Perfiles de ataque")
## Perfiles de utilidad (fase IA 8.3, paso 4). Si la lista está vacía se
## conserva la selección legada por pesos de `ataques_pesos`; con perfiles,
## manda `SelectorAtaque` y cada perfil declara sus filtros, curvas y cadencia.
@export var perfiles: Array[PerfilAtaqueIA] = []
## Pausa mínima global entre acciones ofensivas (s). Complementa el cooldown
## por perfil; con `0` no impone nada extra. Los enemigos sin perfiles no lo
## usan, para conservar intacto el comportamiento legado.
@export var cooldown_global := 0.6
## Stamina mínima para iniciar un ataque. 0 desactiva el umbral.
@export var stamina_minima_ataque := 15.0

@export_group("Compromiso del ataque")
## Parte de la anticipación (0–1) en la que el golpe todavía corrige la
## puntería hacia el objetivo. Pasada, queda bloqueado hasta terminar: rodar
## tarde esquiva, rodar pronto no. 0 = sin seguimiento (el golpe sale hacia
## donde miraba al empezar). Cada `DefinicionAtaque` puede sobrescribirlo.
@export_range(0.0, 1.0, 0.05) var seguimiento_ataque := 0.6
## Velocidad de esa corrección, en grados por segundo (más lenta que el giro
## normal: el enemigo se reorienta, no se teletransporta).
@export var giro_ataque := 180.0
## Giro total máximo durante el seguimiento, en grados desde el inicio del
## golpe. Rodear al enemigo lo bastante rápido saca al jugador del arco.
@export_range(0.0, 180.0, 1.0) var giro_ataque_max := 60.0

@export_group("Guardia")
## Interruptor del arquetipo: sin esto, el enemigo no se cubre aunque la
## probabilidad sea mayor que 0. Es opt-in explícito para no cambiar el
## comportamiento de enemigos ya existentes.
@export var puede_bloquear := false
## Probabilidad (0..1) de cubrirse cuando el objetivo está cerca y el ataque
## aún está en cooldown. 0 desactiva el bloqueo del arquetipo.
@export_range(0.0, 1.0, 0.05) var bloqueo_probabilidad := 0.0
## Duración de la guardia una vez decidida (s). Al agotarse se sale solo.
@export var bloqueo_duracion := 1.0
## Cooldown entre decisiones de bloqueo (s). Se fuerza al menos la duración.
@export var bloqueo_cooldown := 4.0
## Distancia al objetivo por debajo de la cual se considera cubrirse (px).
@export var bloqueo_distancia := 150.0

@export_group("Esquiva reactiva")
## Probabilidad (0..1) de esquivar cuando el objetivo entra en ataque. 0
## desactiva la esquiva reactiva.
@export_range(0.0, 1.0, 0.05) var probabilidad_esquiva := 0.0
## Cooldown entre esquivas (s).
@export var cooldown_esquiva := 2.5
## Retardo de reacción desde que se detecta el ataque hasta que se decide
## esquivar (s). Evita reflejos perfectos.
@export var reaccion_esquiva := 0.2
## Probabilidad (0..1) de encadenar una esquiva tras recibir un golpe, una vez
## que la reacción `hurt` termina. 0 la desactiva.
@export_range(0.0, 1.0, 0.05) var esquivar_tras_golpe := 0.0
## Invulnerabilidad breve tras recibir un golpe (s), activa por defecto para
## enemigos en movimiento. Rompe el stunlock `hurt` + golpes, pero no convierte
## al enemigo en invulnerable permanente. Los maniquíes estáticos la ignoran.
@export var invulnerabilidad_post_golpe := 0.25

@export_group("Grupo")
## Coordina slots angulares y token de ataque entre enemigos que comparten
## objetivo. Con un solo enemigo no tiene efecto.
@export var grupo_activo := true
## Número máximo de enemigos que pueden iniciar ataque a la vez (1–2).
@export var max_atacantes := 1
## Radio del anillo de cobertura alrededor del objetivo (px).
@export var radio_anillo := 120.0
## Número de posiciones angulares repartidas alrededor del objetivo.
@export_range(2, 12, 1) var slots_grupo := 6
## Segundos entre relevos del token de ataque. 0 = siempre los primeros.
@export var tiempo_token := 3.0
## Con `true`, los slots de grupo se reparten por detrás del objetivo (según su
## mirada) en vez de alrededor de todo el círculo. Lo usan las manadas para
## intentar atacar por la espalda.
@export var flanquear_por_detras := false
## Apertura total del arco trasero donde se reparten los slots (radianes).
@export_range(0.5, 6.2, 0.1) var arco_flanqueo := 2.6

@export_group("Reacción al daño")
## Probabilidades (0..1) de cada reacción tras recibir un golpe que quita vida.
## Se sortea una sola vez por golpe; lo que no suma hasta 1 es «nada». Rodar
## usa `esquivar_tras_golpe` (grupo «Esquiva reactiva»). La reacción se ejecuta
## al quedar libre de `hurt`, tras `reaccion_dano_retardo`, y caduca si no puede
## salir en `reaccion_dano_caducidad` segundos.
@export_range(0.0, 1.0, 0.05) var reaccion_contraatacar := 0.0
@export_range(0.0, 1.0, 0.05) var reaccion_bloquear := 0.0
@export_range(0.0, 1.0, 0.05) var reaccion_retroceder := 0.0
## Retardo antes de reaccionar (s): evita reflejos perfectos.
@export var reaccion_dano_retardo := 0.15
## Segundos que la reacción pendiente sigue siendo válida.
@export var reaccion_dano_caducidad := 1.0
## Duración del retroceso de reacción (s), andando hacia atrás sin perder la
## mirada del objetivo.
@export var reaccion_retroceso_duracion := 0.6

@export_group("Poise")
## Aguante de postura. 0 = sin poise (por defecto): cada golpe reacciona como
## siempre. Con poise, los golpes acumulan su daño sin interrumpir; al llegar a
## `poise` la postura se rompe y el enemigo queda aturdido `poise_aturdimiento`.
@export var poise := 0.0
## Segundos aturdido al romper la postura.
@export var poise_aturdimiento := 1.5
## Segundos sin recibir golpes tras los que el poise acumulado se vacía.
@export var poise_reinicio := 3.0

@export_group("Huida y curación")
## Fracción de vida (0..1) por debajo de la cual huye. 0 = nunca huye (por
## defecto).
@export_range(0.0, 1.0, 0.05) var huir_salud := 0.0
## Distancia (px) que intenta poner entre él y el objetivo.
@export var huir_distancia := 300.0
## Duración máxima de la huida (s): pasada, vuelve al combate sí o sí.
@export var huir_duracion := 6.0
## Huidas permitidas por encuentro (se recargan al revivir o volver a casa).
@export var huidas_max := 1
## Curaciones disponibles por encuentro. 0 = no se cura (por defecto).
@export var curar_usos := 0
## Vida recuperada por curación, como fracción de la vida máxima.
@export_range(0.0, 1.0, 0.05) var curar_cantidad := 0.4
## Solo se cura si el objetivo (o su última posición conocida) está al menos a
## esta distancia (px).
@export var curar_distancia := 240.0
## Segundos quieto que tarda en curarse; un golpe lo corta.
@export var curar_tiempo := 1.0

@export_group("Refuerzos")
## Al morir, llama a los aliados cercanos: acuden a investigar el sitio y
## heredan al asesino como objetivo. Apagado por defecto.
@export var pedir_refuerzos := false
## Radio (px) en el que se oye la llamada de refuerzos.
@export var radio_refuerzos := 600.0
