class_name StoryCard
extends Control

## Full-screen narrative card (Section 18.4, D-008): the premise screen shown
## before a new game and the end screen shown when the demo quest completes.
##
## Purely presentational — it renders localized text and forwards button
## presses; it never touches game state.

const BODY_WIDTH: float = 980.0

var _box: VBoxContainer = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop: ColorRect = UiTheme.make_panel(Color(0.03, 0.03, 0.06, 0.97))
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_CENTER)
	_box.offset_left = -BODY_WIDTH * 0.5
	_box.offset_right = BODY_WIDTH * 0.5
	_box.offset_top = -320.0
	_box.offset_bottom = 320.0
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 22)
	add_child(_box)
	visible = false


## Shows the card. `body_keys` render as one paragraph each; `buttons` is an
## array of `{ text_key: String, action: Callable }` rendered in order.
func show_card(title_key: String, body_keys: Array, buttons: Array) -> void:
	for child: Node in _box.get_children():
		child.queue_free()
	var title: Label = UiTheme.make_label(
		LocalizationHelper.t(title_key), 64, UiTheme.COLOR_HIGHLIGHT
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	_box.add_child(_spacer(18.0))
	for body_key: String in body_keys:
		var line: Label = UiTheme.make_label(LocalizationHelper.t(body_key), 30)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(BODY_WIDTH, 0)
		_box.add_child(line)
	_box.add_child(_spacer(26.0))
	for entry: Dictionary in buttons:
		var button := Button.new()
		button.text = LocalizationHelper.t(String(entry["text_key"]))
		button.custom_minimum_size = Vector2(460, 56)
		button.add_theme_font_size_override("font_size", 28)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var action: Callable = entry["action"]
		button.pressed.connect(
			func() -> void:
				visible = false
				action.call()
		)
		_box.add_child(button)
	visible = true


func _spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer
