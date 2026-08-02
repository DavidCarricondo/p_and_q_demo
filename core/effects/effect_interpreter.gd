class_name EffectInterpreter
extends RefCounted

## Executes declarative effect lists — the only code path that mutates
## `GameState` (Sections 5.3, 8.3, 8.4).
##
## Execution is driven from outside: `advance()` runs ops until the queue drains
## or a blocking op is reached, and the presentation layer calls
## `complete_blocking()` when the line/animation/transition it was handed
## finishes. That keeps L1 synchronous and free of `await` (27.2) while still
## supporting cutscene-length sequences.

## Marker op spliced in by `run_sequence` to close a sequence at the right time.
const OP_SEQUENCE_END: String = "__sequence_end"
## Internal ops driving a dialogue session as ordinary queue work, so node
## effects run before their line is presented (14.2.2) and the ops that follow
## `start_dialogue` resume only once the session ends (8.3).
const OP_DIALOGUE_STEP: String = "__dialogue_step"
const OP_DIALOGUE_BEAT: String = "__dialogue_beat"

var queue: EffectQueue = null
var context: EffectContext = null
var quest_engine: QuestEngine = null
var puzzle_engine: PuzzleEngine = null
var dialogue_engine: DialogueEngine = null

## `func(op: Dictionary, blocking: bool, skipping: bool) -> bool` — returns true
## when presentation will call `complete_blocking()` later.
var presentation: Callable = Callable()

var _waiting: bool = false
## Sequences currently being fast-forwarded (`skippable` + player pressed skip).
var _skipping_depth: int = 0
var _running_sequences: Array[String] = []


func _init(effect_context: EffectContext) -> void:
	context = effect_context
	queue = EffectQueue.new()
	context.enqueuer = enqueue


## Appends an effect list to the queue. `context_data` carries per-list metadata
## such as the variant counter used by `say_line` (11.3).
func enqueue(ops: Array, label: String = "", context_data: Dictionary = {}) -> void:
	queue.enqueue(ops, label, context_data)


## Splices ops into the running list instead of appending them. Used by the
## dialogue engine, whose node and option effects must run before the next beat
## rather than after the whole session (14.2.2).
func enqueue_inline(ops: Array, _label: String = "", _context_data: Dictionary = {}) -> void:
	queue.splice_into_current(ops)


## True when nothing is queued and nothing is being awaited — the condition for
## unlocking input (8.4.5) and for allowing a manual save (19.2).
func is_idle() -> bool:
	return not _waiting and queue.is_empty()


func is_waiting() -> bool:
	return _waiting


func is_skipping() -> bool:
	return _skipping_depth > 0


## Runs ops until the queue drains or a blocking op suspends the list.
func advance() -> void:
	if _waiting:
		return
	while true:
		var op: Dictionary = queue.next_op()
		if op.is_empty():
			return
		if _execute(op):
			_waiting = true
			return


## Called by presentation when the blocking op it received has finished.
func complete_blocking() -> void:
	if not _waiting:
		return
	_waiting = false
	advance()


## Fast-forwards the running skippable sequence: blocking ops complete instantly
## while instant ops still execute, so the end state is identical (8.7).
func skip_current_sequence() -> void:
	if _running_sequences.is_empty():
		return
	_skipping_depth += 1
	if _waiting:
		complete_blocking()
	else:
		advance()


## Drops everything queued. Used when a dialogue force-ends a session or a load
## replaces the world (19.2).
func reset() -> void:
	queue.clear()
	_waiting = false
	_skipping_depth = 0
	_running_sequences.clear()


