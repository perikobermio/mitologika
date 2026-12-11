extends RefCounted
## Utilidades de arte procedural para el HUD gótico.
##
## Genera una vez texturas de hierro/piedra/raspones y ofrece primitivas
## reutilizables (remaches, calaveras, puntas). Todo se cachea: no se crean
## texturas nuevas en cada frame y no se usan assets externos.

static var _cache: Dictionary = {}


## Ruido metálico oscuro, con vetas y arañazos. Se usa como overlay tenue.
static func textura_hierro() -> Texture2D:
	if _cache.has("hierro"):
		return _cache["hierro"]
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	var ruido := FastNoiseLite.new()
	ruido.seed = 417
	ruido.frequency = 0.11
	ruido.fractal_octaves = 4
	for y in 96:
		for x in 96:
			var n := ruido.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var v := 0.30 + n * 0.24
			# Vetas verticales suaves, como hierro forjado.
			v += sin(float(x) * 0.42 + float(y) * 0.07) * 0.025
			img.set_pixel(x, y, Color(v, v * 0.96, v * 0.88, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 902
	for i in 18:
		var x0 := rng.randi_range(0, 95)
		var y0 := rng.randi_range(0, 95)
		var largo := rng.randi_range(4, 18)
		var claro := Color(0.72, 0.68, 0.58, 0.16)
		for t in largo:
			var px := clampi(x0 + t, 0, 95)
			var py := clampi(y0 + int(t * 0.22), 0, 95)
			img.set_pixel(px, py, img.get_pixel(px, py).lightened(0.18))
		img.set_pixel(clampi(x0, 0, 95), clampi(y0, 0, 95), claro)
	var tex := ImageTexture.create_from_image(img)
	_cache["hierro"] = tex
	return tex


## Piedra casi negra con grietas finas para el panel de la esquina.
static func textura_piedra() -> Texture2D:
	if _cache.has("piedra"):
		return _cache["piedra"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var ruido := FastNoiseLite.new()
	ruido.seed = 73
	ruido.frequency = 0.045
	ruido.fractal_octaves = 5
	for y in 128:
		for x in 128:
			var n := ruido.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var v := 0.075 + n * 0.075
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.92, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1501
	for i in 5:
		var x := rng.randi_range(8, 119)
		var y := rng.randi_range(8, 119)
		for t in rng.randi_range(14, 36):
			x = clampi(x + rng.randi_range(-1, 1), 0, 127)
			y = clampi(y + 1, 0, 127)
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.55))
	var tex := ImageTexture.create_from_image(img)
	_cache["piedra"] = tex
	return tex


## Arañazos transparentes para superponer al hierro sin teñir el relleno.
static func textura_raspones() -> Texture2D:
	if _cache.has("raspones"):
		return _cache["raspones"]
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	for i in 26:
		var x := rng.randi_range(0, 95)
		var y := rng.randi_range(0, 95)
		var largo := rng.randi_range(3, 16)
		var alfa := rng.randf_range(0.06, 0.18)
		for t in largo:
			var px := clampi(x + t, 0, 95)
			var py := clampi(y + int(t * rng.randf_range(-0.2, 0.2)), 0, 95)
			img.set_pixel(px, py, Color(0.85, 0.80, 0.68, alfa))
	var tex := ImageTexture.create_from_image(img)
	_cache["raspones"] = tex
	return tex


static func remache(ci: CanvasItem, pos: Vector2, radio: float,
		hierro: Color, brillo: Color) -> void:
	ci.draw_circle(pos, radio + 0.6, Color(0.02, 0.02, 0.02, 0.85))
	ci.draw_circle(pos, radio, hierro)
	ci.draw_circle(pos + Vector2(-radio * 0.25, -radio * 0.25),
		maxf(radio * 0.38, 0.6), brillo)


## Calavera pequeña y estilizada. No intenta ser realista: lee como emblema.
static func calavera(ci: CanvasItem, centro: Vector2, escala: float,
		hueso: Color, sombra: Color, brillo: Color) -> void:
	var e := maxf(escala, 0.5)
	ci.draw_circle(centro + Vector2(0, -0.6) * e, 4.7 * e, Color(0.02, 0.02, 0.02, 0.9))
	ci.draw_circle(centro + Vector2(0, -0.6) * e, 4.1 * e, hueso)
	ci.draw_rect(Rect2(centro.x - 2.7 * e, centro.y + 2.0 * e, 5.4 * e, 3.0 * e),
		hueso)
	ci.draw_rect(Rect2(centro.x - 2.7 * e, centro.y + 4.5 * e, 5.4 * e, 0.8 * e),
		sombra)
	ci.draw_circle(centro + Vector2(-1.7, -1.3) * e, 1.25 * e, sombra)
	ci.draw_circle(centro + Vector2(1.7, -1.3) * e, 1.25 * e, sombra)
	ci.draw_colored_polygon(PackedVector2Array([
		centro + Vector2(0, 0.0) * e,
		centro + Vector2(-0.9, 1.4) * e,
		centro + Vector2(0.9, 1.4) * e,
	]), sombra)
	ci.draw_line(centro + Vector2(-1.5, 3.4) * e, centro + Vector2(-1.5, 4.6) * e,
		sombra, maxf(0.7, 0.5 * e))
	ci.draw_line(centro + Vector2(1.5, 3.4) * e, centro + Vector2(1.5, 4.6) * e,
		sombra, maxf(0.7, 0.5 * e))
	ci.draw_circle(centro + Vector2(-1.2, -2.2) * e, 0.55 * e, brillo)


## Punta triangular para remates de marcos y barras.
static func punta(ci: CanvasItem, base: Vector2, direccion: Vector2,
		largo: float, medio: float, color: Color) -> void:
	var d := direccion.normalized()
	var perp := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([
		base - perp * medio,
		base + perp * medio,
		base + d * largo,
	]), color)


