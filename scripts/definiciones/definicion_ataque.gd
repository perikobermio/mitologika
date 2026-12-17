class_name DefinicionAtaque
extends Resource
## Ataque de un personaje (punto 18 de «combate souls.pdf»: ataques como
## Resources). Cada ataque declara su animación, sus fases, su daño, su hitbox
## y sus propiedades; el sistema común de Personaje lo ejecuta sin saber de qué
## personaje se trata. Para crear un ataque nuevo basta con un .tres de este
## tipo en `definiciones/ataques/<personaje>/` (p. ej.
## `definiciones/ataques/artzai/ataque_ligero.tres` o
## `definiciones/ataques/warrok/ataque_manotazo.tres`, etc.).
##
## Los primeros grupos son los parámetros comunes a todos los ataques. Los
## grupos del final (Efectos, Parry, Selección IA, Compromiso, Telegrafía y los
## alias legados) los usan sobre todo los enemigos.

@export_group("Identidad")
## Casilla para activar o desactivar el ataque. Desactivado no sale nunca: el
## cerebro pasa a la siguiente opción de su botón (p. ej. sin ataque en
## carrera, X corriendo lanza el ligero).
@export var habilitado := true
## Identificador interno: con él se pide el ataque (`empezar_ataque_id`).
@export var id := "ataque"
## Nombre para mostrar (paneles y depuración).
@export var nombre := ""
## Animación del ataque con sus marcas (contacto, barrido, estela). Varios
## ataques pueden compartir el mismo clip. Si hay clip, manda sobre
## `animacion`.
@export var clip: DefinicionClip
## Nombre lógico de la animación para los ataques sin `clip` (los enemigos).
## Con clip, devuelve el del clip (en Artzai, el nombre normalizado del FBX,
## p. ej. "standing_melee_attack_backhand").
@export var animacion := "attack":
	get:
		return clip.animacion if clip != null and clip.animacion != "" else animacion

@export_group("Anatomía (preparación / impacto / recuperación)")
## Fases del ataque en segundos (punto 2 de «combate souls.pdf»). Si
## `anticipacion` o `activo` son mayores que 0, mandan sobre las fracciones
## del clip y la animación se estira o encoge para encajar en ellas.
## PREPARACIÓN (startup): desde que empieza el ataque hasta que el arma
## contacta. Todavía no hace daño.
@export var anticipacion := 0.0
## IMPACTO (active): ventana de daño. La hitbox solo hiere durante este tramo.
@export var activo := 0.0
## RECUPERACIÓN (recovery): compromiso tras el impacto, no cancelable.
@export var recuperacion := 0.0
## VELOCIDAD del ataque entero: divide las tres fases. 1 = los tiempos de
## arriba; 1,25 = un 25 % más rápido, con las mismas proporciones.
@export_range(0.1, 4.0, 0.05) var velocidad := 1.0
## Curva visual de la preparación: >1 ralentiza el comienzo y acelera el final
## sin mover el instante de contacto. 1 = lineal. Solo afecta a la animación.
@export_range(0.25, 4.0, 0.05) var curva_carga := 1.0

@export_group("Daño")
## Daño que reparte a cada objetivo alcanzado.
@export var dano := 25.0
## Forma de la hitbox del ataque, relativa a los pies del atacante.
@export var zona: DefinicionZona

@export_group("Propiedades")
## Si es false, la guardia no lo amortigua: el daño pasa entero y la guardia
## se rompe (agarres, golpes imbloqueables).
@export var bloqueable := true
## Si es false (golpes de poder), este ataque no se puede parar: el parry falla
## y el daño pasa. El bloqueo normal sigue funcionando.
@export var parryable := true

@export_group("Carga")
## Ataque cargado: mientras se mantiene el botón, la preparación avanza a
## velocidad normal hasta entrar en una ventana de cámara lenta local de la
## animación. Dentro de la ventana la animación sigue avanzando ralentizada
## (no se congela) y el daño escala con el tiempo transcurrido.
@export var cargable := false:
	set(valor):
		if cargable == valor:
			return
		cargable = valor
		notify_property_list_changed()
## Segundos que hay que mantener pulsada la entrada para que arranque este
## ataque cargado (se mide desde que se pulsa; antes de ese umbral se decide
## entre el ataque de toque y este). Solo se usa en el ataque cargado de una
## entrada con `mantener` (p. ej. `ataque_cargado`).
@export_range(0.0, 2.0, 0.01) var carga_umbral := 0.2
## Fracción del clip (0..1) en la que empieza la ventana de cámara lenta. Se
## recorta al contacto del clip. El instante de ataque equivalente se calcula
## invirtiendo la curva visual de la preparación (`curva_carga`).
@export_range(0.0, 1.0, 0.01) var carga_ventana_clip_inicio := 0.29
## Escala de velocidad de la animación dentro de la ventana de cámara lenta:
## 1.0 = velocidad normal; valores menores = más lenta (0.1 = 10 % de velocidad,
## 10× más lenta).
@export_range(0.01, 1.0, 0.01) var carga_ventana_escala := 0.1
## Duración real de la ventana de cámara lenta en segundos. Es independiente de
## la escala: si se mantiene el botón hasta agotarla, el golpe se libera con el
## daño máximo; si el clip llega al contacto antes, el impacto manda.
@export_range(0.01, 5.0, 0.01) var carga_ventana_duracion := 1.2
## Multiplicador del daño máximo al completar la ventana (lineal desde 1×).
@export_range(1.0, 5.0, 0.05) var carga_dano_max := 2.0
## Soltar antes de entrar en la ventana cancela el ataque (sin golpe). Si es
## false, el golpe sale igualmente con el daño base.
@export var carga_cancelable := true

