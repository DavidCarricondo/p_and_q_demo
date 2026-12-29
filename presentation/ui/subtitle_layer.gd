class_name SubtitleLayer
extends Control

## Renders `say_line` and `show_text` (Sections 8.3, 18.3).
##
## Lines appear as outlined text above the speaker's head, clamped into the
## viewport, and are never unskippable: a click or `skip_line` dismisses them.

signal line_dismissed

const MARGIN: float = 24.0
const TOAST_SEC: float = 2.2

var _label: Label = null
var _toast: Label = null
var _speaker_id: String = ""
## Who is currently playing their talk animation, so the pose is taken off the
## previous speaker when a line replaces another.
var _talking_id: String = ""
var _blocking: bool = false
## Runs when the current line is dismissed (dialogue lines acknowledge the
## session through this instead of completing the effect queue directly).
var _on_dismiss: Callable = Callable()
## Invalidates stale auto-dismiss timers when a newer line replaces the old one.
var _generation: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_label = Label.new()
	_label.visible = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_subtitle(_label, Color.WHITE)
	add_child(_label)
	_toast = Label.new()
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_subtitle(_toast, UiTheme.COLOR_HIGHLIGHT)
	add_child(_toast)


func _process(_delta: float) -> void:
	if _label.visible and not _speaker_id.is_empty():
		_place_above_speaker()


## Presenter for `say_line` / `show_text`.
func handle_op(op: Dictionary, blocking: bool, skipping: bool) -> bool:
	var text: String = LocalizationHelper.t(String(op.get("text_key", "")))
	if String(op.get("op", "")) == Ops.SHOW_TEXT:
		_show_toast(text)
		return false
	_speaker_id = String(op.get("speaker_id", ""))
	_blocking = blocking and not skipping
	show_line(text, _color_for(_speaker_id), _duration_for(op, text))
	return _blocking


## Shows one line for `duration` seconds, or until dismissed.
func show_line(text: String, color: Color, duration: float) -> void:
	_present(text, color)
	_arm_timer(duration)


## Renders a dialogue-session line (Section 18.3). Identical to `say_line` on
## screen; the difference is who gets told when it goes away: the dialogue
## session, never the effect queue directly. Auto-advance only when the node
## asks for it (14.2.3) — otherwise the line waits for a click or `skip_line`.
func show_dialogue_line(
	speaker_id: String, text: String, color: Color, auto: bool, duration: float
) -> void:
	_speaker_id = speaker_id
	_blocking = false
	_on_dismiss = DialogueService.advance
	_present(text, color)
	if auto:
		_arm_timer(duration)


## Dismisses the showing line and releases whoever is waiting on it.
func dismiss() -> void:
	if not _label.visible:
		return
	_label.visible = false
	_generation += 1
	_set_talking("")
	var callback: Callable = _on_dismiss
	_on_dismiss = Callable()
	line_dismissed.emit()
	if _blocking:
		_blocking = false
		GameStateService.interpreter.complete_blocking()
	elif callback.is_valid():
		callback.call()


func _present(text: String, color: Color) -> void:
	_generation += 1
	_label.text = text
	_label.add_theme_color_override("font_color", color)
	_label.visible = true
	_set_talking(_speaker_id)
	_place_above_speaker()


## The speaker holds its talk animation for exactly as long as its line is on
## screen (12.2) — a `say_line` and a dialogue line behave identically here.
func _set_talking(speaker_id: String) -> void:
	if speaker_id != _talking_id:
		var previous: ActorView = _view_for(_talking_id)
		if previous != null:
			previous.set_action("")
		_talking_id = speaker_id
	# Reapplied on every line rather than only on a change of speaker: walking
	# away mid-line takes the pose off the actor, and the next line puts it back.
	var view: ActorView = _view_for(_talking_id)
	if view != null:
		view.set_action(Statuses.ANIM_TALK)


## The speaker's view in the room on screen, or null — a line may well be spoken
## by someone the player cannot see (an offscreen object, a narrator).
func _view_for(speaker_id: String) -> ActorView:
	if speaker_id.is_empty() or SceneManager.current_view == null:
		return null
	return SceneManager.current_view.get_entity_view(speaker_id)


## Auto-dismiss that goes stale the moment a newer line replaces this one.
func _arm_timer(duration: float) -> void:
	var generation: int = _generation
	get_tree().create_timer(duration).timeout.connect(
		func() -> void:
			if generation == _generation:
				dismiss()
	)


func is_showing() -> bool:
	return _label.visible


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.position = Vector2(0.0, UiTheme.CANVAS.y * 0.35)
	_toast.size = Vector2(UiTheme.CANVAS.x, 60.0)
	await get_tree().create_timer(TOAST_SEC).timeout
	_toast.visible = false


## Subtitle placement clamps into the viewport at screen edges (18.6).
func _place_above_speaker() -> void:
	var width: float = 900.0
	var anchor: Vector2 = Vector2(UiTheme.CANVAS.x * 0.5, UiTheme.CANVAS.y * 0.5)
	var view: ActorView = _view_for(_speaker_id)
	if view != null:
		var rect: Rect2 = view.get_pick_rect()
		anchor = (
			SceneManager.current_view.get_global_transform()
			* Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y)
		)
	_label.size = Vector2(width, 80.0)
	_label.position = Vector2(
		clampf(anchor.x - width * 0.5, MARGIN, UiTheme.CANVAS.x - width - MARGIN),
		clampf(anchor.y - 96.0, MARGIN, UiTheme.ROOM_VIEWPORT_HEIGHT - 96.0)
	)


func _color_for(speaker_id: String) -> Color:
	var actor: ActorDef = ContentDB.get_actor(speaker_id)
	if actor != null:
		return actor.text_color
	# Speaking objects are allowed (21.7); they get the neutral subtitle colour.
	return UiTheme.COLOR_TEXT


## Reading-speed formula shared with the dialogue UI (14.2.3).
func _duration_for(op: Dictionary, text: String) -> float:
	if op.has("duration_sec"):
		return float(op["duration_sec"])
	return maxf(1.6, text.length() * 0.09)
