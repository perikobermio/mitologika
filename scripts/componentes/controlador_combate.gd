class_name ControladorCombate
extends ComponentePersonaje
## CombatController del roadmap: ataques, combos y daño.
##
## Ejecuta el combo activo (`DefinicionCombo`, con una DefinicionAtaque por
## golpe): fases del golpe, impacto único por ataque (a través de la Hitbox),
## encadenado del siguiente golpe, onda expansiva y recuperación obligatoria
## tras el último golpe. No lee la entrada: el controlador de la raíz le dice
## cuándo atacar y si quiere encadenar (`_quiere_encadenar_ataque`).

const ONDA := preload("res://scripts/efectos/onda_expansiva.gd")
const DESTELLO := preload("res://scripts/efectos/destello_telegrafia.gd")

## Telegrafía (fase IA 8.3): el golpe en curso se anuncia. `parryable` dice si
## admite parry (destello blanco) o no (rojo). Punto de enganche para sonidos.
signal telegrafia(ataque: DefinicionAtaque, parryable: bool)
const DERRAPE := preload("res://scripts/derrape.gd")

## Ataque cargado en curso (`DefinicionAtaque.cargable`): la ventana de cámara
## lenta está abierta o a punto de abrirse, y `t_carga` lleva los segundos
## transcurridos dentro de ella (de 1× a `carga_dano_max`).
var cargando := false
var t_carga := 0.0
## Golpe del combo en curso (1..n; 0 = ninguno) y su definición.
var ataque_actual := 0
var ataque_def: DefinicionAtaque
## Multiplicador de daño forzado (-1 = el del combo). La variante corta del
## tercer golpe usa 1.0 explícito para no heredar la escala 1.2 del remate.
var multiplicador_forzado := -1.0
var t_ataque := 0.0
## El golpe en curso ya repartió su daño (evita impactos duplicados).
var golpe_dado := false
## Se pidió el siguiente golpe del combo durante el actual.
var cola_ataque := false
## El impacto lo avisa el cuerpo 3D (fases sincronizadas) y no el retardo.
var impacto_sincronizado := false
## Ventana de golpe en curso: la hitbox se muestrea cada frame (fase 3).
var ventana_activa := false
## Tiempo dentro de la ventana actual y duración configurada.
var t_ventana := 0.0
var duracion_ventana := 0.08
## Recuperación obligatoria en curso.
var t_recuperacion := 0.0
var recuperacion := 0.0
## Ataque pedido durante la voltereta: se ejecuta al terminar de rodar.
var ataque_tras_rodar := false
## El ataque actual es el encadenado tras la voltereta: mantiene su dirección
## y no deja mover al personaje.
var ataque_rodar_activo := false
## Combo activo. Null = se usa el combo por defecto de la definición o, si no
## hay, la lista legada `combo`.
var combo_def: DefinicionCombo
## Compromiso del golpe (fase IA 8.3): mirada al empezar y seguimiento
## resuelto (x = segundos desde el inicio en los que corrige, y = grados por
## segundo, z = giro máximo en grados). x = 0: sin seguimiento.
var mira_inicio := 0.0
var _seguimiento := Vector3.ZERO
## El seguimiento ya terminó y la mirada quedó bloqueada.
var _mira_bloqueada := false
## El golpe en curso ya se anunció (telegrafía).
var _telegrafiado := false
## Ataques cuyo margen de aviso ya se comprobó (un aviso por ataque).
static var _avisos_comprobados := {}


## Combo que se está usando. Si no hay uno elegido, toma el de por defecto.
func combo_actual() -> DefinicionCombo:
	if combo_def and combo_def.total() > 0:
		return combo_def
	var d: DefinicionPersonaje = personaje.definicion
	if d:
		combo_def = d.combo_por_defecto()
		if combo_def and combo_def.total() > 0:
			return combo_def
	return null


## Id del combo activo ("" si el personaje usa la lista legada).
func combo_actual_id() -> String:
	var c := combo_actual()
	return c.id if c else ""


## Elige un combo por id sin lanzarlo. Devuelve false si no existe.
func seleccionar_combo(id: String) -> bool:
	var d: DefinicionPersonaje = personaje.definicion
	if d == null:
		return false
	var c := d.combo_por_id(id)
	if c == null or c.total() == 0:
		return false
	combo_def = c
	return true


