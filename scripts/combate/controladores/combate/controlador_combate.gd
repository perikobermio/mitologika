class_name ControladorCombate3D
extends Node
## Ataques, ventanas de impacto, combos, stamina y detección de golpes con
## Area3D. El ataque es un compromiso: durante inicio/activo/recuperación no se
## puede iniciar otra acción salvo el siguiente golpe dentro de su ventana.

enum Fase { NINGUNA, INICIO, ACTIVO, RECUPERACION }

var _cuerpo: CharacterBody3D
var _stats: Estadisticas3D
var _maquina: MaquinaEstados3D
var _animador: ControladorAnimacion3D
var _estela: ControladorEstela3D
var _hitbox: Area3D
var _forma: CollisionShape3D
var _ataques: Array[DatosAtaque] = []

var _fase := Fase.NINGUNA
var _datos: DatosAtaque
var _indice := 0
var _t_fase := 0.0
var _t_total := 0.0
var _buffer := false
var _golpeados := {}


func configurar(
	cuerpo: CharacterBody3D,
	stats: Estadisticas3D,
	maquina: MaquinaEstados3D,
	animador: ControladorAnimacion3D,
	estela: ControladorEstela3D,
	hitbox: Area3D,
	forma: CollisionShape3D,
	ataques: Array[DatosAtaque]
) -> void:
	_cuerpo = cuerpo
	_stats = stats
	_maquina = maquina
	_animador = animador
	_estela = estela
	_hitbox = hitbox
	_forma = forma
	_ataques = ataques
	if _forma and _forma.shape:
		_forma.shape = _forma.shape.duplicate()
	if _hitbox:
		_hitbox.monitoring = false
		_hitbox.area_entered.connect(_al_entrar_area)


func intentar_ataque() -> void:
	if _maquina == null or _maquina.esta_muerto():
		return
	if _maquina.accion == MaquinaEstados3D.Accion.HIT \
			or _maquina.accion == MaquinaEstados3D.Accion.STUN:
		return
	# Si ya hay ataque, solo se bufferiza dentro de la ventana de combo.
	if _fase != Fase.NINGUNA:
		if _datos and _datos.siguiente and _t_total >= _datos.combo_inicio \
				and _t_total <= _datos.combo_fin:
			_buffer = true
		return
	if not _maquina.puede_atacar():
		return
	_empezar_ataque(0)


func procesar(delta: float) -> void:
	if _fase == Fase.NINGUNA:
		return
	_t_fase += delta
	_t_total += delta
	match _fase:
		Fase.INICIO:
			if _t_fase >= _datos.inicio:
				_entrar_activo()
		Fase.ACTIVO:
			_comprobar_golpes()
			if _estela:
				var p := clampf(_t_fase / maxf(_datos.activo, 0.001), 0.0, 1.0)
				var fuera := smoothstep(0.0, 0.06, p) * (1.0 - smoothstep(0.90, 1.0, p))
				_estela.actualizar(p, fuera)
			if _t_fase >= _datos.activo:
				_salir_activo()
				if _buffer and _datos.siguiente != null \
						and _stats.stamina >= _datos.siguiente.coste_stamina:
					_empezar_ataque(_indice + 1)
				else:
					_entrar_recuperacion()
		Fase.RECUPERACION:
			if _t_fase >= _datos.recuperacion:
				_terminar()


func cancelar_ataque() -> void:
	if _fase == Fase.NINGUNA:
		return
	_fase = Fase.NINGUNA
	_datos = null
	_buffer = false
	if _estela:
		_estela.ocultar()
	if _hitbox:
		_hitbox.set_deferred("monitoring", false)


func en_ataque() -> bool:
	return _fase != Fase.NINGUNA


func _empezar_ataque(indice: int) -> void:
	if indice < 0 or indice >= _ataques.size():
		return
	var datos := _ataques[indice]
	if datos == null:
		return
	if not _stats.gastar_stamina(datos.coste_stamina):
		if _cuerpo.has_method("_al_fallar_stamina"):
			_cuerpo._al_fallar_stamina()
		return
	_datos = datos
	_indice = indice
	_fase = Fase.INICIO
	_t_fase = 0.0
	_t_total = 0.0
	_buffer = false
	_golpeados.clear()
	if _hitbox:
		_hitbox.monitoring = false
	if _estela:
		_estela.empezar("attack%d" % (indice + 1))
	if _forma:
		_forma.position = Vector3(0.0, 1.0, datos.alcance)
		if _forma.shape is SphereShape3D:
			(_forma.shape as SphereShape3D).radius = datos.radio_golpe
	var acciones := [
		MaquinaEstados3D.Accion.ATTACK1,
		MaquinaEstados3D.Accion.ATTACK2,
		MaquinaEstados3D.Accion.ATTACK3,
	]
	_maquina.poner_accion(acciones[mini(indice, 2)])


func _entrar_activo() -> void:
	_fase = Fase.ACTIVO
	_t_fase = 0.0
	if _hitbox:
		_hitbox.monitoring = true


func _salir_activo() -> void:
	if _hitbox:
		_hitbox.monitoring = false


func _entrar_recuperacion() -> void:
	_fase = Fase.RECUPERACION
	_t_fase = 0.0
	if _estela:
		_estela.soltar()
	_maquina.poner_accion(MaquinaEstados3D.Accion.RECUPERACION)


func _terminar() -> void:
	_fase = Fase.NINGUNA
	_datos = null
	_buffer = false
	if _estela:
		_estela.ocultar()
	_maquina.poner_accion(MaquinaEstados3D.Accion.NEUTRAL)


func _comprobar_golpes() -> void:
	if _hitbox == null:
		return
	for area in _hitbox.get_overlapping_areas():
		_golpear_area(area)


func _al_entrar_area(area: Area3D) -> void:
	if _fase != Fase.ACTIVO:
		return
	_golpear_area(area)


func _golpear_area(area: Area3D) -> void:
	var objetivo := area.get_parent()
	if objetivo == null or objetivo == _cuerpo or _golpeados.has(objetivo):
		return
	if not objetivo.has_method("recibir_golpe"):
		return
	_golpeados[objetivo] = true
	objetivo.recibir_golpe(_datos.dano, _cuerpo, _datos)
	if _cuerpo.has_method("_al_conectar_golpe"):
		_cuerpo._al_conectar_golpe(objetivo, _datos)
