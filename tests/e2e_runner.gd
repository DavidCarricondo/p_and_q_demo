class_name E2ERunner
extends RefCounted

## Drives a full playthrough of the demo through the real services, headlessly
## (Section 30.4).
##
## It replaces only the presentation layer: every blocking op completes
## immediately, `change_room` publishes the room events `SceneManager` would, and
## timers are advanced by injected time. Everything else — ContentDB, the effect
## queue, the resolver, the engines, the EventBus — is the shipping code.

## Ops the runner stands in for. Anything not listed here has no presentation
## side and runs entirely in L1.
const PRESENTED_OPS: Array[String] = [
	Ops.SAY_LINE,
	Ops.SHOW_TEXT,
	Ops.PLAY_ANIM,
	Ops.PLAY_SFX,
	Ops.PLAY_MUSIC,
	Ops.STOP_MUSIC,
	Ops.SET_AMBIENT,
	Ops.MOVE_ACTOR,
	Ops.FACE_ACTOR,
	Ops.WAIT,
	Ops.CHANGE_ROOM,
]

## Fast-forward every sequence instead of playing it (invariant 30.2.2).
var skip_sequences: bool = false

## Text keys presentation was asked to show, in order.
var _spoken: Array[String] = []
## Event names published, in order — the determinism fingerprint (30.2.3).
var _events: Array[String] = []
## Progress regressions observed, which must stay empty (30.2.6).
var _regressions: Array[String] = []
var _visited_rooms: Dictionary = {}
## This runner's own event subscriptions: [{ event, handler }].
var _watchers: Array[Dictionary] = []


## Boots a new game exactly as the main menu would.
func start(content_db: Node) -> void:
	content_db.call("load_corpus")
	_watch_events()
	GameStateService.register_presenter(PRESENTED_OPS, _present)
	GameStateService.register_presenter([EffectInterpreter.OP_DIALOGUE_BEAT], _present_beat)
	DialogueService.auto_advance_lines = true
	GameStateService.new_game()
	_enter_room(GameStateService.state.current_room_id, ContentDB.get_config().starting_entry)
	_settle()


## Detaches the runner completely: a torn-down runner must stop observing, or a
## later playthrough would keep appending to its log.
func teardown() -> void:
	DialogueService.auto_advance_lines = false
	GameStateService.register_presenter(PRESENTED_OPS, Callable())
	GameStateService.register_presenter([EffectInterpreter.OP_DIALOGUE_BEAT], Callable())
	for watcher: Dictionary in _watchers:
		EventBus.unsubscribe(String(watcher["event"]), watcher["handler"])
	_watchers.clear()


# --- Player actions ---------------------------------------------------------


func intent(verb: String, target_id: String, item_id: String = "") -> InteractionResult:
	var result: InteractionResult = GameStateService.perform_intent(verb, target_id, item_id)
	_settle()
	return result


func combine(item_a: String, item_b: String) -> InteractionResult:
	var result: InteractionResult = GameStateService.perform_combine(item_a, item_b)
	_settle()
	return result


## Talks to `actor_id` and takes `option_ids` in order, then leaves.
func talk_through(actor_id: String, option_ids: Array) -> void:
	intent(Verbs.TALK, actor_id)
	for option_id: String in option_ids:
		if not DialogueService.is_session_open():
			break
		DialogueService.choose(option_id)
		_settle()
	finish_dialogue()


## Closes whatever session is open by taking its last (farewell) option.
func finish_dialogue() -> void:
	var guard: int = 0
	while DialogueService.is_session_open() and guard < 64:
		guard += 1
		var options: Array = DialogueService.get_pending_options()
		if options.is_empty():
			_settle()
			continue
		DialogueService.choose(String((options[-1] as Dictionary)["id"]))
		_settle()


## Walks into a region, which is what publishes `region_entered` in game (10.2).
func enter_region(region_id: String) -> void:
	EventBus.publish(Events.REGION_ENTERED, {"region_id": region_id, "actor_id": "pc_player"})
	_settle()


## Advances injected time, so timer-driven content is testable (7.1.5, 8.6).
func advance_time(seconds: float) -> void:
	GameStateService.tick(seconds)
	_settle()


## Replaces the live state with a snapshot, as `SaveService` does on load.
func reload_from(snapshot: Dictionary) -> void:
	GameStateService.install_state(GameState.from_dict(snapshot))


# --- Golden-path shortcuts (Section 21.5) -----------------------------------


func go_to_street() -> void:
	if GameStateService.state.current_room_id != "room_street":
		_travel("room_street", "entry_from_alley")


func play_to_alley() -> void:
	talk_through("npc_bouncer", ["opt_music", "opt_flyers", "opt_rufino", "opt_bye"])
	intent(Verbs.PICK_UP, "obj_flyer_stack")
	intent(Verbs.LOOK, "obj_bench")
	intent(Verbs.PICK_UP, "obj_bench")
	_travel("room_alley", "entry_from_street")


func play_to_coin() -> void:
	play_to_alley()
	talk_through("npc_drunk", ["opt_herminia", "opt_password", "opt_bye"])
	intent(Verbs.PUSH, "obj_dumpster")
	intent(Verbs.PICK_UP, "obj_stick")
	combine("item_stick", "item_gum")
	intent(Verbs.USE, "obj_grate", "item_sticky_stick")