## Lanza el primer golpe de un combo. `id` vacío = combo por defecto.
func empezar_combo(id := "") -> bool:
	var d: DefinicionPersonaje = personaje.definicion
	if d == null:
		return false
	var c: DefinicionCombo
	if id != "":
		c = d.combo_por_id(id)
	else:
		c = d.combo_por_defecto()
	if c == null or c.total() == 0:
		return false
	combo_def = c
	return empezar_ataque(1)


## Lanza un ataque suelto del repertorio (`DefinicionPersonaje.ataques`) por su
## id, sin combo: un golpe con sus fases y vuelta a neutral. Devuelve false si
## no existe o no puede arrancar.
func empezar_ataque_id(id: String) -> bool:
	var d: DefinicionPersonaje = personaje.definicion
	if d == null:
		return false
	var def := d.ataque_por_id(id)
	if def == null:
		return false
	combo_def = null
	return empezar_ataque_def(def, 1)


## Total de golpes del combo activo.
func total_combo() -> int:
	var c := combo_actual()
	if c:
		return c.total()
	var d: DefinicionPersonaje = personaje.definicion
	if d and d.total_combo() > 0:
		return d.total_combo()
	return 3


## Definición de ataque 1..n del combo activo, con respaldo si no hay recurso.
func ataque_por_indice(indice: int) -> DefinicionAtaque:
	var p = personaje
	var c := combo_actual()
	if c:
		var a := c.ataque(indice)
		if a:
			return a
	if p.definicion:
		var d: DefinicionAtaque = p.definicion.ataque(indice)
		if d:
			return d
	var z := DefinicionZona.new()
	z.forma = DefinicionZona.Forma.CONO
	z.radio = p.alcance_golpe
	z.angulo = p.angulo_golpe
	var f := DefinicionAtaque.new()
	f.id = "attack" if indice <= 1 else "attack%d" % indice
	f.animacion = f.id
	f.dano = p.danio_golpe
	f.zona = z
	f.retardo = p.retardo_golpe
	f.anticipacion = p.retardo_golpe
	f.activo = p.ventana_golpe
	f.ventana_golpe = p.ventana_golpe
	f.recuperacion = p.recuperacion_tras_combo if indice >= total_combo() else 0.0
	return f


## ¿Hay un golpe del combo en curso?
func en_combo() -> bool:
	return ataque_actual > 0 and ataque_def != null


## Arranca el golpe 1..n del combo. La acción sigue siendo "attack".
## `forzar_reposo` deja la fase de reposo aunque el golpe no la tenga por
## defecto. `animacion` permite usar otra animación del modelo (la estocada
## tras la voltereta) manteniendo daño y zona del golpe.
##
## Devuelve true solo si el golpe arranca de verdad. El coste de stamina se
## paga una única vez, después de validar la animación y la transición; si no
## hay stamina, no se cobra nada y el golpe no empieza (la barra avisa).
func empezar_ataque(indice: int, forzar_reposo := false, animacion := "") -> bool:
	var p = personaje
	var def := ataque_por_indice(indice)
	if def == null:
		return false
	if not p.animacion.puede(def.animacion):
		def = ataque_por_indice(1)
		indice = 1
	return empezar_ataque_def(def, indice, forzar_reposo, animacion)


