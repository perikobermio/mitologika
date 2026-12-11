class_name ControladorDefensa
extends ComponentePersonaje
## DefenseController del roadmap: bloqueo, parry y esquiva.
##
## - Bloqueo: mientras se mantiene, reduce el daño, deja andar despacio y el
##   golpe recibido empuja hacia atrás.
## - Parry: ventana precisa desde que se pulsa; si un golpe llega dentro de
##   ella, se anula y el atacante queda aturdido. Fuera de la ventana, el resto
##   de la acción deja al personaje expuesto (castigo por fallar).
## - Esquiva: voltereta en la dirección elegida, con invulnerabilidad.
##
## Los tiempos y fuerzas se configuran en la raíz del personaje (grupo Defensa).

## Tiempo transcurrido de la acción de parry.
var t_parry := 0.0


# ---------------------------------------------------------------- Bloqueo ----

## Al empezar la acción "block": pose con el arma en alto y cuerpo agachado.
func empezar_bloqueo() -> void:
	var p = personaje
	if p.animacion.cuerpo:
		p.animacion.retener(p.pose_bloqueo)
		p.animacion.agachar(true)


## Clip de guardia para una entrada de movimiento concreta. Devuelve `block`
## sin entrada, `block_walk_left/right` para los lados (si existen) y
## `block_walk` para delante/atrás o como respaldo.
func clip_bloqueo(input: Vector2) -> String:
	var p = personaje
	if input.length() <= 0.1:
		return "block"
	var clip := "block_walk"
	# Con objetivo fijado el cuerpo mira al enemigo, así que la entrada se mide
	# respecto a la mirada.
	var rel := wrapf(ControladorMovimiento.angulo_de(input) - p.movimiento.mira, -PI, PI)
	if absf(rel) > 0.785:
		var lateral := "block_walk_right" if rel > 0.0 else "block_walk_left"
		# Los clips agachados nuevos (Crouched Sneaking) están autorados
		# mirando al movimiento: con objetivo (sobre todo el derecho, ~180°)
		# dejan al héroe de espaldas. Sin un offset limpio se usa el paso
		# frontal `block_walk`, que mantiene la mirada en el enemigo. Los
		# laterales quedan para cuando no hay objetivo fijado.
		if not p._mirada_fija() and p.animacion.puede(lateral):
			clip = lateral
	return clip if p.animacion.puede(clip) else "block"


## Solo se está cubierto mientras se mantiene el botón. Al soltarlo se sale al
## instante, sin esperar a que acabe la animación.
func seguir_bloqueo() -> void:
	var p = personaje
	if not p._mantiene_bloqueo():
		salir_bloqueo()
		return
	# Desde el bloqueo se puede pasar directamente al parry.
	if p._quiere_parry() and puede_parry():
		empezar_parry()
		return
	var input: Vector2 = p._leer_movimiento()
	var clip := clip_bloqueo(input)
	if clip != "block":
		p.animacion.poner(clip)
	else:
		p.animacion.poner("block")
		p.animacion.retener(p.pose_bloqueo)
	p.movimiento.andar_comprometido(input, p.walk_speed * p.multiplicador_bloqueo)


## Sale del bloqueo al soltar el botón. Si el modelo trae el clip de
## incorporarse (`levantarse`), pasa por él antes de volver a idle para no
## cortar la transición de cuclillas a de pie; las interrupciones por daño o
## muerte siguen entrando desde este estado.
func salir_bloqueo() -> void:
	var p = personaje
	p.animacion.agachar(false)
	if p.animacion.puede("levantarse") and p.estados.cambiar("levantarse"):
		p.animacion.poner("levantarse")
		return
	p.estados.accion = ""
	p.animacion.poner("idle")


## Daño que pasa la defensa. Bloqueando se reduce y el golpe empuja.
func amortiguar(cantidad: float, atacante: Node) -> float:
	var p = personaje
	if p.estados.accion == "block":
		cantidad *= 1.0 - p.reduccion_bloqueo
		aplicar_retroceso(atacante)
	return cantidad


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
		and p.animacion.cuerpo != null and p.animacion.puede("block")


## Parry desde neutral o desde el bloqueo (la máquina de estados lo valida).
func empezar_parry() -> void:
	if not puede_parry():
		return
	var p = personaje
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


func en_ventana_parry() -> bool:
	var p = personaje
	return p.estados.accion == "parry" and t_parry >= p.parry_ventana_inicio \
		and t_parry <= p.parry_ventana_fin


## Si el golpe llega dentro de la ventana de parry, lo anula. Devuelve true si
## el golpe quedó parado.
func intentar_parry(atacante: Node) -> bool:
	if not en_ventana_parry():
		return false
	parry_exitoso(atacante)
	return true


## Parry perfecto: anula el golpe, aturde al atacante y deja al personaje libre
## para contraatacar durante el aturdimiento.
func parry_exitoso(atacante: Node) -> void:
	var p = personaje
	if atacante != null and is_instance_valid(atacante) and atacante.has_method("aturdir"):
		atacante.aturdir(p.parry_aturdimiento)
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
func empezar_esquiva(direccion := Vector2.ZERO) -> void:
	var p = personaje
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
	var dur: float = p.animacion.duracion("roll")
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
	p._empezar_accion("roll")


## Durante la voltereta el personaje avanza sin control.
func seguir_esquiva() -> void:
	personaje.movimiento.seguir_voltereta()


## I-frames: durante la voltereta no se recibe daño.
func esquiva_golpe() -> bool:
	var p = personaje
	return p.estados.accion == "roll" and p.invulnerable_rodando
