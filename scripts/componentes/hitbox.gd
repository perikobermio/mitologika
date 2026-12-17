class_name Hitbox
extends Node2D
## Hitbox del roadmap: zona que produce daño.
##
## La zona está activa durante la ventana de golpe del ataque (el cuerpo 3D
## avisa del inicio y del final). ControladorCombate llama a `golpear()` cada
## frame de la ventana y aquí se recuerdan los objetivos ya alcanzados, así un
## mismo objetivo recibe el golpe una sola vez aunque el barrido dure varios
## frames. La forma es un DefinicionZona del ataque (círculo, cono o
## rectángulo), escalada por la perspectiva y comparada con la Hurtbox de cada
## objetivo. Sin fases (enemigos) la ventana es un único instante por retardo.

var personaje
## Objetivos ya alcanzados en la ventana de golpe actual (id de instancia).
var _golpeados := {}
## Marca de la zona de ataque del modo debug (F2); null si el autoload no existe.
var _marca_debug: MarcaAtaque


func configurar(p) -> void:
	personaje = p
	_crear_marca_debug()


## Crea la ayuda visual si está disponible el autoload del modo debug. Se
## muestra sola mientras el personaje ataca y el modo está activo.
func _crear_marca_debug() -> void:
	if _marca_debug != null or not is_inside_tree():
		return
	var modo := get_node_or_null("/root/ModoDebug")
	if modo == null:
		return
	_marca_debug = MarcaAtaque.new()
	add_child(_marca_debug)
	_marca_debug.configurar(self, modo)


## Olvida los impactos de la ventana anterior (al empezar cada ataque).
func reiniciar_golpe() -> void:
	_golpeados.clear()


## Reparte `def.dano * multiplicador` a todos los objetivos del grupo cuya
## hurtbox alcance la zona del ataque, orientada hacia `dir` (dirección de
## mirada en el plano del suelo), durante la ventana de golpe. `multiplicador`
## aplica la escala de daño del combo.
func golpear(def: DefinicionAtaque, zona: DefinicionZona, dir: Vector2,
		multiplicador := 1.0) -> void:
	for objetivo in get_tree().get_nodes_in_group(personaje.grupo_objetivos):
		if not is_instance_valid(objetivo) or not (objetivo is Node2D):
			continue
		if objetivo.get("_muerto"):
			continue
		var id := objetivo.get_instance_id()
		if _golpeados.has(id):
			continue
		if not alcanza(zona, objetivo as Node2D, dir):
			continue
		# El barrido no atraviesa muros: mismo criterio que el rayo y el fijado.
		if personaje.detector_objetivos \
				and not personaje.detector_objetivos.linea_vision(objetivo as Node2D):
			continue
		_golpeados[id] = true
		if objetivo.has_method("recibir_golpe"):
			objetivo.recibir_golpe(def.dano * multiplicador, personaje, def)


## ¿La zona del ataque alcanza la hurtbox del objetivo?
##
## La comprobación se hace en el **plano del suelo**, con la misma distancia en
## todas las direcciones: la Y de pantalla se deshace con `pantalla_a_suelo`
## (`ISO = 0.5`) antes de medir. Así un círculo de radio R alcanza R px de suelo
## al norte, sur, este y oeste; en pantalla se ve como una elipse achatada 2:1.
## El alcance del ataque usa `factor_profundidad` del atacante y la hurtbox del
## objetivo su `factor_perspectiva`; ambos se multiplican por la escala del nodo
## en la escena (`Personaje.factor_escala_nodo`) para que las zonas crezcan
## proporcionalmente al cambiar el `scale` del personaje en el Inspector.
## `dir` es la dirección de mirada en el plano del suelo (unitaria o no; se
## normaliza).
func alcanza(zona: DefinicionZona, objetivo: Node2D, dir: Vector2) -> bool:
	var f_atacante: float = personaje.factor_profundidad \
		* Personaje.factor_escala_nodo(personaje)
	var f_obj := 1.0
	var fp = objetivo.get("factor_perspectiva")
	if fp != null:
		f_obj = float(fp)
	f_obj *= Personaje.factor_escala_nodo(objetivo)
	var z = objetivo.get("zona_cuerpo")
	# Diferencia de posiciones en el plano del suelo (misma unidad en X y en Y).
	var v := ControladorMovimiento.pantalla_a_suelo(
		objetivo.global_position - personaje.global_position)
	var centro_zona := zona.desplazamiento * f_atacante
	var centro := v
	var radio_obj := 0.0
	if z is DefinicionZona:
		centro += z.desplazamiento * f_obj
		if z.forma == DefinicionZona.Forma.CIRCULO:
			radio_obj = z.radio * f_obj
		elif z.forma == DefinicionZona.Forma.RECTANGULO:
			# Aproximación por el círculo que envuelve el rectángulo.
			radio_obj = z.tamano.length() * 0.5 * f_obj
	var rel: Vector2 = centro - centro_zona
	var dist := rel.length()
	var d := dir.normalized()
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			return dist <= zona.radio * f_atacante + radio_obj
		DefinicionZona.Forma.CONO:
			var radio_zona: float = zona.radio * f_atacante
			if dist > radio_zona + radio_obj:
				return false
			if dist <= 1.0:
				return true
			return d.dot(rel / dist) >= cos(zona.angulo)
		DefinicionZona.Forma.RECTANGULO:
			var tam: Vector2 = zona.tamano * f_atacante
			var right := Vector2(-d.y, d.x)
			return absf(rel.dot(d)) <= tam.x * 0.5 + radio_obj \
				and absf(rel.dot(right)) <= tam.y * 0.5 + radio_obj
	return false
