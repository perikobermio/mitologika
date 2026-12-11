class_name DefinicionPercepcion
extends Resource
## Parámetros de percepción de un enemigo: vista, oído, consciencia y agresión.
##
## Son datos puros: la lógica que los usa vive en `PercepcionEnemigo`. Todas las
## distancias están en píxeles de pantalla, igual que las zonas de golpe, para
## no mezclar unidades con el cuerpo 3D. Los ángulos son grados totales (no
## semiángulos), porque es lo que se lee mejor en el Inspector.

@export_group("Vista")
## Alcance del cono de visión en píxeles de pantalla.
@export var vision_rango := 420.0
## Apertura total del cono en grados (100 = 50° a cada lado de la mirada).
@export_range(0.0, 360.0, 1.0) var vision_angulo := 100.0
## Burbuja que ignora el cono: evita que un enemigo sea ciego a alguien pegado
## a su espalda.
@export var vision_rango_cercano := 90.0
## Segundos entre chequeos de visión (10–20 Hz, escalonado entre enemigos).
@export var vision_intervalo := 0.12
## Puntos de muestreo en píxeles (cabeza, torso, pies) para no fallar por una
## sola silueta tapada.
@export var vision_puntos: Array[Vector2] = [
	Vector2(0, -20), Vector2.ZERO, Vector2(0, 12)
]
## Si está activo, un rayo contra `mascara_vision` puede tapar al objetivo.
@export var requiere_linea_vision := true
## Qué capas bloquean la vista. Los cuerpos de personajes no deben taparla.
@export var mascara_vision := Capas.MUNDO

@export_group("Oído")
## Radio de sonidos normales (andar, pasos).
@export var oido_radio := 260.0
## Radio de un héroe corriendo.
@export var oido_radio_correr := 380.0
## Radio de golpes y armas al atacar.
@export var oido_radio_ataque := 300.0
## Radio de hechizos y magia.
@export var oido_radio_magia := 420.0
## Segundos entre chequeos de oído. Evita que el mismo paso o golpe dispare un
## estímulo cada frame; el oído no se bloquea con paredes en esta fase.
@export var oido_intervalo := 0.5

@export_group("Consciencia")
## Consciencia 0..1 a partir de la que se pasa a SOSPECHA.
@export_range(0.0, 1.0, 0.01) var sospecha_umbral := 0.30
## Consciencia 0..1 a partir de la que se pasa a COMBATE.
@export_range(0.0, 1.0, 0.01) var alerta_umbral := 1.0
## Retardo humano antes de reaccionar a un estímulo (segundos).
@export var reaccion_retardo := 0.25
## Tiempo sin ver al objetivo antes de empezar a olvidar.
@export var perdida_gracia := 0.8
## Segundos que conserva la última posición conocida.
@export var memoria_segundos := 12.0
## Segundos que tarda la confianza en bajar hasta 0.
@export var olvido_segundos := 8.0
## Velocidad de subida de la consciencia (unidades 0..1 por segundo). Sube
## rápido para que romper la línea de visión sea una decisión, no un reset.
@export var velocidad_subida := 2.0
## Velocidad de bajada de la consciencia (0..1 por segundo). Baja lenta para
## que el enemigo no olvide al héroe en cuanto deja de verlo.
@export var velocidad_bajada := 0.5

@export_group("Agresión")
## Consciencia que aporta recibir daño (1.0 = alerta plena).
@export_range(0.0, 1.0, 0.01) var aggro_por_dano := 1.0
## Consciencia que contagia un aliado alertado.
@export_range(0.0, 1.0, 0.01) var aggro_por_aliado := 0.6
## Radio del «grito» que alerta a los aliados.
@export var radio_alerta_aliados := 420.0
## Si un aliado ya tiene objetivo, este lo adopta.
@export var heredar_objetivo := true
## No reacciona a un héroe que ya está muerto.
@export var ignorar_muerto := true
## Ve a través de paredes. Solo para jefes o scripts concretos; la percepción
## normal necesita línea de visión.
@export var ver_a_traves_de_paredes := false
