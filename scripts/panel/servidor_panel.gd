class_name ServidorPanel
extends RefCounted
## Servidor local del panel de ajustes.
##
## Lo usan el lanzador de escritorio (`tools/panel/servidor.gd`) y el autoload
## `PanelVivo` del juego. El primero permite editar sin abrir Godot; el segundo
## aplica los cambios en caliente sobre los personajes que están en la escena.
##
## Se escucha solo en localhost. Antes de guardar valida que Godot pueda cargar
## el recurso resultante; si no, restaura el texto anterior.

const PUERTO := 8787
const HOST := "127.0.0.1"
const DIR_DEF := "res://definiciones"
const DIR_IA := "res://definiciones/ia"
const DIR_PANEL := "res://tools/panel"
const DIR_BACKUPS := "user://panel_backups"

var _servidor: TCPServer
var _arbol: SceneTree
var _aplicador: Callable


## Arranca el servidor. `aplicador` (opcional) recibe la ruta guardada y
## devuelve true si se pudo aplicar en vivo.
func iniciar(arbol: SceneTree, puerto := PUERTO, aplicador := Callable()) -> bool:
	_arbol = arbol
	_aplicador = aplicador
	_servidor = TCPServer.new()
	var err := _servidor.listen(puerto, HOST)
	if err != OK:
		push_error("No se pudo abrir el panel en %s:%d (error %d)" % [HOST, puerto, err])
		return false
	print("Panel de Mitologika: http://%s:%d" % [HOST, puerto])
	if aplicador.is_valid():
		print("Modo en vivo: los cambios se aplican al juego en ejecución.")
	return true


func procesar() -> void:
	if _servidor == null:
		return
	while _servidor.is_connection_available():
		var peer := _servidor.take_connection()
		if peer != null:
			_atender(peer)


func _atender(peer: StreamPeerTCP) -> void:
	peer.set_no_delay(true)
	var bytes := PackedByteArray()
	var limite := Time.get_ticks_msec() + 4000
	var cabeceras := ""
	var cuerpo := ""
	var largo := -1
	while Time.get_ticks_msec() < limite:
		var disponibles := peer.get_available_bytes()
		if disponibles > 0:
			var leidos := peer.get_data(disponibles)
			if leidos[0] == OK:
				bytes.append_array(leidos[1])
		var texto := bytes.get_string_from_utf8()
		var corte := texto.find("\r\n\r\n")
		if corte >= 0:
			cabeceras = texto.substr(0, corte)
			cuerpo = texto.substr(corte + 4)
			largo = _largo_contenido(cabeceras)
			if largo < 0 or cuerpo.to_utf8_buffer().size() >= largo:
				break
		OS.delay_msec(2)
	if cabeceras == "":
		_responder(peer, 400, "text/plain; charset=utf-8", "Petición HTTP incompleta")
		return
	var primera := cabeceras.split("\r\n")[0]
	var partes := primera.split(" ")
	if partes.size() < 2:
		_responder(peer, 400, "text/plain; charset=utf-8", "Petición inválida")
		return
	var metodo := partes[0]
	var objetivo := partes[1]
	var ruta := objetivo
	var query := ""
	var interrogacion := objetivo.find("?")
	if interrogacion >= 0:
		ruta = objetivo.substr(0, interrogacion)
		query = objetivo.substr(interrogacion + 1)

	if metodo == "GET" and (ruta == "/" or ruta == "/index.html"):
		_servir_estatico(peer, DIR_PANEL.path_join("index.html"), "text/html; charset=utf-8")
		return
	if metodo == "GET" and ruta == "/api/archivos":
		_responder_json(peer, {"ok": true, "archivos": _listar_tres()})
		return
	if metodo == "GET" and ruta == "/api/estado":
		_responder_json(peer, {"ok": true, "vivo": _aplicador.is_valid()})
		return
	if metodo == "GET" and ruta == "/api/archivo":
		var params := _query_params(query)
		var archivo := str(params.get("path", ""))
		if not _ruta_valida(archivo):
			_responder_json(peer, {"ok": false, "error": "Ruta no permitida"}, 400)
			return
		if not FileAccess.file_exists(archivo):
			_responder_json(peer, {"ok": false, "error": "No existe"}, 404)
			return
		var texto := FileAccess.get_file_as_string(archivo)
		_responder_json(peer, {"ok": true, "path": archivo, "texto": texto})
		return
	if metodo == "POST" and ruta == "/api/archivo":
		_guardar(peer, cuerpo)
		return
	if metodo == "GET" and ruta == "/favicon.ico":
		_responder(peer, 204, "text/plain", "")
		return
	_responder(peer, 404, "text/plain; charset=utf-8", "No encontrado")


