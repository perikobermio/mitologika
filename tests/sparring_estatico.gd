extends SceneTree
## Sparring estático de la plaza con IA.
##
## `estatico` solo significa «sin desplazamiento»: el maniquí conserva la
## percepción, la memoria, los modos y la selección de ataques. IA pura: solo
## gira y ataca cuando ve al héroe; sin vista no persigue ni se orienta hacia su
## posición real. `atacar` sigue siendo el interruptor de maniquí.

var fallos := 0
var heroe: Node2D
var enemigo: Node2D
## Segundo sparring de la plaza: debe convivir con `Enemigo` sin compartir IA.
var warrok: Node2D
var cerebro: CerebroIA
var estados: MaquinaEstados
## Marcas de tiempo de cada ataque iniciado por el enemigo.
var ataques: Array[float] = []
var reloj := 0.0


func _initialize() -> void:
	var escena: Node = load("res://scenes/plaza.tscn").instantiate()
	root.add_child(escena)
	for i in 5:
		await process_frame
	heroe = escena.get_node("Mundo/Abade")
	enemigo = escena.get_node("Mundo/Enemigo")
	warrok = escena.get_node_or_null("Mundo/Warrok")
	cerebro = enemigo.get("cerebro")
	estados = enemigo.get("estados")
	heroe.set_physics_process(false)
	estados.accion_cambiada.connect(func(_anterior: String, nueva: String):
		if nueva == "attack":
			ataques.append(reloj))

	_check(enemigo.get("estatico"), "el enemigo es estático")
	_check(enemigo.get("atacar"), "el sparring de la plaza ataca cuando percibe")
	_check(cerebro != null and not cerebro.usando_legado(),
		"el estático con DefinicionIA ejecuta la IA, no el cerebro legado")

	_comprobar_dos_sparrings()

	await _probar_quieto_sin_vista()
	await _probar_combate_alcance_y_cooldown()
	await _probar_interruptor_atacar()
	await _probar_oido()
	await _probar_dano_y_revivir()

	print("sparring_estatico: ", "OK" if fallos == 0 else "%d FALLO(S)" % fallos)
	quit(1 if fallos > 0 else 0)


## La plaza tiene dos sparrings vivos: el maniquí de siempre y Warrok, en
## puntos distintos del mapa y con cerebros independientes. Se comprueba antes
## de mover nada: los tests siguientes solo manipulan `Enemigo`.
func _comprobar_dos_sparrings() -> void:
	_check(warrok != null, "la plaza coloca a Warrok junto al sparring")
	if warrok == null:
		return
	_check(warrok != enemigo, "son dos nodos distintos")
	_check(warrok.scene_file_path == "res://scenes/warrok.tscn",
		"Warrok es la escena reutilizable (%s)" % warrok.scene_file_path)
	_check(enemigo.global_position.distance_to(warrok.global_position) > 250.0,
		"los dos sparrings están lejos (%.0f px)"
		% enemigo.global_position.distance_to(warrok.global_position))
	_check(heroe.global_position.distance_to(warrok.global_position) > 200.0,
		"Warrok no se solapa con el héroe (%.0f px)"
		% heroe.global_position.distance_to(warrok.global_position))

	var enemigo_def: DefinicionPersonaje = enemigo.get("definicion")
	var warrok_def: DefinicionPersonaje = warrok.get("definicion")
	_check(enemigo_def != null and enemigo_def.nombre == "sparring",
		"el sparring de siempre conserva su ficha")
	_check(warrok_def != null and warrok_def.nombre == "warrok",
		"Warrok usa definiciones/warrok.tres")
	_check(enemigo_def != null and enemigo_def.ia != null,
		"el sparring de siempre declara DefinicionIA")
	_check(warrok_def != null and warrok_def.ia != null,
		"Warrok declara DefinicionIA")

	for n in [enemigo, warrok]:
		_check(bool(n.get("sparring")), "%s es sparring" % n.name)
		_check(bool(n.get("estatico")), "%s es estático" % n.name)
		_check(bool(n.get("atacar")), "%s ataca cuando percibe" % n.name)

	# Tamaño ×3: el cuerpo, los pies y la hurtbox crecen con la escala.
	_check(is_equal_approx(float(warrok.get("escala_heroe")), 3.0),
		"Warrok llega a la plaza a escala 3×")
	var pies := warrok.get_node_or_null("Pies") as CollisionShape2D
	_check(pies != null and pies.shape is CapsuleShape2D
		and float(pies.shape.height) >= 60.0,
		"los pies de Warrok cubren el tamaño ×3")
	if warrok_def != null and warrok_def.zona_cuerpo != null:
		var hurtbox: float = warrok_def.zona_cuerpo.radio \
			* float(warrok.get("factor_perspectiva"))
		_check(hurtbox >= 35.0,
			"la hurtbox efectiva crece con la escala (%.0f px)" % hurtbox)

	var warrok_cerebro: CerebroIA = warrok.get("cerebro")
	_check(warrok_cerebro != null and not warrok_cerebro.usando_legado(),
		"Warrok ejecuta la IA con DefinicionIA")
	_check(warrok_cerebro != null and warrok_cerebro != cerebro,
		"cada sparring tiene su propio CerebroIA")
	if warrok_cerebro == null:
		return
	_check(warrok_cerebro.percepcion != cerebro.percepcion
		and warrok_cerebro.memoria != cerebro.memoria
		and warrok_cerebro.modos != cerebro.modos,
		"percepción, memoria y modos no se comparten")
	_check(warrok_cerebro.definicion != cerebro.definicion,
		"cada cerebro lee su propia ficha de IA")


