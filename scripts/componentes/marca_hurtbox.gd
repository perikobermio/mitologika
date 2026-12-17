class_name MarcaHurtbox
extends Node2D
## Ayuda visual del modo debug: marca en rojo la hurtbox del personaje.
##
## Dibuja la misma zona que comprueba `Hitbox.alcanza`: `DefinicionZona` en el
## plano del suelo, desplazada y escalada por `factor_perspectiva` y por la
## escala del nodo del personaje en la escena, y proyectada a pantalla con
## ISO 2:1 (la Y se achata a la mitad, igual que el círculo del suelo). Es un
## nodo `top_level` para no heredar la escala/rotación del personaje y quedar
## por encima del sprite. Solo lee datos: no modifica la hurtbox ni participa en
## el combate.

const COLOR_RELLENO := Color(1.0, 0.08, 0.08, 0.24)
const COLOR_CONTORNO := Color(1.0, 0.12, 0.12, 0.92)
const GROSOR := 2.0
const COLOR_RELLENO_SELECCION := Color(1.0, 0.12, 0.12, 0.34)
const COLOR_CONTORNO_SELECCION := Color(1.0, 0.24, 0.16, 1.0)
const GROSOR_SELECCION := 3.0
## Segmentos del contorno de círculos y conos.
const PASOS := 40

## Hurtbox observada.
var hurtbox: Hurtbox
## Autoload del modo debug.
var _modo: Node


func configurar(h: Hurtbox, modo: Node) -> void:
	hurtbox = h
	_modo = modo
	name = "MarcaDebugHurtbox"
	top_level = true
	z_as_relative = false
	z_index = 100
	if not _modo.estado_cambiado.is_connected(_al_cambiar_modo):
		_modo.estado_cambiado.connect(_al_cambiar_modo)
	if _modo.has_signal("seleccion_cambiada") \
			and not _modo.seleccion_cambiada.is_connected(_al_cambiar_seleccion):
		_modo.seleccion_cambiada.connect(_al_cambiar_seleccion)
	_al_cambiar_modo(bool(_modo.activo))


func _al_cambiar_modo(activo: bool) -> void:
	visible = activo
	set_process(activo)
	if activo:
		_seguir_hurtbox()
		queue_redraw()


func _al_cambiar_seleccion(_personaje: Node) -> void:
	if visible:
		queue_redraw()


func _process(_delta: float) -> void:
	_seguir_hurtbox()
	queue_redraw()


## La marca vive en coordenadas de mundo, en los pies del personaje.
func _seguir_hurtbox() -> void:
	if hurtbox != null and is_instance_valid(hurtbox):
		global_position = hurtbox.global_position


## Escala total con la que se dibuja la hurtbox: perspectiva por profundidad,
## escala de la definición y escala del nodo del personaje en la escena.
func factor_dibujado() -> float:
	if hurtbox == null or hurtbox.personaje == null:
		return 1.0
	return float(hurtbox.personaje.factor_perspectiva) \
		* Personaje.factor_escala_nodo(hurtbox.personaje)


func _draw() -> void:
	if hurtbox == null or hurtbox.zona == null:
		return
	var zona := hurtbox.zona
	var factor := factor_dibujado()
	# La hurtbox se mide en el plano del suelo y se proyecta en isométrico 2:1.
	var centro := _al_suelo(zona.desplazamiento * factor)
	var sel: bool = _modo != null and _modo.seleccionado == hurtbox.personaje
	var relleno := COLOR_RELLENO_SELECCION if sel else COLOR_RELLENO
	var borde := COLOR_CONTORNO_SELECCION if sel else COLOR_CONTORNO
	var grosor := GROSOR_SELECCION if sel else GROSOR
	match zona.forma:
		DefinicionZona.Forma.CIRCULO:
			var radio := zona.radio * factor
			if radio <= 0.01:
				return
			var puntos := _puntos_elipse(centro, radio, radio * ControladorMovimiento.ISO)
			_pintar_poligono(puntos, relleno, borde, grosor)
		DefinicionZona.Forma.RECTANGULO:
			var tam := Vector2(zona.tamano.x * factor,
				zona.tamano.y * factor * ControladorMovimiento.ISO)
			if tam.x <= 0.01 or tam.y <= 0.01:
				return
			var rect := Rect2(centro - tam * 0.5, tam)
			draw_rect(rect, relleno, true)
			draw_rect(rect, borde, false, grosor)
		DefinicionZona.Forma.CONO:
			var radio := zona.radio * factor
			if radio <= 0.01:
				return
			var puntos := PackedVector2Array([centro])
			for i in range(PASOS + 1):
				var a := -zona.angulo + 2.0 * zona.angulo * float(i) / float(PASOS)
				puntos.append(centro + _al_suelo(Vector2.from_angle(a) * radio))
			_pintar_poligono(puntos, relleno, borde, grosor)


## Proyecta un vector del plano del suelo a la pantalla isométrica (2:1).
func _al_suelo(v: Vector2) -> Vector2:
	return ControladorMovimiento.suelo_a_pantalla(v)


## Contorno de la proyección isométrica de un círculo del suelo.
func _puntos_elipse(centro: Vector2, radio_x: float, radio_y: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in PASOS:
		var a := TAU * float(i) / float(PASOS)
		puntos.append(centro + Vector2(cos(a) * radio_x, sin(a) * radio_y))
	return puntos


func _cerrado(puntos: PackedVector2Array) -> PackedVector2Array:
	var cerrado := puntos.duplicate()
	if cerrado.size() > 0:
		cerrado.append(cerrado[0])
	return cerrado


func _pintar_poligono(puntos: PackedVector2Array, relleno: Color,
		color_borde: Color, grosor: float) -> void:
	draw_colored_polygon(puntos, relleno)
	draw_polyline(_cerrado(puntos), color_borde, grosor, true)
