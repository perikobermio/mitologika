class_name ControladorDefensa
extends ComponentePersonaje
## DefenseController del roadmap: bloqueo, bloqueo perfecto/parry y esquiva.
##
## - Bloqueo: mientras se mantiene reduce el daño, deja andar despacio y el
##   golpe recibido empuja hacia atrás. La pulsación que entra en guardia abre
##   además la ventana de **bloqueo perfecto** con el mismo botón.
## - Bloqueo perfecto: si el golpe llega dentro de la ventana del ataque, se
##   anula, aturde al atacante y no cobra stamina. Solo cuenta la pulsación
##   inicial: mantener la guardia no renueva la ventana y soltarla y volver a
##   pulsarla demasiado pronto choca con `bloqueo_perfecto_rearme`. Fuera de la
##   ventana el bloqueo es normal (80 % menos daño, stamina y retroceso).
## - Parry: se conserva la acción separada heredada (`empezar_parry`) para
##   tests, IA y add-ons; el héroe ya no la necesita para el bloqueo perfecto.
## - Esquiva: voltereta en la dirección elegida, con invulnerabilidad.
##
## Los tiempos y fuerzas se configuran en la raíz del personaje (grupo Defensa).

## Tiempo transcurrido de la acción de parry heredada.
var t_parry := 0.0
## Tiempo desde que se pulsó el bloqueo actual (ventana de bloqueo perfecto).
var t_bloqueo := 0.0
## Tiempo restante de la reacción al golpe bloqueado (`block_react`).
var t_reaccion := 0.0
## ¿La pulsación actual de bloqueo aún puede dar bloqueo perfecto?
var _perfecto_disponible := false
## Tiempo de rearme que queda tras soltar la guardia para admitir otra ventana
## perfecta (anti-spam de pulsaciones).
var _rearme_perfecto := 0.0


## Avanza los relojes propios del controlador. La llama el personaje cada
## frame de física aunque no esté bloqueando.
func actualizar(delta: float) -> void:
	_rearme_perfecto = maxf(_rearme_perfecto - maxf(delta, 0.0), 0.0)


# ---------------------------------------------------------------- Bloqueo ----

## Al empezar la acción "block": pose con el arma en alto y cuerpo agachado.
## `fresco` es true solo si viene de una pulsación nueva del botón: abre la
## ventana de bloqueo perfecto (si el rearme ya expiró). Retomar la guardia con
## el botón aún mantenido entra en bloqueo normal sin ventana perfecta.
func empezar_bloqueo(fresco := true) -> void:
	var p = personaje
	t_reaccion = 0.0
	t_bloqueo = 0.0
	_perfecto_disponible = p._usa_bloqueo_perfecto() and fresco \
		and _rearme_perfecto <= 0.0
	if p.animacion.cuerpo:
		p.animacion.retener(p.pose_bloqueo)
		p.animacion.agachar(true)


## ¿Está disponible la ventana de bloqueo perfecto en la guardia actual?
func perfecto_disponible() -> bool:
	return _perfecto_disponible


## Clip de guardia para una entrada de movimiento concreta. Devuelve `block`
## sin entrada, el paso lateral correspondiente (`defense_walk_left/right`), el
## paso atrás (`defense_walk_back`) cuando la entrada va contra la mirada y
## `defense_walk` para delante. Son clips compuestos: torso y hacha en la pose
## de guardia y piernas del paso de andar/strafe, así que miran ya en la
## dirección de la mirada y se usan también con objetivo fijado.
func clip_bloqueo(input: Vector2) -> String:
	var p = personaje
	if input.length() <= 0.1:
		return "block"
	var clip := "defense_walk"
	# Con objetivo fijado el cuerpo mira al enemigo, así que la entrada se mide
	# respecto a la mirada.
	var rel := wrapf(ControladorMovimiento.angulo_de(input) - p.movimiento.mira, -PI, PI)
	if absf(rel) > 2.356:
		if p.animacion.puede("defense_walk_back"):
			clip = "defense_walk_back"
	elif rel > 0.785:
		if p.animacion.puede("defense_walk_right"):
			clip = "defense_walk_right"
	elif rel < -0.785:
		if p.animacion.puede("defense_walk_left"):
			clip = "defense_walk_left"
	return clip if p.animacion.puede(clip) else "block"


