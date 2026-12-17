class_name CerebroIA
extends RefCounted
## Orquestador de la IA enemiga: percepción → memoria → modo.
##
## En 8.1 ya decide el modo (patrulla, sospecha, investigar, combate) y avisa a
## los aliados, pero **no mueve ni ataca**: eso lo ejecuta `Enemigo` cuando el
## personaje está libre. La regla de la arquitectura se mantiene: la IA decide
## intenciones; `Personaje` y `MaquinaEstados` ejecutan y comprometen.
##
## Sin `DefinicionIA` el cerebro se queda en `LEGADO` y `actualizar()` no hace
## nada, para conservar el comportamiento de los enemigos antiguos.

var personaje: Personaje
var definicion: DefinicionIA
var percepcion: PercepcionEnemigo
var memoria: MemoriaEnemigo
var modos: MaquinaModosIA
var navegacion: NavegacionEnemigo
var tactica: MovimientoTacticoIA
## Coordinación de grupo: slots angulares y token de ataque. Con un enemigo
## solo no tiene efecto; con varios evita que se amontonen o ataquen todos a
## la vez. Vive aquí para que cada cerebro comparta la misma foto del grupo.
var coordinacion: CoordinacionGrupoIA
## Selector de ataque por utilidad (8.3 paso 4). Con `DefinicionCombateIA.perfiles`
## decide el golpe; sin perfiles queda vacío y `Enemigo` usa el sorteo legado.
var selector: SelectorAtaque
## Pila de intenciones (8.3 paso 5): planes de combo y secuencias que esperan
## a que el ataque en curso termine. Se actualiza cada frame mientras la IA
## está activa, también durante la acción `attack`.
var pila: PilaIntenciones
var def_movimiento: DefinicionMovimientoIA
var def_combate: DefinicionCombateIA
## Nivel de IA efectivo (1..20) de esta instancia. Sale de `DefinicionIA`;
## los componentes lo consultan vía `permite()` sin mutar la ficha.
var nivel_ia := NivelIA.DEFECTO
## Punto de origen al que vuelve el leash. Se fija en cada `configurar()` con la
## posición actual del personaje: los tests y las escenas lo reconfiguran al
## colocarlo, y al revivir se adopta el punto de reaparición como hogar.
var hogar := Vector2.ZERO
## Tiempo acumulado en modos de persecución/investigación para `leash_tiempo`.
var _t_combate := 0.0
## Última posición vista por el cerebro para detectar teletransportes/colocaciones
## de escena o tests: un salto mayor que el doble del leash no es persecución,
## es un spawn/reset, y reajusta el hogar en vez de disparar VOLVER.
var _ultima_pos := Vector2.INF
## Aviso de un solo uso para que `Enemigo` reinicie sus cooldowns al llegar.
var _volvio_a_casa := false
## Recursos por encuentro (8.4): huidas y curaciones que le quedan. Se recargan
## al configurar (revivir) y al volver a casa.
var huidas_restantes := 0
var curas_restantes := 0