## Sin ver ni oír al héroe: PATRULLA, quieto y sin girarse automáticamente.
func _probar_quieto_sin_vista() -> void:
	_preparar_limpio()
	# El héroe está detrás (sur) y fuera de la burbuja cercana.
	heroe.global_position = enemigo.global_position + Vector2(0, 300)
	await physics_frame
	var inicio := enemigo.global_position
	var mira: float = enemigo.movimiento.mira
	ataques.clear()

	await _esperar(2.0)

	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"sin verlo sigue en PATRULLA (modo=%s)" % cerebro.modos.modo)
	_check(not cerebro.percepcion.visto, "no lo ve a la espalda")
	_check(enemigo.global_position.distance_to(inicio) < 0.5,
		"no se desplaza")
	_check(absf(wrapf(enemigo.movimiento.mira - mira, -PI, PI)) < 0.01,
		"no se gira automáticamente hacia el héroe")
	_check(ataques.is_empty(), "no ataca fuera de la vista (ataques=%s)" % [ataques])


## Con el héroe delante: COMBATE, encara y ataca solo dentro de
## `distancia_ataque` y respetando `cooldown_ataque`.
func _probar_combate_alcance_y_cooldown() -> void:
	_preparar_limpio()
	heroe.global_position = _punto(0.0, 170.0)
	await physics_frame
	var inicio := enemigo.global_position
	ataques.clear()

	# 170 px: dentro de la visión (420) pero fuera del ataque (110).
	await _esperar(1.2)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"al verlo entra en COMBATE (modo=%s)" % cerebro.modos.modo)
	_check(ataques.is_empty(), "a 170 px no ataca (alcance 110)")
	_check(_mira_al_heroe(), "lo encara aunque esté fuera de alcance")
	_check(enemigo.global_position.distance_to(inicio) < 0.5,
		"en COMBATE tampoco se desplaza")

	# 100 px: dentro del alcance; el primer golpe no tiene cooldown previo.
	heroe.global_position = _punto(0.0, 100.0)
	await physics_frame
	await _esperar(0.8)
	_check(not ataques.is_empty(), "dentro de distancia_ataque ataca")
	if ataques.is_empty():
		return

	# El ataque dura ~0,6 s y el cooldown son 2,6 s: no debe repetir aún.
	var n := ataques.size()
	await _esperar(1.0)
	_check(ataques.size() == n,
		"respeta el cooldown (ataques en 1 s: %d)" % (ataques.size() - n))

	await _esperar(2.2)
	_check(ataques.size() > n, "pasado el cooldown vuelve a atacar")


## `atacar = false`: el cerebro sigue percibiendo y girando, pero no golpea.
func _probar_interruptor_atacar() -> void:
	_preparar_limpio()
	enemigo.set("atacar", false)
	heroe.global_position = _punto(0.0, 100.0)
	await physics_frame
	ataques.clear()

	await _esperar(1.2)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"con atacar=false sigue entrando en COMBATE al verlo")
	_check(_mira_al_heroe(), "con atacar=false sí se gira al verlo")
	_check(ataques.is_empty(), "con atacar=false no ataca (ataques=%s)" % [ataques])
	enemigo.set("atacar", true)


