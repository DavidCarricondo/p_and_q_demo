class_name DialogueUi
extends VBoxContainer

## The choice menu of a dialogue session (Section 18.3).
##
## Options replace the verb grid and inventory area while a menu is open; number
## keys 1–5 select. Lines themselves are rendered by the subtitle layer, since a
## dialogue line and a `say_line` look identical to the player by design.

const MAX_VISIBLE: int = 5

var _buttons: Array[Button] = []


func _ready() -> void:
	visible = false
	add_theme_constant_override("separation", 4)
	DialogueService.choices_shown.connect(show_options)
	DialogueService.session_ended.connect(func(_id: String) -> void: hide_options())


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	var key_event := event as InputEventKey
	if key_event == null:
		return
	var index: int = key_event.keycode - KEY_1
	if index >= 0 and index < _buttons.size():
		get_viewport().set_input_as_handled()
		_buttons[index].emit_signal("pressed")


## Shows `options` — Array of { id, text } — as a vertical list.
func show_options(options: Array) -> void:
	hide_options()
	var shown: int = 0
	for option: Dictionary in options:
		if shown >= MAX_VISIBLE:
			break
		var button := Button.new()
		button.text = "%d. %s" % [shown + 1, String(option["text"])]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE_VERB)
		var option_id: String = String(option["id"])
		button.pressed.connect(func() -> void: _choose(option_id))
		add_child(button)
		_buttons.append(button)
		shown += 1
	visible = shown > 0


func hide_options() -> void:
	for button: Button in _buttons:
		button.queue_free()
	_buttons.clear()
	visible = false


func _choose(option_id: String) -> void:
	hide_options()
	DialogueService.choose(option_id)
