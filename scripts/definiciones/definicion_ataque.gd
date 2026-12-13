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
## Cada golpe del combo declara la suya. 0 = usar la ventana fija del defensor
## (`parry_ventana_inicio/fin`).
@export_range(0.0, 0.6, 0.01) var ventana_parry := 0.0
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