## Lee la ficha de IA del personaje y crea los componentes. Si no hay ficha,
## usa una percepción por defecto para que el esqueleto sea seguro y deja el
## modo en `LEGADO`. Los subrecursos de movimiento y combate usan sus valores
## por defecto si el arquetipo no los declara.
func configurar(p: Personaje) -> void:
	personaje = p
	definicion = p.definicion.ia if p and p.definicion else null
	nivel_ia = NivelIA.normalizar(definicion.nivel_ia if definicion \
		else NivelIA.DEFECTO)
	var def_percepcion: DefinicionPercepcion = DefinicionPercepcion.new()
	if definicion and definicion.percepcion:
		def_percepcion = definicion.percepcion
	percepcion = PercepcionEnemigo.new()
	percepcion.configurar(p, def_percepcion)
	memoria = MemoriaEnemigo.new()
	memoria.configurar(p, def_percepcion)
	modos = MaquinaModosIA.new()
	def_movimiento = definicion.movimiento if definicion and definicion.movimiento \
		else DefinicionMovimientoIA.new()
	def_combate = definicion.combate if definicion and definicion.combate \
		else DefinicionCombateIA.new()
	var semilla := definicion.semilla if definicion else 0
	if semilla == 0 and p:
		semilla = absi(p.get_instance_id())
	navegacion = NavegacionEnemigo.new()
	navegacion.configurar(p, def_movimiento)
	if p:
		hogar = p.global_position
		_ultima_pos = p.global_position
	navegacion.fijar_hogar(hogar)
	tactica = MovimientoTacticoIA.new()
	tactica.configurar(p, def_combate, semilla, nivel_ia)
	selector = SelectorAtaque.new()
	# RNG propio del selector: misma semilla base desplazada para no acoplar
	# las tiradas de ataque con las de movimiento/defensa.
	selector.configurar(p, def_combate, semilla + 104729, nivel_ia)
	pila = PilaIntenciones.new()
	coordinacion = CoordinacionGrupoIA.new()
	coordinacion.configurar(p, def_combate, nivel_ia)
	_t_combate = 0.0
	_volvio_a_casa = false
	recargar_recursos()
	# Con ficha de IA el enemigo empieza patrullando. Sin ficha se queda en el
	# cerebro antiguo para no cambiar el comportamiento de una ficha sin IA.
	modos.modo = MaquinaModosIA.PATRULLA if definicion else MaquinaModosIA.LEGADO


## ¿La IA tiene desbloqueado el rasgo `rasgo` para su nivel actual?
func permite(rasgo: String) -> bool:
	return NivelIA.permite(nivel_ia, rasgo)


## Pipeline de 8.1: percepción → asimilar estímulos → memoria → transiciones.
## No mueve, no ataca y no cambia la acción del personaje.
func actualizar(delta: float) -> void:
	if personaje == null or modos == null:
		return
	if modos.modo == MaquinaModosIA.LEGADO:
		return
	if personaje.estados == null or personaje.estados.muerto:
		return
	if selector:
		selector.actualizar(delta)
	percepcion.actualizar(delta)
	_asimilar_oido()
	memoria.actualizar(delta)
	# Se recuerda después de envejecer la memoria: así un delta grande (tests o
	# un tirón) no hace que el enemigo olvide justo cuando está viendo.
	if percepcion.visto and is_instance_valid(percepcion.objetivo):
		memoria.objetivo = percepcion.objetivo
		memoria.recordar(percepcion.objetivo.global_position)
	_detectar_teleporte()
	_acumular_combate(delta)
	_transicionar()
	modos.actualizar(delta)
	if pila:
		pila.actualizar(delta)


## Reajusta el hogar si el personaje saltó de golpe (colocación de escena, test
## o reaparición). Sin esto, mover al enemigo a otra zona antes de reconfigurar
## dispararía el leash y borraría la percepción en el frame siguiente.
func _detectar_teleporte() -> void:
	if personaje == null:
		return
	var pos := personaje.global_position
	if _ultima_pos != Vector2.INF:
		var salto := pos.distance_to(_ultima_pos)
		var umbral := maxf(def_movimiento.leash_radio * 2.0, 250.0) \
			if def_movimiento.leash_radio > 0.0 else INF
		if salto > umbral:
			hogar = pos
			if navegacion:
				navegacion.fijar_hogar(pos)
	_ultima_pos = pos


## Suma tiempo en modos de persecución. `leash_tiempo` limita cuánto puede
## durar una persecución aunque el héroe no se aleje del hogar.
func _acumular_combate(delta: float) -> void:
	if modos.modo in [
			MaquinaModosIA.COMBATE, MaquinaModosIA.INVESTIGAR, MaquinaModosIA.SOSPECHA,
			MaquinaModosIA.HUIR]:
		_t_combate += maxf(delta, 0.0)
	else:
		_t_combate = 0.0