func play_to_password() -> void:
	play_to_coin()
	intent(Verbs.USE, "npc_drunk", "item_coin")
	finish_dialogue()


func play_to_distraction() -> void:
	play_to_password()
	go_to_street()
	intent(Verbs.USE, "npc_bouncer", "item_flyer")


func play_to_bar() -> void:
	play_to_distraction()
	intent(Verbs.OPEN, "obj_bar_door")


func play_to_end() -> void:
	play_to_bar()
	intent(Verbs.TALK, "npc_friend")
	finish_dialogue()
	intent(Verbs.USE, "obj_mixer")
	intent(Verbs.TALK, "npc_friend")
	finish_dialogue()


# --- Observations -----------------------------------------------------------


func state() -> GameState:
	return GameStateService.state


func stage() -> String:
	return GameStateService.queries.get_quest_stage("quest_find_friend")


func flag(name: String) -> Variant:
	return GameStateService.queries.get_flag(name)


func has_item(item_id: String) -> bool:
	return GameStateService.queries.has_item(item_id)


func entity_state(entity_id: String) -> String:
	return GameStateService.queries.get_entity_state(entity_id)


func entity_room(entity_id: String) -> String:
	return GameStateService.queries.get_entity_room(entity_id)


func puzzle_step(step_id: String) -> String:
	return GameStateService.queries.get_puzzle_step("puzzle_enter_bar", step_id)


func spoken() -> Array[String]:
	return _spoken.duplicate()


func event_log() -> Array[String]:
	return _events.duplicate()


func regressions() -> Array[String]:
	return _regressions


func can_save() -> bool:
	return GameStateService.can_save()


# --- Internals --------------------------------------------------------------


## Drains the queue, then keeps draining while blocking ops complete — the
## headless equivalent of the player clicking through everything.
func _settle() -> void:
	var guard: int = 0
	GameStateService.drain()
	while not GameStateService.interpreter.is_idle() and guard < 512:
		guard += 1
		if skip_sequences and GameStateService.interpreter.is_skipping() == false:
			GameStateService.interpreter.skip_current_sequence()
		GameStateService.interpreter.complete_blocking()


func _travel(room_id: String, entry_id: String) -> void:
	GameStateService.enqueue_effects(
		[{"op": Ops.CHANGE_ROOM, "room_id": room_id, "entry_id": entry_id}], "e2e.travel"
	)
	_settle()


## Publishes the room events `SceneManager` publishes around a transition (10.5).
func _enter_room(room_id: String, entry_id: String) -> void:
	var first_time: bool = not _visited_rooms.has(room_id)
	_visited_rooms[room_id] = true
	EventBus.publish(
		Events.ROOM_ENTERED, {"room_id": room_id, "entry_id": entry_id, "first_time": first_time}
	)


func _present(op: Dictionary, blocking: bool, _skipping: bool) -> bool:
	var name: String = String(op.get("op", ""))
	if name == Ops.SAY_LINE or name == Ops.SHOW_TEXT:
		_spoken.append(String(op.get("text_key", "")))
	if name == Ops.CHANGE_ROOM:
		var room_id: String = String(op.get("room_id", ""))
		EventBus.publish(Events.ROOM_EXITED, {"room_id": String(op.get("from_room", ""))})
		_enter_room(room_id, String(op.get("entry_id", "")))
	return false if not blocking else false


## Dialogue beats are answered by `DialogueService`, which auto-advances lines
## and waits for `choose` on menus.
func _present_beat(op: Dictionary, blocking: bool, skipping: bool) -> bool:
	var beat: DialogueBeat = op.get("beat")
	if beat != null and beat.kind == DialogueBeat.KIND_LINE:
		_spoken.append(beat.text_key)
	return DialogueService.handle_op(op, blocking, skipping)


## Records every event and flags any backwards move in quest or puzzle progress.
func _watch_events() -> void:
	if not _watchers.is_empty():
		return
	for event_name: String in Events.ALL:
		var handler: Callable = func(payload: Dictionary) -> void: _on_event(event_name, payload)
		EventBus.subscribe(event_name, handler)
		_watchers.append({"event": event_name, "handler": handler})


func _on_event(event_name: String, payload: Dictionary) -> void:
	_events.append(event_name)
	if event_name == Events.QUEST_STAGE_CHANGED:
		var quest: QuestDef = ContentDB.get_quest(String(payload["quest_id"]))
		if quest != null:
			var from_index: int = quest.stage_index(String(payload["old_stage"]))
			var to_index: int = quest.stage_index(String(payload["new_stage"]))
			if from_index >= 0 and to_index <= from_index:
				_regressions.append(
					(
						"quest %s: %s -> %s"
						% [payload["quest_id"], payload["old_stage"], payload["new_stage"]]
					)
				)
	elif event_name == Events.PUZZLE_STEP_CHANGED:
		if (
			String(payload["old"]) == Statuses.STEP_DONE
			and String(payload["new"]) != Statuses.STEP_DONE
		):
			_regressions.append(
				"puzzle step %s.%s regressed" % [payload["puzzle_id"], payload["step_id"]]
			)
