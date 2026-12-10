class_name ControladorCombate
extends ComponentePersonaje
## CombatController del roadmap: ataques, combos y daño.
##
## Ejecuta el combo descrito por la DefinicionPersonaje (DefinicionAtaque por
## golpe): fases del golpe, impacto único por ataque (a través de la Hitbox),
## encadenado del siguiente golpe, onda expansiva y recuperación obligatoria
## tras el último golpe. No lee la entrada: el controlador de la raíz le dice
## cuándo atacar y si quiere encadenar (`_quiere_encadenar_ataque`).

const ONDA := preload("res://scripts/onda.gd")
const DERRAPE := preload("res://scripts/derrape.gd")

## Golpe del combo en curso (1..n; 0 = ninguno) y su definición.
var ataque_actual := 0
var ataque_def: DefinicionAtaque
var t_ataque := 0.0
## El golpe en curso ya repartió su daño (evita impactos duplicados).
var golpe_dado := false
## Se pidió el siguiente golpe del combo durante el actual.
var cola_ataque := false
## El impacto lo avisa el cuerpo 3D (fases sincronizadas) y no el retardo.
var impacto_sincronizado := false
## Recuperación obligatoria en curso.
var t_recuperacion := 0.0
var recuperacion := 0.0
## Ataque pedido durante la voltereta: se ejecuta al terminar de rodar.
var ataque_tras_rodar := false
## El ataque actual es el encadenado tras la voltereta: mantiene su dirección
## y no deja mover al personaje.
var ataque_rodar_activo := false


## Total de golpes del combo configurado.
func total_combo() -> int:
	var d: DefinicionPersonaje = personaje.definicion
	if d and d.total_combo() > 0:
		return d.total_combo()
	return 3


## Definición de ataque 1..n, con respaldo si el personaje no trae recurso.
func ataque_por_indice(indice: int) -> DefinicionAtaque:
	var p = personaje
	if p.definicion:
		var d: DefinicionAtaque = p.definicion.ataque(indice)
		if d:
			return d
	var z := DefinicionZona.new()
	z.forma = DefinicionZona.Forma.CONO
	z.radio = p.alcance_golpe
	z.angulo = acos(-0.15)
	var f := DefinicionAtaque.new()
	f.id = "attack" if indice <= 1 else "attack%d" % indice
	f.animacion = f.id
	f.dano = p.danio_golpe
	f.zona = z
	f.retardo = p.retardo_golpe
	f.recuperacion = p.recuperacion_tras_combo if indice >= total_combo() else 0.0
	return f


## ¿Hay un golpe del combo en curso?
func en_combo() -> bool:
	return ataque_actual > 0 and ataque_def != null


## Arranca el golpe 1..n del combo. La acción sigue siendo "attack".
## `forzar_reposo` deja la fase de reposo aunque el golpe no la tenga por
## defecto. `animacion` permite usar otra animación del modelo (la estocada
## tras la voltereta) manteniendo daño y zona del golpe.
func empezar_ataque(indice: int, forzar_reposo := false, animacion := "") -> void:
	var p = personaje
	var def := ataque_por_indice(indice)
	if def == null:
		return
	if not p.animacion.puede(def.animacion):
		def = ataque_por_indice(1)
		indice = 1
	# El siguiente golpe del combo sigue en "attack" (permitido); desde otra
	# acción, la máquina de estados decide.
	if not p.estados.cambiar("attack"):
		return
	ataque_actual = indice
	ataque_def = def
	t_ataque = 0.0
	golpe_dado = false
	var cuerpo: Node = p.animacion.cuerpo
	if cuerpo:
		cuerpo.reposo_forzado = def.animacion if forzar_reposo else ""
		cuerpo.animacion_forzada = animacion
	p.animacion.poner(def.animacion)


## Regla de orientación durante el ataque: el primer golpe, que deja andar,
## gira con el movimiento; los siguientes solo siguen al objetivo fijado; el
## ataque tras la voltereta conserva la dirección de la rodada.
func orientacion() -> ControladorMovimiento.Orientacion:
	if ataque_rodar_activo:
		return ControladorMovimiento.Orientacion.QUIETA
	if personaje._permite_movimiento_ataque(ataque_actual):
		return ControladorMovimiento.Orientacion.LIBRE
	return ControladorMovimiento.Orientacion.OBJETIVO


## Pulsaciones extra durante un ataque: se encola el siguiente golpe.
func encolar_si_se_pide() -> void:
	var p = personaje
	if p.estados.accion == "attack" and ataque_actual < total_combo() and p._quiere_encadenar_ataque():
		cola_ataque = true


## Frame de la acción "attack": impacto por retardo (si no lo sincroniza el
## cuerpo 3D) y, en el primer golpe, movimiento libre.
func seguir_ataque() -> void:
	var p = personaje
	t_ataque += p.get_physics_process_delta_time()
	var retardo: float = ataque_def.retardo if ataque_def else p.retardo_golpe
	if not impacto_sincronizado and not golpe_dado and t_ataque >= retardo:
		p._al_golpear()
	# El primer golpe no frena al héroe: se puede atacar caminando.
	if p.estados.permite_mover():
		p.movimiento.andar_comprometido(p._leer_movimiento(), p.walk_speed)


