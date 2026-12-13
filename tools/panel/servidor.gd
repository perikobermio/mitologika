extends SceneTree
## Lanzador del panel sin abrir el juego.
##
##   godot --headless --path . --script tools/panel/servidor.gd
##   abrir http://127.0.0.1:8787
##
## Sirve para editar los `.tres` sin ejecutar la escena. Para aplicar cambios
## en caliente mientras juegas, arranca el juego (el autoload `PanelVivo` abre
## el mismo panel) y edita desde ahí.

var _servidor: ServidorPanel


func _initialize() -> void:
	_servidor = ServidorPanel.new()
	if not _servidor.iniciar(self, ServidorPanel.PUERTO):
		quit(1)
		return
	print("Ctrl+C para detenerlo. Sin juego abierto, los cambios se guardan pero no se aplican en vivo.")


func _process(_delta: float) -> bool:
	if _servidor != null:
		_servidor.procesar()
	return false
