class_name ConditionEvaluator
extends RefCounted

## Evaluates D-007 condition trees against the game state (Sections 9.3, B.12).
##
## Leaves map 1:1 to the `StateQueries` API, composites nest arbitrarily, and an
## empty or absent condition list is always true — so a condition reading an
## unset flag is valid, never an error (7.3).

var queries: StateQueries = null


func _init(state_queries: StateQueries) -> void:
	queries = state_queries


## Evaluates a `conditions` field: a list (implicit `all`), a single condition,
## or nothing at all.
func evaluate_list(conditions: Variant) -> bool:
	if conditions == null:
		return true
	if conditions is Dictionary:
		return evaluate(conditions)
	if not (conditions is Array):
		return true
	for condition: Variant in conditions as Array:
		if not evaluate(condition):
			return false
	return true


## Evaluates one condition node.
func evaluate(condition: Variant) -> bool:
	if not (condition is Dictionary):
		return true
	var node: Dictionary = condition

	if node.has("all"):
		for child: Variant in ContentUtils.as_array(node["all"]):
			if not evaluate(child):
				return false
		return true
	if node.has("any"):
		for child: Variant in ContentUtils.as_array(node["any"]):
			if evaluate(child):
				return true
		return false
	if node.has("not"):
		return not evaluate(node["not"])

	# Leaves split in two groups purely for readability: what the world is, and
	# how far the player has got.
	if _is_world_leaf(node):
		return _evaluate_world_leaf(node)
	if _is_progress_leaf(node):
		return _evaluate_progress_leaf(node)

	Log.runtime_warning("ConditionEvaluator", "unknown condition shape: %s" % str(node))
	return false


## Applies whichever comparison operator the condition carries.
func _compare(actual: Variant, node: Dictionary) -> bool:
	if node.has("is"):
		return _equals(actual, node["is"])
	if node.has("contains"):
		if actual is Array:
			return (actual as Array).has(node["contains"])
		if actual is String:
			return (actual as String).contains(String(node["contains"]))
		return false
	if node.has("gte"):
		return _as_number(actual) >= _as_number(node["gte"])
	if node.has("gt"):
		return _as_number(actual) > _as_number(node["gt"])
	if node.has("lte"):
		return _as_number(actual) <= _as_number(node["lte"])
	if node.has("lt"):
		return _as_number(actual) < _as_number(node["lt"])
	# No operator: truthiness of the queried value (only reached for `flag`).
	return _is_truthy(actual)


## Equality with the "absent numeric flags read as 0, absent booleans as false"
## rule of Section 7.3.
func _equals(actual: Variant, expected: Variant) -> bool:
	if actual == null:
		if expected is bool:
			return expected == false
		if expected is int or expected is float:
			return _as_number(expected) == 0.0
		return false
	if (actual is int or actual is float) and (expected is int or expected is float):
		return is_equal_approx(_as_number(actual), _as_number(expected))
	return actual == expected


func _as_number(value: Variant) -> float:
	if value is bool:
		return 1.0 if value else 0.0
	if value is int or value is float:
		return float(value)
	return 0.0


func _is_truthy(value: Variant) -> bool:
	if value is bool:
		return value
	if value is int or value is float:
		return _as_number(value) != 0.0
	if value is String:
		return not (value as String).is_empty()
	return value != null


## Leaves describing the state of the world right now.
func _is_world_leaf(node: Dictionary) -> bool:
	return (
		node.has("flag")
		or node.has("has_item")
		or node.has("entity_state")
		or node.has("entity_var")
		or node.has("in_room")
	)


func _evaluate_world_leaf(node: Dictionary) -> bool:
	if node.has("flag"):
		return _compare(queries.get_flag(String(node["flag"]), false), node)
	if node.has("has_item"):
		return queries.has_item(String(node["has_item"]))
	if node.has("entity_state"):
		return _compare(queries.get_entity_state(String(node["entity_state"])), node)
	if node.has("entity_var"):
		var pair: Array = node["entity_var"]
		return _compare(queries.get_entity_var(String(pair[0]), String(pair[1]), null), node)
	return queries.get_current_room() == String(node["in_room"])


## Leaves describing how far the playthrough has got.
func _is_progress_leaf(node: Dictionary) -> bool:
	return (
		node.has("quest_stage")
		or node.has("puzzle_step")
		or node.has("node_visits")
		or node.has("attempts")
	)


func _evaluate_progress_leaf(node: Dictionary) -> bool:
	if node.has("quest_stage"):
		return _compare(queries.get_quest_stage(String(node["quest_stage"])), node)
	if node.has("puzzle_step"):
		var step_pair: Array = node["puzzle_step"]
		return _compare(queries.get_puzzle_step(String(step_pair[0]), String(step_pair[1])), node)
	if node.has("node_visits"):
		return _compare(queries.get_node_visits(String(node["node_visits"])), node)
	var attempt_pair: Array = node["attempts"]
	return _compare(queries.get_attempts(String(attempt_pair[0]), String(attempt_pair[1])), node)
