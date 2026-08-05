class_name UiTheme
extends RefCounted

## Shared layout constants and small builders for the gameplay UI (Section 18.1).
##
## Keeping them in one place means the fixed 1920×1080 canvas layout is stated
## once, and every widget agrees on where the bottom bar starts.

const CANVAS: Vector2 = Vector2(1920, 1080)
const ROOM_VIEWPORT_HEIGHT: float = 860.0
const SENTENCE_HEIGHT: float = 40.0
const BAR_HEIGHT: float = 180.0
const VERB_GRID_WIDTH: float = 700.0
const SLOT_SIZE: float = 96.0
const VISIBLE_SLOTS: int = 8

const COLOR_BAR: Color = Color(0.07, 0.06, 0.09, 0.94)
const COLOR_TEXT: Color = Color(0.92, 0.90, 0.85)
const COLOR_HIGHLIGHT: Color = Color(1.0, 0.86, 0.45)
const FONT_SIZE_SENTENCE: int = 26
const FONT_SIZE_VERB: int = 24
const FONT_SIZE_SUBTITLE: int = 28


## The scale the 1920×1080 room art is drawn at so it fits above the bar.
static func room_scale() -> float:
	return ROOM_VIEWPORT_HEIGHT / CANVAS.y


## Horizontal offset that centres the scaled room in the canvas.
static func room_offset() -> Vector2:
	return Vector2((CANVAS.x - CANVAS.x * room_scale()) * 0.5, 0.0)


static func make_label(text: String, size: int, color: Color = COLOR_TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


static func make_panel(color: Color) -> ColorRect:
	var panel := ColorRect.new()
	panel.color = color
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel


## Outlined subtitle style: readable over any background (18.3).
static func style_subtitle(label: Label, color: Color) -> void:
	label.add_theme_font_size_override("font_size", FONT_SIZE_SUBTITLE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