## Arranca una DefinicionAtaque concreta con el índice lógico indicado. Lo usa
## el tercer golpe corto (`attack3_simple`) para compartir el índice 3 sin
## heredar la escala de daño ni la onda del remate mantenido.
func empezar_ataque_def(def: DefinicionAtaque, indice: int,
		forzar_reposo := false, animacion := "") -> bool:
	var p = personaje
	if def == null or not def.habilitado:
		return false
	if not p.animacion.puede(def.animacion):
		return false
	# El siguiente golpe del combo sigue en "attack" (permitido); desde otra
	# acción, la máquina de estados decide.
	if not p.estados.puede("attack"):
		return false
	if not p.estadisticas.pagar_stamina(def.coste_stamina):
		return false
	var desde_bloqueo: bool = p.estados.accion == "block"
	p.estados.cambiar("attack")
	if desde_bloqueo:
		p.animacion.agachar(false)
	ataque_actual = indice
	ataque_def = def
	# Al cambiar de acción la mirada ya completó su giro: ese es el punto de
	# partida del seguimiento.
	mira_inicio = p.movimiento.mira
	_seguimiento = _resolver_seguimiento(def)
	_mira_bloqueada = false
	_telegrafiado = false
	_comprobar_aviso(def)
	if personaje._muestra_telegrafia() and def.camara_lenta_duracion > 0.0:
		var camara: Node = personaje.get_tree().root.get_node_or_null("CamaraLenta")
		if camara and camara.has_method("pedir"):
			camara.call("pedir", def.camara_lenta_duracion, def.camara_lenta_escala)
	var combo := combo_actual()
	multiplicador_forzado = 1.0 if combo and combo.es_ataque_corto(def) else -1.0
	cargando = def.cargable
	t_carga = 0.0
	t_ataque = 0.0
	golpe_dado = false
	ventana_activa = false
	var cuerpo: Node = p.animacion.cuerpo
	if cuerpo:
		cuerpo.reposo_forzado = def.animacion if forzar_reposo else ""
		cuerpo.animacion_forzada = animacion
		# La duración es por ataque; 0 = la del personaje (compatibilidad).
		cuerpo.duracion_ataque = def.duracion if def.duracion > 0.0 else p.duracion_ataque
		# Los ajustes del inspector mandan también sobre el modelo en vivo.
		cuerpo.fases_golpe = p.fases_golpe
		cuerpo.impactos_golpe = p.impactos_golpe
		_aplicar_marcas_clip(cuerpo, def)
		cuerpo.fraccion_carga = p.fraccion_carga
		cuerpo.retardo_impacto = def.retardo
		# Ventanas estándar (segundos). Si el ataque no las trae, se calculan
		# desde el clip como antes.
		cuerpo.usar_ventanas = def.usa_ventanas()
		cuerpo.anticipacion = def.anticipacion_efectiva()
		var activo_def := def.activo_efectivo()
		cuerpo.activo = activo_def if activo_def > 0.0 else p.ventana_golpe
		cuerpo.recuperacion = def.recuperacion_efectiva()
		cuerpo.curva_carga = def.curva_carga
		cuerpo.estela_activa = def.estela
		cuerpo.usar_ventana_carga = def.cargable and def.anticipacion_efectiva() > 0.0 \
			and def.duracion_ventana_carga() > 0.0 and def.carga_ventana_escala > 0.0
		cuerpo.carga_ventana_clip_inicio = def.carga_ventana_clip_inicio if def.cargable else 0.0
		cuerpo.carga_ventana_escala = def.carga_ventana_escala if def.cargable else 1.0
		cuerpo.duracion_ventana_carga = def.duracion_ventana_carga() if def.cargable else 0.0
	p.hitbox.reiniciar_golpe()
	if def.usa_ventanas():
		duracion_ventana = def.activo_efectivo()
		if duracion_ventana <= 0.0:
			duracion_ventana = p.ventana_golpe
	else:
		duracion_ventana = def.ventana_golpe if def.ventana_golpe > 0.0 else p.ventana_golpe
	p.animacion.poner(def.animacion)
	return true


## Marcas del clip del ataque (`DefinicionClip`: inicio del barrido, contacto
## y fin): pisan las del personaje solo para esa animación. Se copian los
## diccionarios para no tocar los del personaje, que comparten otros ataques.
## Sin clip, mandan las marcas del personaje (`fases_golpe`, `impactos_golpe`).
func _aplicar_marcas_clip(cuerpo: Node, def: DefinicionAtaque) -> void:
	if def.clip == null:
		return
	var nombre: String = cuerpo.animacion_forzada if cuerpo.animacion_forzada != "" \
		else def.animacion
	var fases: Dictionary = cuerpo.fases_golpe.duplicate(true)
	fases[nombre] = def.clip.tramo_golpe()
	cuerpo.fases_golpe = fases
	var impactos: Dictionary = cuerpo.impactos_golpe.duplicate(true)
	impactos[nombre] = def.clip.contacto
	cuerpo.impactos_golpe = impactos


## Regla de orientación durante el ataque: si el golpe deja andar (hook
## `_permite_movimiento_ataque`), gira con el movimiento; si no, solo sigue al
## objetivo fijado. El ataque tras la voltereta conserva la dirección de la
## rodada.
func orientacion() -> ControladorMovimiento.Orientacion:
	if ataque_rodar_activo:
		return ControladorMovimiento.Orientacion.QUIETA
	# Golpe con compromiso: la mirada la lleva el seguimiento (`_seguir_objetivo`).
	if _seguimiento.x > 0.0:
		return ControladorMovimiento.Orientacion.QUIETA
	if personaje._permite_movimiento_ataque(ataque_actual):
		return ControladorMovimiento.Orientacion.LIBRE
	return ControladorMovimiento.Orientacion.OBJETIVO


