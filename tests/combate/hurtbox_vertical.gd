extends SceneTree
## Regresión isométrica: el ataque cubre el mismo radio de suelo en todas las
## direcciones. En pantalla la Y se ve achatada 2:1, así que la marca de hurtbox
## y la zona de ataque se dibujan como elipses y `Hitbox.alcanza` mide en el
## plano del suelo (no en píxeles de pantalla sin corregir ISO).

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/arena.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var heroe: Node = escena.get_node("Mundo/Artzai")
	var warrok: Node = escena.get_node("Mundo/Warrok")
	warrok.set("atacar", false)
	heroe.set_physics_process(false)
	warrok.set_physics_process(false)
	# Escalas de nodo distintas en la escena: las zonas deben crecer con ellas.
	heroe.scale = Vector2(2, 2)
	warrok.scale = Vector2(1.5, 1.5)

	# Factores de perspectiva distintos a propósito: Warrok arriba (más lejos)
	# y el héroe abajo (más cerca).
	heroe.animacion.factor_profundidad = 1.0
	heroe.animacion.factor_perspectiva = 1.0
	warrok.animacion.factor_profundidad = 0.9
	warrok.animacion.factor_perspectiva = 0.9

	var zona := DefinicionZona.new()
	zona.forma = DefinicionZona.Forma.CIRCULO
	zona.radio = 80.0
	warrok.global_position = Vector2(600, 360)
	heroe.global_position = warrok.global_position

	var r_hurt: float = float(heroe.hurtbox.zona.radio) \
		* float(heroe.factor_perspectiva) * Personaje.factor_escala_nodo(heroe)
	var r_ataque: float = zona.radio * float(warrok.factor_profundidad) \
		* Personaje.factor_escala_nodo(warrok)
	var limite_suelo := r_ataque + r_hurt
	var dir_suelo := Vector2(1, 0)
	var iso := ControladorMovimiento.ISO
	_check(is_equal_approx(Personaje.factor_escala_nodo(heroe), 2.0)
		and is_equal_approx(Personaje.factor_escala_nodo(warrok), 1.5),
		"las zonas usan el scale de la escena (héroe ×2, Warrok ×1.5)")

	# Mismo radio de suelo al este (horizontal) y al sur (vertical).
	heroe.global_position = warrok.global_position + Vector2(limite_suelo * 0.75, 0.0)
	_check(warrok.hitbox.alcanza(zona, heroe, dir_suelo),
		"alcanza al este a 0.75 del radio de suelo")
	heroe.global_position = warrok.global_position \
		+ Vector2(0.0, limite_suelo * 0.75 * iso)
	_check(warrok.hitbox.alcanza(zona, heroe, dir_suelo),
		"alcanza al sur a la misma distancia de suelo (0.75, en pantalla *ISO)")

	# El mismo desplazamiento de pantalla que al este, pero en vertical, es el
	# doble de suelo: ya no alcanza. Así el alcance no es un círculo de pantalla.
	heroe.global_position = warrok.global_position + Vector2(0.0, limite_suelo * 0.75)
	_check(not warrok.hitbox.alcanza(zona, heroe, dir_suelo),
		"en vertical el desplazamiento de pantalla sin ISO no alcanza")

	# Marca de hurtbox: elipse 2:1 con el radio de suelo real.
	var marca: Node2D = heroe.hurtbox.get_node_or_null("MarcaDebugHurtbox")
	_check(marca != null, "el héroe tiene marca debug de hurtbox")
	if marca != null:
		_check(is_equal_approx(float(marca.call("factor_dibujado")),
				float(heroe.factor_perspectiva) * 2.0),
			"la marca de hurtbox incluye el scale del nodo (%.2f)"
				% float(marca.call("factor_dibujado")))
		var puntos: PackedVector2Array = marca.call("_puntos_elipse",
			Vector2.ZERO, r_hurt, r_hurt * iso)
		var max_x := 0.0
		var max_y := 0.0
		for punto in puntos:
			max_x = maxf(max_x, absf(punto.x))
			max_y = maxf(max_y, absf(punto.y))
		_check(absf(max_x - r_hurt) < 0.01
			and absf(max_y - r_hurt * iso) < 0.01,
			"la marca de hurtbox es una elipse 2:1 (x=%.1f y=%.1f)"
				% [max_x, max_y])

	# Cambiar el Scale del personaje en la escena agranda hitbox y hurtbox en
	# la misma proporción, sin tocar ningún parámetro de la definición.
	heroe.scale = Vector2(4, 4)
	await physics_frame
	var r_hurt_doble: float = float(heroe.hurtbox.zona.radio) \
		* float(heroe.factor_perspectiva) * Personaje.factor_escala_nodo(heroe)
	_check(is_equal_approx(r_hurt_doble, r_hurt * 2.0),
		"al doblar el scale del héroe la hurtbox se duplica (%.1f -> %.1f)"
			% [r_hurt, r_hurt_doble])
	_check(is_equal_approx(float(marca.call("factor_dibujado")),
			float(heroe.factor_perspectiva) * 4.0),
		"la marca de hurtbox sigue el scale nuevo (%.2f)"
			% float(marca.call("factor_dibujado")))
	warrok.scale = Vector2(3, 3)
	await physics_frame
	var r_ataque_doble: float = zona.radio * float(warrok.factor_profundidad) \
		* Personaje.factor_escala_nodo(warrok)
	_check(is_equal_approx(r_ataque_doble, r_ataque * 2.0),
		"al doblar el scale de Warrok la hitbox se duplica (%.1f -> %.1f)"
			% [r_ataque, r_ataque_doble])
	heroe.global_position = warrok.global_position \
		+ Vector2(r_ataque_doble + r_hurt_doble + 5.0, 0.0)
	_check(not warrok.hitbox.alcanza(zona, heroe, dir_suelo),
		"fuera del radio ampliado no alcanza")
	heroe.global_position = warrok.global_position \
		+ Vector2(r_ataque_doble + r_hurt_doble * 0.75, 0.0)
	_check(warrok.hitbox.alcanza(zona, heroe, dir_suelo),
		"dentro del radio ampliado alcanza")

	print("hurtbox_vertical: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
