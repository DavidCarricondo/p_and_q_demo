class_name GameplayUi
extends Control

## Assembles the gameplay HUD and translates clicks into intents
## (Sections 11.4, 18.1).
##
## This is the only place player input becomes an intent. It never decides an
## outcome: it walks the character to the target and asks `GameStateService`
## what happens.

## How close the player character must be for a walk_to interaction to count.
const INTERACTION_RANGE: float = 90.0

var verb_grid: VerbGrid = null
var sentence_line: SentenceLine = null
var inventory_strip: InventoryStrip = null
var dialogue_ui: DialogueUi = null
var subtitles: SubtitleLayer = null
var cursor: CursorManager = null

var selected_item: String = ""

var _hovered_id: String = ""
var _pending: Dictionary = {}
var _bar: Control = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_bar()
	subtitles = SubtitleLayer.new()
	add_child(subtitles)
	cursor = CursorManager.new()
	add_child(cursor)


func _ready() -> void:
	GameStateService.register_presenter([Ops.SAY_LINE, Ops.SHOW_TEXT], subtitles.handle_op)
	GameStateService.register_presenter(
		[EffectInterpreter.OP_DIALOGUE_BEAT], DialogueService.handle_op
	)
	DialogueService.line_shown.connect(subtitles.show_dialogue_line)
	verb_grid.verb_armed.connect(_on_verb_armed)
	inventory_strip.slot_clicked.connect(_on_slot_clicked)
	inventory_strip.slot_hovered.connect(_on_slot_hovered)
	DialogueService.session_started.connect(_on_dialogue_session_started)
	DialogueService.session_ended.connect(_on_dialogue_session_ended)


func _process(_delta: float) -> void:
	_update_hover()
	_update_pending_interaction()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skip_line") and subtitles.is_showing():
		get_viewport().set_input_as_handled()
		subtitles.dismiss()
		return
	if not (event is InputEventMouseButton) or not event.is_pressed():
		return
	var button := event as InputEventMouseButton
	if button.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_clear_selection()
		return
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if subtitles.is_showing():
		get_viewport().set_input_as_handled()
		subtitles.dismiss()
		return
	if button.position.y > UiTheme.ROOM_VIEWPORT_HEIGHT:
		return
	get_viewport().set_input_as_handled()
	_on_room_click(button.position)


# --- Input → intent ---------------------------------------------------------


func _on_room_click(screen_point: Vector2) -> void:
	if GameStateService.is_input_locked() or SceneManager.current_view == null:
		return
	var room_point: Vector2 = _to_room(screen_point)
	var pick: Dictionary = SceneManager.current_view.pick(room_point)
	if pick.is_empty():
		_cancel_pending()
		_walk_to(room_point)
		return

	var target_id: String = String(pick["id"])
	var verb: String = _verb_for(target_id)
	_pending = {"verb": verb, "target": target_id, "item": selected_item}
	var walk_to: Dictionary = GameStateService.queries.get_walk_to(target_id)
	if not walk_to["has"]:
		_run_pending()
		return
	_walk_to(walk_to["value"])


## A new click during approach cancels the pending interaction (Pillar 5).
func _walk_to(point: Vector2) -> void:
	var player: ActorView = SceneManager.current_view.player_view
	if player == null or player.walker == null:
		_run_pending()
		return
	player.walker.walk_to(point)


func _update_pending_interaction() -> void:
	if _pending.is_empty() or SceneManager.current_view == null:
		return
	# A bark or sequence can lock input mid-approach; the pending interaction
	# waits it out instead of firing into a busy queue (8.4.5).
	if GameStateService.is_input_locked():
		return
	var player: ActorView = SceneManager.current_view.player_view
	if player == null:
		return
	if player.walker != null and player.walker.is_walking():
		return
	var walk_to: Dictionary = GameStateService.queries.get_walk_to(String(_pending["target"]))
	if walk_to["has"] and player.position.distance_to(walk_to["value"]) > INTERACTION_RANGE:
		var pending: Dictionary = _pending
		_pending = {}
		GameStateService.perform_unreachable(String(pending["verb"]), String(pending["target"]))
		return
	if walk_to["has"]:
		player.face_point(walk_to["value"])
	_run_pending()


func _run_pending() -> void:
	if _pending.is_empty():
		return
	var pending: Dictionary = _pending
	_pending = {}
	var target_id: String = String(pending["target"])
	var item_id: String = String(pending["item"])
	if ContentDB.corpus.exits.has(target_id) and item_id.is_empty():
		GameStateService.perform_intent(Verbs.USE, target_id)
	else:
		GameStateService.perform_intent(String(pending["verb"]), target_id, item_id)
	_clear_selection()


func _cancel_pending() -> void:
	_pending = {}


