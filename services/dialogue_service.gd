extends Node

## Runs a dialogue session and coordinates the engine with the UI (Section 5.2).
##
## The engine decides *what* is said; this service decides *when* the player has
## seen it. It presents one beat, waits for the UI (or, headless, for the test
## runner) to acknowledge, and reports back to the effect queue.

signal line_shown(speaker_id: String, text: String, color: Color, auto: bool, duration: float)
signal choices_shown(options: Array)  ## Array of { id, text }
signal session_started(dialogue_id: String)
signal session_ended(dialogue_id: String)

## When no dialogue UI is present (headless tests, the E2E runner), lines
## acknowledge themselves and choices are answered by `choose`.
var auto_advance_lines: bool = false

var _pending_beat: DialogueBeat = null


func _ready() -> void:
	EventBus.subscribe(Events.DIALOGUE_STARTED, _on_dialogue_started)
	EventBus.subscribe(Events.DIALOGUE_ENDED, _on_dialogue_ended)


## Presenter for the interpreter's dialogue beat op.
func handle_op(op: Dictionary, _blocking: bool, _skipping: bool) -> bool:
	var beat: DialogueBeat = op.get("beat")
	if beat == null:
		return false
	_pending_beat = beat
	if beat.kind == DialogueBeat.KIND_CHOICE:
		choices_shown.emit(_localize_options(beat.options))
		return true
	line_shown.emit(
		beat.speaker_id,
		LocalizationHelper.t(beat.text_key),
		_speaker_color(beat.speaker_id),
		beat.auto,
		beat.duration_sec if beat.duration_sec > 0.0 else _reading_time(beat.text_key)
	)
	if auto_advance_lines:
		advance()
		return false
	return true


## Acknowledges the shown line and lets the session continue.
func advance() -> void:
	if _pending_beat == null or _pending_beat.kind != DialogueBeat.KIND_LINE:
		return
	_pending_beat = null
	GameStateService.dialogue_engine.advance_to_next()
	GameStateService.interpreter.complete_blocking()


## Applies the player's menu pick.
func choose(option_id: String) -> void:
	if _pending_beat == null or _pending_beat.kind != DialogueBeat.KIND_CHOICE:
		return
	_pending_beat = null
	GameStateService.dialogue_engine.choose(option_id)
	GameStateService.interpreter.complete_blocking()


## The option list currently on screen (E2E runner and UI rebuilds).
func get_pending_options() -> Array:
	if _pending_beat == null or _pending_beat.kind != DialogueBeat.KIND_CHOICE:
		return []
	return _localize_options(_pending_beat.options)


func is_session_open() -> bool:
	return GameStateService.dialogue_engine != null and GameStateService.dialogue_engine.is_active()


## Reading-speed formula of Section 14.2.3.
func _reading_time(text_key: String) -> float:
	return maxf(1.6, LocalizationHelper.t(text_key).length() * 0.09)


func _localize_options(options: Array) -> Array:
	var localized: Array = []
	for option: Dictionary in options:
		localized.append(
			{"id": option["id"], "text": LocalizationHelper.t(String(option["text_key"]))}
		)
	return localized


## Subtitle colour per speaker (18.3); non-actor speakers fall back to white.
func _speaker_color(speaker_id: String) -> Color:
	var actor: ActorDef = ContentDB.get_actor(speaker_id)
	if actor != null:
		return actor.text_color
	return Color.WHITE


func _on_dialogue_started(payload: Dictionary) -> void:
	GameStateService.dialogue_active = true
	session_started.emit(String(payload.get("dialogue_id", "")))


func _on_dialogue_ended(payload: Dictionary) -> void:
	GameStateService.dialogue_active = false
	_pending_beat = null
	session_ended.emit(String(payload.get("dialogue_id", "")))