## Frame de la recuperación obligatoria: al acabar, vuelve a neutral.
func seguir_recuperacion() -> void:
	var p = personaje
	t_recuperacion += p.get_physics_process_delta_time()
	if t_recuperacion >= recuperacion:
		p.estados.accion = ""
		t_recuperacion = 0.0
		p.animacion.poner("idle")


## El ataque impacta: reparte daño, onda y efecto visual una sola vez.
func al_golpear() -> void:
	if golpe_dado:
		return
	golpe_dado = true
	golpear()
	if ataque_def:
		if ataque_def.onda:
			onda_expansiva(ataque_def)
		if ataque_def.efecto:
			var e := ataque_def.efecto.instantiate()
			personaje.add_child(e)
			if e.has_method("ejecutar"):
				e.call("ejecutar", personaje, ataque_def)


## Reparte el ataque actual a los objetivos a través de la Hitbox.
func golpear() -> void:
	var p = personaje
	var def := ataque_def
	if def == null:
		return
	var zona := def.zona
	if zona == null:
		zona = DefinicionZona.new()
		zona.forma = DefinicionZona.Forma.CONO
		zona.radio = p.alcance_golpe
		zona.angulo = acos(-0.15)
	# La zona se mide en pantalla: se orienta hacia donde se ve que mira.
	var dir := ControladorMovimiento.direccion_pantalla(p.movimiento.mira).normalized()
	p.hitbox.golpear(def, zona, dir)


## Onda expansiva configurada en el ataque.
func onda_expansiva(def: DefinicionAtaque) -> void:
	var base: float = def.zona.radio if def.zona else personaje.alcance_golpe
	crear_onda(base * def.onda_radio_mult, def.onda_dano, def.onda_duracion)
	personaje._al_onda()


## Anillo de aire a ras de suelo, con el epicentro en los pies.
func crear_onda(radio: float, danio: float, duracion: float) -> void:
	var padre: Node = personaje.get_parent()
	if padre == null:
		return
	var onda: Node2D = ONDA.new()
	onda.set("radio", radio)
	onda.set("danio", danio)
	onda.set("duracion", duracion)
	onda.position = personaje.position
	padre.add_child(onda)
	padre.move_child(onda, 0)


## El cuerpo 3D avisa del final de la fase de golpe: encadena si hay cola.
func fin_golpe() -> void:
	if personaje.estados.accion != "attack":
		return
	if cola_ataque and ataque_actual < total_combo():
		cola_ataque = false
		empezar_ataque(ataque_actual + 1)


## Termina la animación de un golpe: recuperación, siguiente golpe o neutral.
func terminar_golpe() -> void:
	var p = personaje
	var rec := ataque_def.recuperacion
	if ataque_actual >= total_combo() and total_combo() > 1:
		rec = p.recuperacion_tras_combo
	if rec > 0.0:
		recuperacion = rec
		p.estados.accion = "recuperacion"
		t_recuperacion = 0.0
		cola_ataque = false
		ataque_actual = 0
		return
	if cola_ataque and ataque_actual < total_combo():
		cola_ataque = false
		empezar_ataque(ataque_actual + 1)
		return
	p.estados.accion = ""
	cola_ataque = false
	ataque_actual = 0


## Cancela el ataque en curso al recibir un impacto y deja la reacción de daño.
func interrumpir() -> void:
	var p = personaje
	var estaba: String = p.estados.accion
	reiniciar()
	if estaba == "attack" or estaba == "recuperacion":
		if p.animacion.puede("hurt"):
			p.estados.accion = "hurt"
			p.animacion.poner("hurt")
		else:
			p.estados.accion = ""
			p.animacion.poner("idle")


## Al acabar una voltereta con ataque pedido: estocada en la misma dirección de
## la rodada, con fase de reposo y marca de derrape en el suelo.
func atacar_tras_rodar() -> void:
	ataque_tras_rodar = false
	ataque_rodar_activo = true
	personaje.estados.accion = ""
	cola_ataque = false
	_dejar_derrape()
	empezar_ataque(1, true, "estocada")


## Deja la marca de derrape en el suelo, justo detrás de la estocada.
func _dejar_derrape() -> void:
	var dir := ControladorMovimiento.direccion_pantalla(personaje.movimiento.mira).normalized()
	var d: Node2D = DERRAPE.new()
	personaje.add_child(d)
	d.position = Vector2(0, -2)
	d.rotation = dir.angle()


## Olvida el golpe en curso y todos sus temporizadores (aturdimiento, muerte,
## revivir o interrupción). No cambia el estado ni la animación.
func reiniciar() -> void:
	ataque_actual = 0
	ataque_def = null
	t_ataque = 0.0
	golpe_dado = false
	cola_ataque = false
	t_recuperacion = 0.0
	recuperacion = 0.0
	ataque_tras_rodar = false
	ataque_rodar_activo = false
	var cuerpo = personaje.animacion.cuerpo
	if cuerpo:
		cuerpo.reposo_forzado = ""
		cuerpo.animacion_forzada = ""
