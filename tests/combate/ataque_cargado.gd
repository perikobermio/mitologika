extends SceneTree
## Ataque cargado del héroe (rama `new_combat`): mantener círculo más de
## `Jugador.UMBRAL_CARGA` arranca `ataque_cargado` (clip `attack3`):
##  - un toque de círculo sigue siendo el pesado;
##  - mantenido, la preparación se detiene en la pose de carga y no hay daño;
##  - con la carga completa el golpe sale solo con `carga_dano_max` × daño;
##  - soltando nada más empezar, el golpe sale con el daño base.

var fallos := 0
var heroe: Node
var enemigo: Node
var combate: ControladorCombate


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	enemigo.set("estatico", true)
	enemigo.set("atacar", false)
	enemigo.set_physics_process(false)
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(650, 420)
	heroe.get("movimiento").encarar(PI * 0.5)   # mirando al este
	await create_timer(0.3).timeout
	combate = heroe.get("combate")
	var def: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_cargado")
	_check(def != null and def.cargable, "el repertorio tiene ataque_cargado (cargable)")
	if def == null:
		quit(1)
		return
	_check(def.animacion == "attack3", "el cargado usa el clip attack3")
	_check(not def.estela and not def.onda and def.efecto == null, "el cargado no tiene efectos")

	# --- Toque: pesado, no cargado.
	Input.action_press("ataque_pesado")
	await physics_frame
	await physics_frame
	Input.action_release("ataque_pesado")
	await physics_frame
	_check(combate.ataque_def != null and combate.ataque_def.id == "ataque_pesado",
		"un toque de círculo es el pesado")
	await _esperar_libre()

	# --- Carga completa: se mantiene hasta que el golpe sale solo.
	_vida(500.0)
	Input.action_press("ataque_pesado")
	await create_timer(0.3).timeout
	_check(combate.ataque_def == def and combate.cargando,
		"mantener círculo arranca el ataque cargado")
	await create_timer(def.tiempo_retencion() + 0.4).timeout
	var cuerpo = heroe.get("_cuerpo")
	_check(combate.cargando and combate.t_carga > 0.2 and is_equal_approx(_vida(), 500.0),
		"mantenido, retiene la pose y carga sin hacer daño (%.2f s)" % combate.t_carga)
	_check(float(cuerpo.get("pausa_ataque")) >= 0.0, "el clip queda detenido en la pose de carga")
	await create_timer(def.carga_max).timeout
	_check(not combate.cargando, "con la carga completa el golpe sale solo")
	Input.action_release("ataque_pesado")
	await create_timer(def.anticipacion_efectiva() - def.tiempo_retencion()
		+ def.activo_efectivo() + 0.1).timeout
	var esperado := def.dano * def.carga_dano_max
	_check(is_equal_approx(500.0 - _vida(), esperado),
		"carga completa: %.1f de daño (esperado %.1f)" % [500.0 - _vida(), esperado])
	await _esperar_libre()

	# --- Soltar nada más empezar: daño base.
	_vida(500.0)
	Input.action_press("ataque_pesado")
	await create_timer(0.25).timeout
	Input.action_release("ataque_pesado")
	await create_timer(def.duracion_total()).timeout
	_check(is_equal_approx(500.0 - _vida(), def.dano),
		"sin carga: %.1f de daño (esperado %.1f)" % [500.0 - _vida(), def.dano])
	await _esperar_libre()
	_check(heroe.get("estados").accion == "", "al acabar vuelve a estar libre")
	quit(1 if fallos > 0 else 0)


## Vida del enemigo; con valor, la fija antes de medir.
func _vida(valor := -1.0) -> float:
	var est = enemigo.get("estadisticas")
	if valor >= 0.0:
		est.vida = valor
	return float(est.vida)


func _esperar_libre() -> void:
	var t := 0.0
	while heroe.get("estados").accion != "" and t < 4.0:
		await create_timer(0.05).timeout
		t += 0.05
	await create_timer(0.1).timeout


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
