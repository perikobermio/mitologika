class_name PilaIntenciones
extends RefCounted
## Pila de intenciones ligera (goal stack, roadmap 4.5).
##
## Reglas:
## - Solo se actualiza la intención de arriba.
## - `EXITO`/`FALLO` hacen pop de la intención.
## - `interrumpir()` sube por la pila desde arriba; el primero que devuelve
##   true consume el evento y la intención se retira.
## - No ejecuta acciones por su cuenta: los callbacks son de quien apila.

var _pila: Array[IntencionIA] = []


## Apila una intención nueva encima y llama a `al_activar` si existe.
func apilar(intencion: IntencionIA) -> void:
	if intencion == null:
		return
	_pila.append(intencion)
	if intencion.al_activar.is_valid():
		intencion.al_activar.call()


## Actualiza solo la cima. Devuelve el resultado de la intención (o CONTINUAR
## si la pila está vacía).
func actualizar(delta: float) -> int:
	if _pila.is_empty():
		return IntencionIA.Resultado.CONTINUAR
	var cima: IntencionIA = _pila[_pila.size() - 1]
	var resultado := IntencionIA.Resultado.CONTINUAR
	if cima.al_actualizar.is_valid():
		var r = cima.al_actualizar.call(delta)
		if r is int:
			resultado = r
	if resultado == IntencionIA.Resultado.EXITO \
			or resultado == IntencionIA.Resultado.FALLO:
		if not _pila.is_empty() and _pila[_pila.size() - 1] == cima:
			_pila.pop_back()
	return resultado


## Propaga un evento de interrupción desde la cima hacia abajo. El primer
## callback que devuelve true consume el evento y su intención se retira.
func interrumpir(evento: String, datos := {}) -> bool:
	for i in range(_pila.size() - 1, -1, -1):
		var intencion: IntencionIA = _pila[i]
		if not intencion.al_interrumpir.is_valid():
			continue
		var consumido = intencion.al_interrumpir.call(evento, datos)
		if bool(consumido):
			if i >= 0 and i < _pila.size() and _pila[i] == intencion:
				_pila.remove_at(i)
			return true
	return false


func cima() -> IntencionIA:
	if _pila.is_empty():
		return null
	return _pila[_pila.size() - 1]


func tamano() -> int:
	return _pila.size()


func vacia() -> bool:
	return _pila.is_empty()


func contiene(intencion: IntencionIA) -> bool:
	return _pila.has(intencion)


## Retira una intención concreta sin activar callbacks. Devuelve true si estaba.
func retirar(intencion: IntencionIA) -> bool:
	var i := _pila.find(intencion)
	if i < 0:
		return false
	_pila.remove_at(i)
	return true


func limpiar() -> void:
	_pila.clear()


func ids() -> Array[String]:
	var lista: Array[String] = []
	for intencion in _pila:
		lista.append(intencion.id)
	return lista
