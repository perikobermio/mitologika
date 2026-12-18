extends SceneTree
## Arnés de perfilado de Mitologika.
##
## Carga una escena, la calienta y mide durante N segundos. Escribe un JSON con
## mediana, p95 y máximo de frame time, FPS, tiempo de proceso/física, draw
## calls y primitivas, más memoria y recuentos de nodos.
##
## Uso (ventana real, para GPU; añade --headless solo para lógica/carga):
##   godot --path . --script tools/perfil/medir_escena.gd -- \
##     --escena=arena --segundos=20 --calentamiento=2 \
##     --salida=informes/rendimiento/base-arena.json
##
## Notas:
## - En headless las métricas de render (draw calls, VRAM) no son válidas.
## - Si la escena entra en bucle de errores, usa --log-file con una ruta
##   temporal y un --segundos corto para no llenar el disco.
## - No forma parte del juego: no se referencia desde escenas ni scripts.

const VERSION := 1

var _cfg := {
	"escena": "valle_p1",
	"segundos": 20.0,
	"calentamiento": 2.0,
	"salida": "",
	"vsync": "0",
	"escala_cuerpos": "1.0",
	"msaa_cuerpos": "",
	"ocultar_cuerpos": "0",
	"sin_oclusion": "0",
}


func _initialize() -> void:
	_leer_args()
	_ejecutar.call_deferred()


func _leer_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--") and s.contains("="):
			var partes := s.substr(2).split("=", true, 1)
			if partes.size() == 2:
				_cfg[partes[0].replace("-", "_")] = partes[1]