## Copia el oído a la memoria. La vista se recuerda después de envejecer la
## memoria, para no perder al objetivo por un delta grande.
func _asimilar_oido() -> void:
	if not percepcion.oido_nuevo:
		return
	percepcion.oido_nuevo = false
	# En COMBATE el oído es la señal de que se ha perdido de vista: se investiga
	# el ruido en vez de seguir tras una posición vieja. Sin esta salida, oír al
	# héroe mantenía el modo COMBATE hasta agotar `olvido_segundos` y no se
	# investigaba el sonido nuevo.
	if modos.modo == MaquinaModosIA.COMBATE and not percepcion.visto:
		memoria.estimar(percepcion.estimulo_pos, percepcion.estimulo_tipo)
		memoria.iniciar_busqueda(_def().memoria_segundos)
		modos.cambiar(MaquinaModosIA.INVESTIGAR)
		return
	# Mientras investiga, un sonido no le cambia el destino: evita que el
	# enemigo siga los pasos del héroe como si lo viera.
	if modos.modo == MaquinaModosIA.INVESTIGAR:
		return
	memoria.estimar(percepcion.estimulo_pos, percepcion.estimulo_tipo)
	if modos.modo in [MaquinaModosIA.PATRULLA, MaquinaModosIA.DORMIDO, MaquinaModosIA.VOLVER]:
		modos.cambiar(MaquinaModosIA.SOSPECHA)


## Transiciones de la HFSM. La vista y el daño son las únicas fuentes que
## confirman objetivo; el oído y las alertas solo elevan la sospecha.
func _transicionar() -> void:
	var def := _def()
	var vio := percepcion.visto
	var c := percepcion.consciencia
	var modo := modos.modo

	# VOLVER es el único modo que no puede encadenar otra transición de leash:
	# o sigue caminando a casa o, al llegar, recupera y vuelve a patrullar.
	if modo == MaquinaModosIA.VOLVER:
		if personaje.global_position.distance_to(hogar) <= def_movimiento.radio_llegada:
			_llegar_a_casa()
		return
	if modo != MaquinaModosIA.DORMIDO and _debe_volver():
		_entrar_volver()
		return
	# La huida manda sobre la vista: ver al objetivo no la corta.
	if modo == MaquinaModosIA.HUIR:
		_seguir_huida()
		return
	if modo == MaquinaModosIA.COMBATE and _debe_huir():
		_entrar_huida()
		return

	# Un objetivo muerto o liberado deja de ser válido.
	if memoria.objetivo != null:
		if _esta_muerto(memoria.objetivo):
			memoria.olvidar()

	if vio and is_instance_valid(percepcion.objetivo):
		if c >= def.alerta_umbral or modo == MaquinaModosIA.INVESTIGAR:
			_entrar_combate()
			return
		if c >= def.sospecha_umbral and modo in [
				MaquinaModosIA.PATRULLA, MaquinaModosIA.DORMIDO, MaquinaModosIA.VOLVER]:
			modos.cambiar(MaquinaModosIA.SOSPECHA)
		return

	# Sin vista confirmada.
	if modo == MaquinaModosIA.COMBATE:
		# Un único reloj: se sale de COMBATE cuando la memoria deja de tener
		# objetivo o confianza, no cuando baja la consciencia. El oído puede
		# mantener la consciencia alta sin que el enemigo vea nada.
		if memoria.objetivo == null or memoria.confianza <= 0.0:
			_entrar_investigar()
		return
	if modo == MaquinaModosIA.INVESTIGAR:
		if memoria.presupuesto_busqueda <= 0.0:
			_terminar_investigacion()
		return
	if modo == MaquinaModosIA.SOSPECHA:
		# Reacción humana: no se lanza a investigar en el mismo frame del ruido.
		if modos.t_modo >= def.reaccion_retardo:
			if memoria.tiene_rastro:
				_entrar_investigar()
			else:
				_entrar_patrulla()
		return
	if c >= def.sospecha_umbral:
		modos.cambiar(MaquinaModosIA.SOSPECHA)