## Gema romboidal pequeña, con filo dorado y una luz interior.
static func diamante(ci: CanvasItem, centro: Vector2, radio: float,
		relleno: Color, brillo: Color) -> void:
	var r := maxf(radio, 1.0)
	var puntos := PackedVector2Array([
		centro + Vector2(0, -r),
		centro + Vector2(r * 0.62, 0),
		centro + Vector2(0, r),
		centro + Vector2(-r * 0.62, 0),
	])
	ci.draw_colored_polygon(puntos, relleno.darkened(0.22))
	ci.draw_polyline(PackedVector2Array([
		puntos[0], puntos[1], puntos[2], puntos[3], puntos[0],
	]), brillo, 1.0, true)
	if r >= 2.0:
		ci.draw_line(centro + Vector2(-r * 0.20, -r * 0.18),
			centro + Vector2(r * 0.20, -r * 0.18), Color(1, 1, 1, 0.35),
			maxf(r * 0.22, 0.6))


## Filigrana fina: curva suave entre dos puntos con un arco lateral. Sirve para
## enlazar el medallón del avatar con las barras del jugador.
static func filigrana(ci: CanvasItem, desde: Vector2, hacia: Vector2,
		curva: float, color: Color, grosor := 1.0) -> void:
	var dir := hacia - desde
	var perp := Vector2(-dir.y, dir.x)
	if perp.length() > 0.001:
		perp = perp.normalized()
	var puntos := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		var p := desde.lerp(hacia, t) + perp * sin(t * PI) * curva
		puntos.append(p)
	ci.draw_polyline(puntos, color, grosor, true)


## Trenza circular celta: dos hebras sinusoidales desfasadas 180° que se
## cruzan alrededor del medallón. La sombra de hierro bajo cada hebra separa
## el entramado del fondo sin usar texturas. Barata: cuatro polilíneas.
static func trenza_circular(ci: CanvasItem, centro: Vector2, radio: float,
		amplitud: float, vueltas: int, muestras: int, hierro: Color,
		oro: Color, brillo: Color, grosor := 1.2) -> void:
	var hebra_a := PackedVector2Array()
	var hebra_b := PackedVector2Array()
	var pasos := maxi(muestras, 12)
	for i in pasos + 1:
		var t := TAU * float(i) / float(pasos)
		var onda := sin(t * float(maxi(vueltas, 1)))
		var dir := Vector2(cos(t), sin(t))
		hebra_a.append(centro + dir * (radio + onda * amplitud))
		hebra_b.append(centro + dir * (radio - onda * amplitud))
	# Sombra de hierro compartida: da profundidad al cruce de las hebras.
	ci.draw_polyline(hebra_a, hierro, grosor + 1.8, true)
	ci.draw_polyline(hebra_b, hierro, grosor + 1.8, true)
	ci.draw_polyline(hebra_a, oro, grosor, true)
	ci.draw_polyline(hebra_b, oro.darkened(0.22), grosor, true)
	# Destellos en las crestas de la hebra principal: leen como hilo metálico.
	for i in pasos:
		var t := TAU * float(i) / float(pasos)
		if sin(t * float(maxi(vueltas, 1))) > 0.88:
			var dir := Vector2(cos(t), sin(t))
			ci.draw_circle(centro + dir * (radio + amplitud), 0.65, brillo)


