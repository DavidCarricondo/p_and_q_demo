class_name DialogueValidator
extends RefCounted

## Validates dialogue trees (Appendix B.6, Section 14.1), including the lints
## that keep menus and branches from dead-ending (14.2.4).

const FIELDS: Array[String] = ["id", "start", "nodes"]
const NODE_FIELDS: Array[String] = [
	"type",
	"speaker",
	"text_key",
	"variants",
	"auto",
	"duration_sec",
	"effects",
	"next",
	"next_dialogue",
	"options",
	"cases",
]
const OPTION_FIELDS: Array[String] = [
	"id", "text_key", "conditions", "once", "effects", "next"
]
const START_CASE_FIELDS: Array[String] = ["conditions", "node"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_DIALOGUE)
	ctx = "%s [%s]" % [file_path, id]

	var nodes: Dictionary = Schema.require_dict(report, ctx, data, "nodes")
	if nodes.is_empty():
		report.error(ctx, "'nodes' must declare at least one node")

	_validate_start(report, refs, ctx, data, nodes)

	for node_id: String in nodes.keys():
		_validate_node(report, refs, ctx, id, node_id, nodes[node_id], nodes)

	_check_reachability(report, ctx, data, nodes)


static func _validate_start(
	report: ValidationReport,
	refs: ReferenceCollector,
	ctx: String,
	data: Dictionary,
	nodes: Dictionary
) -> void:
	if not data.has("start"):
		report.error(ctx, "missing required field 'start'")
		return
	var start: Variant = data["start"]
	if start is String:
		if not nodes.has(start):
			report.error(ctx, "'start' node '%s' does not exist" % start)
		return
	if not (start is Array):
		report.error(ctx, "'start' must be a node id or an array of conditional entries")
		return
	var cases: Array = start
	if cases.is_empty():
		report.error(ctx, "'start' case list must not be empty")
	var index: int = 0
	for case_data: Variant in cases:
		var case_ctx: String = "%s.start[%d]" % [ctx, index]
		if not (case_data is Dictionary):
			report.error(case_ctx, "start case must be an object")
			index += 1
			continue
		var case_dict: Dictionary = case_data
		Schema.check_fields(report, case_ctx, case_dict, START_CASE_FIELDS)
		var node_id: String = Schema.require_string(report, case_ctx, case_dict, "node")
		if not nodes.has(node_id):
			report.error(case_ctx, "start node '%s' does not exist" % node_id)
		ConditionValidator.validate_list(
			report, refs, case_ctx + ".conditions", case_dict.get("conditions")
		)
		index += 1
	var last: Variant = cases.back()
	if last is Dictionary:
		var last_conditions: Array = ContentUtils.as_condition_list(
			(last as Dictionary).get("conditions")
		)
		if not last_conditions.is_empty():
			report.error(ctx + ".start", "the last start case must be unconditional")


static func _validate_node(
	report: ValidationReport,
	refs: ReferenceCollector,
	ctx: String,
	dialogue_id: String,
	node_id: String,
	value: Variant,
	nodes: Dictionary
) -> void:
	var node_ctx: String = "%s.%s" % [ctx, node_id]
	if not (value is Dictionary):
		report.error(node_ctx, "node must be an object")
		return
	var node: Dictionary = value
	Schema.check_fields(report, node_ctx, node, NODE_FIELDS)
	var type: String = Schema.require_string(report, node_ctx, node, "type")
	Schema.check_enum(report, node_ctx, type, Statuses.NODE_ALL, "type")
	EffectValidator.validate_list(report, refs, node_ctx + ".effects", node.get("effects"))
	if node.has("variants"):
		Schema.check_enum(
			report, node_ctx, String(node["variants"]), Statuses.VARIANTS_ALL, "variants"
		)

	match type:
		Statuses.NODE_LINE:
			refs.add_id(
				ReferenceCollector.KIND_SPEAKER,
				Schema.require_string(report, node_ctx, node, "speaker"),
				node_ctx
			)
			refs.add_key(
				Schema.optional_string(
					report, node_ctx, node, "text_key", "%s.%s" % [dialogue_id, node_id]
				),
				node_ctx,
				Schema.optional_string(report, node_ctx, node, "variants")
			)
			_check_next(report, node_ctx, node, nodes, refs)
		Statuses.NODE_CHOICE:
			_validate_options(report, refs, node_ctx, dialogue_id, node_id, node, nodes)
		Statuses.NODE_BRANCH:
			_validate_cases(report, refs, node_ctx, node, nodes)