## Executes one op. Returns true when the op blocks the list.
func _execute(op: Dictionary) -> bool:
	var name: String = String(op.get("op", ""))
	Log.trace("effect", "%s %s" % [name, str(op)])
	match name:
		Ops.SET_FLAG:
			StateOps.set_flag(context, op)
		Ops.INC_FLAG:
			StateOps.inc_flag(context, op)
		Ops.SET_ENTITY_STATE:
			StateOps.set_entity_state(context, op)
		Ops.SET_ENTITY_VAR:
			StateOps.set_entity_var(context, op)
		Ops.INC_ENTITY_VAR:
			StateOps.inc_entity_var(context, op)
		Ops.MOVE_ENTITY:
			StateOps.move_entity(context, op)
		Ops.ADD_ITEM:
			StateOps.add_item(context, op)
		Ops.REMOVE_ITEM:
			StateOps.remove_item(context, op)
		Ops.SET_QUEST_STAGE:
			ProgressOps.set_quest_stage(context, quest_engine, op)
		Ops.START_QUEST:
			ProgressOps.start_quest(context, quest_engine, op)
		Ops.COMPLETE_QUEST:
			ProgressOps.complete_quest(context, quest_engine, op)
		Ops.SET_PUZZLE_STEP:
			ProgressOps.set_puzzle_step(context, puzzle_engine, op)
		Ops.START_PUZZLE:
			ProgressOps.start_puzzle(context, puzzle_engine, op)
		Ops.ENABLE_TRIGGER:
			ProgressOps.set_trigger_enabled(context, op, true)
		Ops.DISABLE_TRIGGER:
			ProgressOps.set_trigger_enabled(context, op, false)
		Ops.START_TIMER:
			ProgressOps.start_timer(context, op)
		Ops.CANCEL_TIMER:
			ProgressOps.cancel_timer(context, op)
		Ops.IF:
			_execute_if(op)
		Ops.RANDOM_ONE_OF:
			_execute_random_one_of(op)
		Ops.RUN_SEQUENCE:
			_execute_run_sequence(op)
		OP_SEQUENCE_END:
			_execute_sequence_end(op)
		Ops.START_DIALOGUE:
			_execute_start_dialogue(op)
		OP_DIALOGUE_STEP:
			_execute_dialogue_step()
		OP_DIALOGUE_BEAT:
			return _execute_dialogue_beat(op)
		Ops.CHANGE_ROOM:
			return _execute_change_room(op)
		Ops.SAY_LINE, Ops.SHOW_TEXT:
			return _execute_text_op(op, name)
		_:
			return _forward(op, _is_blocking(name, op))
	return false


# --- Control ops ------------------------------------------------------------


func _execute_if(op: Dictionary) -> void:
	var evaluator := ConditionEvaluator.new(context.queries)
	var branch: Array = (
		ContentUtils.as_array(op.get("then"))
		if evaluator.evaluate(op.get("condition"))
		else ContentUtils.as_array(op.get("else"))
	)
	queue.splice_into_current(branch)


func _execute_random_one_of(op: Dictionary) -> void:
	var lists: Array = ContentUtils.as_array(op.get("lists"))
	if lists.is_empty():
		return
	var index: int = context.rng.randi_range(0, lists.size() - 1)
	queue.splice_into_current(ContentUtils.as_array(lists[index]))


## A sequence inlines as one atomic list, bracketed by its start/end events.
func _execute_run_sequence(op: Dictionary) -> void:
	var sequence_id: String = String(op.get("sequence_id", ""))
	var sequence: SequenceDef = context.corpus.get_sequence(sequence_id)
	if sequence == null:
		context.warn("run_sequence: unknown sequence '%s'" % sequence_id)
		return
	_running_sequences.append(sequence_id)
	context.publish(Events.SEQUENCE_STARTED, {"sequence_id": sequence_id, "skipped": false})
	var ops: Array = sequence.effects.duplicate(true)
	ops.append({"op": OP_SEQUENCE_END, "sequence_id": sequence_id})
	queue.splice_into_current(ops)


func _execute_sequence_end(op: Dictionary) -> void:
	var sequence_id: String = String(op.get("sequence_id", ""))
	var skipped: bool = is_skipping()
	_running_sequences.erase(sequence_id)
	if skipped and _skipping_depth > 0:
		_skipping_depth -= 1
	context.publish(Events.SEQUENCE_ENDED, {"sequence_id": sequence_id, "skipped": skipped})


# --- Dialogue loop ----------------------------------------------------------


## Opens a session and splices the walk loop into the running list, so whatever
## follows `start_dialogue` resumes only after the session ends.
func _execute_start_dialogue(op: Dictionary) -> void:
	if dialogue_engine == null:
		context.warn("start_dialogue: no dialogue engine wired")
		return
	if dialogue_engine.start(String(op.get("dialogue_id", ""))):
		queue.splice_into_current([{"op": OP_DIALOGUE_STEP}])


