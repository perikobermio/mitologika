extends SceneTree
## Contrato de la luna azul (`scripts/escena.gd`):
##  - las tres escenas montan una única DirectionalLight2D claramente fría;
##  - la noche se recolorea en runtime: calles a un azul más profundo y
##    Santa Eufemia a un azul de interior algo más claro, sin tocar los .tscn;
##  - la energía se recalibra con la nueva noche (NOCHE_REF), la calle lleva
##    más relleno que el interior y `noche_ajustar = false` respeta el color
##    original del CanvasModulate;
##  - la luz cuelga de la raíz, no proyecta sombras y se puede desactivar sin
##    dejar nodo.
## Headless no mide píxeles: se comprueban nodo, padre, color, energía y noche.

const NOCHE_REF := 0.3631

var _fallos := 0


func _initialize() -> void:
	var plaza: Node = await _cargar("plaza")
	var p = plaza.get("luna")
	_comprobar("plaza crea una luz direccional", p is DirectionalLight2D)
	_comprobar("plaza cuelga de la raíz", p != null and p.get_parent() == plaza)
	_comprobar("plaza sin sombras 2D", p != null and not p.shadow_enabled)
	_comprobar("plaza claramente fría (azul > verde > rojo)",
		p != null and p.color.b > p.color.g and p.color.g > p.color.r
		and p.color.b >= 0.9)
	_comprobar("plaza energía de calle", _cerca(_energia(p), _esperada(0.30, 0.26, 0.32, 0.56)))
	_comprobar("plaza recolorea Noche",
		_cerca_color(_canvas(plaza), Color(0.26, 0.32, 0.56)))
	_comprobar("plaza una sola Luna", _cuenta_lunas(plaza) == 1)
	var energia_calle := _energia(p)
	plaza.queue_free()
	await process_frame

	var nardiz: Node = await _cargar("nardiz")
	var n = nardiz.get("luna")
	_comprobar("nardiz crea la misma Luna", n is DirectionalLight2D)
	_comprobar("nardiz misma energía de calle",
		_cerca(_energia(n), _esperada(0.30, 0.26, 0.32, 0.56)))
	_comprobar("nardiz recolorea Noche",
		_cerca_color(_canvas(nardiz), Color(0.26, 0.32, 0.56)))
	nardiz.queue_free()
	await process_frame

	var santa: Node = await _cargar("santa_eufemia")
	var s = santa.get("luna")
	_comprobar("santa crea la misma Luna", s is DirectionalLight2D)
	_comprobar("santa energía de interior",
		_cerca(_energia(s), _esperada(0.28, 0.30, 0.36, 0.58)))
	_comprobar("santa recolorea Penumbra",
		_cerca_color(_canvas(santa), Color(0.30, 0.36, 0.58)))
	_comprobar("santa menos relleno que la calle", _energia(s) < energia_calle - 0.01)
	santa.queue_free()
	await process_frame

	var original: Node = load("res://scenes/plaza.tscn").instantiate()
	original.set("noche_ajustar", false)
	root.add_child(original)
	await process_frame
	var o = original.get("luna")
	_comprobar("noche_ajustar=false conserva el CanvasModulate original",
		_cerca_color(_canvas(original), Color(0.38, 0.42, 0.56)))
	_comprobar("noche original reduce la luna",
		_cerca(_energia(o), _esperada(0.30, 0.38, 0.42, 0.56)))
	original.queue_free()
	await process_frame

	var apagada: Node = load("res://scenes/plaza.tscn").instantiate()
	apagada.set("luna_activa", false)
	root.add_child(apagada)
	await process_frame
	_comprobar("luna_activa=false no crea nodo", apagada.get("luna") == null)
	apagada.queue_free()
	await process_frame

	if _fallos == 0:
		print("OK: luna azul y noche recoloreada en las tres escenas")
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


func _esperada(energia: float, r: float, g: float, b: float) -> float:
	return energia * _factor(r, g, b)


func _factor(r: float, g: float, b: float) -> float:
	var lum := 0.2126 * r + 0.7152 * g + 0.0722 * b
	return clampf((1.0 - lum) / (1.0 - NOCHE_REF), 0.0, 1.5)


func _canvas(escena: Node) -> CanvasModulate:
	for hijo in escena.get_children():
		if hijo is CanvasModulate:
			return hijo
	return null


func _cuenta_lunas(escena: Node) -> int:
	var n := 0
	for hijo in escena.get_children():
		if hijo.name == "Luna":
			n += 1
	return n


func _cerca(a: float, b: float) -> bool:
	return absf(a - b) < 0.01


func _cerca_color(cm: CanvasModulate, c: Color) -> bool:
	return cm != null and cm.color.is_equal_approx(c)


func _comprobar(que: String, ok: bool) -> void:
	print(("OK: " if ok else "FALLO: ") + que)
	if not ok:
		_fallos += 1
