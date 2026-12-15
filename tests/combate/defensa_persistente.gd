extends SceneTree
## Defensa persistente (L1 mantenido):
##  - desde la guardia arrancan ataque, voltereta, poción, magia y parry;
##  - al terminar cada acción, si L1 sigue pulsado se vuelve a `block`;
##  - soltar L1 al final devuelve el control (levantarse si está parado).

var fallos := 0
var heroe: Node
var est: Node
var cuerpo: Node
var hechizos: Node


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	var enemigo: Node = EscenaPrueba.warrok_movil(escena)
	enemigo.set_physics_process(false)
	enemigo.set("sparring", false)
	enemigo.global_position = Vector2(2000, 420)
	heroe.global_position = Vector2(600, 420)
	est = heroe.get("estados")
	cuerpo = heroe.get("_cuerpo")
	hechizos = heroe.get("hechizos")
	await process_frame

	Input.action_press("bloquear")
	await create_timer(0.25).timeout
	_check(est.accion == "block", "L1 mantenido entra en guardia")

	# Ataque desde la guardia.
	await _pulsar("atacar")
	_check(est.accion == "attack", "desde la guardia arranca el ataque")
	_check(await _vuelve_a_guardia(), "tras el ataque vuelve a block con L1 pulsado")
	_check(cuerpo.get("_anim") == "block", "el clip vuelve a block")

	# Voltereta desde la guardia.
	await _pulsar("rodar")
	_check(est.accion == "roll", "desde la guardia arranca la voltereta")
	_check(await _vuelve_a_guardia(), "tras la voltereta vuelve a block")

	# Poción desde la guardia.
	await _pulsar("pocima")
	_check(est.accion == "pocima", "desde la guardia arranca la poción")
	_check(await _vuelve_a_guardia(3.2), "tras la poción vuelve a block")

	# Magia desde la guardia: se mantiene el rayo y al soltar vuelve a block.
	await _pulsar("rayo", false)
	_check(hechizos.activa == true, "desde la guardia arranca el rayo")
	Input.action_release("rayo")
	_check(await _vuelve_a_guardia(), "tras cancelar el rayo vuelve a block")

	# Parry desde la guardia (fallido: sin golpe enemigo) y vuelta a block.
	await _pulsar("parry")
	_check(est.accion == "parry", "desde la guardia arranca el parry")
	_check(await _vuelve_a_guardia(), "tras el parry vuelve a block")

	# Soltar L1: se sale de la guardia (parado -> levantarse).
	Input.action_release("bloquear")
	await create_timer(0.12).timeout
	_check(est.accion == "levantarse", "soltar L1 parado reproduce levantarse")
	await create_timer(0.9).timeout
	_check(est.accion == "", "levantarse termina y devuelve el control")

	print("defensa_persistente: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## Pulsa una acción una vez y deja pasar unos frames. `mantener` permite
## comprobar acciones que se mantienen (rayo) sin soltarlas todavía.
func _pulsar(accion: String, soltar := true) -> void:
	Input.action_press(accion)
	await create_timer(0.06).timeout
	if soltar:
		Input.action_release(accion)
	await create_timer(0.06).timeout


## Espera a que la acción vuelva a `block`; devuelve false si no ocurre.
func _vuelve_a_guardia(espera := 2.0) -> bool:
	var t := 0.0
	while t < espera:
		if est.accion == "block":
			return true
		await create_timer(0.02).timeout
		t += 0.02
	return est.accion == "block"


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
