extends SceneTree
## Fase IA 8.1: reloj único de salida de COMBATE.
## Sin ver al héroe se sale de COMBATE cuando la memoria pierde el objetivo o
## la confianza, no cuando baja la consciencia. Un ruido nuevo mientras combate
## hace investigar ese ruido en vez de mantener el modo indefinidamente.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
var cerebro: CerebroIA


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Artzai")
	enemigo = EscenaPrueba.warrok_movil(escena)
	heroe.set_physics_process(false)
	enemigo.set_physics_process(false)
	cerebro = enemigo.get("cerebro")

	await _probar_confianza()
	await _probar_oido()
	_finalizar()


## Sin ruido: la consciencia puede seguir alta, pero sin confianza se investiga.
func _probar_confianza() -> void:
	_preparar(999.0)
	_colocar_heroe(0.0, 150.0)
	for i in 20:
		cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"ve al héroe y entra en COMBATE")
	_colocar_heroe(180.0, 300.0)
	cerebro.percepcion.consciencia = 1.0
	cerebro.memoria.confianza = 0.0
	cerebro.actualizar(0.05)
	_check(cerebro.modos.modo == MaquinaModosIA.INVESTIGAR,
		"sin confianza sale de COMBATE aunque la consciencia sea plena")
	_check(cerebro.memoria.objetivo != null,
		"la memoria conserva la referencia para poder investigar")


## Con un ruido nuevo: el oído no mantiene COMBATE; se investiga el sonido.
func _probar_oido() -> void:
	_preparar(0.0)
	_colocar_heroe(0.0, 150.0)
	for i in 20:
		cerebro.actualizar(0.2)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"vuelve a ver al héroe y entra en COMBATE")
	_colocar_heroe(180.0, 300.0)
	heroe.movimiento.velocidad = Vector2(200, 0)   # corriendo, dentro del oído
	cerebro.actualizar(0.05)
	_check(cerebro.modos.modo == MaquinaModosIA.INVESTIGAR,
		"un ruido nuevo saca de COMBATE a INVESTIGAR")
	_check(cerebro.memoria.ultima_pos.distance_to(heroe.global_position) < 1.0,
		"investiga la posición del ruido")
	var se_quedo_en_combate := false
	for i in 20:
		cerebro.actualizar(0.1)
		if cerebro.modos.modo == MaquinaModosIA.COMBATE:
			se_quedo_en_combate = true
	_check(not se_quedo_en_combate,
		"sin verlo, el oído no mantiene COMBATE indefinidamente")


func _preparar(oido_intervalo: float) -> void:
	cerebro.configurar(enemigo)
	var d := DefinicionPercepcion.new()
	d.vision_intervalo = 0.0
	d.oido_intervalo = oido_intervalo
	d.velocidad_subida = 5.0
	d.velocidad_bajada = 0.5
	d.perdida_gracia = 0.8
	d.sospecha_umbral = 0.3
	d.alerta_umbral = 1.0
	d.reaccion_retardo = 0.0
	d.memoria_segundos = 12.0
	d.olvido_segundos = 8.0
	cerebro.percepcion.definicion = d
	cerebro.memoria.definicion = d
	enemigo.global_position = Vector2(3000, 3000)
	enemigo.movimiento.encarar(0.0)
	enemigo.estados.forzar("")
	heroe.estados.muerto = false
	heroe.estados.forzar("")
	heroe.hechizos.activa = false
	heroe.movimiento.velocidad = Vector2.ZERO


func _colocar_heroe(ang_deg: float, dist: float) -> void:
	var dir_suelo := ControladorMovimiento.vector_de(deg_to_rad(ang_deg))
	var dir_pantalla := ControladorMovimiento.suelo_a_pantalla(dir_suelo).normalized()
	heroe.global_position = enemigo.global_position + dir_pantalla * dist


func _finalizar() -> void:
	print("ia_combate_reloj: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
