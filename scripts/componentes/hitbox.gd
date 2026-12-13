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


func configurar(p) -> void:
	personaje = p


## Olvida los impactos de la ventana anterior (al empezar cada ataque).
func reiniciar_golpe() -> void:
	_golpeados.clear()


## Reparte `def.dano * multiplicador` a todos los objetivos del grupo cuya
## hurtbox alcance la zona del ataque, orientada hacia `dir`, durante la ventana
## de golpe. `multiplicador` aplica la escala de daño del combo.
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


## ¿La zona del ataque alcanza la hurtbox del objetivo? El alcance del ataque
## se mide en alturas de personaje (`factor_profundidad`, como movimiento y
## voltereta) y la hurtbox del objetivo en su tamaño real (`factor_perspectiva`).
func alcanza(zona: DefinicionZona, objetivo: Node2D, dir: Vector2) -> bool:
	var f_atacante: float = personaje.factor_profundidad
	var centro_zona: Vector2 = personaje.global_position + zona.desplazamiento * f_atacante
	var radio_zona: float = zona.radio * f_atacante
	var centro := objetivo.global_position
	var radio_obj := 0.0
	var z = objetivo.get("zona_cuerpo")
	if z is DefinicionZona:
		var f := 1.0
		var fp = objetivo.get("factor_perspectiva")
		if fp != null:
			f = float(fp)
		centro += z.desplazamiento * f
		if z.forma == DefinicionZona.Forma.CIRCULO:
			radio_obj = z.radio * f
		elif z.forma == DefinicionZona.Forma.RECTANGULO:
			# Aproximación por el círculo que envuelve el rectángulo.
			radio_obj = z.tamano.length() * 0.5 * f
	var v: Vector2 = centro - centro_zona
	var dist := v.length()
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			return dist <= radio_zona + radio_obj
		DefinicionZona.Forma.CONO:
			if dist > radio_zona + radio_obj:
				return false
			if dist <= 1.0:
				return true
			return dir.dot(v / dist) >= cos(zona.angulo)
		DefinicionZona.Forma.RECTANGULO:
			var local := v.rotated(-dir.angle())
			var tam := zona.tamano * f_atacante
			return absf(local.x) <= tam.x * 0.5 + radio_obj \
				and absf(local.y) <= tam.y * 0.5 + radio_obj
	return false
