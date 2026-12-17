extends Node
## Panel de ajustes en vivo.
##
## En ejecuciones de depuración con ventana (no en tests headless) abre el
## servidor del panel en `http://127.0.0.1:8787`. Al guardar un `.tres`, el
## servidor valida el recurso y llama a `RecargaEnVivo` para aplicarlo a los
## personajes que ya están en la escena.
##
## También vigila `res://definiciones/` en disco: si un `.tres` se guarda desde
## el Inspector de Godot o un editor externo con el juego en marcha, detecta el
## cambio y lo aplica en vivo, igual que si se hubiera guardado en el panel.
##
## Se desactiva con el ajuste de proyecto `mitologika/panel_vivo = false` o en
## builds de release. Para editarlo sin abrir el juego usa
## `tools/panel/servidor.gd`.

## Cadencia de la comprobación de cambios en disco (segundos).
const INTERVALO_VIGILANCIA := 0.25

var _servidor: ServidorPanel
var _huellas := {}
var _t_vigilancia := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		return
	if DisplayServer.get_name() == "headless":
		return
	if not bool(ProjectSettings.get_setting("mitologika/panel_vivo", true)):
		return
	_huellas = RecargaEnVivo.huella_definiciones()
	_servidor = ServidorPanel.new()
	_servidor.iniciar(get_tree(), ServidorPanel.PUERTO,
			Callable(self, "_aplicar_en_vivo"))
	set_process(true)


func _process(delta: float) -> void:
	if _servidor == null:
		# Desactivado (headless, release o panel apagado): no vigilar ni servir.
		return
	_servidor.procesar()
	_t_vigilancia += delta
	if _t_vigilancia < INTERVALO_VIGILANCIA:
		return
	_t_vigilancia = 0.0
	RecargaEnVivo.recargar_cambios(get_tree(), _huellas)


func _aplicar_en_vivo(ruta: String) -> bool:
	var ok := RecargaEnVivo.aplicar(get_tree(), ruta)
	if ok:
		# Ya aplicado por el panel: que la vigilancia no lo vuelva a cargar.
		_huellas[ruta] = RecargaEnVivo.huella_archivo(ruta)
	return ok
