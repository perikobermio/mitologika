class_name ControladorMagia
extends ComponentePersonaje
## Magias del personaje (ampliación del CombatController del roadmap).
##
## Versión genérica: lanza la DefinicionMagia indicada, paga su coste, pone su
## animación e instancia su efecto, y termina tras su duración mínima. Un
## personaje con magias propias usa una subclase (ControladorRayo para el
## rayo del artzai) sin tocar el resto del combate.

## Hay una magia en curso (bloquea el resto de acciones).
var activa := false
var def: DefinicionMagia
var t := 0.0


## Lanza la magia 0..n-1 de la definición.
func empezar(indice := 0) -> void:
	var p = personaje
	var d: DefinicionMagia = p._magia_por_indice(indice)
	if d == null:
		return
	if not p.estados.puede("magia") or not p.estadisticas.pagar_magia(d.coste):
		return
	p.estados.cambiar("magia")
	activa = true
	def = d
	t = 0.0
	if p.animacion.puede(d.animacion):
		p.animacion.poner(d.animacion)
	if d.efecto:
		var e := d.efecto.instantiate()
		p.add_child(e)
		if e.has_method("ejecutar"):
			e.call("ejecutar", p, d)


## Frame de la magia: dura un instante (o su duración mínima).
func seguir(delta: float) -> void:
	var p = personaje
	t += delta
	var minima := def.duracion_min if def else 0.4
	if t >= maxf(minima, 0.4):
		activa = false
		p.estados.accion = ""
		p.animacion.poner("idle")


## Corta la magia en curso (al recibir daño, morir...).
func terminar() -> void:
	activa = false
	if personaje.estados.accion == "magia":
		personaje.estados.cambiar("")


## Olvida cualquier magia en curso sin rematar animaciones (revivir).
func reiniciar() -> void:
	activa = false
	def = null
	t = 0.0