## Solo se está cubierto mientras se mantiene el botón. Al soltarlo se sale al
## instante, sin esperar a que acabe la animación.
func seguir_bloqueo() -> void:
	var p = personaje
	if not p._mantiene_bloqueo():
		salir_bloqueo()
		return
	t_bloqueo += p.get_physics_process_delta_time()
	var input: Vector2 = p._leer_movimiento()
	# Correr cancela la guardia: el héroe baja el arma y queda expuesto. Si solo
	# se pulsa correr sin dirección no se sale; la guardia sigue siendo postura.
	if p._quiere_correr() and input.length() > 0.1:
		salir_bloqueo()
		return
	# Desde el bloqueo se puede pasar directamente al parry.
	if p._quiere_parry() and puede_parry():
		empezar_parry()
		return
	# Reacción al golpe bloqueado: se deja acabar sin mover ni cambiar de clip.
	if t_reaccion > 0.0:
		t_reaccion = maxf(t_reaccion - p.get_physics_process_delta_time(), 0.0)
		if t_reaccion > 0.0:
			return
	var clip := clip_bloqueo(input)
	if clip != "block":
		p.animacion.poner(clip)
	else:
		p.animacion.poner("block")
		p.animacion.retener(p.pose_bloqueo)
	p.movimiento.andar_comprometido(input, p.walk_speed * p.multiplicador_bloqueo)


## Sale del bloqueo al soltar el botón. Si el héroe sigue agachado (toggle
## cuadrado/Ctrl), vuelve directamente a la locomoción agachada sin pasar por
## `levantarse`: la postura de guardia ya era agachada. Si está de pie y parado,
## pasa por `levantarse` antes de volver a idle para no cortar la transición de
## cuclillas a de pie; las interrupciones por daño o muerte siguen entrando
## desde este estado.
##
## `levantarse` es una acción comprometida: solo se reproduce si el héroe está
## parado. Si sale andando (o corriendo) se devuelve el control en el acto para
## que la locomoción no espere a la animación de incorporarse.
func salir_bloqueo() -> void:
	var p = personaje
	t_reaccion = 0.0
	t_bloqueo = 0.0
	_perfecto_disponible = false
	_rearme_perfecto = maxf(_rearme_perfecto, p.bloqueo_perfecto_rearme)
	p.animacion.agachar(false)
	var en_movimiento := _esta_moviendose()
	# La IA sale de la guardia de forma directa: su `block` es un clip de estar
	# en pie y `levantarse` es una incorporación desde el suelo. El héroe
	# conserva la transición para no cortar la salida de cuclillas.
	if not p._salida_bloqueo_directa() and not p.agachado and not en_movimiento \
			and p.animacion.puede("levantarse") and p.estados.cambiar("levantarse"):
		p.animacion.poner("levantarse")
		return
	p.estados.accion = ""
	if not en_movimiento:
		p.animacion.poner("idle")


## ¿El personaje se está desplazando al soltar la guardia? Cuenta la entrada
## actual y la inercia del paso agachado. El umbral es una fracción del walk
## para no confundir el frenado final con movimiento.
func _esta_moviendose() -> bool:
	var p = personaje
	if p._leer_movimiento().length() > 0.1:
		return true
	return p.movimiento.velocidad.length() > p.walk_speed * 0.15


## Daño que pasa la defensa. Bloqueando se reduce y el golpe empuja, pero cada
## impacto cuesta `coste_bloqueo` de stamina. Si no llega, la guardia se rompe:
## el daño pasa entero, se pierde la postura y la reacción de daño deja al héroe
## expuesto (opción simple, sin estado extra de "guardia rota").
## La guardia solo cubre el arco frontal (`arco_bloqueo`): un golpe por la
## espalda no se amortigua, no cuesta stamina y rompe la postura, para que
## colocarse de cara sea parte del combate.
## Si el modelo trae reacción de bloqueo (`block_react`), se reproduce una vez y
## la guardia espera a que acabe antes de volver a su clip.
## Un ataque con `bloqueable = false` trata la guardia como si no cubriera.
func amortiguar(cantidad: float, atacante: Node, ataque: DefinicionAtaque = null) -> float:
	var p = personaje
	if p.estados.accion == "block":
		if not cubre(atacante) or (ataque != null and not ataque.bloqueable):
			_romper_guardia()
			return cantidad
		if not p.estadisticas.pagar_stamina(p.coste_bloqueo):
			_romper_guardia()
			return cantidad
		# Un golpe amortiguado fuera de la ventana consume la pulsación: la
		# guardia sigue, pero ya no puede volverse perfecta hasta soltar.
		_perfecto_disponible = false
		cantidad *= 1.0 - p.reduccion_bloqueo
		aplicar_retroceso(atacante)
		if p.animacion.puede("block_react"):
			t_reaccion = p.animacion.duracion("block_react")
			p.animacion.poner("block_react")
	return cantidad