## ¿Toca abandonar la persecución? Tres disparadores independientes: radio de
## leash, presupuesto de tiempo en combate y atasco persistente.
func _debe_volver() -> bool:
	if personaje == null or def_movimiento == null:
		return false
	if def_movimiento.leash_radio > 0.0 \
			and personaje.global_position.distance_to(hogar) > def_movimiento.leash_radio:
		return true
	if def_movimiento.leash_tiempo > 0.0 \
			and _t_combate > def_movimiento.leash_tiempo:
		return true
	return navegacion != null and def_movimiento.atasco_volver and navegacion.atascado()


## Entra en VOLVER soltando el objetivo y el rastro. El enemigo dejará de
## perseguir la última posición y caminará a `hogar`.
func _entrar_volver() -> void:
	memoria.olvidar()
	memoria.terminar_busqueda()
	percepcion.consciencia = 0.0
	if navegacion:
		navegacion.reiniciar_atasco()
	_t_combate = 0.0
	modos.cambiar(MaquinaModosIA.VOLVER)


## Al llegar a casa: se cura (si la ficha lo permite), se limpia la memoria y
## se vuelve a patrullar. El aviso `_volvio_a_casa` lo consume `Enemigo` para
## reiniciar `cooldown_ataque` y el ritmo estático. No mueve al personaje.
func _llegar_a_casa() -> void:
	if def_movimiento.curar_al_volver and personaje:
		personaje.estadisticas.curar_todo(true)
	recargar_recursos()
	percepcion.consciencia = 0.0
	memoria.olvidar()
	memoria.terminar_busqueda()
	if navegacion:
		navegacion.reiniciar_atasco()
	_t_combate = 0.0
	_volvio_a_casa = true
	modos.cambiar(MaquinaModosIA.PATRULLA)


## ¿Se acaba de llegar a casa? Devuelve true una sola vez.
func consumir_volvio_a_casa() -> bool:
	var volvio := _volvio_a_casa
	_volvio_a_casa = false
	return volvio


func _entrar_combate() -> void:
	if not is_instance_valid(percepcion.objetivo):
		return
	memoria.objetivo = percepcion.objetivo
	memoria.recordar(percepcion.objetivo.global_position)
	if modos.modo == MaquinaModosIA.COMBATE:
		return
	modos.cambiar(MaquinaModosIA.COMBATE)
	_alertar_aliados()


func _entrar_investigar() -> void:
	if not memoria.tiene_rastro:
		_entrar_patrulla()
		return
	memoria.iniciar_busqueda(_def().memoria_segundos)
	modos.cambiar(MaquinaModosIA.INVESTIGAR)


## Fin de la búsqueda sin encontrar a nadie (objetivo muerto, desaparecido o
## perdido). Si quedó lejos de su zona, vuelve a casa (y se cura allí si la
## ficha lo permite); si no, retoma la patrulla en el sitio.
func _terminar_investigacion() -> void:
	var margen := def_movimiento.patrulla_radio + def_movimiento.radio_llegada * 2.0
	if personaje and personaje.global_position.distance_to(hogar) > margen:
		_entrar_volver()
		return
	_entrar_patrulla()


# ---------------------------------------------------------------- Huida ----

## Recarga huidas y curaciones del encuentro desde la ficha de combate.
func recargar_recursos() -> void:
	huidas_restantes = maxi(def_combate.huidas_max, 0) if def_combate else 0
	curas_restantes = maxi(def_combate.curar_usos, 0) if def_combate else 0


## Fracción de vida actual (0..1).
func fraccion_vida() -> float:
	if personaje == null or personaje.vida_max <= 0.0:
		return 1.0
	return clampf(personaje.vida / personaje.vida_max, 0.0, 1.0)


## ¿Toca huir? Solo con `huir_salud` > 0, huidas disponibles, un objetivo vivo
## y la vida por debajo del umbral. Un estático nunca huye.
func _debe_huir() -> bool:
	if def_combate == null or def_combate.huir_salud <= 0.0 or huidas_restantes <= 0:
		return false
	if not permite(NivelIA.SUPERVIVENCIA):
		return false
	if personaje == null or bool(personaje.get("estatico")):
		return false
	if _esta_muerto(memoria.objetivo):
		return false
	return fraccion_vida() < def_combate.huir_salud


