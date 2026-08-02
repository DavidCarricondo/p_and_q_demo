class_name PlaceholderArt
extends RefCounted

## Generates labelled placeholder textures in memory when an asset is missing
## (Sections 26.2, 29.2).
##
## Placeholder discipline: the game is playable the moment content validates, so
## art never blocks design. `tools/gen_placeholders.gd` writes the same images to
## disk at their real asset paths for committing.

const LABEL_BAND_HEIGHT: int = 18


## A flat colour box, deterministically tinted from `id` so entities stay
## distinguishable at a glance.
static func entity_texture(id: String, size: Vector2i) -> Texture2D:
	return ImageTexture.create_from_image(entity_image(id, size))


static func entity_image(id: String, size: Vector2i) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(color_for(id))
	_draw_border(image, Color(0, 0, 0, 0.6))
	_draw_label_band(image, color_for(id).darkened(0.4))
	return image


## A room background: solid colour with a border, sized to the room canvas.
static func room_image(room_id: String, size: Vector2i) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(color_for(room_id).darkened(0.55))
	_draw_border(image, color_for(room_id))
	return image


static func room_texture(room_id: String, size: Vector2i) -> Texture2D:
	return ImageTexture.create_from_image(room_image(room_id, size))


static func icon_image(item_id: String, size: Vector2i = Vector2i(96, 96)) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(color_for(item_id))
	_draw_border(image, Color(0, 0, 0, 0.7))
	return image


static func icon_texture(item_id: String) -> Texture2D:
	return ImageTexture.create_from_image(icon_image(item_id))


## Stable pseudo-colour derived from the ID's hash.
static func color_for(id: String) -> Color:
	var hashed: int = absi(id.hash())
	return Color.from_hsv(float(hashed % 360) / 360.0, 0.45, 0.75)


static func _draw_border(image: Image, color: Color) -> void:
	var width: int = image.get_width()
	var height: int = image.get_height()
	for x: int in width:
		image.set_pixel(x, 0, color)
		image.set_pixel(x, height - 1, color)
	for y: int in height:
		image.set_pixel(0, y, color)
		image.set_pixel(width - 1, y, color)


## A darker band at the top stands in for the ID label until real art lands.
static func _draw_label_band(image: Image, color: Color) -> void:
	var band: int = mini(LABEL_BAND_HEIGHT, image.get_height() / 4)
	for y: int in band:
		for x: int in image.get_width():
			image.set_pixel(x, y, color)