## ¿El cerebro pide esperar al total del ataque antes de encadenar el tercer
## golpe? La IA con plan de combo lo activa; el héroe no define el hook y
## conserva el flujo actual del tercer golpe corto.
func _espera_total_ataque() -> bool:
	return personaje.has_method("_espera_total_ataque") \
		and bool(personaje.call("_espera_total_ataque"))


## Pulsaciones durante el ataque: se encola el siguiente golpe. El segundo
## golpe arranca al terminar el ataque completo (incluida su recuperación).
func encolar_si_se_pide() -> void:
	var p = personaje
	if p.estados.accion == "attack" \
			and ataque_actual < total_combo() and p._quiere_encadenar_ataque():
		cola_ataque = true


## Frame de la acción "attack": el daño empieza en el impacto real del arma
## (`al_golpear`) y se mantiene durante `duracion_ventana`, así el objetivo
## recibe el golpe cuando el ataque lo alcanza, no al pulsar el botón. Sin
## fases (enemigos) el impacto es único por retardo.
func seguir_ataque() -> void:
	var p = personaje
	t_ataque += p.get_physics_process_delta_time()
	_seguir_carga()
	if ataque_def == null:
		return   # carga cancelada este frame
	_seguir_avance()
	_seguir_objetivo()
	_anunciar_golpe()
	if ventana_activa:
		t_ventana += p.get_physics_process_delta_time()
		golpear()
		if t_ventana >= duracion_ventana:
			ventana_activa = false
		return
	var retardo: float = p.retardo_golpe
	if ataque_def:
		retardo = ataque_def.anticipacion_efectiva()
		if retardo <= 0.0:
			retardo = p.retardo_golpe
	if not impacto_sincronizado and not golpe_dado and t_ataque >= retardo:
		p._al_golpear()
	# Tercer simple con flujo: si el segundo ya ha golpeado (su ventana activa
	# terminó) y el tercer click fue corto, entra durante la recuperación del
	# segundo. Así los tres golpes van seguidos; el mantenido sigue esperando.
	# La IA con un plan de combo pide esperar al total del ataque (`_espera_total_ataque`)
	# para que sus eslabones no se adelanten a la recuperación.
	if ataque_def and ataque_actual == 2 and cola_ataque and not _espera_total_ataque():
		var fin_golpe := ataque_def.anticipacion_efectiva() + ataque_def.activo_efectivo()
		if t_ataque >= fin_golpe:
			var combo := combo_actual()
			if combo:
				if p._permite_tercer_golpe():
					# Tercero de poder: entra en cuanto el segundo ha golpeado y
					# el tercer click ya lleva el umbral mantenido.
					cola_ataque = false
					if empezar_ataque(3):
						return
				elif p._tercer_golpe_corto() and combo.ataque_corto:
					# Tercero simple: entra durante la recuperación del segundo.
					cola_ataque = false
					if empezar_ataque_def(combo.ataque_corto, 3):
						return
	# Solo si el golpe permite moverse (hoy ninguno lo hace) se desplaza.
	if p.estados.permite_mover():
		p.movimiento.andar_comprometido(p._leer_movimiento(), p.walk_speed)


# ------------------------------------------------------------- Avance ----

## Desplazamiento propio del ataque (`DefinicionAtaque.avance`): avanza hacia
## la mirada a ritmo constante dentro de su tramo. Solo se mueve la parte de
## este frame que cae dentro del tramo, así la distancia total es exacta.
func _seguir_avance() -> void:
	if ataque_def == null or ataque_def.avance <= 0.0:
		return
	var tramo := ataque_def.tramo_avance()
	var dt: float = personaje.get_physics_process_delta_time()
	var dentro := minf(t_ataque, tramo.y) - maxf(t_ataque - dt, tramo.x)
	if dentro <= 0.0 or dt <= 0.0:
		return
	var duracion := maxf(tramo.y - tramo.x, 0.001)
	var mov: ControladorMovimiento = personaje.movimiento
	var rapidez: float = ataque_def.avance / duracion * dentro / dt
	mov.desplazar(mov.velocidad_suelo(ControladorMovimiento.vector_de(mov.mira),
		rapidez * float(personaje.animacion.factor_profundidad)))


