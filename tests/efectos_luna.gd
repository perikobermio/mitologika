extends SceneTree
## Contrato de la luz de luna (`scripts/escena.gd`):
##  - las tres escenas jugables montan una única DirectionalLight2D fría;
##  - la calle usa la energía de referencia y el interior la reduce sola por
##    su `Penumbra` más clara, sin editar los .tscn generados;
##  - la luz cuelga de la raíz (mismo canvas que el mundo), no proyecta sombras
##    y se puede desactivar sin dejar nodo.
## Headless no mide el brillo: se comprueban nodo, padres, color y energía.

const NOCHE_REF := 0.4215

var _fallos := 0


func _initialize() -> void:
	var plaza: Node = await _cargar("plaza")
	var p = plaza.get("luna")
	_comprobar("plaza crea una Dirección", p is DirectionalLight2D)
	_comprobar("plaza cuelga de la raíz", p != null and p.get_parent() == plaza)
	_comprobar("plaza sin sombras 2D", p != null and not p.shadow_enabled)
	_comprobar("plaza fría (azul > rojo)",
		p != null and p.color.b > p.color.r and p.color.b > p.color.g)
	_comprobar("plaza energía 0.18", _cerca(_energia(p), 0.18))
	_comprobar("plaza una sola Luna", _cuenta_lunas(plaza) == 1)
	plaza.queue_free()
	await process_frame

	var nardiz: Node = await _cargar("nardiz")
	var n = nardiz.get("luna")
	_comprobar("nardiz crea la misma Luna", n is DirectionalLight2D)
	_comprobar("nardiz energía de calle 0.18", _cerca(_energia(n), 0.18))
	nardiz.queue_free()
	await process_frame

	var santa: Node = await _cargar("santa_eufemia")
	var s = santa.get("luna")
	_comprobar("santa crea la misma Luna", s is DirectionalLight2D)
	var esperado := 0.16 * _factor(0.55, 0.55, 0.65)
	_comprobar("santa reduce la luna por Penumbra", _cerca(_energia(s), esperado))
	_comprobar("santa menos relleno que la calle", _energia(s) < 0.18)
	santa.queue_free()
	await process_frame

	var apagada: Node = load("res://scenes/plaza.tscn").instantiate()
	apagada.set("luna_activa", false)
	root.add_child(apagada)
	await process_frame
	_comprobar("luna_activa=false no crea nodo", apagada.get("luna") == null)
	apagada.queue_free()
	await process_frame

	if _fallos == 0:
		print("OK: luz de luna en las tres escenas")
		quit(0)
	else:
		print("FALLOS: ", _fallos)
		quit(1)


func _cargar(nombre: String) -> Node:
	var escena: Node = load("res://scenes/%s.tscn" % nombre).instantiate()
	root.add_child(escena)
	await process_frame
	return escena


func _energia(l) -> float:
	return float(l.energy) if l != null else -1.0


func _factor(r: float, g: float, b: float) -> float:
	var lum := 0.2126 * r + 0.7152 * g + 0.0722 * b
	return clampf((1.0 - lum) / (1.0 - NOCHE_REF), 0.0, 1.5)


func _cuenta_lunas(escena: Node) -> int:
	var n := 0
	for hijo in escena.get_children():
		if hijo.name == "Luna":
			n += 1
	return n


func _cerca(a: float, b: float) -> bool:
	return absf(a - b) < 0.01


func _comprobar(que: String, ok: bool) -> void:
	print(("OK: " if ok else "FALLO: ") + que)
	if not ok:
		_fallos += 1
