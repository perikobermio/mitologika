extends SceneTree
## Fase 3 del roadmap: el golpe se resuelve durante toda la ventana de impacto,
## una sola vez por objetivo, con alcance por profundidad y sin atravesar muros.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	# El maniquí es el sparring estático: sin invulnerabilidad post-golpe, para
	# comprobar el reparto único de daño de una misma ventana.
	var enemigo: Node = escena.get_node("Mundo/Warrok")
	# La plaza ya no trae un maniquí estático: se fuerza para medir daño.
	enemigo.set("estatico", true)
	var movil: Node = EscenaPrueba.warrok_movil(escena)
	movil.set_physics_process(false)
	movil.global_position = Vector2(3000, 3000)
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)

	await _probar_ventana(heroe, enemigo)
	await _probar_impacto_unico(heroe, enemigo)
	await _probar_profundidad(heroe, enemigo)
	await _probar_muros(heroe, enemigo, escena)

	print("fase3_ataque: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## El daño no sale al pulsar: el cuerpo 3D abre la ventana en el impacto.
func _probar_ventana(heroe: Node, enemigo: Node) -> void:
	_preparar(heroe, enemigo)
	var def: DefinicionAtaque = heroe.combate.ataque_por_indice(1)
	_check(def.usa_ventanas(), "el ataque usa ventanas estándar (segundos)")
	var datos: Dictionary = heroe.animacion.cuerpo.get("_ataque_datos")
	var suma: float = def.anticipacion + def.activo + def.recuperacion
	_check(absf(float(datos.get("total", 0.0)) - suma) < 0.001,
		"total = anticipación + activo + recuperación")
	var pos: float = float(heroe.animacion.cuerpo.call(
		"_posicion_ataque", float(datos.get("impacto", 0.0))))
	var largo: float = float(datos.get("len", 1.0))
	var contacto: float = float(datos.get("contacto", 0.0))
	_check(absf(pos / largo - contacto) < 0.01,
		"el impacto coincide con el contacto visual del clip")
	_check(is_equal_approx(heroe.combate.duracion_ventana, def.activo),
		"la ventana de daño dura el tramo activo")
	# Dos frames después del botón todavía no ha golpeado (queda la anticipación).
	await process_frame
	await process_frame
	_check(is_equal_approx(enemigo.get("vida"), 100.0),
		"no hay daño al pulsar el botón")
	var impacto := await _esperar(heroe.combate, "golpe_dado", true, 0.8)
	_check(impacto, "el impacto llega cuando el arma golpea")
	_check(heroe.combate.ventana_activa, "la ventana de daño se abre en el impacto")
	_check(is_equal_approx(enemigo.get("vida"), 100.0 - def.dano), "el daño entra en el impacto")
	var cerrada := await _esperar(heroe.combate, "ventana_activa", false, 1.0)
	_check(cerrada, "la ventana de daño se cierra al acabar")
	await _esperar_libre(heroe, 2.0)


## Un objetivo alcanzado dos veces en la misma ventana sólo recibe un golpe.
func _probar_impacto_unico(heroe: Node, enemigo: Node) -> void:
	_preparar(heroe, enemigo)
	heroe.combate.abrir_ventana()
	heroe.combate.golpear()
	heroe.combate.golpear()
	var dano: float = heroe.combate.ataque_por_indice(1).dano
	_check(is_equal_approx(enemigo.get("vida"), 100.0 - dano),
		"el barrido reparte el daño una sola vez (vida %.1f)" % enemigo.get("vida"))
	heroe.combate.reiniciar()


## El alcance se mide en el plano del suelo (con ISO en vertical) y escala con
## la profundidad del atacante.
func _probar_profundidad(heroe: Node, enemigo: Node) -> void:
	_preparar(heroe, enemigo)
	var f_heroe_antes := float(heroe.animacion.factor_profundidad)
	var f_enemigo_antes := float(enemigo.animacion.factor_perspectiva)
	enemigo.factor_perspectiva = 1.0
	var zona: DefinicionZona = heroe.combate.ataque_por_indice(1).zona
	var dir := Vector2(0, -1)
	heroe.animacion.factor_profundidad = 1.0
	# Distancia de suelo dentro del alcance a factor 1 y fuera a 0.72; en
	# pantalla la vertical se proyecta con ISO.
	var r_hurt := float(enemigo.get("hurtbox").zona.radio) * float(enemigo.factor_perspectiva)
	var dist_suelo := (float(zona.radio) + r_hurt) * 0.90
	enemigo.global_position = heroe.global_position \
		+ Vector2(0.0, -dist_suelo * ControladorMovimiento.ISO)
	var cerca: bool = heroe.hitbox.alcanza(zona, enemigo, dir)
	heroe.animacion.factor_profundidad = 0.72
	var lejos: bool = heroe.hitbox.alcanza(zona, enemigo, dir)
	_check(cerca and not lejos,
		"el alcance escala con la profundidad (cerca=%s lejos=%s)" % [cerca, lejos])
	heroe.animacion.factor_profundidad = f_heroe_antes
	enemigo.animacion.factor_perspectiva = f_enemigo_antes
	heroe.combate.reiniciar()


## Un muro entre los pies corta el golpe, aunque la zona llegue.
func _probar_muros(heroe: Node, enemigo: Node, escena: Node) -> void:
	_preparar(heroe, enemigo)
	enemigo.global_position = heroe.global_position + Vector2(0, -35)
	var muro := StaticBody2D.new()
	muro.collision_layer = Capas.MUNDO
	muro.collision_mask = 0
	var forma := CollisionShape2D.new()
	var caja := RectangleShape2D.new()
	# Muro fino entre ambos: no debe solaparse con los cuerpos (si los atraviesa,
	# la resolución de colisión los empuja y el test deja de medir el muro).
	caja.size = Vector2(40, 10)
	forma.shape = caja
	muro.add_child(forma)
	escena.add_child(muro)
	muro.global_position = heroe.global_position + Vector2(0, -17.5)
	await physics_frame
	await physics_frame

	heroe.combate.abrir_ventana()
	heroe.combate.golpear()
	_check(is_equal_approx(enemigo.get("vida"), 100.0), "el muro corta el golpe")

	muro.queue_free()
	await physics_frame
	await physics_frame
	# Reabre el ataque tras los frames de espera: el objeto de prueba puede
	# haber consumido su ventana con el muro.
	_preparar(heroe, enemigo)
	heroe.combate.abrir_ventana()
	heroe.combate.golpear()
	var dano: float = heroe.combate.ataque_por_indice(1).dano
	_check(is_equal_approx(enemigo.get("vida"), 100.0 - dano), "sin muro el mismo golpe entra")
	heroe.combate.reiniciar()


func _preparar(heroe: Node, enemigo: Node) -> void:
	if heroe.estados.accion != "":
		heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)
	# En pantalla la vertical es ISO (0.5): -35 px son 70 px de suelo.
	enemigo.global_position = heroe.global_position + Vector2(0, -35)
	enemigo.estados.forzar("")
	enemigo.set("vida", 100.0)
	heroe.call("_empezar_ataque", 1)


func _esperar(nodo: Node, propiedad: String, valor, limite: float) -> bool:
	var t := 0.0
	while nodo.get(propiedad) != valor and t < limite:
		await create_timer(0.02).timeout
		t += 0.02
	return nodo.get(propiedad) == valor


func _esperar_libre(nodo: Node, limite: float) -> void:
	var t := 0.0
	while nodo.get("_accion") != "" and t < limite:
		await create_timer(0.05).timeout
		t += 0.05


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
