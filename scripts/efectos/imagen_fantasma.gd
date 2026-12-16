class_name ImagenFantasma
extends Sprite2D
## Imagen fantasma (afterimage): una copia fija y translúcida de cómo se ve un
## personaje en un instante, que se desvanece y se borra sola. La usa el paso
## rápido para dar sensación de velocidad sin animación propia.
##
## `ImagenFantasma.dejar(personaje, ...)` copia el aspecto actual del cuerpo
## (la textura del SubViewport del modelo 3D o el frame del sprite) y la deja
## en el mundo, en la posición donde está ahora.

## Grupo de las imágenes vivas (para tests y depuración).
const GRUPO := "imagenes_fantasma"


static func dejar(personaje: Node2D, color: Color, opacidad: float, vida: float) -> ImagenFantasma:
	var fuente := _fuente(personaje)
	if fuente == null or personaje.get_parent() == null:
		return null
	var textura: Texture2D = fuente.texture if fuente is Sprite2D else null
	if fuente is AnimatedSprite2D:
		var a := fuente as AnimatedSprite2D
		if a.sprite_frames:
			textura = a.sprite_frames.get_frame_texture(a.animation, a.frame)
	if textura == null:
		return null
	# Copia congelada del instante. Sin GPU (headless) no hay imagen: se usa la
	# textura tal cual para que el efecto exista igualmente.
	if DisplayServer.get_name() != "headless":
		var imagen := textura.get_image()
		if imagen != null and not imagen.is_empty():
			textura = ImageTexture.create_from_image(imagen)
	var f := ImagenFantasma.new()
	f.texture = textura
	f.centered = fuente.centered
	f.offset = fuente.offset
	f.flip_h = fuente.flip_h
	f.flip_v = fuente.flip_v
	f.z_index = fuente.z_index
	f.z_as_relative = fuente.z_as_relative
	f.texture_filter = fuente.texture_filter
	f.modulate = Color(color.r, color.g, color.b, opacidad)
	personaje.get_parent().add_child(f)
	f.global_transform = fuente.global_transform
	f.add_to_group(GRUPO)
	var tween := f.create_tween()
	tween.tween_property(f, "modulate:a", 0.0, maxf(vida, 0.01))
	tween.tween_callback(f.queue_free)
	return f


static func _fuente(personaje: Node) -> Node2D:
	var anim = personaje.get("animacion")
	if anim == null:
		return null
	if anim.cuerpo is Sprite2D:
		return anim.cuerpo
	if anim.sprite is AnimatedSprite2D:
		return anim.sprite
	return null
