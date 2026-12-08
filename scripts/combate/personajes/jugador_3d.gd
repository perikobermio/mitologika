class_name Jugador3D
extends Combatiente3D
## Jugador: movimiento relativo a la cámara y ataque con buffer de combo.

const ACCIONES_TECLADO := {
	"ui_left": KEY_A,
	"ui_right": KEY_D,
	"ui_up": KEY_W,
	"ui_down": KEY_S,
}


func _ready() -> void:
	es_jugador = true
	super._ready()


func _configurar_control() -> void:
	_preparar_accion("atacar")
	_evento_tecla("atacar", KEY_SPACE)
	_evento_boton("atacar", JOY_BUTTON_A)
	_preparar_accion("correr")
	_evento_tecla("correr", KEY_SHIFT)
	_evento_eje("correr", JOY_AXIS_TRIGGER_RIGHT, 0.5)
	for accion in ACCIONES_TECLADO:
		if InputMap.has_action(accion):
			_evento_tecla(accion, ACCIONES_TECLADO[accion])


func _control(delta: float) -> void:
	var entrada := _leer_movimiento()
	var correr := Input.is_action_pressed("correr")
	movimiento.mover(entrada, correr, delta)
	if Input.is_action_just_pressed("atacar"):
		combate.intentar_ataque()


func _leer_movimiento() -> Vector2:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var stick := Vector2(
		Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	)
	if stick.length() > 0.2:
		v = stick
	return v.limit_length(1.0)


func _preparar_accion(nombre: String) -> void:
	if not InputMap.has_action(nombre):
		InputMap.add_action(nombre, 0.2)


func _evento_tecla(nombre: String, tecla: Key) -> void:
	for e in InputMap.action_get_events(nombre):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == tecla:
			return
	var ev := InputEventKey.new()
	ev.physical_keycode = tecla
	InputMap.action_add_event(nombre, ev)


func _evento_boton(nombre: String, boton: JoyButton) -> void:
	for e in InputMap.action_get_events(nombre):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == boton:
			return
	var ev := InputEventJoypadButton.new()
	ev.button_index = boton
	InputMap.action_add_event(nombre, ev)


func _evento_eje(nombre: String, eje: JoyAxis, umbral: float) -> void:
	for e in InputMap.action_get_events(nombre):
		if e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis == eje:
			return
	var ev := InputEventJoypadMotion.new()
	ev.axis = eje
	ev.axis_value = umbral
	InputMap.action_add_event(nombre, ev)