func _entrar_huida() -> void:
	huidas_restantes -= 1
	if navegacion:
		navegacion.reiniciar_atasco()
	modos.cambiar(MaquinaModosIA.HUIR)


## La huida siempre termina: al curarse por encima del umbral, al agotar
## `huir_duracion` o si el objetivo muere/desaparece.
func _seguir_huida() -> void:
	if _esta_muerto(memoria.objetivo):
		memoria.olvidar()
		_entrar_investigar()
		return
	var curado := fraccion_vida() >= def_combate.huir_salud
	if curado or modos.t_modo >= maxf(def_combate.huir_duracion, 0.0):
		modos.cambiar(MaquinaModosIA.COMBATE)


## Consume una curación (la ejecuta `Enemigo` tras `curar_tiempo` quieto).
func consumir_cura() -> bool:
	if curas_restantes <= 0 or not permite(NivelIA.SUPERVIVENCIA):
		return false
	curas_restantes -= 1
	return true


func _entrar_patrulla() -> void:
	# Al volver a patrullar se descarta el rastro investigado: si no, un
	# `tiene_rastro` viejo haría que el enemigo reinvestigara esa posición
	# indefinidamente.
	memoria.terminar_busqueda()
	modos.cambiar(MaquinaModosIA.PATRULLA)


## Recibir daño confirma al atacante como objetivo y alerta a los aliados.
func recibir_dano(_cantidad: float, atacante: Node) -> void:
	if personaje == null or modos == null or modos.modo == MaquinaModosIA.LEGADO:
		return
	if personaje.estados == null or personaje.estados.muerto:
		return
	if not is_instance_valid(atacante) or not (atacante is Node2D):
		return
	var grupo := ""
	if personaje.definicion:
		grupo = personaje.definicion.grupo_objetivos
	if grupo != "" and not atacante.is_in_group(grupo):
		return
	percepcion.consciencia = maxf(percepcion.consciencia, _def().aggro_por_dano)
	memoria.objetivo = atacante
	memoria.recordar((atacante as Node2D).global_position)
	# Huyendo, un golpe no lo devuelve al combate: sigue alejándose.
	if modos.modo == MaquinaModosIA.HUIR:
		return
	_t_combate = 0.0
	if navegacion:
		navegacion.reiniciar_atasco()
	modos.cambiar(MaquinaModosIA.COMBATE)
	_alertar_aliados()


## Alerta de un aliado. Llega una posición conocida, no la posición real del
## héroe, y como mucho sube la consciencia a `aggro_por_aliado`: el receptor
## sospecha e investiga, pero no entra en combate ni retransmite el aviso.
func recibir_alerta(pos: Vector2, objetivo: Node2D, fuerza: float, fuente: Node) -> void:
	if personaje == null or modos == null or modos.modo == MaquinaModosIA.LEGADO:
		return
	if fuente == personaje:
		return
	var def := _def()
	if is_instance_valid(fuente) and fuente is Node2D:
		var dist := personaje.global_position.distance_to((fuente as Node2D).global_position)
		if dist > def.radio_alerta_aliados:
			return
	var tope := maxf(0.0, minf(fuerza, def.alerta_umbral - 0.001))
	percepcion.consciencia = maxf(percepcion.consciencia, tope)
	if memoria.objetivo == null and def.heredar_objetivo \
			and is_instance_valid(objetivo) and not _esta_muerto(objetivo):
		# El objetivo heredado lleva confianza y posición: así caduca solo con
		# `olvido_segundos` en vez de quedar para siempre como referencia sin
		# rastro ni confianza.
		memoria.heredar(objetivo, pos, def.aggro_por_aliado)
	elif not percepcion.visto:
		memoria.estimar(pos, "alerta")
	if modos.modo != MaquinaModosIA.COMBATE:
		modos.cambiar(MaquinaModosIA.SOSPECHA)


