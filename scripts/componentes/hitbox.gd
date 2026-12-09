class_name Hitbox
extends Node2D
## Hitbox del roadmap: zona que produce daño.
##
## Solo está "activa" en el instante de impacto del ataque: ControladorCombate
## llama a `golpear()` una vez por golpe (la ventana de impacto la marca el
## cuerpo 3D o el retardo del ataque) y así un mismo objetivo no recibe impactos
## duplicados. La forma es un DefinicionZona del ataque (círculo, cono o
## rectángulo), comparada con la Hurtbox de cada objetivo.

var personaje


func configurar(p) -> void:
	personaje = p


## Reparte `def.dano` a todos los objetivos del grupo cuya hurtbox alcance la
## zona del ataque, orientada hacia `dir`.
func golpear(def: DefinicionAtaque, zona: DefinicionZona, dir: Vector2) -> void:
	for objetivo in get_tree().get_nodes_in_group(personaje.grupo_objetivos):
		if not is_instance_valid(objetivo) or not (objetivo is Node2D):
			continue
		if objetivo.get("_muerto"):
			continue
		if alcanza(zona, objetivo as Node2D, dir):
			if objetivo.has_method("recibir_golpe"):
				objetivo.recibir_golpe(def.dano, personaje)


## ¿La zona del ataque alcanza la hurtbox del objetivo?
func alcanza(zona: DefinicionZona, objetivo: Node2D, dir: Vector2) -> bool:
	var centro := objetivo.global_position
	var radio_obj := 0.0
	var z = objetivo.get("zona_cuerpo")
	if z is DefinicionZona:
		var f: float = personaje.factor_perspectiva
		var fp = objetivo.get("factor_perspectiva")
		if fp != null:
			f = float(fp)
		centro += z.desplazamiento * f
		if z.forma == DefinicionZona.Forma.CIRCULO:
			radio_obj = z.radio * f
		elif z.forma == DefinicionZona.Forma.RECTANGULO:
			# Aproximación por el círculo que envuelve el rectángulo.
			radio_obj = z.tamano.length() * 0.5 * f
	var v: Vector2 = centro - personaje.global_position
	var dist := v.length()
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			return dist <= zona.radio + radio_obj
		DefinicionZona.Forma.CONO:
			if dist > zona.radio + radio_obj:
				return false
			if dist <= 1.0:
				return true
			return dir.dot(v / dist) >= cos(zona.angulo)
		DefinicionZona.Forma.RECTANGULO:
			var local := v.rotated(-dir.angle())
			return absf(local.x) <= zona.tamano.x * 0.5 + radio_obj \
				and absf(local.y) <= zona.tamano.y * 0.5 + radio_obj
	return false