# ------------------------------------------------------ Ataque cargado ----

## Carga del ataque en curso: la preparación avanza a velocidad normal hasta
## `inicio_ventana_carga()` (cuando el clip alcanza `carga_ventana_clip_inicio`)
## y ahí se abre una ventana de cámara lenta local de
## `duracion_ventana_carga()` segundos reales a `carga_ventana_escala` de
## velocidad; la animación sigue avanzando ralentizada y el multiplicador sube
## de 1× a `carga_dano_max`.
## - Soltar antes de la ventana: cancela sin daño (`carga_cancelable`).
## - Soltar dentro de la ventana: el golpe sale con el multiplicador del punto
##   en que se suelta y la animación vuelve a velocidad normal hasta el contacto.
## - Mantener hasta el final: el golpe se libera solo con daño máximo.
func _seguir_carga() -> void:
	if not cargando or ataque_def == null:
		return
	var inicio := ataque_def.inicio_ventana_carga()
	var duracion := maxf(ataque_def.duracion_ventana_carga(), 0.001)
	var en_ventana := t_ataque >= inicio
	if en_ventana:
		t_carga = clampf(t_ataque - inicio, 0.0, duracion)
	if not personaje._mantiene_carga():
		if not en_ventana and ataque_def.carga_cancelable:
			cancelar_carga()
		else:
			soltar_carga(false)
		return
	if en_ventana and t_carga >= duracion:
		# Al acabar la ventana el ataque sale automáticamente con el máximo.
		soltar_carga(true)


## Cancela el ataque cargado antes de completar la precarga: sin golpe y de
## vuelta a neutral.
func cancelar_carga() -> void:
	reiniciar()
	personaje.estados.accion = ""
	personaje.animacion.poner("idle")


## ¿El ataque cargado en curso está dentro de la ventana de cámara lenta?
func en_ventana_carga() -> bool:
	return cargando and ataque_def != null \
		and t_ataque >= ataque_def.inicio_ventana_carga()


## Suelta la carga: el reloj del ataque sigue y el daño queda fijado.
## `al_max` = liberación automática al terminar la ventana (daño máximo).
func soltar_carga(al_max := false) -> void:
	if not cargando:
		return
	cargando = false
	var duracion := ataque_def.duracion_ventana_carga()
	if al_max:
		t_carga = duracion
	else:
		t_carga = clampf(t_carga, 0.0, duracion)
	multiplicador_forzado = ataque_def.multiplicador_carga(t_carga)
	var cuerpo: Node = personaje.animacion.cuerpo
	if cuerpo and cuerpo.has_method("soltar_carga_ataque"):
		cuerpo.call("soltar_carga_ataque", al_max)


## Fracción de carga acumulada (0..1) dentro de la ventana del ataque en curso.
func fraccion_carga() -> float:
	if ataque_def == null or not ataque_def.cargable:
		return 0.0
	return clampf(t_carga / maxf(ataque_def.duracion_ventana_carga(), 0.001), 0.0, 1.0)


# ------------------------------------------------ Compromiso del golpe ----

## Seguimiento del golpe: parte de la anticipación (del ataque o, si no lo
## declara, de la ficha de IA), velocidad y giro máximo. Sin ficha ni valor
## propio (el héroe) no hay seguimiento y la orientación sigue como siempre.
func _resolver_seguimiento(def: DefinicionAtaque) -> Vector3:
	var ficha: DefinicionCombateIA = personaje._ficha_combate_ia()
	var fraccion := def.seguimiento
	if fraccion < 0.0:
		fraccion = ficha.seguimiento_ataque if ficha else 0.0
	var giro := def.giro_seguimiento
	if giro < 0.0:
		giro = ficha.giro_ataque if ficha else float(personaje.giro)
	var maximo := def.giro_seguimiento_max
	if maximo < 0.0:
		maximo = ficha.giro_ataque_max if ficha else 180.0
	var anticipo := def.anticipacion_efectiva()
	if fraccion <= 0.0 or giro <= 0.0 or anticipo <= 0.0:
		return Vector3.ZERO
	return Vector3(clampf(fraccion, 0.0, 1.0) * anticipo, giro, maxf(maximo, 0.0))


