extends SceneTree
## Punto 2 de «combate souls.pdf» (anatomía de un ataque) en la rama
## `new_combat`: el héroe lanza el ataque ligero con X y sus tiempos salen de
## su ficha (`definiciones/ataques/artzai/ataque_ligero.tres`):
##  - X arranca `ataque_ligero` con la animación
##    `standing_melee_combo_attack_ver_3_1`, sin estela;
##  - durante la preparación no hay daño; al acabarla, el golpe entra una vez;
##  - el cuerpo 3D coloca el contacto del clip en el fin de la preparación;
##  - al acabar la recuperación el héroe vuelve a quedar libre;
##  - cambiar los valores de la ficha cambia el timing del siguiente golpe;
##  - `velocidad` divide las tres fases.

var fallos := 0
var heroe: Node
var enemigo: Node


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
	# Otros enemigos de la plaza, lejos y quietos.
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(650, 420)
	var mov: ControladorMovimiento = heroe.get("movimiento")
	mov.encarar(PI * 0.5)   # mirando al este, hacia el enemigo
	await create_timer(0.3).timeout

	var combate: ControladorCombate = heroe.get("combate")
	var def: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_ligero")
	_check(def != null, "el repertorio del héroe tiene ataque_ligero")
	_check(def.clip != null and def.clip.resource_path.ends_with(
		"clips/artzai/standing_melee_combo_attack_ver_3_1.tres"),
		"ataque_ligero usa el clip compartido standing_melee_combo_attack_ver_3_1.tres")
	_check(def.animacion == "standing_melee_combo_attack_ver_3_1",
		"la animación sale del clip (standing_melee_combo_attack_ver_3_1)")
	var prep := def.anticipacion_efectiva()
	var total := def.duracion_total()

	# --- Golpe con los valores de la tabla.
	var vida_antes := _vida_enemigo()
	await _pulsar_ataque()
	_check(heroe.get("estados").accion == "attack", "X arranca el ataque")
	_check(combate.ataque_def == def, "el ataque en curso es ataque_ligero")
	var cuerpo = heroe.get("_cuerpo")
	_check(cuerpo.get("_estela_actual") == null, "el ataque ligero no tiene estela")
	var clave := def.animacion
	_check(is_equal_approx(float(cuerpo.impactos_golpe.get(clave, -1.0)), def.clip.contacto)
		and cuerpo.fases_golpe.get(clave) == def.clip.tramo_golpe(),
		"las marcas del clip llegan al cuerpo 3D")
	_check(absf(float(cuerpo.impacto_actual()) - prep) < 0.02,
		"el contacto del clip cae al acabar la preparación (%.2f s)" % prep)
	await create_timer(prep * 0.6).timeout
	_check(not combate.golpe_dado and is_equal_approx(_vida_enemigo(), vida_antes),
		"durante la preparación no hay daño")
	await create_timer(prep * 0.4 + def.activo_efectivo() + 0.03).timeout
	_check(_vida_enemigo() < vida_antes, "tras la preparación el golpe entra")
	_check(is_equal_approx(vida_antes - _vida_enemigo(), def.dano),
		"el golpe entra una sola vez (%.1f de %.1f)" % [vida_antes - _vida_enemigo(), def.dano])
	await create_timer(total - prep - def.activo_efectivo() + 0.15).timeout
	_check(heroe.get("estados").accion == "",
		"al acabar la recuperación vuelve a estar libre (accion=%s)" % heroe.get("estados").accion)

	# --- La tabla manda: con más preparación el golpe llega más tarde.
	def.anticipacion = 0.6
	vida_antes = _vida_enemigo()
	await _pulsar_ataque()
	await create_timer(0.45).timeout
	_check(is_equal_approx(_vida_enemigo(), vida_antes),
		"con preparación 0,6 s a los 0,45 s aún no hay daño")
	await create_timer(0.3).timeout
	_check(_vida_enemigo() < vida_antes, "con preparación 0,6 s el golpe entra después")
	def.anticipacion = prep
	await create_timer(def.duracion_total() + 0.3).timeout

	# --- Velocidad 2: las tres fases duran la mitad.
	def.velocidad = 2.0
	_check(is_equal_approx(def.duracion_total(), total * 0.5),
		"con velocidad 2 el ataque dura la mitad (%.2f s)" % def.duracion_total())
	await _pulsar_ataque()
	await create_timer(total * 0.5 + 0.15).timeout
	_check(heroe.get("estados").accion == "",
		"con velocidad 2 el héroe queda libre a la mitad del tiempo")
	def.velocidad = 1.0
	quit(1 if fallos > 0 else 0)


func _vida_enemigo() -> float:
	return float(enemigo.get("estadisticas").vida)


## Pulsa y suelta X (cruz) como lo haría el mando.
func _pulsar_ataque() -> void:
	Input.action_press("atacar")
	await physics_frame
	await physics_frame
	Input.action_release("atacar")


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
