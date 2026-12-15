extends SceneTree
## IA 8.2: persecución real en la plaza.
##
## Warrok nace junto al héroe y la explanada tiene paredes, árboles, farolas y
## pasos estrechos. El test lo agravia a distancia y comprueba que la navegación
## por máscara de suelo lo lleva hasta el héroe sin clavarse en una esquina ni
## rendirse con el leash. Es la regresión del bug "la IA no persigue": antes el
## navmesh horneado desde colliders finos dejaba el mapa partido y el cuerpo
## grande de Warrok (pies de 54 px) se atascaba en los huecos.
##
## El segundo caso coloca una farola entre los dos: el path following debe
## avanzar al siguiente punto antes de frenar, no quedarse oscilando en la
## esquina del poste.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var heroe: Node2D = escena.get_node("Mundo/Abade")
	# El Warrok móvil es `Mundo/Warrok2` en la plaza regenerada; se mantiene el
	# fallback `Mundo/Enemigo` para escenas antiguas. El sparring estático
	# `Mundo/Warrok` se aparta para que no estorbe.
	var warrok: Node2D = escena.get_node_or_null("Mundo/Warrok2") as Node2D
	if warrok == null:
		warrok = escena.get_node_or_null("Mundo/Enemigo") as Node2D
	var sparring: Node2D = escena.get_node_or_null("Mundo/Warrok")
	_check(warrok != null, "la plaza coloca al Warrok móvil")
	if warrok == null:
		_finalizar()
		return
	if sparring:
		sparring.set_physics_process(false)
		sparring.global_position = Vector2(3000, 3000)
	var cerebro: CerebroIA = warrok.get("cerebro")
	_check(cerebro != null, "Warrok tiene cerebro")
	if cerebro == null:
		_finalizar()
		return
	_check(not bool(warrok.get("estatico")), "Warrok se mueve en la plaza")

	# Caso 1: cruza la plaza desde su spawn.
	var r1: Dictionary = await _perseguir(warrok, heroe, cerebro,
		Vector2(480, 630), Vector2(900, 450), 540)
	_check(bool(r1["movio"]), "caso 1: se desplaza de verdad")
	_check(not bool(r1["volvio"]), "caso 1: no abandona por el leash")
	_check(float(r1["minimo"]) < 140.0,
		"caso 1: llega al alcance (mínimo %.0f px)" % float(r1["minimo"]))

	# Caso 2: una farola (pie en 830,519) queda entre el enemigo y el héroe.
	var r2: Dictionary = await _perseguir(warrok, heroe, cerebro,
		Vector2(830, 450), Vector2(830, 590), 240)
	_check(bool(r2["movio"]), "caso 2: rodea la farola, no se queda quieto")
	_check(not bool(r2["volvio"]), "caso 2: no abandona por el leash")
	_check(float(r2["minimo"]) < 130.0,
		"caso 2: llega al otro lado de la farola (mínimo %.0f px)" % float(r2["minimo"]))

	# Caso 3: el cuerpo no se mete en edificios ni muros durante la persecución.
	await _probar_edificios(warrok, heroe, cerebro)

	_finalizar()


func _perseguir(warrok: Node2D, heroe: Node2D, cerebro: CerebroIA,
		desde: Vector2, hasta: Vector2, max_frames: int) -> Dictionary:
	warrok.global_position = desde
	heroe.global_position = hasta
	cerebro.configurar(warrok)
	await physics_frame
	cerebro.recibir_dano(1.0, heroe)
	var distancia_inicial := warrok.global_position.distance_to(heroe.global_position)
	var minimo := distancia_inicial
	var volvio := false
	var movio := false
	var frames := 0
	while frames < max_frames:
		await physics_frame
		frames += 1
		var d := warrok.global_position.distance_to(heroe.global_position)
		minimo = minf(minimo, d)
		movio = movio or warrok.get_real_velocity().length() > 20.0
		if cerebro.modos.modo == MaquinaModosIA.VOLVER:
			volvio = true
		if d < 120.0:
			break
	return {"minimo": minimo, "volvio": volvio, "movio": movio}


## La máscara de navegación guarda 0 en edificios, muros y objetos. Durante una
## persecución, el centro del cuerpo debe mantener al menos su radio de pies:
## si baja de ahí, el enemigo está atravesando la colisión.
func _probar_edificios(warrok: Node2D, heroe: Node2D,
		cerebro: CerebroIA) -> void:
	var tex := load("res://assets/scenes/plaza/navegacion.png") as Texture2D
	_check(tex != null, "caso 3: hay máscara de navegación de la plaza")
	if tex == null:
		return
	var imagen := tex.get_image()
	imagen.convert(Image.FORMAT_L8)
	var ancho := imagen.get_width()
	var alto := imagen.get_height()
	var datos := imagen.get_data()
	var radio := cerebro.navegacion.radio_cuerpo()
	warrok.global_position = Vector2(480, 630)
	heroe.global_position = Vector2(900, 450)
	cerebro.configurar(warrok)
	await physics_frame
	cerebro.recibir_dano(1.0, heroe)
	var minima := 255
	var llego := false
	var frames := 0
	while frames < 600:
		await physics_frame
		frames += 1
		var p: Vector2 = warrok.global_position
		var x := int(clampf(p.x, 0.0, float(ancho - 1)))
		var y := int(clampf(p.y, 0.0, float(alto - 1)))
		minima = mini(minima, datos[y * ancho + x])
		if p.distance_to(heroe.global_position) < 140.0:
			llego = true
			break
	_check(llego, "caso 3: cruza la plaza hasta el héroe")
	_check(float(minima) >= radio,
		"caso 3: no entra en edificios (holgura %.0f px, radio %.0f)" % [
			minima, radio])


func _finalizar() -> void:
	print("ia_persecucion: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
