class_name ConditionValidator
extends RefCounted

## Validates D-007 condition trees (Sections 9.3, B.12) and records the
## references they make, so unknown leaves or malformed operators are caught at
## load rather than silently evaluating to false.

const COMPARISONS: Array[String] = ["is", "gt", "gte", "lt", "lte", "contains"]
const COMPOSITES: Array[String] = ["all", "any", "not"]
const LEAF_KEYS: Array[String] = [
	"flag",
	"has_item",
	"entity_state",
	"entity_var",
	"in_room",
	"quest_stage",
	"puzzle_step",
	"node_visits",
	"attempts",
]


## Validates a `conditions` field, which may be a list (implicit `all`), a
## single condition object, or absent (always true).
static func validate_list(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, value: Variant
) -> void:
	if value == null:
		return
	if value is Array:
		for condition: Variant in value as Array:
			validate(report, refs, ctx, condition)
		return
	if value is Dictionary:
		validate(report, refs, ctx, value)
		return
	report.error(ctx, "conditions must be an object or an array of objects")


## Validates one condition node: a composite or a leaf.
static func validate(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, value: Variant
) -> void:
	if not (value is Dictionary):
		report.error(ctx, "condition must be an object, got %s" % type_string(typeof(value)))
		return
	var condition: Dictionary = value

	for composite: String in COMPOSITES:
		if condition.has(composite):
			_validate_composite(report, refs, ctx, condition, composite)
			return

	var leaf: String = ""
	for candidate: String in LEAF_KEYS:
		if condition.has(candidate):
			if leaf != "":
				report.error(ctx, "condition mixes leaves '%s' and '%s'" % [leaf, candidate])
				return
			leaf = candidate
	if leaf == "":
		report.error(
			ctx,
			(
				"condition has no known leaf or composite (keys: %s)"
				% ", ".join(condition.keys())
			)
		)
		return
	_validate_leaf(report, refs, ctx, condition, leaf)


static func _validate_composite(
	report: ValidationReport,
	refs: ReferenceCollector,
	ctx: String,
	condition: Dictionary,
	composite: String
) -> void:
	if condition.size() > 1:
		report.error(ctx, "composite '%s' must be the only key of its object" % composite)
	var operand: Variant = condition[composite]
	if composite == "not":
		validate(report, refs, ctx, operand)
		return
	if not (operand is Array):
		report.error(ctx, "composite '%s' expects an array of conditions" % composite)
		return
	if (operand as Array).is_empty():
		report.error(ctx, "composite '%s' must not be empty" % composite)
	for child: Variant in operand as Array:
		validate(report, refs, ctx, child)


static func _validate_leaf(
	report: ValidationReport,
	refs: ReferenceCollector,
	ctx: String,
	condition: Dictionary,
	leaf: String
) -> void:
	var operators: Array[String] = []
	for key: String in condition.keys():
		if key != leaf and COMPARISONS.has(key):
			operators.append(key)
		elif key != leaf and not COMPARISONS.has(key):
			report.error(ctx, "unknown key '%s' in '%s' condition" % [key, leaf])
	if operators.size() > 1:
		report.error(ctx, "'%s' condition has several operators: %s" % [leaf, str(operators)])

	var leaf_ctx: String = "%s [%s]" % [ctx, leaf]
	match leaf:
		"flag":
			var name: String = _expect_string(report, leaf_ctx, condition[leaf], leaf)
			refs.add_flag_read(name, leaf_ctx)
			_require_operator(report, leaf_ctx, operators, leaf)
		"has_item":
			refs.add_id(
				ReferenceCollector.KIND_ITEM,
				_expect_string(report, leaf_ctx, condition[leaf], leaf),
				leaf_ctx
			)
		"entity_state":
			refs.add_id(
				ReferenceCollector.KIND_ENTITY,
				_expect_string(report, leaf_ctx, condition[leaf], leaf),
				leaf_ctx
			)
			_require_operator(report, leaf_ctx, operators, leaf)
		"entity_var":
			var pair: Array = _expect_pair(report, leaf_ctx, condition[leaf], leaf)
			if not pair.is_empty():
				refs.add_id(ReferenceCollector.KIND_ENTITY, String(pair[0]), leaf_ctx)
			_require_operator(report, leaf_ctx, operators, leaf)
		"in_room":
			refs.add_id(
				ReferenceCollector.KIND_ROOM,
				_expect_string(report, leaf_ctx, condition[leaf], leaf),
				leaf_ctx
			)
		"quest_stage":
			var quest_id: String = _expect_string(report, leaf_ctx, condition[leaf], leaf)
			refs.add_id(ReferenceCollector.KIND_QUEST, quest_id, leaf_ctx)
			_require_operator(report, leaf_ctx, operators, leaf)
			if condition.has("is"):
				refs.add_quest_stage(quest_id, String(condition["is"]), leaf_ctx)
		"puzzle_step":
			var step_pair: Array = _expect_pair(report, leaf_ctx, condition[leaf], leaf)
			if not step_pair.is_empty():
				refs.add_id(ReferenceCollector.KIND_PUZZLE, String(step_pair[0]), leaf_ctx)
				refs.add_puzzle_step(String(step_pair[0]), String(step_pair[1]), leaf_ctx)
			_require_operator(report, leaf_ctx, operators, leaf)
		"node_visits":
			var node_ref: String = _expect_string(report, leaf_ctx, condition[leaf], leaf)
			var parts: PackedStringArray = node_ref.split(".", true, 1)
			if parts.size() == 2:
				refs.add_id(ReferenceCollector.KIND_DIALOGUE, parts[0], leaf_ctx)
				refs.add_dialogue_node(parts[0], parts[1], leaf_ctx)
			else:
				report.error(leaf_ctx, "'node_visits' expects '<dialogue_id>.<node_id>'")
			_require_operator(report, leaf_ctx, operators, leaf)
		"attempts":
			var attempt_pair: Array = _expect_pair(report, leaf_ctx, condition[leaf], leaf)
			if not attempt_pair.is_empty():
				refs.add_id(ReferenceCollector.KIND_ENTITY, String(attempt_pair[0]), leaf_ctx)
				var verb: String = String(attempt_pair[1])
				if not Verbs.is_grid_verb(verb):
					report.error(leaf_ctx, "'attempts' verb '%s' is not a grid verb" % verb)
			_require_operator(report, leaf_ctx, operators, leaf)


static func _require_operator(
	report: ValidationReport, ctx: String, operators: Array[String], leaf: String
) -> void:
	if operators.is_empty():
		report.error(ctx, "'%s' condition needs a comparison (%s)" % [leaf, ", ".join(COMPARISONS)])


static func _expect_string(
	report: ValidationReport, ctx: String, value: Variant, leaf: String
) -> String:
	if not (value is String):
		report.error(ctx, "'%s' expects a string value" % leaf)
		return ""
	return value


static func _expect_pair(
	report: ValidationReport, ctx: String, value: Variant, leaf: String
) -> Array:
	if not (value is Array) or (value as Array).size() != 2:
		report.error(ctx, "'%s' expects a two-element array" % leaf)
		return []
	return value