## ¿El atacante entra dentro del arco frontal de la guardia? Sin atacante
## (daño ambiental) se considera cubierto: no hay dirección que juzgar.
func cubre(atacante: Node) -> bool:
	var p = personaje
	if not (atacante is Node2D) or not is_instance_valid(atacante):
		return true
	var v: Vector2 = (atacante as Node2D).global_position - p.global_position
	if v.length() <= 0.01:
		return true
	var rel := wrapf(ControladorMovimiento.angulo_de(v) - p.movimiento.mira, -PI, PI)
	return absf(rel) <= deg_to_rad(p.arco_bloqueo * 0.5)


## Guardia rota por un golpe no cubierto o por falta de stamina: se suelta la
## pose y el estado, y la reacción de daño deja al personaje expuesto.
func _romper_guardia() -> void:
	var p = personaje
	t_reaccion = 0.0
	t_bloqueo = 0.0
	_perfecto_disponible = false
	_rearme_perfecto = maxf(_rearme_perfecto, p.bloqueo_perfecto_rearme)
	p.animacion.liberar()
	p.animacion.agachar(false)
	p.estados.accion = ""


## Aplica un pequeño retroceso en dirección contraria al atacante.
func aplicar_retroceso(atacante: Node) -> void:
	var p = personaje
	# Por defecto, hacia atrás de donde mira; con atacante, alejándose de él
	# en línea recta sobre la pantalla.
	var dir := -ControladorMovimiento.direccion_pantalla(p.movimiento.mira)
	if atacante is Node2D and is_instance_valid(atacante):
		var v: Vector2 = p.global_position - (atacante as Node2D).global_position
		if v.length() > 0.01:
			dir = v
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	p.movimiento.empujar(dir.normalized() * p.retroceso_bloqueo, p.duracion_retroceso)


# ------------------------------------------------------------------ Parry ----

func puede_parry() -> bool:
	var p = personaje
	var est: MaquinaEstados = p.estados
	return not est.muerto and est.aturdido <= 0.0 and est.puede("parry") \
		and p.animacion.cuerpo != null and p.animacion.puede("block") \
		and p.estadisticas.tiene_stamina(p.coste_parry)


## Parry desde neutral o desde el bloqueo (la máquina de estados lo valida).
## Cuesta `coste_parry` al arrancar; sin stamina no hay intento.
func empezar_parry() -> void:
	if not puede_parry():
		return
	var p = personaje
	if not p.estadisticas.pagar_stamina(p.coste_parry):
		return
	t_reaccion = 0.0
	if p.estados.accion == "block":
		p.animacion.agachar(false)
	if not p.estados.cambiar("parry"):
		return
	t_parry = 0.0
	p.animacion.poner("block")
	p.animacion.retener(p.pose_bloqueo)


func seguir_parry() -> void:
	var p = personaje
	t_parry += p.get_physics_process_delta_time()
	if t_parry >= p.duracion_parry:
		p.estados.accion = ""
		t_parry = 0.0
		p.animacion.liberar()
		p.animacion.poner("idle")


## Cancela el parry en curso sin contraataque (daño, aturdimiento, muerte).
func cancelar_parry() -> void:
	var p = personaje
	t_parry = 0.0
	if p.estados.accion == "parry":
		p.estados.accion = ""
		p.animacion.liberar()
		p.animacion.poner("idle")


