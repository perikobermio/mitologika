extends SceneTree
## Recarga en vivo del panel: el recurso que ya usa un personaje se actualiza
## sin recrear la escena. Se prueba con la ficha de Warrok (personaje) y su IA.

var fallos := 0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await physics_frame
	var enemigo: Node = load("res://scenes/artzai.tscn").instantiate()
	enemigo.set_script(load("res://scripts/enemigo.gd"))
	enemigo.set("definicion", load("res://definiciones/warrok.tres"))
	enemigo.set("sparring", false)
	enemigo.set("estatico", false)
	enemigo.set("atacar", false)
	enemigo.global_position = Vector2(360, 500)
	escena.get_node("Mundo").add_child(enemigo)
	for i in 5:
		await physics_frame
	_check(enemigo.is_in_group("personajes"), "el personaje está en el grupo personajes")
	var dano_original: float = enemigo.definicion.ataque(1).dano
	var ataque_original: float = enemigo.distancia_ataque

	var ruta_personaje := "res://definiciones/warrok.tres"
	var texto_personaje := FileAccess.get_file_as_string(ruta_personaje)
	var modificado := texto_personaje.replace("dano = 16.0", "dano = 99.0")
	FileAccess.open(ruta_personaje, FileAccess.WRITE).store_string(modificado)
	_check(RecargaEnVivo.aplicar(self, ruta_personaje), "recarga el personaje Warrok")
	_check(is_equal_approx(enemigo.definicion.ataque(1).dano, 99.0),
		"el daño del ataque cambia en vivo (%.1f)" % enemigo.definicion.ataque(1).dano)
	_check(enemigo.animacion.cuerpo != null and enemigo.animacion.puede("walk"),
		"el cuerpo sigue montado y reconoce walk")
	FileAccess.open(ruta_personaje, FileAccess.WRITE).store_string(texto_personaje)
	RecargaEnVivo.aplicar(self, ruta_personaje)
	_check(is_equal_approx(enemigo.definicion.ataque(1).dano, dano_original),
		"al restaurar vuelve el daño original")

	var ruta_ia := "res://definiciones/ia/warrok.tres"
	var texto_ia := FileAccess.get_file_as_string(ruta_ia)
	var modificado_ia := texto_ia.replace("distancia_ataque = 120.0", "distancia_ataque = 130.0")
	FileAccess.open(ruta_ia, FileAccess.WRITE).store_string(modificado_ia)
	_check(RecargaEnVivo.aplicar(self, ruta_ia), "recarga la ficha de IA Warrok")
	_check(is_equal_approx(enemigo.distancia_ataque, 130.0),
		"la distancia de ataque cambia en vivo (%.0f)" % enemigo.distancia_ataque)
	FileAccess.open(ruta_ia, FileAccess.WRITE).store_string(texto_ia)
	RecargaEnVivo.aplicar(self, ruta_ia)
	_check(is_equal_approx(enemigo.distancia_ataque, ataque_original),
		"al restaurar vuelve la distancia original")

	print("panel_vivo: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
