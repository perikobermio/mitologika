extends SceneTree
## Fase 1.1 (movimiento relativo a cámara): comprueba que la entrada de
## pantalla se convierte al suelo de forma coherente en un solo sitio.
##  - Arriba en el stick sube en pantalla; derecha va a la derecha.
##  - La diagonal sigue la diagonal isométrica 2:1.
##  - Mirar hacia un punto, proyectado de nuevo, apunta exactamente a él.
##  - Con velocidad uniforme en suelo, la vertical en pantalla va a la mitad.

func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var mov: ControladorMovimiento = heroe.get("movimiento")
	var v := 100.0

	# Modo del héroe: velocidad uniforme sobre el suelo. La vertical en
	# pantalla va a la mitad por la proyección isométrica.
	mov.velocidad_uniforme_suelo = true
	var arriba := mov.velocidad_suelo(Vector2.UP, v)
	var derecha := mov.velocidad_suelo(Vector2.RIGHT, v)
	var diagonal := mov.velocidad_suelo(Vector2(1, -1), v)
	print("arriba=", arriba.snappedf(0.01), " (esperado (0, -50))")
	print("derecha=", derecha.snappedf(0.01), " (esperado (100, 0))")
	print("diagonal pendiente=", snappedf(diagonal.y / diagonal.x, 0.01), " (esperado -0.5)")

	# Mirar a un punto en diagonal de pantalla: la mirada proyectada debe
	# apuntar justo a él, no a una dirección más plana o más empinada.
	heroe.global_position = Vector2(600, 400)
	var destino := Vector2(700, 300)
	mov.mirar_hacia(destino)
	mov.girar(1.0)   # mirar_hacia fija la mirada deseada; girar la aplica
	var vista := ControladorMovimiento.direccion_pantalla(mov.mira).normalized()
	var real: Vector2 = (destino - heroe.global_position).normalized()
	print("mirar_hacia desvio=", snappedf(vista.angle_to(real), 0.001), " (esperado 0)")

	# Ida y vuelta pantalla <-> suelo.
	var p := Vector2(37, -21)
	var ida := ControladorMovimiento.suelo_a_pantalla(ControladorMovimiento.pantalla_a_suelo(p))
	print("ida_vuelta=", ida.is_equal_approx(p), " (esperado true)")

	# Modo alternativo: velocidad uniforme en pantalla (la vertical completa).
	# El componente lo conserva por si una escena prefiere esa sensación.
	mov.velocidad_uniforme_suelo = false
	var arriba_p := mov.velocidad_suelo(Vector2.UP, v)
	var derecha_p := mov.velocidad_suelo(Vector2.RIGHT, v)
	print("pantalla arriba=", arriba_p.snappedf(0.01), " derecha=", derecha_p.snappedf(0.01),
		" (esperado (0, -100) y (100, 0))")
	mov.velocidad_uniforme_suelo = true
	quit()
