class_name DefinicionMovimiento
extends Resource
## Movimiento, defensa, combate base y ajustes de jugador propios de un
## personaje. `Personaje` copia **todas** las propiedades exportadas de este
## recurso a sus campos homónimos al arrancar y en caliente, salvo que la
## escena o la instancia las sobrescriban explícitamente.

@export_group("Movimiento")
@export var walk_speed := 110.0
## Velocidad de carrera = walk_speed × multiplicador_correr. Se edita aquí,
## en la DefinicionMovimiento de cada personaje (para Artzai, en
## `definiciones/artzai.tres` → movimiento) o en vivo en la fila
## «multiplicador_correr» del modo debug F2.
@export var multiplicador_correr := 1.9
@export var velocidad_anim_caminar := 1.0
@export var velocidad_anim_correr := 1.0
@export var velocidad_anim_ataque := 1.0
@export var velocidad_anim_esquivar := 1.0
## Distancia que debe cubrir la voltereta sobre el suelo (px). La velocidad se
## deriva de ella. En pantalla, el eje vertical se ve a la mitad por ISO.
@export var distancia_voltereta := 90.0
## Segundos para pasar de parado a la velocidad máxima (0 = instantáneo).
@export var tiempo_aceleracion := 0.1
## Segundos para pararse, bajar de velocidad o invertir el sentido.
@export var tiempo_frenado := 0.07
@export var invulnerable_rodando := true
## Si true, la velocidad de pantalla es constante en todas las direcciones;
## si false, es constante sobre el suelo (la vertical se ve a la mitad).
@export var velocidad_uniforme_suelo := false
## La voltereta cubre la misma distancia sobre el suelo en todas direcciones.
@export var voltereta_uniforme_suelo := true

@export_group("Ataques (base)")
## Multiplica la velocidad de todos los clips de ataque del personaje.
## Los ataques con `DefinicionAtaque.clip` y ventanas estándar usan además
## `DefinicionAtaque.velocidad`; este factor se aplica igualmente al ritmo.
@export_range(0.5, 3.0, 0.05) var multiplicador_velocidad_ataque := 1.0
## Duración base de la fase de ataque (modelo legado sin ventanas estándar).
## En el modelo actual cada ataque lleva su preparación, impacto y recuperación
## en su DefinicionAtaque; este valor es el respaldo para ataques sin ventanas.
@export var duracion_ataque := 1.0
## Recuperación tras el último golpe del combo (solo ataques sin ventanas).
@export var recuperacion_tras_combo := 1.0
## Fracción de la carga de cada golpe en el modelo legado (menor = arranca
## antes). Los ataques actuales con ventanas no lo usan.
@export_range(0.05, 1.0, 0.05) var carga_primer_ataque := 0.5
@export_range(0.05, 1.0, 0.05) var carga_segundo_ataque := 1.0
@export_range(0.05, 1.0, 0.05) var carga_tercer_ataque := 1.0
## Deja una fase de reposo al final de cada golpe del combo (modelo legado).
@export var reposo_primer_ataque := false
@export var reposo_segundo_ataque := false
@export var reposo_tercer_ataque := true
## Fracción de la carga que ocupa el anticipo (el resto es reposo/seguimiento).
@export_range(0.05, 1.0, 0.05) var fraccion_carga := 0.5
## Duración de la ventana de daño tras el impacto (modelo legado).
@export_range(0.0, 0.5, 0.01) var ventana_golpe := 0.08

@export_group("Combate (respaldo)")
## Valores de respaldo si el personaje no trae ataque definido.
@export var alcance_golpe := 70.0
@export var danio_golpe := 25.0
@export var retardo_golpe := 0.16
@export_range(0.0, PI, 0.01) var angulo_golpe := 1.7214
@export var multiplicador_radio_onda := 2.0
@export var danio_onda := 20.0
## Multiplicador de la animación de ataque de los sprites antiguos.
@export_range(0.1, 5.0, 0.05) var attack_speed := 1.0
## Respaldo legado de `Enemigo.danio` cuando no hay ataque definido.
@export var danio := 12.0

@export_group("Entrada")
## Segundos que una pulsación queda en el buffer esperando a poder ejecutarse.
@export_range(0.0, 0.6, 0.01) var buffer_ventana := 0.18

@export_group("Jugador")
## Umbral del stick derecho para cambiar de objetivo fijado.
@export_range(0.2, 1.0, 0.05) var umbral_stick_objetivo := 0.5
## Tiempo mínimo entre cambios de objetivo con el stick mantenido.
@export var espera_stick_objetivo := 0.18
## Segundos quieto antes de entrar en `idle_unarmed` en bucle.
@export_range(0.0, 30.0, 0.1) var espera_idle_inicial := 5.0

@export_group("Colisión")
## Radio de los pies sobre el suelo (px, antes de `escala_heroe`). En pantalla
## es una elipse 2:1: este radio a lo ancho y la mitad a lo alto.
@export var radio_pies := 7.0

@export_group("Defensa")
@export var reduccion_bloqueo := 0.8
## Arco frontal que protege la guardia, en grados (180 = media vuelta).
@export_range(90.0, 360.0, 5.0) var arco_bloqueo := 180.0
## Velocidad al andar cubierto, como fracción de la velocidad normal.
@export_range(0.0, 1.0) var multiplicador_bloqueo := 0.45
## Velocidad agachado, como fracción de la velocidad normal. Agachado no corre.
@export_range(0.0, 1.0) var multiplicador_agachado := 0.45
@export var pose_bloqueo := 0.35
@export var pose_lanzar := 0.55
## Duración total de las acciones de parry y poción (segundos).
@export var duracion_parry := 0.45
@export var duracion_pocima := 2.0
## Ventana fija del parry del defensor, en segundos desde que se pulsa.
@export var parry_ventana_inicio := 0.06
@export var parry_ventana_fin := 0.24
## Tiempo que queda aturdido el atacante al acertar el parry.
@export var parry_aturdimiento := 2.2
## Fuerza y duración del retroceso al bloquear un golpe.
@export var retroceso_bloqueo := 140.0
@export var duracion_retroceso := 0.18
## Tiempo mínimo sin guardia antes de que una nueva pulsación de bloqueo pueda
## abrir la ventana de bloqueo perfecto (0 = sin rearme).
@export var bloqueo_perfecto_rearme := 0.18
## Stamina que cuesta defender un impacto, un parry acertado o una voltereta.
@export var coste_bloqueo := 10.0
@export var coste_parry := 8.0
@export var coste_voltereta := 25.0

@export_group("Aspecto")
@export var escala_heroe := 1.0

@export_group("Perspectiva")
@export var usar_perspectiva := false
@export var escala_lejos := 0.72
@export var escala_cerca := 1.05
@export_range(0.0, 1.0) var banda_lejos := 0.30
@export_range(0.0, 1.0) var banda_cerca := 0.95
@export var suavizado := 8.0
