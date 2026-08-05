class_name PlaceholderArt
extends RefCounted

## Generates labelled placeholder textures in memory when an asset is missing
## (Sections 26.2, 29.2).
##
## Placeholder discipline: the game is playable the moment content validates, so
## art never blocks design. `tools/gen_placeholders.gd` writes the same images to
## disk at their real asset paths for committing, and final art later overwrites
## those files under the same names.

const LABEL_MARGIN: int = 6
const ROOM_LABEL_SCALE: int = 6
const ENTITY_LABEL_SCALE: int = 2
const ICON_LABEL_SCALE: int = 1


## A flat colour box carrying its entity ID, deterministically tinted so
## entities stay distinguishable at a glance. `sprite_name` (the state's sprite)
## is drawn underneath and shifts the tint, so state changes are visible even at
## placeholder stage — the world must react on screen, not only in text
## (Pillar 4).
static func entity_texture(id: String, size: Vector2i, sprite_name: String = "") -> Texture2D:
	return ImageTexture.create_from_image(entity_image(id, size, sprite_name))


static func entity_image(id: String, size: Vector2i, sprite_name: String = "") -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var tint: Color = color_for(id)
	if not sprite_name.is_empty():
		tint = tint.lerp(color_for(sprite_name), 0.25)
	image.fill(tint)
	_draw_border(image, Color(0, 0, 0, 0.6))
	_draw_label_band(image, tint.darkened(0.45))
	var label: String = id
	if not sprite_name.is_empty():
		label = "%s_%s" % [id, sprite_name]
	_draw_wrapped_label(image, label, tint.darkened(0.45))
	return image


## A room background: solid colour, the walkable area painted so authored
## polygons are checkable at a glance, and the room ID across the middle.
static func room_image(
	room_id: String,
	size: Vector2i,
	walkable: Array[PackedVector2Array] = [],
	holes: Array[PackedVector2Array] = []
) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var tint: Color = color_for(room_id)
	image.fill(tint.darkened(0.6))
	for polygon: PackedVector2Array in walkable:
		_fill_polygon(image, polygon, tint.darkened(0.42))
	for polygon: PackedVector2Array in holes:
		_fill_polygon(image, polygon, tint.darkened(0.72))
	for polygon: PackedVector2Array in walkable:
		_draw_polygon_outline(image, polygon, tint.lightened(0.2))
	for polygon: PackedVector2Array in holes:
		_draw_polygon_outline(image, polygon, tint.lightened(0.35))
	_draw_border(image, tint)
	PlaceholderFont.draw_centered(
		image, room_id, size.x / 2, size.y / 3, tint.lightened(0.35), ROOM_LABEL_SCALE
	)
	return image


static func room_texture(room_id: String, size: Vector2i) -> Texture2D:
	return ImageTexture.create_from_image(room_image(room_id, size))


## An inventory icon labelled with the part of the item ID that fits.
static func icon_image(item_id: String, size: Vector2i = Vector2i(96, 96)) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var tint: Color = color_for(item_id)
	image.fill(tint)
	_draw_border(image, Color(0, 0, 0, 0.7))
	_draw_wrapped_label(image, item_id.trim_prefix("item_"), tint.darkened(0.5), ICON_LABEL_SCALE)
	return image


static func icon_texture(item_id: String) -> Texture2D:
	return ImageTexture.create_from_image(icon_image(item_id))


## Stable pseudo-colour derived from the ID's hash.
static func color_for(id: String) -> Color:
	var hashed: int = absi(id.hash())
	return Color.from_hsv(float(hashed % 360) / 360.0, 0.45, 0.75)


## Splits the ID across lines on `_` so long names stay legible in a small box.
static func _draw_wrapped_label(
	image: Image, id: String, color: Color, scale: int = ENTITY_LABEL_SCALE
) -> void:
	var parts: PackedStringArray = id.split("_", false)
	var line_height: int = PlaceholderFont.height(scale) + 2
	var top: int = maxi(LABEL_MARGIN, (image.get_height() - parts.size() * line_height) / 2)
	for index: int in parts.size():
		if top + line_height > image.get_height():
			return
		PlaceholderFont.draw_centered(image, parts[index], image.get_width() / 2, top, color, scale)
		top += line_height


static func _draw_border(image: Image, color: Color) -> void:
	var width: int = image.get_width()
	var height: int = image.get_height()
	for x: int in width:
		image.set_pixel(x, 0, color)
		image.set_pixel(x, height - 1, color)
	for y: int in height:
		image.set_pixel(0, y, color)
		image.set_pixel(width - 1, y, color)


## A darker band at the top marks the entity's "head" so mirrored and scaled
## placeholders still read as oriented boxes.
static func _draw_label_band(image: Image, color: Color) -> void:
	var band: int = mini(6, image.get_height() / 8)
	for y: int in band:
		for x: int in image.get_width():
			image.set_pixel(x, y, color)


static func _fill_polygon(image: Image, polygon: PackedVector2Array, color: Color) -> void:
	if polygon.size() < 3:
		return
	var bounds: Rect2 = _bounds(polygon)
	var from_y: int = maxi(0, int(bounds.position.y))
	var to_y: int = mini(image.get_height() - 1, int(bounds.end.y))
	var from_x: int = maxi(0, int(bounds.position.x))
	var to_x: int = mini(image.get_width() - 1, int(bounds.end.x))
	for y: int in range(from_y, to_y + 1):
		for x: int in range(from_x, to_x + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), polygon):
				image.set_pixel(x, y, color)


static func _draw_polygon_outline(image: Image, polygon: PackedVector2Array, color: Color) -> void:
	for index: int in polygon.size():
		_draw_line(image, polygon[index], polygon[(index + 1) % polygon.size()], color)


static func _draw_line(image: Image, from: Vector2, to: Vector2, color: Color) -> void:
	var steps: int = int(maxf(absf(to.x - from.x), absf(to.y - from.y)))
	if steps <= 0:
		return
	for step: int in steps + 1:
		var point: Vector2 = from.lerp(to, float(step) / float(steps))
		var x: int = int(point.x)
		var y: int = int(point.y)
		if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
			image.set_pixel(x, y, color)


static func _bounds(polygon: PackedVector2Array) -> Rect2:
	var rect := Rect2(polygon[0], Vector2.ZERO)
	for point: Vector2 in polygon:
		rect = rect.expand(point)
	return rect
