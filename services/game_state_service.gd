extends Node

## Holds the live `GameState`, owns the core engines, and is the only bridge
## between them and the running game (Section 5.2).
##
## Presentation never mutates state: it sends intents here and reacts to events
## on the `EventBus`. Ops that need rendering, audio or navigation are forwarded
## to whoever registered for them, and the effect queue waits for their reply.

signal state_replaced  ## a new game started or a save was loaded

## Deterministic by default; tests and the E2E runner set their own seed (30.2.3).
const DEFAULT_RNG_SEED: int = 20260801

var state: GameState = null
var queries: StateQueries = null
var interpreter: EffectInterpreter = null
var resolver: InteractionResolver = null
var quest_engine: QuestEngine = null
var puzzle_engine: PuzzleEngine = null
var trigger_system: TriggerSystem = null
var dialogue_engine: DialogueEngine = null

var paused: bool = false
## Set by `DialogueService` while a session is open; timers pause with it (8.6).
var dialogue_active: bool = false

var _context: EffectContext = null
var _rng: RandomNumberGenerator = null
## Op name -> Callable(op, blocking, skipping) -> bool.
var _presenters: Dictionary = {}
## Engine event subscriptions of the current state generation: [{ event, handler }].
var _engine_subscriptions: Array[Dictionary] = []
var _draining: bool = false


func _process(delta: float) -> void:
	if state == null:
		return
	tick(delta)


## Starts a fresh playthrough from the L0 configuration (Section 7.5).
func new_game() -> void:
	var config: GameConfigDef = ContentDB.get_config()
	_install(GameState.new_game(config))
	_seed_relationships()
	if not config.initial_quest_id.is_empty():
		enqueue_effects(
			[
				{
					"op": Ops.SET_QUEST_STAGE,
					"quest_id": config.initial_quest_id,
					"stage": config.initial_quest_stage,
				}
			],
			"game.initial_quest"
		)
	state_replaced.emit()


## Replaces the live state wholesale (save loading, tests).
func install_state(new_state: GameState) -> void:
	_install(new_state)
	state_replaced.emit()


## Registers a presentation handler for `op_names`. The handler returns true
## when it will call `EffectInterpreter.complete_blocking()` later.
func register_presenter(op_names: Array, handler: Callable) -> void:
	for op_name: String in op_names:
		_presenters[op_name] = handler


## Queues an effect list and drains the queue.
func enqueue_effects(effects: Array, label: String = "", context_data: Dictionary = {}) -> void:
	if interpreter == null:
		return
	interpreter.enqueue(effects, label, context_data)
	drain()


## Runs the effect queue until it empties or blocks. Re-entrant calls are no-ops:
## the outer loop picks up whatever was appended (8.4.3).
func drain() -> void:
	if _draining or interpreter == null:
		return
	_draining = true
	interpreter.advance()
	_draining = false


## True while the player must not issue new intents (8.4.5).
func is_input_locked() -> bool:
	return paused or dialogue_active or interpreter == null or not interpreter.is_idle()


## Manual saving is only allowed from a settled state (19.2).
func can_save() -> bool:
	return interpreter != null and interpreter.is_idle() and not dialogue_active


# --- Intents (Section 5.3) --------------------------------------------------


## The canonical entry point for player intent: resolve, book-keep, enqueue.
func perform_intent(verb: String, target_id: String, item_id: String = "") -> InteractionResult:
	var result: InteractionResult = resolver.resolve(verb, target_id, item_id)
	_finish_intent(verb, target_id, item_id, result)
	return result


## Combining two inventory items (11.2 form 3).
func perform_combine(item_a: String, item_b: String) -> InteractionResult:
	var result: InteractionResult = resolver.resolve_combine(item_a, item_b)
	_finish_intent(Verbs.COMBINE, item_a, item_b, result)
	if result.source == "combine":
		var combined: Dictionary = _combination_payload(result)
		if not combined.is_empty():
			EventBus.publish(Events.ITEMS_COMBINED, combined)
	return result


## The response for a target the player character cannot reach (11.4.2).
func perform_unreachable(verb: String, target_id: String) -> InteractionResult:
	var result: InteractionResult = resolver.unreachable_response()
	result.blocked = true
	_finish_intent(verb, target_id, "", result)
	return result


## Bookkeeping of 11.4.5: attempts counter, event, then the effects themselves.
## The counter is engine bookkeeping rather than authored state, so it is the
## one write that does not travel through an effect op.
func _finish_intent(
	verb: String, target_id: String, item_id: String, result: InteractionResult
) -> void:
	state.increment_attempts(target_id, verb)
	var payload: Dictionary = {"verb": verb, "target_id": target_id, "item_id": item_id}
	if result.blocked:
		payload["reason"] = result.source
		EventBus.publish(Events.INTERACTION_BLOCKED, payload)
	else:
		EventBus.publish(Events.INTERACTION_PERFORMED, payload)
	enqueue_effects(
		result.queued_effects(ContentDB.get_config().player_actor_id),
		"intent.%s.%s" % [verb, target_id],
		{"variant_counter": result.variant_counter}
	)


func _combination_payload(result: InteractionResult) -> Dictionary:
	var removed: Array[String] = []
	var added: String = ""
	for effect: Variant in result.effects:
		var effect_dict: Dictionary = effect
		if String(effect_dict.get("op", "")) == Ops.REMOVE_ITEM:
			removed.append(String(effect_dict.get("item_id", "")))
		elif String(effect_dict.get("op", "")) == Ops.ADD_ITEM:
			added = String(effect_dict.get("item_id", ""))
	if removed.size() < 2:
		return {}
	return {"item_a": removed[0], "item_b": removed[1], "result_item": added}


# --- Timers (Section 8.6) ---------------------------------------------------


