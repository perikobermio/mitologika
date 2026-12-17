class_name MarcaAtaque
extends Node2D
## Ayuda visual del modo debug: zona de golpe del ataque en curso.
##
## Mientras el personaje ataca dibuja la misma zona que comprueba
## `Hitbox.alcanza` para el ataque actual (`DefinicionAtaque.zona`) en el plano
## del suelo, proyectada a pantalla con ISO 2:1: un círculo se ve como elipse
## achatada y un cono se orienta hacia la mirada de suelo. El desplazamiento se
## escala por `factor_profundidad` del atacante multiplicado por la escala de su
## nodo en la escena. Se marca más fuerte durante la ventana de golpe activa
## (`ventana_activa`) para ver exactamente hasta dónde reparte daño. No modifica
## el ataque ni la hitbox.

const COLOR_RELLENO := Color(1.0, 0.58, 0.12, 0.16)
const COLOR_CONTORNO := Color(1.0, 0.66, 0.18, 0.9)
const GROSOR := 2.0
const COLOR_RELLENO_ACTIVO := Color(1.0, 0.48, 0.08, 0.30)
const COLOR_CONTORNO_ACTIVO := Color(1.0, 0.78, 0.2, 1.0)
const GROSOR_ACTIVO := 3.0
const PASOS := 40

## Hitbox observada.
var hitbox: Hitbox
## Autoload del modo debug.
var _modo: Node


func configurar(h: Hitbox, modo: Node) -> void:
	hitbox = h
	_modo = modo
	name = "MarcaDebugAtaque"
	top_level = true
	z_as_relative = false
	z_index = 99
	if not _modo.estado_cambiado.is_connected(_al_cambiar_modo):
		_modo.estado_cambiado.connect(_al_cambiar_modo)
	for senal in ["seleccion_cambiada", "ataque_cambiado"]:
		if _modo.has_signal(senal) and not _modo.is_connected(senal, _al_cambiar_fijado):
			_modo.connect(senal, _al_cambiar_fijado)
	_al_cambiar_modo(bool(_modo.activo))


func _al_cambiar_modo(activo: bool) -> void:
	set_process(activo)
	if not activo:
		visible = false
	else:
		_actualizar_vista()


func _al_cambiar_fijado(_valor = null) -> void:
	if _modo != null and bool(_modo.activo):
		_actualizar_vista()


func _process(_delta: float) -> void:
	_actualizar_vista()


func _actualizar_vista() -> void:
	var def := _definicion_mostrada()
	if def == null:
		visible = false
		return
	_seguir_personaje()
	visible = true
	queue_redraw()


## Ataque cuya zona se enseña: el que se está ejecutando o, si el personaje
## está seleccionado en debug con un ataque elegido, ese ataque siempre visible
## como vista previa (también entre golpes).
func _definicion_mostrada() -> DefinicionAtaque:
	var actual := _ataque_actual()
	if actual != null:
		return actual
	if _modo == null or not bool(_modo.activo):
		return null
	if hitbox == null or hitbox.personaje == null:
		return null
	if _modo.get("seleccionado") != hitbox.personaje:
		return null
	if not bool(_modo.get("ataque_fijado")):
		return null
	var elegido = _modo.call("ataque_actual")
	return elegido as DefinicionAtaque if elegido is DefinicionAtaque else null


func _seguir_personaje() -> void:
	if hitbox != null and hitbox.personaje is Node2D:
		global_position = (hitbox.personaje as Node2D).global_position


## Ataque en curso del personaje, o null si no está atacando.
func _ataque_actual() -> DefinicionAtaque:
	if hitbox == null or hitbox.personaje == null:
		return null
	var p = hitbox.personaje
	var estados = p.get("estados")
	if estados == null or String(estados.accion) != "attack":
		return null
	var combate = p.get("combate")
	if combate == null:
		return null
	var def = combate.ataque_def
	return def as DefinicionAtaque if def is DefinicionAtaque else null