## ¿El golpe en curso todavía corrige su puntería?
func siguiendo_objetivo() -> bool:
	return _seguimiento.x > 0.0 and not _mira_bloqueada


## Grados por segundo del giro durante el seguimiento (-1 = giro normal).
func giro_ataque() -> float:
	return _seguimiento.y if siguiendo_objetivo() else -1.0


## Durante el seguimiento, apunta la mirada al objetivo dentro del arco
## permitido. Al terminar, la mirada se congela hasta el final del golpe.
func _seguir_objetivo() -> void:
	if not siguiendo_objetivo():
		return
	var mov: ControladorMovimiento = personaje.movimiento
	if t_ataque >= _seguimiento.x or golpe_dado or ventana_activa:
		_mira_bloqueada = true
		mov.mira_deseada = mov.mira
		return
	var obj: Node2D = personaje._objetivo_ataque()
	if obj == null or not is_instance_valid(obj):
		return
	var limite := deg_to_rad(_seguimiento.z)
	var dif := wrapf(mov.angulo_hacia(obj.global_position) - mira_inicio, -PI, PI)
	mov.mira_deseada = wrapf(mira_inicio + clampf(dif, -limite, limite), -PI, PI)


# -------------------------------------------------------- Telegrafía ----

## Anuncia el golpe en su momento: señal `telegrafia` y destello sobre la
## cabeza. Solo los personajes que lo piden (`_muestra_telegrafia`, enemigos).
func _anunciar_golpe() -> void:
	if _telegrafiado or ataque_def == null or not ataque_def.telegrafia:
		return
	if not personaje._muestra_telegrafia():
		return
	if t_ataque < ataque_def.telegrafia_momento:
		return
	_telegrafiado = true
	var admite := parryable(ataque_def)
	telegrafia.emit(ataque_def, admite)
	var destello := DESTELLO.new()
	destello.objetivo = personaje
	destello.parryable = admite
	destello.duracion = maxf(ataque_def.telegrafia_duracion, 0.05)
	personaje.get_parent().add_child(destello)


## Avisa una vez por ataque si se anuncia con menos margen del mínimo.
func _comprobar_aviso(def: DefinicionAtaque) -> void:
	if not def.telegrafia or not personaje._muestra_telegrafia():
		return
	var clave := def.get_instance_id()
	if _avisos_comprobados.has(clave):
		return
	_avisos_comprobados[clave] = true
	var aviso := def.aviso_telegrafia()
	if aviso != "":
		push_warning(aviso)


## Abre la ventana de daño en el impacto real del arma.
func abrir_ventana() -> void:
	ventana_activa = true
	t_ventana = 0.0
	personaje.hitbox.reiniciar_golpe()


## Tiempo del ataque (segundos desde su inicio) en el que contacta `def`. Si es
## el golpe en curso y el cuerpo 3D anuncia el impacto, manda ese dato real
## (modelo de fracciones del clip); si no, la anticipación de la definición o el
## retardo del personaje. Es el eje temporal con el que se compara el parry.
func tiempo_impacto(def: DefinicionAtaque = null) -> float:
	var d := def if def != null else ataque_def
	if d != null and d == ataque_def:
		var cuerpo: Node = personaje.animacion.cuerpo
		if cuerpo and cuerpo.has_method("impacto_actual"):
			var real := float(cuerpo.impacto_actual())
			if real > 0.0:
				return real
	if d != null and d.anticipacion_efectiva() > 0.0:
		return d.anticipacion_efectiva()
	return personaje.retardo_golpe


## Ventana de parry resuelta de un ataque, en segundos desde el inicio del
## ataque: `[inicio, fin]`. `Vector2.ZERO` = sin ventana propia: manda la fija
## del defensor. Si el ataque no la declara, se usan los valores por defecto del
## enemigo (instancia > `DefinicionIA.ajustes`), resueltos en
## `Enemigo.ventana_parry_defecto()`.
func ventana_parry(def: DefinicionAtaque) -> Vector2:
	if def == null:
		return Vector2.ZERO
	var impacto := tiempo_impacto(def)
	var ventana := def.ventana_parry_resuelta(impacto)
	if ventana != Vector2.ZERO:
		return ventana
	var defecto := _ventana_defecto()
	if defecto != Vector2.ZERO:
		return DefinicionAtaque.ventana_parry_en(
			defecto.x, defecto.y, 0.0, impacto)
	return Vector2.ZERO


