class_name DialogueEngine
extends RefCounted

## Walks a dialogue tree one node at a time (Section 14.2).
##
## The engine holds no timing and no rendering. It is driven by the effect
## interpreter's dialogue loop: `peek_node()` enters the next node (counters,
## branch routing), the node's effects are spliced into the running effect list,
## and only then is `build_beat()` presented. That ordering is what Section
## 14.2.2 requires — effects first, then the line.

var queries: StateQueries = null
var corpus: Corpus = null
var context: EffectContext = null

var dialogue: DialogueDef = null
var current_node_id: String = ""
var active: bool = false

## Visit count of the node currently entered, for variant selection.
var _current_visits: int = 0


func _init(state_queries: StateQueries, content: Corpus, effect_context: EffectContext) -> void:
	queries = state_queries
	corpus = content
	context = effect_context


## Opens a session. Returns false when the dialogue is unknown.
func start(dialogue_id: String) -> bool:
	var definition: DialogueDef = corpus.get_dialogue(dialogue_id)
	if definition == null:
		context.warn("start_dialogue: unknown dialogue '%s'" % dialogue_id)
		return false
	dialogue = definition
	active = true
	current_node_id = _resolve_start_node()
	context.publish(Events.DIALOGUE_STARTED, {"dialogue_id": dialogue_id})
	return true


## Enters the next node: routes through `branch` nodes, counts the visit, and
## returns it. Returns `null` at the end of the tree.
func peek_node() -> DialogueNodeDef:
	while active:
		if current_node_id.is_empty() or current_node_id == Statuses.NODE_END:
			return null
		var node: DialogueNodeDef = dialogue.get_node(current_node_id)
		if node == null:
			context.warn("dialogue '%s' has no node '%s'" % [dialogue.id, current_node_id])
			return null
		_current_visits = context.state.increment_node_visits(
			dialogue.node_counter_key(current_node_id)
		)
		if node.type == Statuses.NODE_BRANCH:
			# Branches are silent routers: run their effects, then keep walking.
			if not node.effects.is_empty():
				context.enqueue(node.effects, "%s.%s.effects" % [dialogue.id, node.id])
			current_node_id = _route_branch(node)
			continue
		return node
	return null


## The effect list of the node just entered (spliced by the interpreter).
func node_effects(node: DialogueNodeDef) -> Array:
	return node.effects


## Builds the beat presentation should show for `node`.
func build_beat(node: DialogueNodeDef) -> DialogueBeat:
	if node.type == Statuses.NODE_CHOICE:
		return DialogueBeat.choice(node.id, _visible_options(node))
	var key: String = node.text_key
	if not node.variants.is_empty():
		key = TextVariants.resolve(
			corpus.locale_keys, node.text_key, node.variants, _current_visits - 1, context.rng
		)
	context.publish(
		Events.DIALOGUE_LINE_SHOWN,
		{"dialogue_id": dialogue.id, "node_id": node.id, "speaker_id": node.speaker}
	)
	return DialogueBeat.line(node.id, node.speaker, key, node.auto, node.duration_sec)


## Moves past a shown `line`. Tail-calls into another tree when the node
## declares `next_dialogue` (14.1 — no return stack in v1).
func advance_to_next() -> void:
	var node: DialogueNodeDef = dialogue.get_node(current_node_id) if dialogue != null else null
	if node == null:
		current_node_id = ""
		return
	if not node.next_dialogue.is_empty():
		var next_dialogue_id: String = node.next_dialogue
		close()
		start(next_dialogue_id)
		return
	current_node_id = node.next


## Applies the player's pick: counters, event, effects, next node.
func choose(option_id: String) -> void:
	var node: DialogueNodeDef = dialogue.get_node(current_node_id) if dialogue != null else null
	if node == null:
		return
	for option: DialogueOptionDef in node.options:
		if option.id != option_id:
			continue
		context.state.increment_choices_taken(option.counter_key)
		context.publish(
			Events.DIALOGUE_CHOICE_MADE,
			{"dialogue_id": dialogue.id, "node_id": node.id, "option_id": option.id}
		)
		if not option.effects.is_empty():
			context.enqueue(
				option.effects, "%s.%s.%s.effects" % [dialogue.id, node.id, option.id]
			)
		current_node_id = option.next
		return
	context.warn("dialogue option '%s' is not available on '%s'" % [option_id, node.id])


## Ends the session and publishes `dialogue_ended`.
func close() -> void:
	if not active:
		return
	var dialogue_id: String = dialogue.id if dialogue != null else ""
	active = false
	current_node_id = ""
	context.publish(Events.DIALOGUE_ENDED, {"dialogue_id": dialogue_id})


func is_active() -> bool:
	return active


func get_dialogue_id() -> String:
	return dialogue.id if dialogue != null else ""


# --- Internals --------------------------------------------------------------


func _resolve_start_node() -> String:
	if dialogue.start_cases.is_empty():
		return dialogue.start_node
	var evaluator := ConditionEvaluator.new(queries)
	for case_data: Dictionary in dialogue.start_cases:
		if evaluator.evaluate_list(case_data.get("conditions")):
			return String(case_data.get("node", ""))
	return ""


func _route_branch(node: DialogueNodeDef) -> String:
	var evaluator := ConditionEvaluator.new(queries)
	for case_data: Dictionary in node.cases:
		if evaluator.evaluate_list(case_data.get("conditions")):
			return String(case_data.get("next", ""))
	context.warn("branch '%s.%s' has no passing case" % [dialogue.id, node.id])
	return Statuses.NODE_END


## Options failing their conditions — or already taken when `once` — are hidden,
## never greyed out (14.2.4).
func _visible_options(node: DialogueNodeDef) -> Array[Dictionary]:
	var evaluator := ConditionEvaluator.new(queries)
	var visible: Array[Dictionary] = []
	for option: DialogueOptionDef in node.options:
		if option.once and context.state.get_choices_taken(option.counter_key) > 0:
			continue
		if not evaluator.evaluate_list(option.conditions):
			continue
		visible.append({"id": option.id, "text_key": option.text_key})
	return visible