## Región de la zona del ataque actual en coordenadas locales del personaje:
## { "forma", "centro", "radio", "angulo", "tamano", "dir", "puntos",
##   "activo" }. Devuelve {} si no hay ataque.
func zona_actual() -> Dictionary:
	var en_curso := _ataque_actual()
	var def := _definicion_mostrada()
	if def == null or hitbox == null or hitbox.personaje == null:
		return {}
	var p = hitbox.personaje
	var zona: DefinicionZona = def.zona
	if zona == null:
		zona = DefinicionZona.new()
		zona.forma = DefinicionZona.Forma.CONO
		zona.radio = float(p.alcance_golpe)
		zona.angulo = acos(-0.15)
	var f := 1.0
	var fp = p.get("factor_profundidad")
	if fp != null:
		f = maxf(float(fp), 0.05)
	f *= Personaje.factor_escala_nodo(p)
	var mov = p.get("movimiento")
	var mira := float(mov.mira) if mov != null else 0.0
	var dir_suelo := ControladorMovimiento.vector_de(mira)
	var dir := ControladorMovimiento.direccion_pantalla(mira).normalized()
	# Centro y radio viven en el plano del suelo; los puntos se proyectan a
	# pantalla con ISO (la Y se achata a la mitad, respetando la isométrica).
	var centro := ControladorMovimiento.suelo_a_pantalla(zona.desplazamiento * f)
	var radio := zona.radio * f
	var puntos := PackedVector2Array()
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			if radio > 0.01:
				for i in PASOS:
					var a := TAU * float(i) / float(PASOS)
					puntos.append(centro + _al_suelo(Vector2.from_angle(a) * radio))
		DefinicionZona.Forma.CONO:
			if radio > 0.01:
				var pasos := maxi(PASOS, 8)
				puntos.append(centro)
				for i in range(pasos + 1):
					var off := -zona.angulo + 2.0 * zona.angulo * float(i) / float(pasos)
					puntos.append(centro + _al_suelo(dir_suelo.rotated(off) * radio))
		DefinicionZona.Forma.RECTANGULO:
			var tam := zona.tamano * f
			if tam.x > 0.01 and tam.y > 0.01:
				var right := Vector2(-dir_suelo.y, dir_suelo.x)
				var hf: Vector2 = dir_suelo * (tam.x * 0.5)
				var hr: Vector2 = right * (tam.y * 0.5)
				for esquina in [-hf - hr, -hf + hr, hf + hr, hf - hr]:
					puntos.append(centro + _al_suelo(esquina))
	var combate = p.get("combate")
	var activo := false
	if combate != null and en_curso != null:
		activo = bool(combate.get("ventana_activa"))
		if not activo and bool(combate.get("golpe_dado")) \
				and not bool(combate.call("en_recuperacion")):
			activo = true
	return {
		"forma": zona.forma, "centro": centro, "radio": radio,
		"angulo": zona.angulo,
		"grados": rad_to_deg(zona.angulo * 2.0),
		"tamano": zona.tamano * f, "dir": dir, "dir_suelo": dir_suelo,
		"puntos": puntos, "activo": activo,
		"vista_previa": en_curso == null,
	}


## Proyecta un vector del plano del suelo a la pantalla isométrica (2:1).
func _al_suelo(v: Vector2) -> Vector2:
	return ControladorMovimiento.suelo_a_pantalla(v)


func _draw() -> void:
	var datos := zona_actual()
	if datos.is_empty():
		return
	var puntos: PackedVector2Array = datos.puntos
	if puntos.size() < 3:
		return
	var activo := bool(datos.activo)
	var relleno := COLOR_RELLENO_ACTIVO if activo else COLOR_RELLENO
	var borde := COLOR_CONTORNO_ACTIVO if activo else COLOR_CONTORNO
	var grosor := GROSOR_ACTIVO if activo else GROSOR
	draw_colored_polygon(puntos, relleno)
	var cerrado := puntos.duplicate()
	cerrado.append(puntos[0])
	draw_polyline(cerrado, borde, grosor, true)
	# En cono, eje central y apertura en grados para leer el ángulo de un vistazo.
	if int(datos.forma) == DefinicionZona.Forma.CONO:
		var centro: Vector2 = datos.centro
		var dir_suelo: Vector2 = datos.dir_suelo
		var radio: float = datos.radio
		var eje: Vector2 = _al_suelo(dir_suelo * radio)
		if eje.length() > 0.001:
			draw_line(centro, centro + eje,
				Color(borde.r, borde.g, borde.b, 0.5), maxf(1.0, grosor * 0.5), true)
			var fuente := ThemeDB.fallback_font
			if fuente != null:
				var pos := centro + eje * 0.55 + Vector2(4.0, -4.0)
				draw_string(fuente, pos, "%d°" % roundi(float(datos.grados)),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 12, borde)