@export_group("Desplazamiento")
## Distancia (px sobre el suelo) que avanza el atacante hacia su mirada
## durante el ataque, a ritmo constante. 0 = el ataque no desplaza.
@export_range(0.0, 600.0, 1.0) var avance := 0.0
## Segundo del ataque (desde que arranca) en el que empieza el avance.
@export_range(0.0, 3.0, 0.01) var avance_inicio := 0.0
## Segundo en el que termina el avance; 0 = al llegar el contacto (fin de la
## preparación efectiva), así sigue al golpe aunque cambie la anatomía.
@export_range(0.0, 3.0, 0.01) var avance_fin := 0.0

@export_group("Coste")
## Stamina que cuesta arrancar este golpe. 0 = gratis. Se paga una sola vez al
## empezar el golpe, nunca al encadenar en falso ni al terminar la animación.
@export var coste_stamina := 0.0

@export_group("Efectos")
## Estela de viento del arma durante el impacto. Dónde se dibuja lo dice el
## clip (`DefinicionClip.estela_inicio/fin`).
@export var estela := true
## Tramo de la estela para ataques sin `clip`, en fracciones 0..1. 0 =
## automático (el efecto detecta el barrido real del arma).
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

@export_group("Parry")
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

@export_group("Legado")
## ALIAS LEGADO de `anticipacion` (segundos). Se usa si `anticipacion` es 0.
@export var retardo := 0.0
## ALIAS LEGADO de `activo` (segundos). Se usa si `activo` es 0.
@export var ventana_golpe := 0.0
## ALIAS LEGADO de duración total base; solo para ataques sin ventanas.
@export var duracion := 0.0
## Velocidad del clip para ataques SIN ventanas (modo fracciones). Con
## preparación/impacto en segundos no se usa: manda `velocidad`.
@export var velocidad_animacion := 1.0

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

## Oculta los parámetros de carga en los ataques que no son cargables: sus
## campos no se usan y verlos en el inspector (p. ej. en `ataque_pesado`) lleva
## a confusión sobre cuál es el umbral que manda.
func _validate_property(property: Dictionary) -> void:
	if not cargable and String(property.get("name", "")).begins_with("carga_"):
		property["usage"] = int(property.get("usage", 0)) & ~PROPERTY_USAGE_EDITOR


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
	return anticipacion_efectiva() + activo_efectivo() + recuperacion_efectiva()


## ¿El ataque usa las ventanas estándar en segundos? Si no, se calculan desde
## el clip (modelo anterior) para no romper los recursos existentes.
func usa_ventanas() -> bool:
	return anticipacion > 0.0 or activo > 0.0


## Preparación efectiva: la estándar o el alias legado `retardo`, dividida por
## la `velocidad` del ataque.
func anticipacion_efectiva() -> float:
	return (anticipacion if anticipacion > 0.0 else retardo) / _velocidad()


## Impacto efectivo: el estándar o el alias legado `ventana_golpe`, dividido
## por la `velocidad` del ataque.
func activo_efectivo() -> float:
	return (activo if activo > 0.0 else ventana_golpe) / _velocidad()


## Recuperación efectiva, dividida por la `velocidad` del ataque.
func recuperacion_efectiva() -> float:
	return maxf(recuperacion, 0.0) / _velocidad()


## Tramo de la estela `[inicio, fin]` del clip (o del propio ataque sin clip).
## Vacío = automático.
func rango_estela() -> Array:
	var ini := clip.estela_inicio if clip != null else estela_inicio
	var fin := clip.estela_fin if clip != null else estela_fin
	if fin > ini and fin > 0.0:
		return [ini, fin]
	return []


## Nombre para mostrar: `nombre` o, si está vacío, el id.
func nombre_visible() -> String:
	return nombre if nombre != "" else id


## Fracción del clip donde contacta el ataque (`DefinicionClip.contacto`; 1.0
## si el ataque no tiene clip).
func contacto_clip() -> float:
	if clip != null:
		return clampf(clip.contacto, 0.001, 1.0)
	return 1.0


## Segundo del ataque (desde su inicio) en el que la animación alcanza
## `carga_ventana_clip_inicio`, que es cuando empieza la ventana de cámara
## lenta. La preparación se mapea como
## `clip = contacto * (t / anticipacion_efectiva)^curva_carga`, así que se
## invierte esa curva: `t = a * (clip / contacto)^(1 / curva)`.
func inicio_ventana_carga() -> float:
	var a := anticipacion_efectiva()
	var c := contacto_clip()
	var f := clampf(carga_ventana_clip_inicio, 0.0, c)
	var k := maxf(curva_carga, 0.01)
	return a * pow(f / c, 1.0 / k)


## Duración real de la ventana de cámara lenta en segundos. Es un parámetro
## propio (`carga_ventana_duracion`), independiente de la escala; se protege
## contra duraciones <= 0 usando el mínimo exportado (0.01).
func duracion_ventana_carga() -> float:
	return maxf(carga_ventana_duracion, 0.01)


## Multiplicador de daño para `t_carga` segundos dentro de la ventana: sube
## linealmente de 1× a `carga_dano_max` en `duracion_ventana_carga()`.
func multiplicador_carga(t_carga: float) -> float:
	var r := clampf(t_carga / maxf(duracion_ventana_carga(), 0.001), 0.0, 1.0)
	return lerpf(1.0, maxf(carga_dano_max, 1.0), r)


## Tramo del avance [inicio, fin] en segundos desde el inicio del ataque.
func tramo_avance() -> Vector2:
	var fin := avance_fin if avance_fin > 0.0 else anticipacion_efectiva()
	return Vector2(minf(avance_inicio, fin), fin)


func _velocidad() -> float:
	return maxf(velocidad, 0.01)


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
