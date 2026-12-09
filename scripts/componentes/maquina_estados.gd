class_name MaquinaEstados
extends ComponentePersonaje
## StateMachine del roadmap: estados del personaje y sus transiciones.
##
## Coordina dos grupos de estados, como pide el roadmap:
## - LOCOMOCIÓN: idle, walk, run (lo que hace el cuerpo cuando está libre).
## - ACCIÓN: "" (neutral) o una acción que compromete al personaje hasta que
##   termina: attack, recuperacion, block, parry, roll, hurt, pocima, cast, die.
##
## Las acciones usan los mismos nombres lógicos que las animaciones, para que el
## combate decida qué se hace y la animación solo lo represente.

signal accion_cambiada(anterior: String, nueva: String)

const LOCOMOCION: Array[String] = ["idle", "walk", "run"]
const ACCIONES: Array[String] = [
	"", "attack", "recuperacion", "block", "parry", "roll", "hurt", "pocima",
	"cast", "die",
]

## Acción en curso; "" = neutral (libre para moverse y empezar otra acción).
var accion := "":
	set(valor):
		if valor == accion:
			return
		var anterior := accion
		accion = valor
		accion_cambiada.emit(anterior, valor)
## Locomoción actual (solo informativa: la decide el controlador al moverse).
var locomocion := "idle"
var muerto := false
## Muerte de sparring en curso: impide repetirla y controla el revivir.
var reviviendo := false
## Segundos que quedan de aturdimiento (sin control voluntario).
var aturdido := 0.0


## ¿Está en neutral, sin acción en curso?
func libre() -> bool:
	return accion == ""


## ¿Puede empezar voluntariamente una acción nueva (parry, poción...)?
func puede_actuar() -> bool:
	return accion == "" and not muerto and aturdido <= 0.0


## Avanza el aturdimiento. Devuelve true si el personaje sigue sin control este
## frame (el aturdimiento anula cualquier acción voluntaria).
func seguir_aturdido(delta: float) -> bool:
	if aturdido <= 0.0:
		return false
	aturdido = maxf(aturdido - delta, 0.0)
	personaje.velocity = Vector2.ZERO
	if aturdido == 0.0:
		personaje.animacion.poner("idle")
	return true


## Deja al personaje aturdido al menos `tiempo` segundos.
func aturdir(tiempo: float) -> void:
	aturdido = maxf(aturdido, tiempo)
	accion = ""


## Registra la locomoción y pone su animación.
func poner_locomocion(nombre: String) -> void:
	locomocion = nombre
	personaje.animacion.poner(nombre)