## Enters the next node and schedules "its effects, then its beat".
func _execute_dialogue_step() -> void:
	if dialogue_engine == null or not dialogue_engine.is_active():
		return
	var node: DialogueNodeDef = dialogue_engine.peek_node()
	if node == null:
		dialogue_engine.close()
		return
	var ops: Array = dialogue_engine.node_effects(node).duplicate(true)
	ops.append({"op": OP_DIALOGUE_BEAT, "node_id": node.id})
	queue.splice_into_current(ops)


## Presents one line or menu. The step op that follows it is spliced first, so
## the loop continues as soon as presentation reports back.
func _execute_dialogue_beat(op: Dictionary) -> bool:
	if dialogue_engine == null or not dialogue_engine.is_active():
		return false
	var node: DialogueNodeDef = dialogue_engine.dialogue.get_node(String(op.get("node_id", "")))
	if node == null:
		return false
	queue.splice_into_current([{"op": OP_DIALOGUE_STEP}])
	var beat: DialogueBeat = dialogue_engine.build_beat(node)
	var blocking: bool = _forward({"op": OP_DIALOGUE_BEAT, "beat": beat}, true)
	if blocking:
		return true
	# Presentation did not take the beat. That is fine when it advanced the
	# session itself (auto-advancing lines do exactly that); it is a bug when the
	# session sits on the same node, because the loop would then re-enter that
	# node forever. Close the session loudly rather than hang (Section 5.6).
	if dialogue_engine.is_active() and dialogue_engine.current_node_id == node.id:
		context.warn(
			(
				"dialogue '%s': presentation left the session stuck on node '%s'"
				% [dialogue_engine.get_dialogue_id(), node.id]
			)
		)
		dialogue_engine.close()
	return false


## The room change writes state first, then hands presentation the transition —
## the fade order of 10.5 is presentation's business, the state is ours.
func _execute_change_room(op: Dictionary) -> bool:
	var room_id: String = String(op.get("room_id", ""))
	var entry_id: String = String(op.get("entry_id", ""))
	var room: RoomDef = context.corpus.get_room(room_id)
	if room == null:
		context.warn("change_room: unknown room '%s'" % room_id)
		return false
	var entry: EntryDef = room.get_entry(entry_id)
	if entry == null:
		context.warn("change_room: room '%s' has no entry '%s'" % [room_id, entry_id])
		return false

	var visited_flag: String = "meta.visited.%s" % room_id
	var first_time: bool = not bool(context.state.get_flag(visited_flag, false))
	var from_room: String = context.state.current_room_id
	context.state.current_room_id = room_id
	context.state.set_flag(visited_flag, true)

	var player_id: String = context.corpus.config.player_actor_id
	context.state.set_entity_room(player_id, room_id)
	context.state.set_entity_position(player_id, entry.position)
	context.state.set_entity_facing(player_id, entry.facing)

	var request: Dictionary = op.duplicate()
	request["from_room"] = from_room
	request["first_time"] = first_time
	return _forward(request, true)


# --- Text ops ---------------------------------------------------------------


## Resolves numbered variants before handing the line to presentation, so the
## UI only ever receives one concrete key.
func _execute_text_op(op: Dictionary, name: String) -> bool:
	var request: Dictionary = op.duplicate()
	var base_key: String = String(op.get("text_key", ""))
	var mode: String = String(op.get("variants", ""))
	if not mode.is_empty():
		var counter: int = int(queue.current_context().get("variant_counter", 0))
		request["text_key"] = TextVariants.resolve(
			context.corpus.locale_keys, base_key, mode, counter, context.rng
		)
	return _forward(request, name == Ops.SAY_LINE)


# --- Presentation bridge ----------------------------------------------------


## Hands an op to presentation. Returns true when the list must suspend.
func _forward(op: Dictionary, blocking: bool) -> bool:
	if not presentation.is_valid():
		return false
	var will_block: bool = bool(presentation.call(op, blocking, is_skipping()))
	return blocking and will_block


func _is_blocking(name: String, op: Dictionary) -> bool:
	if Ops.ALWAYS_BLOCKING.has(name):
		return true
	if name == Ops.PLAY_ANIM:
		return bool(op.get("wait", false))
	if name == Ops.MOVE_ACTOR:
		return bool(op.get("wait", true))
	return false