## ¿El golpe llega dentro de la ventana de parry o bloqueo perfecto?
##
## La ventana se declara en el **tiempo del ataque** (`parry_inicio` +
## `parry_duracion`, o el legado `ventana_parry`) y, si el ataque no la trae, en
## los ajustes del arquetipo (`AjustesEnemigo.parry_inicio/parry_duracion`).
## El tiempo `t` es lo que pasó desde la pulsación (botón de bloqueo actual, o
## `t_parry` en la acción parry heredada); como la comprobación ocurre al
## impactar, la pulsación cae en el ataque en `tiempo_impacto - t`.
##
## En la guardia unificada solo puede ser perfecto el primer toque de la
## pulsación, el atacante debe entrar en el arco frontal y el golpe debe traer
## su `DefinicionAtaque` (un daño sin ataque no tiene timing que juzgar).
##
## Los ataques sin ventana propia (el héroe, magia, onda) conservan la ventana
## fija del defensor `parry_ventana_inicio/fin`.
func en_ventana_parry(ataque: DefinicionAtaque = null, atacante: Node = null) -> bool:
	var p = personaje
	var t := 0.0
	if p.estados.accion == "parry":
		t = t_parry
	elif p.estados.accion == "block":
		if not p._usa_bloqueo_perfecto() or not _perfecto_disponible:
			return false
		if ataque == null or not cubre(atacante):
			return false
		t = t_bloqueo
	else:
		return false
	if ataque == null:
		return _en_ventana_fija(t)

	var combate: ControladorCombate = _combate_de(atacante)
	if combate != null:
		if not combate.parryable(ataque):
			return false
		var impacto := combate.tiempo_impacto(ataque)
		var ventana := combate.ventana_parry(ataque)
		if ventana == Vector2.ZERO:
			return _en_ventana_fija(t)
		return _cae_en(impacto - t, ventana)

	# Sin el controlador del atacante (regla pura, tests o daño ambiental): se
	# resuelve con lo que declare el propio ataque.
	if not ataque.parryable:
		return false
	if ataque.parry_inicio <= 0.0 and ataque.parry_duracion <= 0.0 \
			and ataque.ventana_parry > 0.0:
		return t <= ataque.ventana_parry
	var impacto_sin_atacante := ataque.anticipacion_efectiva()
	var ventana_sin_atacante := ataque.ventana_parry_resuelta(impacto_sin_atacante)
	if ventana_sin_atacante == Vector2.ZERO:
		return _en_ventana_fija(t)
	return _cae_en(impacto_sin_atacante - t, ventana_sin_atacante)


## Ventana fija del defensor, medida desde que pulsa el parry o el bloqueo.
func _en_ventana_fija(t: float) -> bool:
	var p = personaje
	return t >= p.parry_ventana_inicio and t <= p.parry_ventana_fin


## ¿La pulsación, situada en el tiempo del ataque, cae dentro de la ventana?
## Un margen mínimo absorbe el redondeo de los acumuladores por frame.
func _cae_en(pulsacion: float, ventana: Vector2) -> bool:
	return pulsacion >= ventana.x - 0.001 and pulsacion <= ventana.y + 0.001


## Controlador de combate del atacante, si es un personaje. La onda expansiva
## pasa a su lanzador, así que la comprobación también encuentra su combate.
func _combate_de(atacante: Node) -> ControladorCombate:
	if atacante == null or not is_instance_valid(atacante):
		return null
	if not (atacante is Personaje):
		return null
	return (atacante as Personaje).combate


## Si el golpe llega dentro de la ventana de parry, lo anula. Devuelve true si
## el golpe quedó parado.
func intentar_parry(atacante: Node, ataque: DefinicionAtaque = null) -> bool:
	if not en_ventana_parry(ataque, atacante):
		return false
	parry_exitoso(atacante)
	return true


## Bloqueo perfecto / parry acertado: anula el golpe y aturde al atacante.
## Con el botón de guardia unificado la acción `block` sigue activa (la guardia
## no se rompe y no se cobra stamina); esta pulsación ya no repite perfecto
## hasta soltar y volver a pulsar. La acción `parry` heredada vuelve a bloquear
## si el botón sigue pulsado, como antes.
func parry_exitoso(atacante: Node) -> void:
	var p = personaje
	if atacante != null and is_instance_valid(atacante) and atacante.has_method("aturdir"):
		atacante.aturdir(p.parry_aturdimiento)
	if p.estados.accion == "block":
		_perfecto_disponible = false
		t_reaccion = 0.0
		p._al_parry()
		p.animacion.destello(Color(1.8, 1.8, 1.8, 1.0), 0.20)
		return
	p.estados.accion = ""
	t_parry = 0.0
	p.animacion.liberar()
	p._al_parry()
	p.animacion.destello(Color(1.8, 1.8, 1.8, 1.0), 0.20)
	# Un parry acertado no rompe la defensa: si el botón sigue pulsado, se
	# vuelve a cubrir en lugar de quedar en idle. Fallar el parry (no parar
	# ningún golpe) sí deja expuesto hasta que acabe la acción.
	if not volver_a_bloqueo():
		p.animacion.poner("idle")


