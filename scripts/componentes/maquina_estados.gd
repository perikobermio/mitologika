class_name MaquinaEstados
extends ComponentePersonaje
## StateMachine del roadmap (fase 2.2): estados del personaje y sus reglas.
##
## Coordina dos grupos de estados, como pide el roadmap:
## - LOCOMOCIÓN: idle, walk, run (lo que hace el cuerpo cuando está libre).
## - ACCIÓN: "" (neutral) o una acción que compromete al personaje hasta que
##   termina. Usan los mismos nombres lógicos que las animaciones, para que el
##   combate decida qué se hace y la animación solo lo represente.
##
## Toda transición pasa por `cambiar()`, que la valida con la tabla
## TRANSICIONES; si no está permitida, la rechaza (y avisa). Las
## interrupciones (golpeado, aturdido, muerte) se permiten desde cualquier
## acción salvo la muerte: que la voltereta no reciba golpes no es una regla de
## la máquina sino de sus i-frames. Salir de la muerte (revivir) es explícito:
## `forzar()`.

signal accion_cambiada(anterior: String, nueva: String)
## Se intentó una transición no permitida (para depuración).
signal transicion_rechazada(desde: String, hacia: String)

const LOCOMOCION: Array[String] = ["idle", "walk", "run"]
const ACCIONES: Array[String] = [
	"", "attack", "recuperacion", "block", "parry", "roll", "pocima",
	"magia", "cast", "hurt", "aturdido", "die", "levantarse", "paso",
]
## Estados que interrumpen cualquier acción (salvo la muerte).
const INTERRUPCIONES: Array[String] = ["hurt", "aturdido", "die"]

## Acciones voluntarias o de fin a las que se puede pasar desde cada estado
## (además de las INTERRUPCIONES). Es la tabla del roadmap:
## - Neutral: ataque, defensa, esquiva, poción y magia.
## - Ataque: el siguiente golpe del combo (sigue en "attack"), su recuperación
##   o volver a neutral. No se cancela en bloqueo ni en voltereta.
## - Recuperación: no se puede iniciar otro ataque; solo acabar.
## - Bloqueo: parry, ataque, voltereta/paso rápido, poción o magia; al
##   terminar, si L1 sigue pulsado se vuelve a la guardia. También se puede
##   soltar.
## - Parry: acabar (si tiene éxito, el contraataque sale desde neutral).
## - Voltereta: acabar (la estocada encadenada sale desde neutral).
## - Paso rápido (esquiva sin animación): acabar.
## - Magia: rematar la invocación (cast) o acabar.
const TRANSICIONES := {
	"": ["attack", "block", "parry", "roll", "pocima", "magia", "paso"],
	"attack": ["", "recuperacion"],
	"recuperacion": [""],
	"block": ["", "parry", "levantarse", "attack", "roll", "paso", "pocima", "magia"],
	"parry": [""],
	"roll": [""],
	"paso": [""],
	"pocima": [""],
	"magia": ["", "cast"],
	"cast": [""],
	"hurt": [""],
	"aturdido": [""],
	"levantarse": [""],
	"die": [],
}

## Acción en curso; "" = neutral (libre para moverse y empezar otra acción).
## Asignarla equivale a `cambiar()`: se valida igual.
var accion := "":
	get:
		return _accion
	set(valor):
		cambiar(valor)
var _accion := ""
## Locomoción actual (la decide el controlador según la velocidad real).
var locomocion := "idle"
var muerto := false
## Muerte de sparring en curso: impide repetirla y controla el revivir.
var reviviendo := false
## Segundos que quedan de aturdimiento (sin control voluntario).
var aturdido := 0.0
## Transiciones rechazadas (contador y la última) para el panel F3.
var rechazos := 0
var ultimo_rechazo := ""


## ¿Se puede pasar de la acción actual a `nueva`?
func puede(nueva: String) -> bool:
	if nueva == _accion:
		return true
	if _accion == "die":
		return false
	if nueva in INTERRUPCIONES:
		return true
	return nueva in TRANSICIONES.get(_accion, [])


## Pasa a `nueva` si la tabla lo permite. Devuelve false (y avisa) si no.
## Pedir la acción en la que ya está no cambia nada y cuenta como permitido.
func cambiar(nueva: String) -> bool:
	if nueva == _accion:
		return true
	if not puede(nueva):
		rechazos += 1
		ultimo_rechazo = "%s -> %s" % [_nombre(_accion), _nombre(nueva)]
		push_warning("%s: transición no permitida %s" % [personaje.name, ultimo_rechazo])
		transicion_rechazada.emit(_accion, nueva)
		return false
	_poner(nueva)
	return true


## Cambia sin validar. Solo para salir de la muerte (revivir) o reiniciar.
func forzar(nueva: String) -> void:
	if nueva != _accion:
		_poner(nueva)


func _poner(nueva: String) -> void:
	var anterior := _accion
	_accion = nueva
	accion_cambiada.emit(anterior, nueva)


func _nombre(a: String) -> String:
	return "neutral" if a == "" else a


## ¿Está en neutral, sin acción en curso?
func libre() -> bool:
	return _accion == ""


## ¿Puede empezar voluntariamente una acción nueva (parry, poción...)?
func puede_actuar() -> bool:
	return _accion == "" and not muerto and aturdido <= 0.0


## ¿La acción en curso deja desplazarse? (coordinación con la locomoción)
## Bloqueo y magia, sí; el ataque, solo si el golpe lo permite (hoy, ninguno).
func permite_mover() -> bool:
	match _accion:
		"", "block", "magia":
			return true
		"attack":
			return personaje._permite_movimiento_ataque(personaje.combate.ataque_actual)
	return false


## Avanza el aturdimiento. Devuelve true si el personaje sigue sin control este
## frame (el aturdimiento anula cualquier acción voluntaria).
func seguir_aturdido(delta: float) -> bool:
	if aturdido <= 0.0:
		return false
	aturdido = maxf(aturdido - delta, 0.0)
	personaje.velocity = Vector2.ZERO
	if aturdido == 0.0:
		if _accion == "aturdido":
			cambiar("")
		personaje.animacion.poner("idle")
	return true


## Deja al personaje aturdido al menos `tiempo` segundos.
func aturdir(tiempo: float) -> void:
	if muerto:
		return
	aturdido = maxf(aturdido, tiempo)
	cambiar("aturdido")


## Muerte: pasa a "die" desde cualquier acción.
func morir() -> void:
	muerto = true
	cambiar("die")


## Vuelta a la vida (sparring): sale de la muerte con el control libre.
func revivir() -> void:
	reviviendo = false
	muerto = false
	aturdido = 0.0
	forzar("")


## Registra la locomoción y pone su animación.
func poner_locomocion(nombre: String) -> void:
	locomocion = nombre
	personaje.animacion.poner(nombre)
