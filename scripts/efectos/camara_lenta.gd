extends Node
## Cámara lenta breve al arrancar la carga de un ataque enemigo.
##
## Vive como autoload (`CamaraLenta`): un único dueño de `Engine.time_scale`
## para que varios enemigos no apilen o pisen la ralentización. El tramo activo
## y el fundido de vuelta se miden en tiempo real (`Time.get_ticks_usec()`),
## porque `Engine.time_scale` también frena `_process` y los timers del juego.
##
## En headless (tests) se omite por defecto para no alterar las mediciones de
## tiempo de la lógica de combate; un test que quiera comprobarla activa
## `forzar_en_headless = true`.

## Segundos reales que tarda en volver a velocidad normal tras el tramo lento.
const RECUPERACION := 0.10

## Si es true, `pedir()` también actúa en ejecuciones headless (tests).
var forzar_en_headless := false

var _en_curso := false
var _escala := 1.0
var _inicio_us := 0
var _duracion := 0.0
var _headless := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	Engine.time_scale = 1.0


## Pide una ralentización de `duracion` segundos reales a `escala` (0.35 = casi
## 3× más lento). Si ya hay una en curso se ignora: no se encadenan ni acumulan.
func pedir(duracion: float, escala: float) -> bool:
	if _headless and not forzar_en_headless:
		return false
	if _en_curso or duracion <= 0.0 or escala <= 0.0 or escala >= 1.0:
		return false
	_duracion = duracion
	_escala = clampf(escala, 0.05, 1.0)
	_inicio_us = Time.get_ticks_usec()
	_en_curso = true
	Engine.time_scale = _escala
	return true


## Corta la ralentización y devuelve el tiempo a velocidad normal.
func cancelar() -> void:
	_en_curso = false
	_escala = 1.0
	Engine.time_scale = 1.0


## ¿Hay una cámara lenta en curso (incluido su fundido de salida)?
func activa() -> bool:
	return _en_curso


func _process(_delta: float) -> void:
	if not _en_curso:
		return
	var real := float(Time.get_ticks_usec() - _inicio_us) / 1_000_000.0
	if real < _duracion:
		return
	var k := clampf((real - _duracion) / maxf(RECUPERACION, 0.001), 0.0, 1.0)
	Engine.time_scale = lerpf(_escala, 1.0, k)
	if k >= 1.0:
		Engine.time_scale = 1.0
		_en_curso = false


func _exit_tree() -> void:
	cancelar()
