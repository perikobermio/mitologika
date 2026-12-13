extends Node
## Panel de ajustes en vivo.
##
## En ejecuciones de depuración con ventana (no en tests headless) abre el
## servidor del panel en `http://127.0.0.1:8787`. Al guardar un `.tres`, el
## servidor valida el recurso y llama a `RecargaEnVivo` para aplicarlo a los
## personajes que ya están en la escena.
##
## Se desactiva con el ajuste de proyecto `mitologika/panel_vivo = false` o en
## builds de release. Para editarlo sin abrir el juego usa
## `tools/panel/servidor.gd`.

var _servidor: ServidorPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		return
	if DisplayServer.get_name() == "headless":
		return
	if not bool(ProjectSettings.get_setting("mitologika/panel_vivo", true)):
		return
	_servidor = ServidorPanel.new()
	if _servidor.iniciar(get_tree(), ServidorPanel.PUERTO,
			Callable(self, "_aplicar_en_vivo")):
		set_process(true)


func _process(_delta: float) -> void:
	if _servidor != null:
		_servidor.procesar()


func _aplicar_en_vivo(ruta: String) -> bool:
	return RecargaEnVivo.aplicar(get_tree(), ruta)