func _guardar(peer: StreamPeerTCP, cuerpo: String) -> void:
	var datos = JSON.parse_string(cuerpo)
	if not (datos is Dictionary):
		_responder_json(peer, {"ok": false, "error": "JSON inválido"}, 400)
		return
	var archivo := str(datos.get("path", ""))
	var texto := str(datos.get("texto", ""))
	if not _ruta_valida(archivo):
		_responder_json(peer, {"ok": false, "error": "Ruta no permitida"}, 400)
		return
	if not FileAccess.file_exists(archivo):
		_responder_json(peer, {"ok": false, "error": "No existe"}, 404)
		return
	var anterior := FileAccess.get_file_as_string(archivo)
	_hacer_backup(archivo, anterior)
	var f := FileAccess.open(archivo, FileAccess.WRITE)
	if f == null:
		_responder_json(peer, {"ok": false, "error": "No se pudo escribir"}, 500)
		return
	f.store_string(texto)
	f.close()
	# Validación real: Godot debe poder cargar el recurso. Si no, se restaura.
	var cargado := ResourceLoader.load(archivo, "", ResourceLoader.CACHE_MODE_IGNORE)
	if cargado == null:
		var restaurado := FileAccess.open(archivo, FileAccess.WRITE)
		if restaurado != null:
			restaurado.store_string(anterior)
			restaurado.close()
		_responder_json(peer, {"ok": false,
			"error": "Godot no pudo cargar el .tres; se ha restaurado el original"}, 422)
		return
	var vivo := false
	if _aplicador.is_valid():
		vivo = bool(_aplicador.call(archivo))
	_responder_json(peer, {"ok": true, "path": archivo, "vivo": vivo})


func _listar_tres() -> Array:
	var lista: Array = []
	_recoger_tres(DIR_DEF, lista)
	lista.sort()
	return lista


func _recoger_tres(base: String, lista: Array) -> void:
	var dir := DirAccess.open(base)
	if dir == null:
		return
	for nombre in dir.get_files():
		if nombre.ends_with(".tres"):
			lista.append(base.path_join(nombre))
	for sub in dir.get_directories():
		_recoger_tres(base.path_join(sub), lista)


func _ruta_valida(ruta: String) -> bool:
	if ruta == "" or ruta.contains(".."):
		return false
	if not ruta.begins_with(DIR_DEF + "/"):
		return false
	if not ruta.ends_with(".tres"):
		return false
	return true


func _hacer_backup(archivo: String, texto: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR_BACKUPS)
	var sello := Time.get_datetime_string_from_system().replace(":", "-")
	var destino := DIR_BACKUPS.path_join("%s_%s" % [sello, archivo.get_file()])
	var f := FileAccess.open(destino, FileAccess.WRITE)
	if f != null:
		f.store_string(texto)
		f.close()


func _servir_estatico(peer: StreamPeerTCP, ruta: String, tipo: String) -> void:
	if not FileAccess.file_exists(ruta):
		_responder(peer, 404, "text/plain; charset=utf-8", "Falta " + ruta)
		return
	_responder(peer, 200, tipo, FileAccess.get_file_as_string(ruta))


func _responder_json(peer: StreamPeerTCP, datos: Dictionary, codigo := 200) -> void:
	_responder(peer, codigo, "application/json; charset=utf-8", JSON.stringify(datos))


func _responder(peer: StreamPeerTCP, codigo: int, tipo: String, cuerpo: String) -> void:
	var bytes := cuerpo.to_utf8_buffer()
	var cabecera := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n" % [
		codigo, _motivo(codigo), tipo, bytes.size()]
	peer.put_data(cabecera.to_utf8_buffer())
	if bytes.size() > 0:
		peer.put_data(bytes)
	peer.disconnect_from_host()


func _largo_contenido(cabeceras: String) -> int:
	for linea in cabeceras.split("\r\n"):
		if linea.to_lower().begins_with("content-length:"):
			return int(linea.split(":", true, 1)[1].strip_edges())
	return -1


func _query_params(query: String) -> Dictionary:
	var params := {}
	for par in query.split("&"):
		if par == "":
			continue
		var partes := par.split("=", true, 1)
		if partes.size() == 2:
			params[partes[0].uri_decode()] = partes[1].uri_decode()
	return params


func _motivo(codigo: int) -> String:
	match codigo:
		200: return "OK"
		204: return "No Content"
		400: return "Bad Request"
		404: return "Not Found"
		422: return "Unprocessable Entity"
		500: return "Internal Server Error"
	return "Error"
