class_name InventoryStrip
extends HBoxContainer

## A window over the ordered inventory list (Section 13.3): eight visible slots
## with scroll arrows beyond, never a cap — the architecture assumes hundreds.

signal slot_clicked(item_id: String)
signal slot_hovered(item_id: String)

var _slots: Array[TextureRect] = []
var _slot_items: Array[String] = []
var _offset: int = 0
var _left_arrow: Button = null
var _right_arrow: Button = null
var _flash_item: String = ""


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_left_arrow = _make_arrow("◄", -1)
	add_child(_left_arrow)
	for i: int in UiTheme.VISIBLE_SLOTS:
		var slot := TextureRect.new()
		slot.custom_minimum_size = Vector2(UiTheme.SLOT_SIZE, UiTheme.SLOT_SIZE)
		slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		slot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		var index: int = i
		slot.gui_input.connect(func(event: InputEvent) -> void: _on_slot_input(event, index))
		slot.mouse_entered.connect(func() -> void: slot_hovered.emit(_item_at(index)))
		slot.mouse_exited.connect(func() -> void: slot_hovered.emit(""))
		add_child(slot)
		_slots.append(slot)
	_right_arrow = _make_arrow("►", 1)
	add_child(_right_arrow)


func _ready() -> void:
	EventBus.subscribe(Events.ITEM_ADDED, _on_item_added)
	EventBus.subscribe(Events.ITEM_REMOVED, func(_p: Dictionary) -> void: refresh())
	refresh()


## Rebuilds the strip from the live inventory order.
func refresh() -> void:
	_slot_items = GameStateService.get_inventory()
	var max_offset: int = maxi(0, _slot_items.size() - UiTheme.VISIBLE_SLOTS)
	_offset = clampi(_offset, 0, max_offset)
	_left_arrow.visible = _offset > 0
	_right_arrow.visible = _offset < max_offset
	for i: int in _slots.size():
		var item_id: String = _item_at(i)
		var slot: TextureRect = _slots[i]
		if item_id.is_empty():
			slot.texture = null
			slot.modulate = Color.WHITE
			continue
		slot.texture = _icon_for(item_id)
		slot.modulate = (
			UiTheme.COLOR_HIGHLIGHT if item_id == _flash_item else Color.WHITE
		)


func _item_at(slot_index: int) -> String:
	var index: int = _offset + slot_index
	return _slot_items[index] if index < _slot_items.size() else ""


func _icon_for(item_id: String) -> Texture2D:
	var item: ItemDef = ContentDB.get_item(item_id)
	if item != null and ResourceLoader.exists(item.icon):
		return load(item.icon)
	return PlaceholderArt.icon_texture(item_id)


func _make_arrow(label: String, direction: int) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(40, UiTheme.SLOT_SIZE)
	button.pressed.connect(
		func() -> void:
			_offset += direction
			refresh()
	)
	return button


func _on_slot_input(event: InputEvent, slot_index: int) -> void:
	if not (event is InputEventMouseButton) or not event.is_pressed():
		return
	var item_id: String = _item_at(slot_index)
	if item_id.is_empty():
		return
	slot_clicked.emit(item_id)


## New-item feedback: slot flash + `sfx_item_get` (13.3).
func _on_item_added(payload: Dictionary) -> void:
	_flash_item = String(payload.get("item_id", ""))
	refresh()
	AudioService.play_sfx("sfx_item_get")
	await get_tree().create_timer(0.35).timeout
	_flash_item = ""
	refresh()
