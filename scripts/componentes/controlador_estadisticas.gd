class_name ControladorEstadisticas
extends ComponentePersonaje
## StatsController del roadmap: vida, magia y stamina.
##
## Dos modos:
## - Local (enemigos y personajes nuevos): vida, magia y stamina propias, con
##   recarga.
## - Global (el héroe): la fuente de verdad es el autoload Estado (HUD, nivel);
##   aquí se refleja cada frame para que el resto del personaje lo lea igual.
##   La stamina la gasta y la recarga el propio Estado.
##
## Los máximos y ritmos de recarga se configuran en la raíz (grupo
## Estadísticas) o en la DefinicionPersonaje.

signal vida_cambiada(actual: float, maxima: float)
signal magia_cambiada(actual: float, maxima: float)
signal stamina_cambiada(actual: float, maxima: float)
signal danado(cantidad: float)

var vida := 100.0
var magia := 100.0
var stamina := 100.0
## Segundos desde el último gasto de magia (la recarga espera un poco).
var _sin_magia := 0.0
## Segundos desde el último gasto de stamina (la recarga espera un poco).
var _sin_stamina := 0.0
## Autoload Estado cuando el personaje usa las estadísticas globales.
var estado: Node
## Tiempo de la poción en curso.
var t_pocima := 0.0


## Llena vida, magia y stamina hasta los máximos configurados.
func llenar() -> void:
	vida = personaje.vida_max
	magia = personaje.magia_max
	stamina = personaje.stamina_max
	_sin_stamina = 0.0


## Pasa a usar el Estado global como fuente de verdad (el héroe).
func usar_estado_global(e: Node, def: DefinicionPersonaje) -> void:
	estado = e
	if estado == null:
		return
	estado.configurar(def)
	_reflejar_estado()
	if estado.has_signal("danado"):
		estado.danado.connect(personaje._al_recibir_dano)


## Cada frame (en _process): refleja el Estado global o recarga magia y stamina
## propias.
func actualizar(delta: float) -> void:
	if estado:
		_reflejar_estado()
		return
	_sin_magia += delta
	if _sin_magia >= personaje.espera_recarga and magia < personaje.magia_max:
		magia = minf(magia + personaje.recarga_magia * delta, personaje.magia_max)
		magia_cambiada.emit(magia, personaje.magia_max)
	_sin_stamina += delta
	if _sin_stamina >= personaje.espera_stamina and stamina < personaje.stamina_max:
		stamina = minf(stamina + personaje.recarga_stamina * delta, personaje.stamina_max)
		stamina_cambiada.emit(stamina, personaje.stamina_max)


func _reflejar_estado() -> void:
	vida = estado.ps
	personaje.vida_max = estado.ps_max
	magia = estado.magia
	personaje.magia_max = estado.magia_max
	stamina = estado.stamina
	personaje.stamina_max = estado.stamina_max


## Daño que ya pasó la defensa: va al Estado global o a la vida propia.
func recibir_dano(cantidad: float) -> void:
	if estado:
		estado.danar(cantidad)
		return
	vida = maxf(vida - cantidad, 0.0)
	vida_cambiada.emit(vida, personaje.vida_max)
	danado.emit(cantidad)


## ¿Se ha quedado sin vida?
func sin_vida() -> bool:
	return (estado.ps <= 0.0) if estado else (vida <= 0.0)


## Recupera toda la vida (poción y revivir).
func curar_todo(avisar: bool) -> void:
	if estado:
		estado.curar(estado.ps_max)
		if avisar:
			_reflejar_estado()
		return
	vida = personaje.vida_max
	if avisar:
		vida_cambiada.emit(vida, personaje.vida_max)


## ¿Hay magia suficiente? (con el Estado global, la barra parpadea si no).
func tiene_magia(cantidad: float) -> bool:
	if estado:
		return estado.tiene_magia(cantidad)
	return magia >= cantidad


## Paga un coste de magia del recurso que corresponda.
func pagar_magia(cantidad: float) -> bool:
	if estado:
		return bool(estado.gastar_magia(cantidad))
	return gastar_magia(cantidad)


## Gasta magia propia de golpe. Devuelve false (sin gastar) si no llega.
func gastar_magia(cantidad: float) -> bool:
	if magia < cantidad:
		return false
	magia -= cantidad
	_sin_magia = 0.0
	magia_cambiada.emit(magia, personaje.magia_max)
	return true


## Gasto continuo de magia propia. Devuelve false al agotarse.
func consumir_magia(cantidad: float) -> bool:
	magia = maxf(magia - cantidad, 0.0)
	_sin_magia = 0.0
	magia_cambiada.emit(magia, personaje.magia_max)
	return magia > 0.0


## ¿Hay stamina suficiente? (con el Estado global, la barra parpadea si no).
func tiene_stamina(cantidad: float) -> bool:
	if estado:
		return estado.tiene_stamina(cantidad)
	return stamina >= cantidad


## Paga un coste de stamina del recurso que corresponda. Un coste 0 siempre
## se puede pagar, aunque la stamina esté a 0.
func pagar_stamina(cantidad: float) -> bool:
	if estado:
		return bool(estado.gastar_stamina(cantidad))
	return gastar_stamina(cantidad)


## Gasta stamina propia de golpe. Devuelve false (sin gastar) si no llega.
func gastar_stamina(cantidad: float) -> bool:
	if stamina < cantidad:
		return false
	stamina -= cantidad
	_sin_stamina = 0.0
	stamina_cambiada.emit(stamina, personaje.stamina_max)
	return true


## Gasto continuo de stamina propia. Devuelve false al agotarse. Reservado
## para las acciones que la consumen poco a poco (defensa/esquiva, fase 5/6).
func consumir_stamina(cantidad: float) -> bool:
	stamina = maxf(stamina - cantidad, 0.0)
	_sin_stamina = 0.0
	stamina_cambiada.emit(stamina, personaje.stamina_max)
	return stamina > 0.0


# ----------------------------------------------------------------- Poción ----

## Poción: unos segundos bebiendo e indefenso; al terminar, toda la vida.
## Se puede empezar desde neutral o desde la guardia (`block`).
func empezar_pocima() -> void:
	var p = personaje
	if p.estados.muerto or p.estados.aturdido > 0.0 \
			or not p.estados.cambiar("pocima"):
		return
	t_pocima = 0.0
	p.animacion.poner("item")


func seguir_pocima() -> void:
	var p = personaje
	t_pocima += p.get_physics_process_delta_time()
	if t_pocima >= p.duracion_pocima:
		p.estados.accion = ""
		t_pocima = 0.0
		p.animacion.liberar()
		p.animacion.poner("idle")
		p._al_terminar_pocima()


## Cancela la poción en curso sin curar. Si el estado sigue en "pocima",
## vuelve a neutral para que el evento que interrumpe ponga su animación.
func cancelar_pocima() -> void:
	var p = personaje
	t_pocima = 0.0
	if p.estados.accion == "pocima":
		p.estados.accion = ""
		p.animacion.liberar()
		p.animacion.poner("idle")