## Lauburu fiel: cruz vasca de cuatro cabezas de coma, construida con los arcos
## del símbolo tradicional (tres arcos por brazo). Se dibuja como cuatro lóbulos
## de oro con filo de hierro y un pin central, sin disco de fondo, para que lea
## como cresta sobre el medallón y no como un aspa.
const LAUBURU_CENTRO := Vector2(61.5, 61.5)
const LAUBURU_RADIO := 61.0
const LAUBURU_ARCOS := [
	[30.5, 0, 1, Vector2(11.0, -60.0)],
	[15.25, 0, 1, Vector2(-5.5, 30.0)],
	[15.25, 0, 0, Vector2(-5.5, 30.0)],
	[30.5, 0, 1, Vector2(60.0, 11.0)],
	[15.25, 0, 1, Vector2(-30.0, -5.5)],
	[15.25, 0, 0, Vector2(-30.0, -5.5)],
	[30.5, 0, 1, Vector2(-11.0, 60.0)],
	[15.25, 0, 1, Vector2(5.5, -30.0)],
	[15.25, 0, 0, Vector2(5.5, -30.0)],
	[30.5, 0, 1, Vector2(-60.0, -11.0)],
	[15.25, 0, 1, Vector2(30.0, 5.5)],
	[15.25, 0, 0, Vector2(30.0, 5.5)],
]


static func lauburu(ci: CanvasItem, centro: Vector2, radio: float,
		hierro: Color, oro: Color, brillo: Color) -> void:
	var r := maxf(radio, 3.0)
	var escala := r / LAUBURU_RADIO
	var grosor := maxf(r * 0.075, 1.0)
	var p := LAUBURU_CENTRO
	for grupo in 4:
		var lobulo := PackedVector2Array([centro])
		for k in 3:
			var arco: Array = LAUBURU_ARCOS[grupo * 3 + k]
			var fin: Vector2 = p + arco[3]
			var muestras := 18 if float(arco[0]) > 20.0 else 12
			for q in _muestrear_arco(p, fin, float(arco[0]),
					int(arco[1]), int(arco[2]), muestras):
				lobulo.append(centro + (q - LAUBURU_CENTRO) * escala)
			p = fin
		ci.draw_colored_polygon(lobulo, oro)
		ci.draw_polyline(lobulo, hierro, grosor, true)
	# Pin central: cubre la convergencia de los cuatro lóbulos.
	ci.draw_circle(centro, r * 0.13, hierro)
	ci.draw_circle(centro, r * 0.08, oro)
	ci.draw_circle(centro + Vector2(-r * 0.02, -r * 0.02), r * 0.03, brillo)


## Muestrea un arco SVG con rx = ry desde p0 hasta p1, sin incluir p0.
static func _muestrear_arco(p0: Vector2, p1: Vector2, r: float,
		large: int, sweep: int, muestras: int) -> Array:
	var mitad := (p0 - p1) * 0.5
	var d2 := mitad.length_squared()
	var rr := maxf(r, sqrt(d2))
	var signo := -1.0 if large == sweep else 1.0
	var coef := signo * sqrt(maxf(0.0, (rr * rr - d2) / maxf(d2, 0.000001)))
	var cxp := coef * mitad.y
	var cyp := -coef * mitad.x
	var c := Vector2(cxp, cyp) + (p0 + p1) * 0.5
	var th1 := atan2(mitad.y - cyp, mitad.x - cxp)
	var th2 := atan2(-mitad.y - cyp, -mitad.x - cxp)
	var delta := th2 - th1
	if sweep == 0 and delta > 0.0:
		delta -= TAU
	if sweep == 1 and delta < 0.0:
		delta += TAU
	var salida: Array = []
	for i in range(1, muestras + 1):
		var ang := th1 + delta * float(i) / float(muestras)
		salida.append(c + Vector2(cos(ang), sin(ang)) * rr)
	return salida


## Icono de hacha de doble filo para los atajos: mango vertical y dos cabezas
## curvas con muesca, legible a 20-24 px.
static func icono_hacha(ci: CanvasItem, centro: Vector2, tamano: float,
		acero: Color, hierro: Color, brillo: Color, mango: Color) -> void:
	var s := maxf(tamano, 14.0) * 0.5
	var arriba := centro + Vector2(0, -0.78) * s
	var abajo := centro + Vector2(0, 0.88) * s
	ci.draw_line(abajo, arriba, hierro, maxf(s * 0.18, 2.2), true)
	ci.draw_line(abajo, arriba, mango, maxf(s * 0.09, 1.2), true)
	# Dos hojas simétricas, con filo exterior y barba inferior.
	for lado in [-1.0, 1.0]:
		var cabeza := PackedVector2Array([
			centro + Vector2(0, -0.74) * s,
			centro + Vector2(lado * 0.52, -0.68) * s,
			centro + Vector2(lado * 0.95, -0.40) * s,
			centro + Vector2(lado * 0.98, -0.10) * s,
			centro + Vector2(lado * 0.80, 0.20) * s,
			centro + Vector2(lado * 0.38, 0.30) * s,
			centro + Vector2(0, -0.04) * s,
		])
		ci.draw_colored_polygon(cabeza, acero)
		var cerrada := cabeza.duplicate()
		cerrada.append(cabeza[0])
		ci.draw_polyline(cerrada, hierro, maxf(s * 0.09, 1.1), true)
		ci.draw_line(centro + Vector2(lado * 0.58, -0.60) * s,
			centro + Vector2(lado * 0.92, -0.12) * s, brillo,
			maxf(s * 0.06, 0.8), true)
	# Abrazadera central y pomo.
	diamante(ci, centro + Vector2(0, -0.30) * s, maxf(s * 0.10, 1.0),
		hierro, brillo)
	ci.draw_circle(abajo, maxf(s * 0.09, 1.0), hierro)
	ci.draw_circle(abajo + Vector2(0, -s * 0.02), maxf(s * 0.05, 0.6),
		brillo)


