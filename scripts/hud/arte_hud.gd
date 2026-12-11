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
