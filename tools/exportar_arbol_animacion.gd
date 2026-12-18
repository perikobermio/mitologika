extends SceneTree
## Herramienta de depuración (roadmap, fase 2.3): guarda el AnimationTree que
## el juego construye por código, junto al modelo, como escena .tscn para
## abrirla en el editor y ver sus nodos, mezclas y entradas.
##
## Uso:
##     godot --headless --path . -s tools/exportar_arbol_animacion.gd
##
## Crea tools/arboles/<personaje>.tscn por cada personaje de la escena. Son
## copias para mirar: el juego no las usa (el árbol se regenera al arrancar).

const ESCENA := "res://scenes/valle_p1.tscn"
const DESTINO := "res://tools/arboles"


func _initialize() -> void:
	var escena: Node = load(ESCENA).instantiate()
	root.add_child(escena)
	for i in 3:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DESTINO))
	for p in escena.find_children("*", "CharacterBody2D", true, false):
		var cuerpo = p.get("_cuerpo")
		if cuerpo == null or not cuerpo.has_method("exportar_arbol"):
			continue
		var ruta := "%s/%s.tscn" % [DESTINO, p.name.to_snake_case()]
		var err: int = cuerpo.exportar_arbol(ruta)
		print(("exportado " + ruta) if err == OK else ("error %d en %s" % [err, ruta]))
	quit()
