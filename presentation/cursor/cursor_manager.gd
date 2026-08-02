class_name CursorManager
extends Node

## Cursor forms and the carried-item icon (Section 18.2).
##
## The cursor deliberately does not change shape over ordinary hotspots — names
## in the sentence line do the signalling, which is both classic and honest
## about what is interactive (Pillar 3).

const HOTSPOT: Vector2 = Vector2.ZERO
const ITEM_ICON_SIZE: int = 48

var _current: String = ""


## Applies a cursor form by name (`default`, `exit_left`, `wait`, …).
func set_form(form: String) -> void:
	if form == _current:
		return
	_current = form
	if DisplayServer.get_name() == "headless":
		return
	if form == Statuses.CURSOR_DEFAULT:
		Input.set_custom_mouse_cursor(_texture_for(form))
		return
	Input.set_custom_mouse_cursor(_texture_for(form), Input.CURSOR_ARROW, HOTSPOT)


## Carries an item icon on the cursor while it is selected (11.6).
func carry_item(item_id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if item_id.is_empty():
		_current = ""
		set_form(Statuses.CURSOR_DEFAULT)
		return
	_current = Statuses.CURSOR_ITEM
	var item: ItemDef = ContentDB.get_item(item_id)
	var image: Image = null
	if item != null and ResourceLoader.exists(item.icon):
		image = (load(item.icon) as Texture2D).get_image()
	else:
		image = PlaceholderArt.icon_image(item_id)
	image.resize(ITEM_ICON_SIZE, ITEM_ICON_SIZE)
	Input.set_custom_mouse_cursor(
		ImageTexture.create_from_image(image), Input.CURSOR_ARROW, HOTSPOT
	)


func _texture_for(form: String) -> Texture2D:
	var path: String = AssetPaths.cursor(form)
	if ResourceLoader.exists(path):
		return load(path)
	return null
