class_name MemoriaEnemigo
extends RefCounted
## Memoria del enemigo: creencias, no lecturas del mundo.
##
## Guarda a quién persigue, dónde lo vio por última vez y cuánta confianza tiene
## en esa información. La IA nunca debe usar la posición real del héroe si no lo
## ve: para eso está `ultima_pos` y el presupuesto de búsqueda.
##
## El reloj interno (`tiempo`) es independiente del frame y hace que el olvido
## sea reproducible en tests.

var personaje: Personaje
## Percepción que dicta la gracia, la memoria y el olvido.
var definicion: DefinicionPercepcion
## Objetivo actual (null si no hay).
var objetivo: Node2D
## Última posición en la que se cree que está el objetivo.
var ultima_pos := Vector2.ZERO
## ¿Hay un rastro (`ultima_pos`) que merezca la pena investigar?
var tiene_rastro := false
## Momento (segundos internos) de la última vista.
var ultima_vista := 0.0
## Confianza 0..1 en la última posición.
var confianza := 0.0
## Último estímulo oído o contagiado por un aliado.
var estimulo_pos := Vector2.ZERO
var estimulo_tipo := ""
var estimulo_tiempo := 0.0
## Segundos que puede seguir buscando antes de volver a patrullar.
var presupuesto_busqueda := 0.0
## Reloj interno de la memoria.
var tiempo := 0.0

## Tiempo sin ver al objetivo. Al superar `perdida_gracia` empieza a caer la
## confianza.
var _t_desde_vista := 0.0


func configurar(p: Personaje, def_percepcion: DefinicionPercepcion) -> void:
	personaje = p
	definicion = def_percepcion
	tiempo = 0.0
	objetivo = null
	ultima_pos = Vector2.ZERO
	tiene_rastro = false
	ultima_vista = 0.0
	confianza = 0.0
	estimulo_pos = Vector2.ZERO
	estimulo_tipo = ""
	estimulo_tiempo = 0.0
	presupuesto_busqueda = 0.0
	_t_desde_vista = 0.0


## Avanza el reloj, decae la confianza y agota el presupuesto de búsqueda.
## No lee posiciones del mundo.
func actualizar(delta: float) -> void:
	tiempo += delta
	_t_desde_vista += delta
	if confianza > 0.0:
		var gracia := definicion.perdida_gracia if definicion else 0.8
		if _t_desde_vista > gracia:
			var olvido := maxf(definicion.olvido_segundos if definicion else 8.0, 0.001)
			confianza = maxf(confianza - delta / olvido, 0.0)
			if confianza <= 0.0:
				olvidar()
	if presupuesto_busqueda > 0.0:
		presupuesto_busqueda = maxf(presupuesto_busqueda - delta, 0.0)


## Fija una posición vista y restaura la confianza y el reloj de vista.
func recordar(pos: Vector2) -> void:
	ultima_pos = pos
	tiene_rastro = true
	ultima_vista = tiempo
	confianza = 1.0
	_t_desde_vista = 0.0


## Guarda un estímulo (oído, alerta) como posición conocida para investigar.
## No confirma objetivo: eso solo lo hacen la vista y el daño.
func estimar(pos: Vector2, tipo: String) -> void:
	estimulo_pos = pos
	estimulo_tipo = tipo
	estimulo_tiempo = tiempo
	ultima_pos = pos
	tiene_rastro = true


## Adopta el objetivo que confirma un aliado sin haberlo visto. Queda con la
## confianza que le contagia la alerta, no con la referencia suelta: así caduca
## por `olvido_segundos` y nunca se ataca a alguien no percibido.
func heredar(obj: Node2D, pos: Vector2, conf: float) -> void:
	objetivo = obj
	ultima_pos = pos
	tiene_rastro = true
	confianza = clampf(conf, 0.0, 1.0)
	_t_desde_vista = 0.0
	estimulo_pos = pos
	estimulo_tipo = "alerta"
	estimulo_tiempo = tiempo


## Arranca el presupuesto de búsqueda de INVESTIGAR.
func iniciar_busqueda(segundos: float) -> void:
	presupuesto_busqueda = maxf(segundos, 0.0)


## Cierra la búsqueda: se olvida el rastro y su estímulo para no reinvestigar
## una posición vieja al volver a patrullar.
func terminar_busqueda() -> void:
	tiene_rastro = false
	presupuesto_busqueda = 0.0
	estimulo_tipo = ""


## Suelta el objetivo y borra la confianza. Conserva `ultima_pos` como rastro
## para INVESTIGAR; no persigue la posición real.
func olvidar() -> void:
	objetivo = null
	confianza = 0.0
	estimulo_tipo = ""