static func _validate_options(
	report: ValidationReport,
	refs: ReferenceCollector,
	node_ctx: String,
	dialogue_id: String,
	node_id: String,
	node: Dictionary,
	nodes: Dictionary
) -> void:
	var options: Array = Schema.require_array(report, node_ctx, node, "options")
	if options.is_empty():
		report.error(node_ctx, "'choice' node needs at least one option")
	var has_always_available: bool = false
	var seen_ids: Array[String] = []
	for option: Variant in options:
		if not (option is Dictionary):
			report.error(node_ctx + ".options", "option must be an object")
			continue
		var option_dict: Dictionary = option
		var option_id: String = Schema.require_string(
			report, node_ctx + ".options", option_dict, "id"
		)
		var option_ctx: String = "%s.options.%s" % [node_ctx, option_id]
		Schema.check_fields(report, option_ctx, option_dict, OPTION_FIELDS)
		if seen_ids.has(option_id):
			report.error(option_ctx, "duplicate option id")
		seen_ids.append(option_id)
		refs.add_key(
			Schema.optional_string(
				report,
				option_ctx,
				option_dict,
				"text_key",
				"%s.%s.%s" % [dialogue_id, node_id, option_id]
			),
			option_ctx
		)
		ConditionValidator.validate_list(
			report, refs, option_ctx + ".conditions", option_dict.get("conditions")
		)
		EffectValidator.validate_list(
			report, refs, option_ctx + ".effects", option_dict.get("effects")
		)
		_check_next(report, option_ctx, option_dict, nodes, refs)
		var conditional: bool = not ContentUtils.as_condition_list(
			option_dict.get("conditions")
		).is_empty()
		if not conditional and not bool(option_dict.get("once", false)):
			has_always_available = true
	if not has_always_available:
		report.error(
			node_ctx,
			"a choice menu needs one always-available option, conventionally a farewell (14.2.4)"
		)


static func _validate_cases(
	report: ValidationReport,
	refs: ReferenceCollector,
	node_ctx: String,
	node: Dictionary,
	nodes: Dictionary
) -> void:
	var cases: Array = Schema.require_array(report, node_ctx, node, "cases")
	if cases.is_empty():
		report.error(node_ctx, "'branch' node needs at least one case")
		return
	var index: int = 0
	for case_data: Variant in cases:
		var case_ctx: String = "%s.cases[%d]" % [node_ctx, index]
		if not (case_data is Dictionary):
			report.error(case_ctx, "case must be an object")
			index += 1
			continue
		var case_dict: Dictionary = case_data
		Schema.check_fields(report, case_ctx, case_dict, ["conditions", "next", "next_dialogue"])
		ConditionValidator.validate_list(
			report, refs, case_ctx + ".conditions", case_dict.get("conditions")
		)
		_check_next(report, case_ctx, case_dict, nodes, refs)
		index += 1
	var last: Variant = cases.back()
	if last is Dictionary:
		if not ContentUtils.as_condition_list((last as Dictionary).get("conditions")).is_empty():
			report.error(node_ctx, "the last branch case must be unconditional (B.6 lint)")


static func _check_next(
	report: ValidationReport,
	ctx: String,
	holder: Dictionary,
	nodes: Dictionary,
	refs: ReferenceCollector
) -> void:
	if holder.has("next_dialogue"):
		refs.add_id(ReferenceCollector.KIND_DIALOGUE, String(holder["next_dialogue"]), ctx)
		return
	if not holder.has("next"):
		report.error(ctx, "missing 'next' (node id or '@end')")
		return
	var next: String = String(holder["next"])
	if next == Statuses.NODE_END:
		return
	if not nodes.has(next):
		report.error(ctx, "'next' target '%s' does not exist in this dialogue" % next)


static func _check_reachability(
	report: ValidationReport, ctx: String, data: Dictionary, nodes: Dictionary
) -> void:
	var frontier: Array[String] = []
	var start: Variant = data.get("start")
	if start is String:
		frontier.append(start)
	elif start is Array:
		for case_data: Variant in start as Array:
			if case_data is Dictionary:
				frontier.append(String((case_data as Dictionary).get("node", "")))

	var seen: Dictionary = {}
	while not frontier.is_empty():
		var node_id: String = frontier.pop_back()
		if node_id.is_empty() or seen.has(node_id) or not nodes.has(node_id):
			continue
		seen[node_id] = true
		var node: Variant = nodes[node_id]
		if not (node is Dictionary):
			continue
		var node_dict: Dictionary = node
		if node_dict.has("next"):
			frontier.append(String(node_dict["next"]))
		for option: Variant in ContentUtils.as_array(node_dict.get("options")):
			if option is Dictionary and (option as Dictionary).has("next"):
				frontier.append(String((option as Dictionary)["next"]))
		for case_data: Variant in ContentUtils.as_array(node_dict.get("cases")):
			if case_data is Dictionary and (case_data as Dictionary).has("next"):
				frontier.append(String((case_data as Dictionary)["next"]))

	for node_id: String in nodes.keys():
		if not seen.has(node_id):
			report.warn(ctx, "node '%s' is unreachable from the tree root (9.4.6)" % node_id)
