class_name PuzzleEngine
extends RefCounted

## Tracks puzzle step state and evaluates completion (Section 16.2).
##
## The engine is a generic DAG evaluator: it never implements puzzle *content*.
## Steps complete either declaratively (`done_when` re-evaluated when a relevant
## event fires) or imperatively (`set_puzzle_step`), and both paths converge on
## `_complete_step`.

var queries: StateQueries = null
var corpus: Corpus = null
var context: EffectContext = null

## Event name -> Array of puzzle IDs whose steps read that kind of fact.
var _subscriptions: Dictionary = {}


func _init(state_queries: StateQueries, content: Corpus, effect_context: EffectContext) -> void:
	queries = state_queries
	corpus = content
	context = effect_context
	_build_subscriptions()


## Begins tracking `puzzle_id` and activates its root steps (16.2.1).
func start(puzzle_id: String) -> void:
	var puzzle: PuzzleDef = corpus.get_puzzle(puzzle_id)
	if puzzle == null:
		context.warn("start_puzzle: unknown puzzle '%s'" % puzzle_id)
		return
	if context.state.is_puzzle_tracked(puzzle_id):
		return
	for step_id: String in puzzle.root_step_ids():
		_set_status(puzzle_id, step_id, Statuses.STEP_ACTIVE)
	evaluate(puzzle_id)


## The imperative completion path (`set_puzzle_step`).
func set_step_status(puzzle_id: String, step_id: String, status: String) -> void:
	var puzzle: PuzzleDef = corpus.get_puzzle(puzzle_id)
	if puzzle == null or puzzle.get_step(step_id) == null:
		context.warn("set_puzzle_step: unknown step '%s.%s'" % [puzzle_id, step_id])
		return
	if status == Statuses.STEP_DONE:
		_complete_step(puzzle, step_id)
		return
	var current: String = queries.get_puzzle_step(puzzle_id, step_id)
	if current == Statuses.STEP_DONE:
		# Steps never regress in v1 (16.2.5).
		context.warn("set_puzzle_step: '%s.%s' is already done" % [puzzle_id, step_id])
		return
	_set_status(puzzle_id, step_id, status)


## Called by the event subscription wiring; re-evaluates only the puzzles whose
## conditions can be affected by `event_name`.
func on_event(event_name: String, _payload: Dictionary) -> void:
	for puzzle_id: String in _subscriptions.get(event_name, []) as Array:
		if context.state.is_puzzle_tracked(puzzle_id):
			evaluate(puzzle_id)


## Re-evaluates every active step of a tracked puzzle, then its solved state.
func evaluate(puzzle_id: String) -> void:
	var puzzle: PuzzleDef = corpus.get_puzzle(puzzle_id)
	if puzzle == null or not context.state.is_puzzle_tracked(puzzle_id):
		return
	var evaluator := ConditionEvaluator.new(queries)
	for step_id: String in puzzle.steps.keys():
		if queries.get_puzzle_step(puzzle_id, step_id) != Statuses.STEP_ACTIVE:
			continue
		var step: PuzzleStepDef = puzzle.steps[step_id]
		if step.done_when.is_empty():
			continue
		if evaluator.evaluate_list(step.done_when):
			_complete_step(puzzle, step_id)
	_check_solved(puzzle, evaluator)


func _complete_step(puzzle: PuzzleDef, step_id: String) -> void:
	if queries.get_puzzle_step(puzzle.id, step_id) == Statuses.STEP_DONE:
		return
	_set_status(puzzle.id, step_id, Statuses.STEP_DONE)
	var step: PuzzleStepDef = puzzle.get_step(step_id)
	if step != null and not step.on_done.is_empty():
		context.enqueue(step.on_done, "%s.%s.on_done" % [puzzle.id, step_id])
	_activate_dependents(puzzle)


## A step becomes active once every step it depends on is done (AND-join).
func _activate_dependents(puzzle: PuzzleDef) -> void:
	for step_id: String in puzzle.steps.keys():
		if queries.get_puzzle_step(puzzle.id, step_id) != Statuses.STEP_INACTIVE:
			continue
		var step: PuzzleStepDef = puzzle.steps[step_id]
		if step.depends_on.is_empty():
			continue
		var ready: bool = true
		for dependency: String in step.depends_on:
			if queries.get_puzzle_step(puzzle.id, dependency) != Statuses.STEP_DONE:
				ready = false
				break
		if ready:
			_set_status(puzzle.id, step_id, Statuses.STEP_ACTIVE)


func _check_solved(puzzle: PuzzleDef, evaluator: ConditionEvaluator) -> void:
	if context.state.is_puzzle_solved(puzzle.id):
		return
	if not evaluator.evaluate_list(puzzle.solved_when):
		return
	context.state.mark_puzzle_solved(puzzle.id)
	context.publish(Events.PUZZLE_SOLVED, {"puzzle_id": puzzle.id})
	if not puzzle.on_solved.is_empty():
		context.enqueue(puzzle.on_solved, "%s.on_solved" % puzzle.id)


func _set_status(puzzle_id: String, step_id: String, status: String) -> void:
	var old: String = queries.get_puzzle_step(puzzle_id, step_id)
	if old == status:
		return
	context.state.set_puzzle_step(puzzle_id, step_id, status)
	context.publish(
		Events.PUZZLE_STEP_CHANGED,
		{"puzzle_id": puzzle_id, "step_id": step_id, "old": old, "new": status}
	)


## Extracts, per puzzle, which events can possibly change its conditions, so the
## engine subscribes narrowly instead of polling (16.2.2).
func _build_subscriptions() -> void:
	for puzzle_id: String in corpus.puzzles.keys():
		var puzzle: PuzzleDef = corpus.puzzles[puzzle_id]
		var events: Dictionary = {}
		for step_id: String in puzzle.steps.keys():
			_collect_events((puzzle.steps[step_id] as PuzzleStepDef).done_when, events)
		_collect_events(puzzle.solved_when, events)
		for event_name: String in events.keys():
			if not _subscriptions.has(event_name):
				_subscriptions[event_name] = []
			(_subscriptions[event_name] as Array).append(puzzle_id)


## Every event name this engine subscribes to across all puzzles.
func subscribed_events() -> Array[String]:
	var names: Array[String] = []
	for event_name: String in _subscriptions.keys():
		names.append(event_name)
	return names


static func _collect_events(conditions: Variant, into: Dictionary) -> void:
	if conditions is Array:
		for child: Variant in conditions as Array:
			_collect_events(child, into)
		return
	if not (conditions is Dictionary):
		return
	var node: Dictionary = conditions
	for composite: String in ["all", "any", "not"]:
		if node.has(composite):
			_collect_events(node[composite], into)
			return
	if node.has("flag"):
		into[Events.FLAG_CHANGED] = true
	if node.has("has_item"):
		into[Events.ITEM_ADDED] = true
		into[Events.ITEM_REMOVED] = true
	if node.has("entity_state"):
		into[Events.ENTITY_STATE_CHANGED] = true
	if node.has("entity_var"):
		into[Events.ENTITY_VAR_CHANGED] = true
	if node.has("in_room"):
		into[Events.ROOM_ENTERED] = true
	if node.has("quest_stage"):
		into[Events.QUEST_STAGE_CHANGED] = true
	if node.has("puzzle_step"):
		into[Events.PUZZLE_STEP_CHANGED] = true
	if node.has("node_visits"):
		into[Events.DIALOGUE_LINE_SHOWN] = true
	if node.has("attempts"):
		into[Events.INTERACTION_PERFORMED] = true
		into[Events.INTERACTION_BLOCKED] = true