## Advances playtime and timers with injected delta. Timers tick only during
## free play, so a dialogue or a cutscene never runs the clock out.
func tick(delta: float) -> void:
	if paused:
		return
	state.add_playtime(delta)
	if dialogue_active or not interpreter.is_idle():
		return
	var elapsed: Array[String] = TimerTicker.tick(state, delta)
	for timer_id: String in elapsed:
		EventBus.publish(Events.TIMER_ELAPSED, {"timer_id": timer_id})
	if not elapsed.is_empty():
		drain()


# --- Wiring -----------------------------------------------------------------


func _install(new_state: GameState) -> void:
	state = new_state
	_rng = RandomNumberGenerator.new()
	_rng.seed = DEFAULT_RNG_SEED
	queries = StateQueries.new(state, ContentDB.corpus)
	_context = EffectContext.new(state, queries, ContentDB.corpus, _rng)
	_context.publisher = _publish
	interpreter = EffectInterpreter.new(_context)
	interpreter.presentation = _present
	resolver = InteractionResolver.new(queries, ContentDB.corpus)
	quest_engine = QuestEngine.new(queries, ContentDB.corpus, _context)
	puzzle_engine = PuzzleEngine.new(queries, ContentDB.corpus, _context)
	trigger_system = TriggerSystem.new(queries, ContentDB.corpus, _context)
	interpreter.quest_engine = quest_engine
	interpreter.puzzle_engine = puzzle_engine
	# The dialogue engine gets a context that splices rather than appends, so a
	# node's effects land before its own line (14.2.2).
	var dialogue_context := EffectContext.new(state, queries, ContentDB.corpus, _rng)
	dialogue_context.publisher = _publish
	dialogue_context.enqueuer = interpreter.enqueue_inline
	dialogue_engine = DialogueEngine.new(queries, ContentDB.corpus, dialogue_context)
	interpreter.dialogue_engine = dialogue_engine
	_subscribe_engines()


## Engines subscribe at startup; content reacts through triggers instead (8.1).
##
## Installing a state (new game, save load) builds new engines around it, so the
## previous generation's subscriptions are dropped first — otherwise the old
## engines would keep reacting to events and mutating the state they were built
## on, which is exactly the kind of ghost the single-source-of-truth rule (7.1)
## exists to prevent.
func _subscribe_engines() -> void:
	for subscription: Dictionary in _engine_subscriptions:
		EventBus.unsubscribe(String(subscription["event"]), subscription["handler"])
	_engine_subscriptions.clear()

	# Each handler ends with drain(): events published from presentation (a
	# region crossing, a room entry) arrive outside any running drain, and the
	# effects they enqueue must not sit in the queue soft-locking input. During
	# a drain the re-entrant guard makes the call a no-op (8.4.3).
	var engine_puzzle: PuzzleEngine = puzzle_engine
	for event_name: String in engine_puzzle.subscribed_events():
		var handler: Callable = func(payload: Dictionary) -> void:
			engine_puzzle.on_event(event_name, payload)
			drain()
		EventBus.subscribe(event_name, handler)
		_engine_subscriptions.append({"event": event_name, "handler": handler})

	var engine_triggers: TriggerSystem = trigger_system
	for event_name: String in engine_triggers.subscribed_events():
		var handler: Callable = func(payload: Dictionary) -> void:
			engine_triggers.on_event(event_name, payload)
			drain()
		EventBus.subscribe(event_name, handler)
		_engine_subscriptions.append({"event": event_name, "handler": handler})


## Relationship tags are seeded into entity vars on new game (15.4).
func _seed_relationships() -> void:
	for actor_id: String in ContentDB.corpus.actors.keys():
		var actor: ActorDef = ContentDB.corpus.actors[actor_id]
		for target_id: String in actor.relationships.keys():
			state.set_entity_var(
				actor_id,
				"rel_%s" % target_id,
				(actor.relationships[target_id] as Array).duplicate()
			)


func _publish(event_name: String, payload: Dictionary) -> void:
	EventBus.publish(event_name, payload)


## Routes a presentation op to its registered handler.
func _present(op: Dictionary, blocking: bool, skipping: bool) -> bool:
	var op_name: String = String(op.get("op", ""))
	var handler: Callable = _presenters.get(op_name, Callable())
	if not handler.is_valid():
		if blocking:
			Log.runtime_warning(
				"GameStateService", "no presenter for blocking op '%s'; skipping" % op_name
			)
		return false
	return bool(handler.call(op, blocking, skipping))


# --- Query passthrough (Section 7.4) ----------------------------------------


func get_entity_state(id: String) -> String:
	return queries.get_entity_state(id)


func get_entity_var(id: String, key: String, default_value: Variant = null) -> Variant:
	return queries.get_entity_var(id, key, default_value)


func get_entity_room(id: String) -> String:
	return queries.get_entity_room(id)


func has_item(item_id: String) -> bool:
	return queries.has_item(item_id)


func get_flag(name: String, default_value: Variant = false) -> Variant:
	return queries.get_flag(name, default_value)


func get_quest_stage(quest_id: String) -> String:
	return queries.get_quest_stage(quest_id)


func get_puzzle_step(puzzle_id: String, step_id: String) -> String:
	return queries.get_puzzle_step(puzzle_id, step_id)


func get_node_visits(dialogue_node_id: String) -> int:
	return queries.get_node_visits(dialogue_node_id)


func get_attempts(entity_id: String, verb: String) -> int:
	return queries.get_attempts(entity_id, verb)


func get_current_room() -> String:
	return state.current_room_id if state != null else ""


func get_inventory() -> Array[String]:
	var items: Array[String] = []
	if state != null:
		items.assign(state.inventory)
	return items
