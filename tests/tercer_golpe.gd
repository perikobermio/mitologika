extends SceneTree
## El tercer golpe del combo solo arranca con una pulsación prolongada del
## tercer click (≥0,35 s). Comprueba los tres casos y que un tercer click corto
## no cobra stamina ni lanza onda. También fija el cast del pastor y sus poses.

var fallos := 0
var heroe: Node
var enemigo: Node
var estado: Node
var escena: Node


func _initialize() -> void:
	escena = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node("Mundo/Enemigo")
	estado = root.get_node("Estado")
	enemigo.set("sparring", false)
	enemigo.set_physics_process(false)
	heroe.set("sparring", false)

	await _probar_tres_taps()
	await _probar_tercer_mantenido()
	await _probar_soltar_antes_del_umbral()
	_probar_cast()

	print("tercer_golpe: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Tres clicks cortos: el combo termina en el segundo golpe. No hay tercero,
## no se paga su stamina y no se crea onda.
func _probar_tres_taps() -> void:
	await _reiniciar()
	await _pulsar_corto()
	_check(await _esperar_indice(1, 2.0), "el primer click arranca el primer golpe")
	await _pulsar_corto()
	_check(await _esperar_indice(2, 2.0), "el segundo click encadena el segundo")
	await _pulsar_corto()   # tercer click corto
	_check(await _esperar_libre(3.0), "el combo termina tras el segundo golpe")
	_check(heroe.combate.ataque_actual == 0, "no queda índice de combo")
	_check(is_equal_approx(enemigo.get("vida"), 60.0),
		"el tercer click corto no daña (vida %.0f)" % enemigo.get("vida"))
	_check(is_equal_approx(estado.stamina, estado.stamina_max - 22.0),
		"el tercer click corto no cobra stamina (queda %.0f)" % estado.stamina)
	_check(_contar_ondas() == 0, "el tercer click corto no crea onda")


## Dos clicks normales y el tercero mantenido: arranca attack3 con su onda.
func _probar_tercer_mantenido() -> void:
	await _reiniciar()
	await _pulsar_corto()
	_check(await _esperar_indice(1, 2.0), "el primer click arranca el primer golpe")
	await _pulsar_corto()
	_check(await _esperar_indice(2, 2.0), "el segundo click encadena el segundo")
	Input.action_press("atacar")
	_check(await _esperar_indice(3, 2.0),
		"mantener el tercer click arranca el tercer golpe")
	# La stamina se comprueba al arrancar attack3, antes de que empiece a
	# regenerarse durante su recuperación.
	_check(is_equal_approx(estado.stamina, estado.stamina_max - 47.0),
		"el tercer golpe mantenido paga su stamina (queda %.0f)" % estado.stamina)
	await create_timer(0.55).timeout   # impacto de attack3
	_check(_contar_ondas() >= 1, "el tercer golpe mantenido crea la onda")
	_check(await _esperar_libre(3.0), "el tercer golpe termina y vuelve a neutral")
	Input.action_release("atacar")
	_check(is_equal_approx(enemigo.get("vida"), 4.0),
		"los tres golpes y la onda dañan una vez (vida %.2f)" % enemigo.get("vida"))
	await _esperar_sin_ondas(2.0)


## Tercer click mantenido menos de 0,35 s: no arranca el tercero.
func _probar_soltar_antes_del_umbral() -> void:
	await _reiniciar()
	await _pulsar_corto()
	_check(await _esperar_indice(1, 2.0), "el primer click arranca el primer golpe")
	await _pulsar_corto()
	_check(await _esperar_indice(2, 2.0), "el segundo click encadena el segundo")
	Input.action_press("atacar")
	await create_timer(0.15).timeout
	Input.action_release("atacar")
	_check(await _esperar_libre(3.0), "soltar antes del umbral deja el combo en dos")
	_check(is_equal_approx(enemigo.get("vida"), 60.0),
		"el tercer click corto no daña (vida %.0f)" % enemigo.get("vida"))
	_check(is_equal_approx(estado.stamina, estado.stamina_max - 22.0),
		"el tercer click corto no cobra stamina (queda %.0f)" % estado.stamina)
	_check(_contar_ondas() == 0, "soltar antes del umbral no crea onda")


## El cast vuelve a ser el del pastor y conserva las poses de invocación.
func _probar_cast() -> void:
	var anim: Dictionary = heroe.definicion.cuerpo.animaciones_3d
	_check(str(anim.get("cast", "")) == "cast",
		"el héroe mapea cast al clip del pastor")
	_check(str(anim.get("cast_walk", "")) == "cast_walk",
		"el héroe conserva cast_walk del pastor")
	_check(heroe.animacion.puede("cast"), "el GLB contiene la animación cast")
	_check(heroe.animacion.puede("cast_walk"), "el GLB contiene cast_walk")
	_check(heroe.animacion.duracion("cast") < 2.5,
		"cast es el clip del pastor, no el de Brute (%.2f s)" % heroe.animacion.duracion("cast"))
	_check(is_equal_approx(heroe.pose_lanzar, 0.9),
		"pose_lanzar vuelve a 0,9 (%.2f)" % heroe.pose_lanzar)
	_check(is_equal_approx(heroe.retardo_rayo, 0.9),
		"retardo_rayo vuelve a 0,9 (%.2f)" % heroe.retardo_rayo)


func _reiniciar() -> void:
	Input.action_release("atacar")
	heroe.estados.forzar("")
	heroe.combate.reiniciar()
	heroe.buffer.limpiar()
	heroe.global_position = Vector2(600, 420)
	heroe.movimiento.encarar(0.0)
	enemigo.global_position = Vector2(600, 350)
	enemigo.estados.forzar("")
	enemigo.set("vida", 100.0)
	estado.stamina = estado.stamina_max
	estado._sin_stamina = 0.0
	for hijo in escena.get_node("Mundo").get_children():
		if hijo.get_script() == load("res://scripts/efectos/onda_expansiva.gd"):
			hijo.queue_free()
	await process_frame


func _pulsar_corto() -> void:
	Input.action_press("atacar")
	await physics_frame
	Input.action_release("atacar")
	await physics_frame


func _esperar_indice(indice: int, limite: float) -> bool:
	var t := 0.0
	while heroe.combate.ataque_actual != indice and t < limite:
		await create_timer(0.02).timeout
		t += 0.02
	return heroe.combate.ataque_actual == indice


func _esperar_libre(limite: float) -> bool:
	var t := 0.0
	while heroe.estados.accion != "" and t < limite:
		await create_timer(0.05).timeout
		t += 0.05
	return heroe.estados.accion == ""


func _esperar_sin_ondas(limite: float) -> void:
	var t := 0.0
	while _contar_ondas() > 0 and t < limite:
		await create_timer(0.05).timeout
		t += 0.05


func _contar_ondas() -> int:
	var n := 0
	for hijo in escena.get_node("Mundo").get_children():
		if hijo.get_script() == load("res://scripts/efectos/onda_expansiva.gd"):
			n += 1
	return n


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