## Grid verb if one is armed, otherwise the target's own default verb (18.1).
func _verb_for(target_id: String) -> String:
	if not selected_item.is_empty():
		return Verbs.USE
	if not verb_grid.armed_verb.is_empty():
		return verb_grid.armed_verb
	return _default_verb_of(target_id)


func _default_verb_of(target_id: String) -> String:
	var entity: EntityDef = ContentDB.get_entity(target_id)
	if entity != null:
		return entity.get_default_verb(GameStateService.get_entity_state(target_id))
	var hotspot: HotspotDef = ContentDB.get_hotspot(target_id)
	if hotspot != null:
		return hotspot.default_verb
	if ContentDB.corpus.exits.has(target_id):
		return Verbs.USE
	return Verbs.LOOK


# --- Inventory --------------------------------------------------------------


func _on_slot_clicked(item_id: String) -> void:
	if GameStateService.is_input_locked():
		return
	if not verb_grid.armed_verb.is_empty():
		var verb: String = verb_grid.armed_verb
		verb_grid.disarm()
		GameStateService.perform_intent(verb, item_id)
		return
	if selected_item.is_empty():
		_select_item(item_id)
		return
	if selected_item == item_id:
		_clear_selection()
		return
	var first: String = selected_item
	_clear_selection()
	GameStateService.perform_combine(first, item_id)


func _on_slot_hovered(item_id: String) -> void:
	_hovered_id = item_id
	_refresh_sentence(item_id)


func _select_item(item_id: String) -> void:
	selected_item = item_id
	cursor.carry_item(item_id)
	_refresh_sentence(_hovered_id)


func _clear_selection() -> void:
	if selected_item.is_empty() and verb_grid.armed_verb.is_empty():
		return
	selected_item = ""
	verb_grid.disarm()
	cursor.carry_item("")
	_refresh_sentence(_hovered_id)


# --- Hover feedback ---------------------------------------------------------


func _update_hover() -> void:
	if SceneManager.current_view == null:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	if mouse.y > UiTheme.ROOM_VIEWPORT_HEIGHT:
		return
	var pick: Dictionary = SceneManager.current_view.pick(_to_room(mouse))
	var id: String = String(pick.get("id", ""))
	cursor.set_form(String(pick.get("cursor", Statuses.CURSOR_DEFAULT)))
	if id == _hovered_id:
		return
	_hovered_id = id
	_refresh_sentence(id)
	verb_grid.highlight_default(_default_verb_of(id) if not id.is_empty() else "")


func _refresh_sentence(target_id: String) -> void:
	if target_id.is_empty() and selected_item.is_empty() and verb_grid.armed_verb.is_empty():
		sentence_line.clear_sentence()
		return
	sentence_line.compose(verb_grid.armed_verb, selected_item, target_id)


func _on_verb_armed(_verb: String) -> void:
	_refresh_sentence(_hovered_id)


## Choice menus replace the verb grid and inventory area (18.3).
func _on_dialogue_session_started(_dialogue_id: String) -> void:
	_bar.visible = true
	verb_grid.visible = false
	inventory_strip.visible = false


func _on_dialogue_session_ended(_dialogue_id: String) -> void:
	verb_grid.visible = true
	inventory_strip.visible = true
	sentence_line.clear_sentence()


## Screen coordinates to room coordinates through the world transform.
func _to_room(screen_point: Vector2) -> Vector2:
	return SceneManager.current_view.get_global_transform().affine_inverse() * screen_point


# --- Layout -----------------------------------------------------------------


func _build_bar() -> void:
	_bar = UiTheme.make_panel(UiTheme.COLOR_BAR)
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_top = -(UiTheme.BAR_HEIGHT + UiTheme.SENTENCE_HEIGHT)
	_bar.offset_bottom = 0.0
	add_child(_bar)

	sentence_line = SentenceLine.new()
	sentence_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sentence_line.offset_bottom = UiTheme.SENTENCE_HEIGHT
	_bar.add_child(sentence_line)

	var columns := HBoxContainer.new()
	columns.set_anchors_preset(Control.PRESET_FULL_RECT)
	columns.offset_top = UiTheme.SENTENCE_HEIGHT + 6.0
	columns.offset_left = 40.0
	columns.offset_right = -40.0
	columns.add_theme_constant_override("separation", 40)
	_bar.add_child(columns)

	verb_grid = VerbGrid.new()
	verb_grid.custom_minimum_size = Vector2(UiTheme.VERB_GRID_WIDTH, 0)
	columns.add_child(verb_grid)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)

	inventory_strip = InventoryStrip.new()
	right.add_child(inventory_strip)

	dialogue_ui = DialogueUi.new()
	dialogue_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialogue_ui.offset_left = 60.0
	dialogue_ui.offset_top = UiTheme.SENTENCE_HEIGHT + 6.0
	_bar.add_child(dialogue_ui)
