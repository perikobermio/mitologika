class_name ControladorObjetivo
extends ComponentePersonaje
## TargetController del roadmap: adquisición y fijación de objetivo.
##
## Fija el objetivo seleccionable más cercano (DetectorObjetivos), pasa al
## siguiente, orienta al personaje hacia él y dibuja el indicador sobre su
## posición en el mundo. El fijado se mantiene hasta soltarlo; si el objetivo
## muere o desaparece, se pierde el objetivo pero no el modo fijado.

const MARCADOR := preload("res://scripts/marcador_objetivo.gd")

## Modo fijado activo (L3/Tab) y objetivo actual.
var fijado := false
var objetivo: Node2D
var _marcador: Node2D


## Fija el objetivo visible más cercano. Si ya hay fijado, lo suelta.
func alternar() -> void:
	if fijado:
		soltar()
		return
	var lista := _candidatos()
	if lista.is_empty():
		return
	fijar(lista[0])


## Pasa al siguiente objetivo visible. Si no había fijado, fija el primero.
func siguiente() -> void:
	var lista := _candidatos()
	if lista.is_empty():
		return
	var indice := 0
	if activo():
		var actual := lista.find(objetivo)
		if actual >= 0:
			indice = (actual + 1) % lista.size()
	fijar(lista[indice])


func fijar(nuevo: Node2D) -> void:
	if objetivo != null and is_instance_valid(objetivo) and objetivo.has_method("ocultar_hud_fijado"):
		objetivo.ocultar_hud_fijado()
	fijado = true
	objetivo = nuevo
	personaje.movimiento.encarar(personaje.movimiento.angulo_hacia(nuevo.global_position))
	if nuevo.has_method("mostrar_hud"):
		nuevo.mostrar_hud()
	_crear_marcador()


func soltar() -> void:
	if objetivo != null and is_instance_valid(objetivo) and objetivo.has_method("ocultar_hud_fijado"):
		objetivo.ocultar_hud_fijado()
	fijado = false
	objetivo = null
	_quitar_marcador()


## El objetivo sigue existiendo y vivo. No se comprueba pantalla ni visión:
## una vez fijado se mantiene hasta soltarlo.
func activo() -> bool:
	return objetivo != null and is_instance_valid(objetivo) and not objetivo.get("_muerto")


## Cada frame: si el objetivo murió, lo olvida y quita el indicador, pero
## conserva el modo fijado. (Mirar hacia él lo hace Movimiento.)
func actualizar() -> void:
	if not fijado:
		return
	if not activo() and objetivo != null:
		objetivo = null
		_quitar_marcador()


func _candidatos() -> Array[Node2D]:
	return personaje.detector_objetivos.candidatos(personaje.grupo_objetivos)


func _crear_marcador() -> void:
	_quitar_marcador()
	var m: Node2D = MARCADOR.new()
	m.set("objetivo", objetivo)
	var raiz: Node = personaje.get_tree().current_scene
	if raiz == null:
		raiz = personaje.get_tree().root
	raiz.add_child(m)
	_marcador = m


func _quitar_marcador() -> void:
	if _marcador != null and is_instance_valid(_marcador):
		_marcador.queue_free()
	_marcador = null