## Reanuda el bloqueo tras una acción defensiva si se sigue manteniendo el
## botón. Devuelve true si el personaje quedó cubierto.
func volver_a_bloqueo() -> bool:
	var p = personaje
	if not p._mantiene_bloqueo() or not p.animacion.puede("block"):
		return false
	p.estados.accion = ""   # parry -> neutral (la tabla lo permite)
	p._empezar_accion("block")
	return p.estados.accion == "block"


# ---------------------------------------------------------------- Esquiva ----

## Arranca la voltereta. La dirección la elige `direccion` o, si es cero, la
## entrada de movimiento; si también es cero, se mantiene la mirada actual.
## `clip` permite usar una esquiva direccional (el enemigo) manteniendo el
## estado `roll`, las i-frames y la lógica de desplazamiento. Cuesta
## `coste_voltereta`; sin stamina no arranca.
func empezar_esquiva(direccion := Vector2.ZERO, clip := "") -> void:
	var p = personaje
	if not p.estadisticas.tiene_stamina(p.coste_voltereta):
		return
	var anim := clip if clip != "" else "roll"
	if not p.animacion.puede(anim):
		return
	p.combate.ataque_tras_rodar = false
	p.combate.ataque_rodar_activo = false
	if direccion == Vector2.ZERO:
		direccion = p._leer_movimiento()
	if direccion != Vector2.ZERO:
		p.movimiento.encarar(ControladorMovimiento.angulo_de(direccion))
	# La distancia es el parámetro, escalada por la profundidad para que la
	# voltereta cubra las mismas "alturas" de personaje en todo el isométrico.
	# La velocidad se deriva de la duración real del clip y se descuenta la
	# inercia de salida (frenado desde la velocidad de la voltereta) para que
	# acción + salida sumen la distancia pedida.
	var dur: float = p.animacion.duracion(anim)
	if dur > 0.0:
		var d: float = p.distancia_voltereta * p.animacion.factor_profundidad
		if p.tiempo_frenado <= 0.0:
			p.velocidad_voltereta = d / dur
		else:
			# a = ritmo de frenado en pantalla (px/s²). La salida frena en
			# píxeles de pantalla; si la voltereta es uniforme en suelo, el
			# eje vertical se proyecta a la mitad (ISO) y hay que compensarlo.
			var s := 1.0
			if p.movimiento.voltereta_uniforme_suelo:
				s = ControladorMovimiento.suelo_a_pantalla(
					ControladorMovimiento.vector_de(p.movimiento.mira)).length()
			var a: float = p.walk_speed * p.animacion.factor_profundidad / p.tiempo_frenado / maxf(s, 0.001)
			# Resolver v·dur + v²/(2a) = d.
			p.velocidad_voltereta = -a * dur + sqrt(a * a * dur * dur + 2.0 * a * d)
	p._empezar_accion("roll", anim)
	if p.estados.accion == "roll":
		p.estadisticas.pagar_stamina(p.coste_voltereta)


## Durante la voltereta el personaje avanza sin control.
func seguir_esquiva() -> void:
	personaje.movimiento.seguir_voltereta()


## I-frames: durante la voltereta no se recibe daño; en el paso rápido, solo
## dentro de su ventana de invulnerabilidad.
func esquiva_golpe() -> bool:
	var p = personaje
	if p.estados.accion == "paso":
		return paso_def != null and paso_def.invulnerable_en(t_paso)
	return p.estados.accion == "roll" and p.invulnerable_rodando


# ------------------------------------------------------- Paso rápido ----

## Esquiva en curso (null si no hay), su dirección de entrada y su reloj.
var paso_def: DefinicionEsquiva
var paso_direccion := Vector2.ZERO
var t_paso := 0.0
var _t_fantasma := 0.0


