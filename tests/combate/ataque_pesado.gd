extends SceneTree
## Ataque pesado del héroe (rama `new_combat`): un toque de círculo lanza
## `ataque_pesado` al soltar (`definiciones/ataques/artzai/ataque_pesado.tres`,
## clip `standing_melee_combo_attack_ver_3_2`):
##  - es más lento y hace más daño que el ligero;
##  - durante la preparación no hay daño; al acabarla, el golpe entra una vez;
##  - el contacto del clip cae al acabar la preparación;
##  - al acabar la recuperación el héroe vuelve a quedar libre.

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
	for n in get_nodes_in_group("enemigos"):
		if n != enemigo:
			n.global_position = Vector2(9000, 420)
			n.set_physics_process(false)
	heroe.global_position = Vector2(600, 420)
	enemigo.global_position = Vector2(650, 420)
	heroe.get("movimiento").encarar(PI * 0.5)   # mirando al este
	await create_timer(0.3).timeout

	var combate: ControladorCombate = heroe.get("combate")
	var def: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_pesado")
	var ligero: DefinicionAtaque = heroe.definicion.ataque_por_id("ataque_ligero")
	_check(def != null, "el repertorio del héroe tiene ataque_pesado")
	if def == null:
		quit(1)
		return
	_check(def.clip != null and def.clip.resource_path.ends_with(
		"clips/artzai/standing_melee_combo_attack_ver_3_2.tres"),
		"el pesado usa standing_melee_combo_attack_ver_3_2.tres")
	_check(def.animacion == "standing_melee_combo_attack_ver_3_2",
		"el pesado usa el clip standing_melee_combo_attack_ver_3_2")
	_check(def.duracion_total() > ligero.duracion_total()
		and def.anticipacion_efectiva() > ligero.anticipacion_efectiva(),
		"el pesado es más lento que el ligero")
	_check(def.dano > ligero.dano, "el pesado hace más daño que el ligero")
	_check(not def.estela and not def.onda and def.efecto == null, "el pesado no tiene efectos")
	var prep := def.anticipacion_efectiva()

	var vida_antes := _vida_enemigo()
	Input.action_press("ataque_pesado")
	await physics_frame
	await physics_frame
	Input.action_release("ataque_pesado")
	await physics_frame
	_check(heroe.get("estados").accion == "attack" and combate.ataque_def == def,
		"un toque de círculo arranca el ataque pesado al soltar")
	var cuerpo = heroe.get("_cuerpo")
	_check(absf(float(cuerpo.impacto_actual()) - prep) < 0.02,
		"el contacto del clip cae al acabar la preparación (%.2f s)" % prep)
	await create_timer(prep * 0.7).timeout
	_check(is_equal_approx(_vida_enemigo(), vida_antes), "durante la preparación no hay daño")
	await create_timer(prep * 0.3 + def.activo_efectivo() + 0.03).timeout
	_check(is_equal_approx(vida_antes - _vida_enemigo(), def.dano),
		"el golpe entra una sola vez (%.1f de %.1f)" % [vida_antes - _vida_enemigo(), def.dano])
	await create_timer(def.recuperacion_efectiva() + 0.15).timeout
	_check(heroe.get("estados").accion == "",
		"al acabar la recuperación vuelve a estar libre (accion=%s)" % heroe.get("estados").accion)
	quit(1 if fallos > 0 else 0)


func _vida_enemigo() -> float:
	return float(enemigo.get("estadisticas").vida)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
