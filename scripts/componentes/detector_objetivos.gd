class_name DetectorObjetivos
extends Node2D
## TargetDetector del roadmap: qué objetivos se pueden fijar.
##
## Un objetivo es seleccionable si está vivo, se ve en pantalla y o hay línea de
## visión libre (sin paredes ni objetos estáticos en medio) o el enemigo está
## alertado. Así se puede fijar a un enemigo que ya sabe del héroe aunque una
## pared tape su silueta. El filtro de pantalla se conserva: un alertado fuera de
## cámara no se adquiere. Se devuelven ordenados del más cercano al más lejano.

var personaje


func configurar(p) -> void:
	personaje = p


## Objetivos seleccionables del grupo `grupo`, del más cercano al más lejano.
func candidatos(grupo: String) -> Array[Node2D]:
	var lista: Array[Node2D] = []
	var vp := get_viewport().get_visible_rect().grow(8.0)
	var xf := get_viewport().get_canvas_transform()
	for e in get_tree().get_nodes_in_group(grupo):
		if not is_instance_valid(e) or not (e is Node2D):
			continue
		if e.get("_muerto"):
			continue
		var candidato := e as Node2D
		# La pantalla sigue siendo obligatoria, también para los alertados: un
		# enemigo tapado por una pared pero fuera de cámara no se adquiere.
		if not vp.has_point(xf * candidato.global_position):
			continue
		# `esta_alerta()` es una consulta del cerebro enemigo; los nodos sin esa
		# consulta (pruebas, objetivos simples) mantienen el requisito de visión.
		var alertado := candidato.has_method("esta_alerta") \
			and bool(candidato.call("esta_alerta"))
		if not linea_vision(candidato) and not alertado:
			continue
		lista.append(candidato)
	var origen: Vector2 = personaje.global_position
	lista.sort_custom(func(a, b):
		return origen.distance_to(a.global_position) < origen.distance_to(b.global_position)
	)
	return lista


## ¿Hay una pared/objeto estático entre el personaje y el objetivo?
func linea_vision(objetivo: Node2D) -> bool:
	var espacio: PhysicsDirectSpaceState2D = personaje.get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(personaje.global_position, objetivo.global_position)
	q.collision_mask = Capas.MUNDO   # los cuerpos de personajes no tapan
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.exclude = [personaje.get_rid()]
	var hit := espacio.intersect_ray(q)
	if hit.is_empty():
		return true
	return not (hit.get("collider") is StaticBody2D)
