class_name BufferEntrada
extends ComponentePersonaje
## Buffer de pulsaciones (fase 4.2 del roadmap de combate).
##
## Guarda la última acción pulsada y su dirección durante una ventana corta
## (`Personaje.buffer_ventana`). El cerebro lo alimenta con `pulsar()` y lo
## consume cuando la acción puede ejecutarse; la raíz lo envejece cada frame.
##
## Acciones que usa el jugador: "attack", "roll", "parry", "pocima" y "magia".
## El bloqueo no se bufferiza: es una postura que se mantiene con el botón.

## Acción pendiente ("" = vacío).
var accion := ""
## Segundos que le quedan a la pulsación.
var t := 0.0
## Dirección que tenía el stick cuando se pulsó (para la voltereta).
var direccion := Vector2.ZERO


## ¿Está activo el buffer? Con ventana 0 se lee la entrada directamente.
func activo() -> bool:
	return _ventana() > 0.0


## Registra una pulsación. Si la ventana es 0, el buffer está desactivado.
func pulsar(nombre: String, dir := Vector2.ZERO) -> void:
	if nombre == "":
		return
	var ventana := _ventana()
	if ventana <= 0.0:
		limpiar()
		return
	accion = nombre
	t = ventana
	direccion = dir


## Envejece la pulsación. La raíz lo llama una vez por frame de física.
func actualizar(delta: float) -> void:
	if accion == "":
		return
	t = maxf(t - delta, 0.0)
	if t <= 0.0:
		limpiar()


## ¿Hay una pulsación pendiente? Con nombre, solo si es esa acción.
func hay(nombre := "") -> bool:
	return accion != "" and (nombre == "" or accion == nombre)


## Consume la pulsación (opcionalmente solo si es `nombre`) y la devuelve como
## `{accion, direccion, restante}`. Devuelve un diccionario vacío si no hay.
func consumir(nombre := "") -> Dictionary:
	if not hay(nombre):
		return {}
	var datos := {"accion": accion, "direccion": direccion, "restante": t}
	limpiar()
	return datos


## Vuelve a dejar una pulsación consumida, conservando el tiempo que le queda.
## Se usa si la acción no llega a arrancar (magia sin maná, parry sin cuerpo...).
func restaurar(datos: Dictionary) -> void:
	if datos.is_empty():
		return
	var restante := float(datos.get("restante", 0.0))
	if restante <= 0.0:
		limpiar()
		return
	accion = str(datos.get("accion", ""))
	direccion = datos.get("direccion", Vector2.ZERO)
	t = restante


## Olvida la pulsación pendiente (muerte, revivir, reinicio...).
func limpiar() -> void:
	accion = ""
	t = 0.0
	direccion = Vector2.ZERO


## Ventana efectiva: la del personaje, o 0,18 s si no la define.
func _ventana() -> float:
	if personaje:
		var v = personaje.get("buffer_ventana")
		if v != null:
			return float(v)
	return 0.18