## Icono de rayo: silueta limpia en el color de la magia, con contorno oscuro.


## Icono de rayo: silueta limpia en el color de la magia, con contorno oscuro.
static func icono_rayo(ci: CanvasItem, centro: Vector2, tamano: float,
		color: Color, brillo: Color, hierro: Color) -> void:
	var s := maxf(tamano, 10.0) * 0.5
	ci.draw_circle(centro, s * 0.92, Color(color.r, color.g, color.b, 0.12))
	var puntos := PackedVector2Array([
		centro + Vector2(0.10, -0.96) * s,
		centro + Vector2(-0.56, 0.08) * s,
		centro + Vector2(-0.08, 0.08) * s,
		centro + Vector2(-0.30, 0.96) * s,
		centro + Vector2(0.64, -0.20) * s,
		centro + Vector2(0.10, -0.20) * s,
	])
	ci.draw_colored_polygon(puntos, color)
	var cerrada := puntos.duplicate()
	cerrada.append(puntos[0])
	ci.draw_polyline(cerrada, hierro, maxf(s * 0.08, 1.0), true)
	ci.draw_line(centro + Vector2(-0.02, -0.55) * s,
		centro + Vector2(0.10, -0.12) * s, brillo,
		maxf(s * 0.07, 1.0), true)


## Icono de poción: frasco de vidrio oscuro con líquido apagado y corcho.
static func icono_pocion(ci: CanvasItem, centro: Vector2, tamano: float,
		vidrio: Color, liquido: Color, corcho: Color, brillo: Color,
		hierro: Color) -> void:
	var s := maxf(tamano, 12.0) * 0.5
	# Cuello y corcho.
	var cuello := Rect2(centro.x - 0.16 * s, centro.y - 0.62 * s,
		0.32 * s, 0.54 * s)
	ci.draw_rect(cuello, vidrio)
	var tapon := Rect2(centro.x - 0.22 * s, centro.y - 0.84 * s,
		0.44 * s, 0.20 * s)
	ci.draw_rect(tapon, corcho)
	# Cuerpo del frasco.
	var cuerpo := PackedVector2Array([
		centro + Vector2(-0.30, -0.16) * s,
		centro + Vector2(0.30, -0.16) * s,
		centro + Vector2(0.48, 0.12) * s,
		centro + Vector2(0.42, 0.58) * s,
		centro + Vector2(0.20, 0.76) * s,
		centro + Vector2(-0.20, 0.76) * s,
		centro + Vector2(-0.42, 0.58) * s,
		centro + Vector2(-0.48, 0.12) * s,
	])
	ci.draw_colored_polygon(cuerpo, vidrio)
	# Líquido y superficie.
	var liquido_pol := PackedVector2Array([
		centro + Vector2(-0.40, 0.02) * s,
		centro + Vector2(0.40, 0.02) * s,
		centro + Vector2(0.34, 0.52) * s,
		centro + Vector2(0.18, 0.66) * s,
		centro + Vector2(-0.18, 0.66) * s,
		centro + Vector2(-0.34, 0.52) * s,
	])
	ci.draw_colored_polygon(liquido_pol, liquido)
	# Contornos.
	var cerrada := cuerpo.duplicate()
	cerrada.append(cuerpo[0])
	ci.draw_polyline(cerrada, hierro, maxf(s * 0.08, 1.0), true)
	ci.draw_rect(cuello, hierro, false, maxf(s * 0.06, 0.8))
	ci.draw_rect(tapon, hierro, false, maxf(s * 0.06, 0.8))
	# Brillo del vidrio y línea del líquido.
	ci.draw_line(centro + Vector2(-0.32, 0.22) * s,
		centro + Vector2(-0.32, 0.52) * s, brillo,
		maxf(s * 0.06, 0.8), true)
	ci.draw_line(centro + Vector2(-0.38, 0.02) * s,
		centro + Vector2(0.38, 0.02) * s, brillo,
		maxf(s * 0.05, 0.7), true)
