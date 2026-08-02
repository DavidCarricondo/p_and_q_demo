class_name VerbGrid
extends GridContainer

## The nine-verb grid of Decision D-004 (Section 18.1).
##
## Clicking a verb arms it for the next target click; hovering a target
## highlights that target's default verb. Every verb is always attemptable on
## everything — the largest comedy surface the interface can offer (Pillar 1).

signal verb_armed(verb: String)

var armed_verb: String = ""

var _buttons: Dictionary = {}
var _highlighted: String = ""


func _init() -> void:
	columns = 3
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 6)
	for verb: String in Verbs.ALL:
		var button := Button.new()
		button.text = LocalizationHelper.t(Verbs.label_key(verb))
		button.custom_minimum_size = Vector2(210, 46)
		button.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE_VERB)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: arm(verb))
		add_child(button)
		_buttons[verb] = button


## Arms `verb` for the next target click; re-arming the same verb disarms it.
func arm(verb: String) -> void:
	armed_verb = "" if verb == armed_verb else verb
	_refresh()
	verb_armed.emit(armed_verb)


func disarm() -> void:
	if armed_verb.is_empty():
		return
	armed_verb = ""
	_refresh()
	verb_armed.emit("")


## Highlights the default verb of whatever the pointer is over (18.1).
func highlight_default(verb: String) -> void:
	if verb == _highlighted:
		return
	_highlighted = verb
	_refresh()


func _refresh() -> void:
	for verb: String in _buttons.keys():
		var button: Button = _buttons[verb]
		var active: bool = verb == armed_verb
		var hinted: bool = verb == _highlighted and armed_verb.is_empty()
		button.add_theme_color_override(
			"font_color",
			UiTheme.COLOR_HIGHLIGHT if active or hinted else UiTheme.COLOR_TEXT
		)