## Llamada de refuerzos de un aliado que ha muerto en `pos` a manos de
## `objetivo`. Quien no está ya peleando acude a investigar el sitio y hereda
## al asesino (si la percepción lo permite); al verlo entra en combate. No
## recibe la posición real del objetivo, solo el lugar de la muerte.
func recibir_refuerzo(pos: Vector2, objetivo: Node2D, fuente: Node) -> void:
	if personaje == null or modos == null or modos.modo == MaquinaModosIA.LEGADO:
		return
	if fuente == personaje or personaje.estados == null or personaje.estados.muerto:
		return
	if modos.modo in [MaquinaModosIA.COMBATE, MaquinaModosIA.HUIR]:
		return
	var def := _def()
	percepcion.consciencia = maxf(percepcion.consciencia, def.alerta_umbral - 0.001)
	if def.heredar_objetivo and is_instance_valid(objetivo) and not _esta_muerto(objetivo):
		memoria.heredar(objetivo, pos, def.aggro_por_aliado)
	else:
		memoria.estimar(pos, "refuerzo")
	memoria.iniciar_busqueda(def.memoria_segundos)
	_t_combate = 0.0
	modos.cambiar(MaquinaModosIA.INVESTIGAR)


## Al morir: suelta el token y vacía la pila de intenciones. La percepción y
## la memoria se quedan como estaban; el sparring las limpia al revivir.
func al_morir() -> void:
	if pila:
		pila.limpiar()
	if coordinacion:
		coordinacion.liberar_token()


## Avisa a los enemigos dentro del radio con la última posición conocida.
## No usa `call_group` para poder filtrar por distancia y excluirse.
func _alertar_aliados() -> void:
	if personaje == null or not personaje.is_inside_tree() or not permite(NivelIA.GRUPO):
		return
	var arbol := personaje.get_tree()
	if arbol == null:
		return
	var def := _def()
	var radio := def.radio_alerta_aliados
	var pos := memoria.ultima_pos
	var obj := memoria.objetivo
	var fuerza := def.aggro_por_aliado
	for e in arbol.get_nodes_in_group("enemigos"):
		if e == personaje or not is_instance_valid(e) or not (e is Node2D):
			continue
		if not e.has_method("recibir_alerta"):
			continue
		if personaje.global_position.distance_to((e as Node2D).global_position) > radio:
			continue
		e.call("recibir_alerta", pos, obj, fuerza, personaje)


func _def() -> DefinicionPercepcion:
	if percepcion and percepcion.definicion:
		return percepcion.definicion
	return DefinicionPercepcion.new()


## ¿El objetivo está muerto? Acepta cualquier `Node2D`: los personajes exponen
## `_muerto`, pero un objetivo de prueba (o un nodo sin esa propiedad) no debe
## provocar un error de `bool(null)`.
func _esta_muerto(obj: Node) -> bool:
	if obj == null or not is_instance_valid(obj):
		return true
	var muerto = obj.get("_muerto")
	return muerto != null and bool(muerto)


## ¿Manda todavía el cerebro antiguo? Cierto si no hay `DefinicionIA` o si la
## máquina de modos está en `LEGADO`.
func usando_legado() -> bool:
	if definicion == null or modos == null:
		return true
	return modos.modo == MaquinaModosIA.LEGADO


## Resumen corto para debug y tests.
func resumen() -> String:
	var modo := MaquinaModosIA.LEGADO
	if modos:
		modo = modos.modo
	var consciencia := 0.0
	var visible := false
	var estimulo := ""
	if percepcion:
		consciencia = percepcion.consciencia
		visible = percepcion.visto
		estimulo = percepcion.estimulo_tipo
	var objetivo := "ninguno"
	if memoria and is_instance_valid(memoria.objetivo):
		objetivo = String(memoria.objetivo.name)
	var ultima := Vector2.ZERO
	if memoria:
		ultima = memoria.ultima_pos
	var id := "legado"
	if definicion:
		id = definicion.id
	return "IA[%s nivel=%s modo=%s consciencia=%.2f objetivo=%s ultima=(%.0f, %.0f) ve=%s estimulo=%s]" % [
		id, NivelIA.resumen(nivel_ia), modo, consciencia, objetivo, ultima.x, ultima.y,
		"si" if visible else "no", estimulo if estimulo != "" else "-"
	]
