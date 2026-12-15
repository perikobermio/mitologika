class_name DefinicionAtaque
extends Resource
## Ataque de un personaje. Cada entrada del combo declara su animación, daño,
## hitbox, tiempos y efectos. El sistema común de Personaje lo ejecuta sin
## saber de qué personaje se trata.

## Identificador interno (para depuración y efectos).
@export var id := "ataque"
## Nombre lógico de la animación ("attack", "attack2", "attack3"...).
@export var animacion := "attack"
## Daño que reparte a cada objetivo alcanzado.
@export var dano := 25.0
## Stamina que cuesta arrancar este golpe. 0 = gratis (enemigos y ataques
## heredados). Se paga una sola vez al empezar el golpe, nunca al encadenar en
## falso ni al terminar la animación.
@export var coste_stamina := 0.0
## Forma de la hitbox del ataque, relativa a los pies del atacante.
@export var zona: DefinicionZona
## Ventanas estándar del ataque, en segundos (modelo startup/active/recovery
## del roadmap). Si `anticipacion` o `activo` son mayores que 0, mandan sobre
## las fracciones del clip y la animación se retima para encajar.
## Tiempo desde que empieza el ataque hasta que el arma contacta.
@export var anticipacion := 0.0
## Duración de la ventana de daño (la hitbox solo hiere durante este tramo).
@export var activo := 0.0
## Tiempo de compromiso posterior al impacto, no cancelable.
@export var recuperacion := 0.0
## Curva visual de la anticipación: >1 ralentiza el comienzo y acelera el final
## sin mover el instante de contacto. 1 = lineal. Solo afecta a la animación.
@export_range(0.25, 4.0, 0.05) var curva_carga := 1.0
@export_group("Parry")
## Si es false (golpes de poder), este ataque no se puede parar: el parry falla
## y el daño pasa. El bloqueo normal sigue funcionando.
@export var parryable := true
## Ventana de parry de este ataque, en segundos antes del impacto: una pulsación
## cuenta si llega como mucho este tiempo antes de que el golpe conecte. La
## ventana termina en el contacto, así que un valor menor la abre más tarde.
## Cada golpe del combo declara la suya. 0 = usar la ventana por defecto del
## enemigo (`AjustesEnemigo`) y, si tampoco, la fija del defensor
## (`parry_ventana_inicio/fin`).
@export_range(0.0, 0.6, 0.01) var ventana_parry := 0.0
## Ventana de parry en **tiempo del ataque**: segundos desde su inicio en los
## que se abre. Con `parry_duracion > 0` la ventana es
## `[parry_inicio, parry_inicio + parry_duracion]` y el impacto cae en
## `anticipacion` (ventanas estándar) o en `impactos_golpe × duración del clip`
## (modo fracciones). Con `parry_duracion == 0` y `parry_inicio > 0` la ventana
## va de `parry_inicio` hasta el impacto. Ambos a 0 = modo legado
## (`ventana_parry` y, si tampoco, la ventana fija del defensor).
@export_range(0.0, 3.0, 0.01) var parry_inicio := 0.0
## Segundos que la ventana permanece abierta. Se recorta al impacto.
@export_range(0.0, 2.0, 0.01) var parry_duracion := 0.0
@export_group("")
## ALIAS LEGADO de `anticipacion` (segundos). Se usa si `anticipacion` es 0.
@export var retardo := 0.0
## ALIAS LEGADO de `activo` (segundos). Se usa si `activo` es 0.
@export var ventana_golpe := 0.0
## ALIAS LEGADO de duración total base; solo para ataques sin ventanas.
@export var duracion := 0.0
## Multiplicador de velocidad de la animación del modelo.
@export var velocidad_animacion := 1.0
## Tramo del clip para la estela de viento, en fracciones 0..1. 0 = automático
## (el efecto detecta el barrido real del arma). Permite afinar por ataque sin
## tocar el código del efecto; p. ej. el segundo ataque de Brute.
@export_range(0.0, 1.0, 0.01) var estela_inicio := 0.0
@export_range(0.0, 1.0, 0.01) var estela_fin := 0.0
## Efecto visual opcional que se instancia en el impacto.
@export var efecto: PackedScene
## Onda expansiva al impactar (para remates).
@export var onda := false
@export var onda_dano := 20.0
## Radio de la onda como múltiplo del alcance de la hitbox.
@export var onda_radio_mult := 2.0
@export var onda_duracion := 0.9

@export_group("Selección IA")
## Tipo de ataque. La IA lo usa para ponderar y el panel para agrupar.
@export_enum("ligero", "fuerte", "estocada", "area", "proyectil", "magia") \
	var tipo := "ligero"
## Peso relativo cuando hay varios ataques válidos (0 = no elegir).
@export var peso := 1.0
## Prioridad: solo se eligen los ataques de prioridad más alta que quepan.
@export var prioridad := 0
## Cooldown propio en segundos. 0 = usar el `cooldown_ataque` del enemigo.
@export var cooldown := 0.0