## ¿Puede arrancar esta esquiva ahora? Activada, libre o desde la guardia, y
## con stamina. El contexto (fijado, dirección) lo decide quien la elige
## (`DefinicionEsquiva.aplica`).
func puede_paso(def: DefinicionEsquiva) -> bool:
	var p = personaje
	if def == null or not def.habilitado or p.estados.muerto \
			or p.estados.aturdido > 0.0:
		return false
	if not (p.estados.libre() or p.estados.accion == "block"):
		return false
	return p.estadisticas.tiene_stamina(def.coste_stamina)


## Arranca el paso rápido hacia `direccion` (entrada de pantalla, como el
## stick). El paso rápido no cambia la mirada (con objetivo fijado sigue en el
## enemigo); si tiene clip propio (voltereta), el cuerpo mira hacia la
## dirección del recorrido también con objetivo fijado y al acabar vuelve a
## mirar al enemigo.
func empezar_paso(def: DefinicionEsquiva, direccion: Vector2) -> bool:
	var p = personaje
	if direccion == Vector2.ZERO or not puede_paso(def):
		return false
	var desde_bloqueo: bool = p.estados.accion == "block"
	if not p.estados.cambiar("paso"):
		return false
	if desde_bloqueo:
		p.animacion.agachar(false)
	p.estadisticas.pagar_stamina(def.coste_stamina)
	paso_def = def
	paso_direccion = direccion.normalized()
	t_paso = 0.0
	_t_fantasma = 0.0
	if _con_clip():
		p.movimiento.encarar(ControladorMovimiento.angulo_de(paso_direccion))
		_ajustar_clip(def)
		p.animacion.poner(def.animacion, true)
	_dejar_fantasma()
	return true


## ¿La esquiva en curso reproduce su propio clip?
func _con_clip() -> bool:
	return paso_def != null and paso_def.animacion != "" \
		and personaje.animacion.puede(paso_def.animacion)


## ¿La esquiva en curso orienta el cuerpo hacia su dirección? Solo la que tiene
## clip propio (la voltereta); el paso rápido mantiene la mirada.
func paso_orienta_direccion() -> bool:
	return _con_clip()


## Ajusta la velocidad del clip para que dure lo que la esquiva.
func _ajustar_clip(def: DefinicionEsquiva) -> void:
	var cuerpo = personaje.animacion.cuerpo
	if cuerpo == null or def.duracion_total() <= 0.0:
		return
	var vel := float(cuerpo.velocidades.get(def.animacion, 1.0))
	var natural: float = personaje.animacion.duracion(def.animacion) * vel
	if natural > 0.0:
		cuerpo.velocidades[def.animacion] = natural / def.duracion_total()


## Frame del paso: avanza su tramo del recorrido (perfil de la ficha) y, tras
## el dash, espera la recuperación quieto.
func seguir_paso() -> void:
	var p = personaje
	if paso_def == null:
		p.estados.accion = ""
		return
	var dt: float = p.get_physics_process_delta_time()
	var antes := t_paso
	t_paso += dt
	var dur := maxf(paso_def.duracion, 0.001)
	if antes < dur:
		var tramo := paso_def.recorrido(t_paso / dur) - paso_def.recorrido(antes / dur)
		var rapidez: float = paso_def.distancia * tramo / maxf(dt, 0.0001) \
			* float(p.animacion.factor_profundidad)
		p.movimiento.desplazar(p.movimiento.velocidad_suelo(paso_direccion, rapidez))
		if paso_def.fantasmas:
			_t_fantasma += dt
			if _t_fantasma >= paso_def.fantasma_intervalo:
				_t_fantasma -= paso_def.fantasma_intervalo
				_dejar_fantasma()
	if not _con_clip():
		p.estados.poner_locomocion(p.movimiento.locomocion())
	if t_paso >= paso_def.duracion_total():
		cancelar_paso()
		p.estados.accion = ""


## Olvida el paso en curso (al acabar o si un golpe lo interrumpe).
func cancelar_paso() -> void:
	paso_def = null
	paso_direccion = Vector2.ZERO
	t_paso = 0.0


func _dejar_fantasma() -> void:
	if paso_def == null or not paso_def.fantasmas:
		return
	ImagenFantasma.dejar(personaje, paso_def.fantasma_color,
		paso_def.fantasma_opacidad, paso_def.fantasma_vida)