## ¿El golpe se puede parar? Lo puede vetar el ataque (`parryable = false`) o el
## arquetipo completo del atacante (`AjustesEnemigo.parryable = false`).
func parryable(def: DefinicionAtaque) -> bool:
	if def == null or not def.parryable:
		return false
	var ajustes := _ajustes_enemigo()
	return ajustes == null or ajustes.parryable


## Ventana de parry por defecto del enemigo (`[inicio, duracion]` en tiempo de
## ataque). El héroe y los personajes sin ese concepto devuelven `Vector2.ZERO`.
func _ventana_defecto() -> Vector2:
	if personaje.has_method("ventana_parry_defecto"):
		return personaje.ventana_parry_defecto()
	return Vector2.ZERO


## Ajustes del arquetipo si el atacante los declara. Null en el héroe.
func _ajustes_enemigo() -> AjustesEnemigo:
	var d: DefinicionPersonaje = personaje.definicion
	return d.ia.ajustes if d and d.ia else null


## Frame de la recuperación obligatoria: al acabar, vuelve a neutral.
func seguir_recuperacion() -> void:
	var p = personaje
	t_recuperacion += p.get_physics_process_delta_time()
	if t_recuperacion >= recuperacion:
		t_recuperacion = 0.0
		var id_buffer: String = p._ataque_buffer_pendiente()
		if id_buffer != "" and empezar_ataque_id(id_buffer):
			return
		p.estados.accion = ""
		p.animacion.poner("idle")


## ¿El ataque en curso está en su fase de recuperación (después de la
## preparación y del impacto)?
func en_recuperacion() -> bool:
	if ataque_def == null:
		return false
	return t_ataque >= ataque_def.anticipacion_efectiva() + ataque_def.activo_efectivo()


## El ataque impacta: abre la ventana de daño y lanza onda/efecto una sola vez.
func al_golpear() -> void:
	if golpe_dado:
		return
	# Si el cuerpo alcanzó el contacto con la ventana de carga aún abierta
	# (orden de _process/_physics_process), fija el máximo antes de dañar.
	if cargando and ataque_def != null:
		t_carga = ataque_def.duracion_ventana_carga()
		cargando = false
		multiplicador_forzado = ataque_def.multiplicador_carga(t_carga)
	golpe_dado = true
	abrir_ventana()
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
	# La zona se mide en el plano del suelo: se orienta hacia la mirada de suelo
	# y `Hitbox.alcanza` la proyecta con ISO al comparar con el objetivo.
	var dir := ControladorMovimiento.vector_de(p.movimiento.mira)
	var multiplicador := 1.0
	if multiplicador_forzado >= 0.0:
		multiplicador = multiplicador_forzado
	else:
		var combo := combo_actual()
		if combo and ataque_actual > 0:
			multiplicador = combo.multiplicador_dano(ataque_actual)
	p.hitbox.golpear(def, zona, dir, multiplicador)


## Onda expansiva configurada en el ataque.
func onda_expansiva(def: DefinicionAtaque) -> void:
	var base: float = def.zona.radio if def.zona else personaje.alcance_golpe
	# La onda crece también con la escala del personaje en la escena.
	base *= Personaje.factor_escala_nodo(personaje)
	crear_onda(base * def.onda_radio_mult, def.onda_dano, def.onda_duracion, def)
	personaje._al_onda()


## Anillo de aire a ras de suelo, con el epicentro en los pies.
func crear_onda(radio: float, danio: float, duracion: float,
		ataque: DefinicionAtaque = null) -> void:
	var padre: Node = personaje.get_parent()
	if padre == null:
		return
	var onda: Node2D = ONDA.new()
	onda.set("radio", radio)
	onda.set("danio", danio)
	onda.set("duracion", duracion)
	onda.set("ataque", ataque)
	# La onda golpea al grupo contrario al lanzador. Así el héroe daña a
	# `enemigos` y el sparring a `heroe` sin duplicar el efecto.
	onda.set("grupo_objetivos", personaje.grupo_objetivos)
	onda.set("lanzador", personaje)
	onda.position = personaje.position
	padre.add_child(onda)
	padre.move_child(onda, 0)