@export_group("Compromiso")
## Parte de la anticipación (0–1) en la que el golpe sigue al objetivo.
## -1 = la de la ficha de IA (`DefinicionCombateIA.seguimiento_ataque`); sin
## ficha (el héroe), sin seguimiento.
@export_range(-1.0, 1.0, 0.05) var seguimiento := -1.0
## Grados por segundo del seguimiento. -1 = los de la ficha de IA.
@export var giro_seguimiento := -1.0
## Giro total máximo del seguimiento (grados). -1 = el de la ficha de IA.
@export var giro_seguimiento_max := -1.0
## Hiperarmadura: mientras dura el golpe, recibir daño no lo interrumpe (sin
## `hurt` ni cancelación). El daño entra igual y la muerte también; el parry
## sí aturde al atacante.
@export var hiperarmadura := false

@export_group("Telegrafía")
## Destello sobre la cabeza del atacante al cargar el golpe (solo enemigos).
## Blanco si admite parry; rojo si no.
@export var telegrafia := true
## Segundos desde el inicio del ataque en que sale el destello (0 = al empezar
## la carga).
@export var telegrafia_momento := 0.0
## Segundos que dura el destello.
@export var telegrafia_duracion := 0.25
## Cámara lenta breve al empezar la carga (solo enemigos): segundos reales que
## dura el tramo ralentizado. 0 = sin cámara lenta. El impacto y la ventana de
## parry siguen en el mismo instante del ataque; la pausa solo da más margen real.
@export_range(0.0, 0.5, 0.01) var camara_lenta_duracion := 0.12
## Escala de tiempo durante esa cámara lenta (0.35 = casi 3× más lento).
@export_range(0.05, 1.0, 0.05) var camara_lenta_escala := 0.35
@export_group("")

## Anticipación mínima para que el jugador pueda reaccionar (roadmap IA 8.3).
const ANTICIPACION_MINIMA := 0.35
## Mínimo para golpes graves: tipo «fuerte» o sin parry.
const ANTICIPACION_MINIMA_GRAVE := 0.6


## ¿Es un golpe grave? (más daño o sin parry: necesita más aviso).
func es_grave() -> bool:
	return tipo == "fuerte" or not parryable


## Aviso si el golpe se anuncia con poco margen para reaccionar; "" si cumple.
## Solo aplica a ataques con ventanas estándar (los enemigos).
func aviso_telegrafia() -> String:
	if not usa_ventanas():
		return ""
	var minimo := ANTICIPACION_MINIMA_GRAVE if es_grave() else ANTICIPACION_MINIMA
	var margen := anticipacion_efectiva() - maxf(telegrafia_momento, 0.0)
	if margen + 0.0001 < minimo:
		return "El ataque '%s' se anuncia %.2f s antes del golpe; el mínimo es %.2f s%s." % [
			id, margen, minimo, " (golpe grave)" if es_grave() else ""]
	return ""


## Duración total fija del ataque: startup + active + recovery.
## El combo no corta esta duración al encadenar; el siguiente golpe espera.
func duracion_total() -> float:
	return anticipacion_efectiva() + activo_efectivo() + maxf(recuperacion, 0.0)


## ¿El ataque usa las ventanas estándar en segundos? Si no, se calculan desde
## el clip (modelo anterior) para no romper los recursos existentes.
func usa_ventanas() -> bool:
	return anticipacion > 0.0 or activo > 0.0


## Anticipación efectiva: la estándar o el alias legado `retardo`.
func anticipacion_efectiva() -> float:
	return anticipacion if anticipacion > 0.0 else retardo


## Ventana activa efectiva: la estándar o el alias legado `ventana_golpe`.
func activo_efectivo() -> float:
	return activo if activo > 0.0 else ventana_golpe


## Ventana de parry resuelta en segundos desde el inicio del ataque:
## `[inicio, fin]`. `Vector2.ZERO` = el ataque no declara ventana propia y manda
## la fija del defensor (`parry_ventana_inicio/fin`).
##
## `inicio`/`duracion` son la ventana en tiempo de ataque; `legado` es
## `ventana_parry` (segundos antes del impacto) y `impacto` el instante de
## contacto en segundos desde el inicio del ataque. Se recorta al impacto: el
## parry se comprueba al golpear, así que no existe una pulsación posterior.
static func ventana_parry_en(inicio: float, duracion: float,
		legado: float, impacto: float) -> Vector2:
	var fin := maxf(impacto, 0.0)
	if duracion > 0.0:
		var desde := maxf(inicio, 0.0)
		return Vector2(desde, minf(desde + duracion, fin))
	if inicio > 0.0:
		return Vector2(minf(inicio, fin), fin)
	if legado > 0.0:
		return Vector2(maxf(fin - legado, 0.0), fin)
	return Vector2.ZERO


## Ventana de parry de este ataque con su impacto conocido. Ver
## `ventana_parry_en()`.
func ventana_parry_resuelta(impacto: float) -> Vector2:
	return ventana_parry_en(parry_inicio, parry_duracion, ventana_parry, impacto)