func _ejecutar() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if int(_cfg["vsync"]) != 0 else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var nombre := str(_cfg["escena"])
	var ruta := nombre if nombre.begins_with("res://") else "res://scenes/%s.tscn" % nombre
	if not ResourceLoader.exists(ruta):
		printerr("No existe la escena %s" % ruta)
		quit(2)
		return

	var inicio_carga := Time.get_ticks_usec()
	var packed := load(ruta) as PackedScene
	if packed == null:
		printerr("No se pudo cargar %s" % ruta)
		quit(2)
		return
	var escena := packed.instantiate()
	root.add_child(escena)
	await process_frame
	var carga_ms := float(Time.get_ticks_usec() - inicio_carga) / 1000.0

	var ajustes := _ajustar_cuerpos(escena)
	ajustes["oclusion"] = int(_cfg.get("sin_oclusion", "0")) == 0
	if int(_cfg.get("sin_oclusion", "0")) != 0:
		escena.set_process(false)
	await process_frame

	var calentamiento := maxf(float(_cfg["calentamiento"]), 0.0)
	var fin_calentamiento := Time.get_ticks_usec() + int(calentamiento * 1_000_000.0)
	while Time.get_ticks_usec() < fin_calentamiento:
		await process_frame

	var tiempos: Array[float] = []
	var fps: Array[float] = []
	var proceso: Array[float] = []
	var fisica: Array[float] = []
	var draw: Array[float] = []
	var primitivas: Array[float] = []

	var segundos := maxf(float(_cfg["segundos"]), 0.5)
	var fin := Time.get_ticks_usec() + int(segundos * 1_000_000.0)
	var anterior := Time.get_ticks_usec()
	while Time.get_ticks_usec() < fin:
		await process_frame
		var ahora := Time.get_ticks_usec()
		tiempos.append(float(ahora - anterior) / 1000.0)
		anterior = ahora
		fps.append(Performance.get_monitor(Performance.TIME_FPS))
		proceso.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		fisica.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		draw.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitivas.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

	var cuentas := {"nodos": 0, "clases": {}}
	_contar(escena, cuentas)

	var datos := {
		"meta": {
			"version_arnes": VERSION,
			"fecha": Time.get_datetime_string_from_system(true),
			"escena": ruta,
			"segundos": segundos,
			"calentamiento": calentamiento,
			"godot": Engine.get_version_info().string,
			"display_server": DisplayServer.get_name(),
			"headless": DisplayServer.get_name() == "headless",
			"resolucion": [root.size.x, root.size.y],
			"cpu": OS.get_processor_name(),
			"gpu": RenderingServer.get_video_adapter_name(),
			"ajustes_cuerpos": ajustes,
		},
		"carga": {
			"ms": carga_ms,
		},
		"tiempo_frame_ms": _stats(tiempos),
		"fps": _stats(fps),
		"proceso_ms": _stats(proceso),
		"fisica_ms": _stats(fisica),
		"draw_calls": _stats(draw),
		"primitivas": _stats(primitivas),
		"memoria": {
			"estatica_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
			"objetos": Performance.get_monitor(Performance.OBJECT_COUNT),
			"nodos": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"vram_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		},
		"recuentos": cuentas,
	}

	var salida := str(_cfg["salida"])
	if salida == "":
		var sello := Time.get_datetime_string_from_system().replace(":", "-")
		salida = "informes/rendimiento/base-%s.json" % sello
	var ruta_salida := salida
	if salida.begins_with("res://") or salida.begins_with("user://"):
		ruta_salida = ProjectSettings.globalize_path(salida)
	elif not salida.is_absolute_path():
		ruta_salida = ProjectSettings.globalize_path("res://" + salida)
	DirAccess.make_dir_recursive_absolute(ruta_salida.get_base_dir())
	var f := FileAccess.open(ruta_salida, FileAccess.WRITE)
	if f == null:
		printerr("No se pudo escribir %s" % ruta_salida)
		quit(3)
		return
	f.store_string(JSON.stringify(datos, "  "))
	f.close()

	_imprimir_resumen(datos, salida)
	escena.queue_free()
	await process_frame
	quit(0)


func _cuerpos(n: Node, salida: Array) -> void:
	var s = n.get_script()
	if s != null and str(s.resource_path).ends_with("cuerpo_3d.gd"):
		salida.append(n)
	for h in n.get_children():
		_cuerpos(h, salida)


## Aplica en caliente los ajustes de los SubViewport de personaje. No modifica
## el juego: solo redimensiona el viewport y cambia MSAA/visibilidad durante la
## medición. Devuelve lo aplicado para dejarlo en el JSON.
func _ajustar_cuerpos(escena: Node) -> Dictionary:
	var cuerpos: Array = []
	_cuerpos(escena, cuerpos)
	var factor := float(_cfg.get("escala_cuerpos", "1.0"))
	var msaa := str(_cfg.get("msaa_cuerpos", ""))
	var ocultar := int(_cfg.get("ocultar_cuerpos", "0")) != 0
	var aplicado := {
		"cuerpos": cuerpos.size(),
		"escala": factor,
		"msaa": msaa if msaa != "" else "sin cambios",
		"ocultos": ocultar,
	}
	for c in cuerpos:
		var vps: Array = c.find_children("*", "SubViewport", true, false)
		if ocultar:
			c.visible = false
			for vp in vps:
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			continue
		var r := float(c.get("resolucion"))
		if factor != 1.0:
			r *= factor
			c.set("resolucion", r)
			var lado := int(ceil(float(c.get("encuadre")) * float(c.get("px_por_metro")) * r))
			for vp in vps:
				vp.size = Vector2i(lado, lado)
		if msaa != "":
			for vp in vps:
				vp.msaa_3d = int(msaa)
	return aplicado


func _contar(n: Node, cuentas: Dictionary) -> void:
	cuentas["nodos"] = int(cuentas["nodos"]) + 1
	var clase := n.get_class()
	var clases: Dictionary = cuentas["clases"]
	clases[clase] = int(clases.get(clase, 0)) + 1
	for h in n.get_children():
		_contar(h, cuentas)


func _stats(valores: Array[float]) -> Dictionary:
	if valores.is_empty():
		return {"n": 0}
	var ordenados := valores.duplicate()
	ordenados.sort()
	var n := ordenados.size()
	var suma := 0.0
	for v in ordenados:
		suma += v
	return {
		"n": n,
		"mediana": ordenados[n / 2],
		"p95": ordenados[mini(int(round(float(n) * 0.95)), n - 1)],
		"max": ordenados[n - 1],
		"media": suma / float(n),
	}


func _imprimir_resumen(datos: Dictionary, salida: String) -> void:
	var tf: Dictionary = datos["tiempo_frame_ms"]
	var f: Dictionary = datos["fps"]
	var mem: Dictionary = datos["memoria"]
	var car: Dictionary = datos["carga"]
	print("== %s (%s)" % [datos["meta"]["escena"], datos["meta"]["display_server"]])
	print("carga=%.1f ms  frame mediana=%.2f ms  p95=%.2f ms  fps mediana=%.1f" % [
		car["ms"], tf.get("mediana", 0.0), tf.get("p95", 0.0), f.get("mediana", 0.0)])
	print("nodos=%d  objetos=%d  estatica=%.1f MB  vram=%.1f MB" % [
		int(datos["recuentos"]["nodos"]),
		int(mem["objetos"]),
		mem["estatica_bytes"] / 1048576.0,
		mem["vram_bytes"] / 1048576.0])
	print("json=%s" % salida)