## El cuerpo 3D avisa del final de la fase de golpe: cierra la ventana de daño.
## El encadenado espera al final del ataque completo (terminar_golpe).
func fin_golpe() -> void:
	ventana_activa = false
	t_ventana = 0.0


## Termina la animación de un golpe: recuperación, siguiente golpe o neutral.
func terminar_golpe() -> void:
	var p = personaje
	var rec := ataque_def.recuperacion
	if ataque_def.usa_ventanas():
		# La recuperación estándar ya la reproduce el cuerpo dentro del total.
		rec = 0.0
	else:
		# Ataques antiguos: recuperación larga en el último golpe del combo.
		var total_def := total_combo()
		var rec_final: float = p.recuperacion_tras_combo
		var c := combo_actual()
		if c and c.recuperacion_final >= 0.0:
			rec_final = c.recuperacion_final
		if ataque_actual >= total_def and total_def > 1:
			rec = rec_final
	if rec > 0.0:
		recuperacion = rec
		p.estados.accion = "recuperacion"
		t_recuperacion = 0.0
		cola_ataque = false
		ataque_actual = 0
		multiplicador_forzado = -1.0
		return
	# El combo encadena al acabar el ataque completo, con su recuperación ya
	# reproducida. Si el héroe recibe daño antes, la cola se limpia y no hay
	# segundo golpe.
	# Decisión de diseño: el siguiente golpe no empieza hasta el total; no se
	# cancela la recuperación ni se corta la animación del golpe actual.
	if cola_ataque and ataque_actual < total_combo():
		# El tercer golpe mantenido solo arranca con una pulsación prolongada.
		# Si el tercer click fue corto, se usa la variante corta del combo
		# (`attack3_simple`) sin onda; si no existe, el combo termina en dos.
		if ataque_actual == 2 and not p._permite_tercer_golpe():
			cola_ataque = false
			var c := combo_actual()
			if c and c.ataque_corto and empezar_ataque_def(c.ataque_corto, 3):
				return
			p.estados.accion = ""
			ataque_actual = 0
			multiplicador_forzado = -1.0
			return
		cola_ataque = false
		var siguiente := ataque_actual + 1
		if p.has_method("_siguiente_indice_encadenado"):
			var forzado = p.call("_siguiente_indice_encadenado", siguiente)
			if forzado is int and int(forzado) > 0:
				siguiente = int(forzado)
		if empezar_ataque(siguiente):
			p._limpiar_ataque_buffer()
			return
		# Sin stamina para el siguiente golpe: el combo termina aquí. El golpe
		# actual ya se reprodujo entero, así que no se corta ninguna animación.
	# Buffer de ataque (héroe): un clic de más durante la recuperación sale
	# como ataque suelto en cuanto termina el anterior, aunque no sea combo.
	var id_buffer: String = p._ataque_buffer_pendiente()
	if id_buffer != "" and empezar_ataque_id(id_buffer):
		return
	p.estados.accion = ""
	cola_ataque = false
	ataque_actual = 0
	multiplicador_forzado = -1.0


## Al acabar una voltereta con ataque pedido: estocada en la misma dirección de
## la rodada, con fase de reposo y marca de derrape en el suelo.
func atacar_tras_rodar() -> void:
	ataque_tras_rodar = false
	ataque_rodar_activo = true
	personaje.estados.accion = ""
	cola_ataque = false
	if not empezar_ataque(1, true, "estocada"):
		# Sin stamina no hay estocada ni marca de derrape: la rodada acaba.
		ataque_rodar_activo = false
		return
	_dejar_derrape()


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
	multiplicador_forzado = -1.0
	combo_def = null
	_seguimiento = Vector3.ZERO
	_mira_bloqueada = false
	_telegrafiado = false
	t_ataque = 0.0
	golpe_dado = false
	ventana_activa = false
	t_ventana = 0.0
	cola_ataque = false
	t_recuperacion = 0.0
	recuperacion = 0.0
	ataque_tras_rodar = false
	ataque_rodar_activo = false
	cargando = false
	t_carga = 0.0
	personaje.hitbox.reiniciar_golpe()
	var cuerpo = personaje.animacion.cuerpo
	if cuerpo:
		if cuerpo.has_method("reiniciar_ventana_carga"):
			cuerpo.call("reiniciar_ventana_carga")
		cuerpo.reposo_forzado = ""
		cuerpo.animacion_forzada = ""
		cuerpo.duracion_ataque = personaje.duracion_ataque
