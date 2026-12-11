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


## Lee la ficha de IA del personaje y crea los componentes. Si no hay ficha,
## usa una percepción por defecto para que el esqueleto sea seguro y deja el
## modo en `LEGADO`.
func configurar(p: Personaje) -> void:
	personaje = p
	definicion = p.definicion.ia if p and p.definicion else null
	var def_percepcion: DefinicionPercepcion = DefinicionPercepcion.new()
	if definicion and definicion.percepcion:
		def_percepcion = definicion.percepcion
	percepcion = PercepcionEnemigo.new()
	percepcion.configurar(p, def_percepcion)
	memoria = MemoriaEnemigo.new()
	memoria.configurar(p, def_percepcion)
	modos = MaquinaModosIA.new()
	# Con ficha de IA el enemigo empieza patrullando. Sin ficha se queda en el
	# cerebro antiguo para no cambiar el comportamiento de `enemigo.tres`.
	modos.modo = MaquinaModosIA.PATRULLA if definicion else MaquinaModosIA.LEGADO


## Pipeline de 8.1: percepción → asimilar estímulos → memoria → transiciones.
## No mueve, no ataca y no cambia la acción del personaje.
func actualizar(delta: float) -> void:
	if personaje == null or modos == null:
		return
	if modos.modo == MaquinaModosIA.LEGADO:
		return
	if personaje.estados == null or personaje.estados.muerto:
		return
	percepcion.actualizar(delta)
	_asimilar_oido()
	memoria.actualizar(delta)
	# Se recuerda después de envejecer la memoria: así un delta grande (tests o
	# un tirón) no hace que el enemigo olvide justo cuando está viendo.
	if percepcion.visto and is_instance_valid(percepcion.objetivo):
		memoria.objetivo = percepcion.objetivo
		memoria.recordar(percepcion.objetivo.global_position)
	_transicionar()
	modos.actualizar(delta)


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

	# Un objetivo muerto o liberado deja de ser válido.
	if memoria.objetivo != null:
		if not is_instance_valid(memoria.objetivo) or bool(memoria.objetivo.get("_muerto")):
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
			_entrar_patrulla()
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
			and is_instance_valid(objetivo) and not bool(objetivo.get("_muerto")):
		# El objetivo heredado lleva confianza y posición: así caduca solo con
		# `olvido_segundos` en vez de quedar para siempre como referencia sin
		# rastro ni confianza.
		memoria.heredar(objetivo, pos, def.aggro_por_aliado)
	elif not percepcion.visto:
		memoria.estimar(pos, "alerta")
	if modos.modo != MaquinaModosIA.COMBATE:
		modos.cambiar(MaquinaModosIA.SOSPECHA)


## Avisa a los enemigos dentro del radio con la última posición conocida.
## No usa `call_group` para poder filtrar por distancia y excluirse.
func _alertar_aliados() -> void:
	if personaje == null or not personaje.is_inside_tree():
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
	return "IA[%s] modo=%s consciencia=%.2f objetivo=%s ultima=(%.0f, %.0f) ve=%s estimulo=%s" % [
		id, modo, consciencia, objetivo, ultima.x, ultima.y,
		"si" if visible else "no", estimulo if estimulo != "" else "-"
	]