## Oído aislado: un ruido lleva a SOSPECHA/INVESTIGAR y mira al estímulo sin
## desplazarse; nunca confirma COMBATE por sí solo.
func _probar_oido() -> void:
	_preparar_limpio()
	# Vista desactivada para aislar el oído; el héroe está detrás.
	var d := DefinicionPercepcion.new()
	d.vision_rango = 0.0
	d.vision_rango_cercano = 0.0
	d.vision_intervalo = 0.0
	d.oido_intervalo = 0.0
	d.velocidad_subida = 0.0
	d.velocidad_bajada = 1.0
	d.reaccion_retardo = 0.0
	cerebro.percepcion.definicion = d
	cerebro.memoria.definicion = d
	heroe.global_position = _punto(180.0, 200.0)
	heroe.movimiento.velocidad = Vector2(200, 0)   # correr, dentro del oído
	await physics_frame
	var inicio := enemigo.global_position

	await _esperar(0.5)

	_check(cerebro.modos.modo in [MaquinaModosIA.SOSPECHA, MaquinaModosIA.INVESTIGAR],
		"el oído lo pone en SOSPECHA/INVESTIGAR (modo=%s)" % cerebro.modos.modo)
	_check(cerebro.modos.modo != MaquinaModosIA.COMBATE,
		"el oído no confirma COMBATE por sí solo")
	_check(cerebro.memoria.ultima_pos.distance_to(heroe.global_position) < 1.0,
		"investiga la posición del estímulo")
	_check(_mira_al_heroe(), "mira al estímulo sin desplazarse")
	_check(enemigo.global_position.distance_to(inicio) < 0.5,
		"el oído no lo desplaza")
	heroe.movimiento.velocidad = Vector2.ZERO


## El daño alimenta al cerebro también en el estático, pero la IA pura no lo
## gira hacia un atacante que no ve. Al morir revive y vuelve a percibir.
func _probar_dano_y_revivir() -> void:
	_preparar_limpio()
	heroe.global_position = _punto(180.0, 300.0)   # a la espalda
	await physics_frame
	var mira: float = enemigo.movimiento.mira

	enemigo.call("recibir_golpe", 5.0, heroe)
	_check(cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"recibir daño lo mete en COMBATE")
	_check(cerebro.memoria.objetivo == heroe,
		"recibir daño fija al atacante como objetivo")

	await _esperar(1.0)
	_check(absf(wrapf(enemigo.movimiento.mira - mira, -PI, PI)) < 0.01,
		"sin ver al atacante no se gira hacia él")
	_check(ataques.is_empty(), "sin verlo no ataca aunque esté en COMBATE")

	# Muerte y revivir de sparring.
	enemigo.call("recibir_golpe", 999.0, heroe)
	await create_timer(1.8).timeout
	_check(is_instance_valid(enemigo) and float(enemigo.get("vida")) > 0.0,
		"el sparring revive")
	_check(not estados.muerto and not enemigo.get("_muerto_enemigo"),
		"el sparring revive libre")
	_check(cerebro != null and not cerebro.usando_legado(),
		"al revivir conserva la IA")
	_check(cerebro.modos.modo == MaquinaModosIA.PATRULLA,
		"al revivir reinicia el modo (modo=%s)" % cerebro.modos.modo)

	# Con el héroe delante vuelve a percibir; el cooldown de revivir puede
	# retrasar el golpe, pero la vista debe recuperarse.
	heroe.global_position = _punto(0.0, 100.0)
	await physics_frame
	await _esperar(1.2)
	_check(cerebro.percepcion.visto or cerebro.modos.modo == MaquinaModosIA.COMBATE,
		"tras revivir vuelve a percibir al héroe")


func _preparar_limpio() -> void:
	enemigo.global_position = Vector2(3000, 3000)
	enemigo.movimiento.encarar(0.0)
	enemigo.set("_cooldown", 0.0)
	enemigo.set("atacar", true)
	estados.forzar("")
	enemigo.get("combate").reiniciar()
	cerebro.configurar(enemigo)
	heroe.estados.muerto = false
	heroe.estados.forzar("")
	heroe.hechizos.activa = false
	heroe.movimiento.velocidad = Vector2.ZERO
	ataques.clear()


## Punto de pantalla a `dist` px y ángulo de suelo `ang_deg` desde el enemigo.
func _punto(ang_deg: float, dist: float) -> Vector2:
	var dir_suelo := ControladorMovimiento.vector_de(deg_to_rad(ang_deg))
	var dir_pantalla := ControladorMovimiento.suelo_a_pantalla(dir_suelo).normalized()
	return enemigo.global_position + dir_pantalla * dist


func _mira_al_heroe() -> bool:
	var hacia: float = enemigo.movimiento.angulo_hacia(heroe.global_position)
	return absf(wrapf(enemigo.movimiento.mira - hacia, -PI, PI)) < 0.1


func _esperar(segundos: float) -> void:
	var t := 0.0
	while t < segundos:
		await physics_frame
		var d := 1.0 / float(Engine.physics_ticks_per_second)
		t += d
		reloj += d


func _check(condicion: bool, mensaje: String) -> void:
	if condicion:
		print("  OK: ", mensaje)
	else:
		fallos += 1
		print("  FALLO: ", mensaje)
