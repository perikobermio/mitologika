class_name DestelloTelegrafia
extends Node2D
## Telegrafía de un ataque (fase IA 8.3): un destello breve de cuatro puntas
## sobre la cabeza del atacante al empezar la carga del golpe.
##
## - Blanco: el golpe admite parry.
## - Rojo: no lo admite (rodar o apartarse).
##
## Es solo representación: lo crea `ControladorCombate` al llegar el momento
## de la telegrafía y se borra solo al terminar. Sigue al atacante y se coloca
## sobre la cabeza real del modelo 3D (`Cuerpo3D.punto_cabeza()`); sin modelo,
## a la estatura estándar.

const COLOR_PARRY := Color(1.0, 0.97, 0.88)
const COLOR_PELIGRO := Color(1.0, 0.16, 0.12)

## Personaje que ataca.
var objetivo: Node2D
## ¿El golpe admite parry? (blanco) Si no, rojo.
var parryable := true
## Segundos que dura el destello.
var duracion := 0.25
## Radio de las puntas a escala 1 (píxeles).
var tamano := 9.0
## Separación sobre la cabeza (píxeles a escala 1).
var margen := 6.0

var _t := 0.0


func _ready() -> void:
	z_index = 100
	z_as_relative = false
	_compensar_canvas_modulate.call_deferred()
	_colocar()


func _process(delta: float) -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		queue_free()
		return
	_t += delta
	if _t >= duracion:
		queue_free()
		return
	_colocar()
	queue_redraw()


func color() -> Color:
	return COLOR_PARRY if parryable else COLOR_PELIGRO


func _colocar() -> void:
	if objetivo == null or not is_instance_valid(objetivo):
		return
	var f := 1.0
	var fp = objetivo.get("factor_perspectiva")
	if fp != null:
		f = float(fp)
	var cabeza := Vector2.INF
	var anim = objetivo.get("animacion")
	if anim and anim.cuerpo and anim.cuerpo.has_method("punto_cabeza"):
		cabeza = anim.cuerpo.punto_cabeza()
	if cabeza == Vector2.INF:
		cabeza = objetivo.global_position + Vector2(0.0, -Personaje.ESTATURA * f)
	global_position = cabeza + Vector2(0.0, -margen * f)
	scale = Vector2(f, f)


## Crece deprisa, se encoge y se apaga; gira un poco para que brille.
func _draw() -> void:
	var k := clampf(_t / maxf(duracion, 0.001), 0.0, 1.0)
	var crecer := minf(k / 0.25, 1.0)
	var r := tamano * (0.4 + 0.8 * ease(crecer, 0.4)) * (1.0 - 0.35 * k)
	var c := color()
	c.a = 1.0 - ease(k, 2.2)
	var giro := k * 0.6
	for i in 4:
		var a := giro + i * PI * 0.5
		var punta := Vector2.from_angle(a) * r
		var lado := Vector2.from_angle(a + PI * 0.5) * r * 0.16
		draw_colored_polygon(PackedVector2Array([lado, punta, -lado, Vector2.ZERO]), c)
	# El núcleo sigue el color de la estrella: blanco con parry, rojo si no.
	var nucleo := c.lightened(0.6)
	nucleo.a = c.a
	draw_circle(Vector2.ZERO, r * 0.22, nucleo)


## La escena atenúa el mundo con `CanvasModulate` (noche): se compensa para
## que el aviso se lea igual que el HUD (mismo criterio que BarraEnemigo).
func _compensar_canvas_modulate() -> void:
	var raiz := get_tree().current_scene
	if raiz == null:
		raiz = get_tree().root
	var mods := raiz.find_children("*", "CanvasModulate", true, false)
	if mods.is_empty():
		return
	var c: Color = mods[0].color
	self_modulate = Color(1.0 / maxf(c.r, 0.05), 1.0 / maxf(c.g, 0.05),
		1.0 / maxf(c.b, 0.05), 1.0)
