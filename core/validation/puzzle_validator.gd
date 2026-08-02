class_name PuzzleValidator
extends RefCounted

## Validates puzzles (Appendix B.8, Section 16.1), including the honesty rule:
## every step names at least one clue (Pillar 3, Section 16.4).

const FIELDS: Array[String] = ["id", "steps", "solved_when", "on_solved"]
const STEP_FIELDS: Array[String] = ["depends_on", "done_when", "clue_refs", "on_done"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_PUZZLE)
	ctx = "%s [%s]" % [file_path, id]

	var steps: Dictionary = Schema.require_dict(report, ctx, data, "steps")
	if steps.is_empty():
		report.error(ctx, "'steps' must declare at least one step")

	for step_id: String in steps.keys():
		var step_ctx: String = "%s.steps.%s" % [ctx, step_id]
		var step: Variant = steps[step_id]
		if not (step is Dictionary):
			report.error(step_ctx, "step must be an object")
			continue
		var step_dict: Dictionary = step
		Schema.check_fields(report, step_ctx, step_dict, STEP_FIELDS)

		var depends_on: Array = Schema.require_array(report, step_ctx, step_dict, "depends_on")
		for dependency: Variant in depends_on:
			var dep_id: String = String(dependency)
			if not steps.has(dep_id):
				report.error(step_ctx, "depends_on references unknown step '%s'" % dep_id)
			if dep_id == step_id:
				report.error(step_ctx, "step depends on itself")

		ConditionValidator.validate_list(
			report, refs, step_ctx + ".done_when", step_dict.get("done_when")
		)
		EffectValidator.validate_list(report, refs, step_ctx + ".on_done", step_dict.get("on_done"))

		var clue_refs: Array = Schema.require_array(report, step_ctx, step_dict, "clue_refs")
		if clue_refs.is_empty():
			report.warn(step_ctx, "'clue_refs' is empty — every step needs a clue (Pillar 3)")
		for clue: Variant in clue_refs:
			refs.add_key(String(clue), step_ctx + ".clue_refs", "any")
		report.note("%s clues: %s" % [step_ctx, ", ".join(PackedStringArray(clue_refs))])

	_check_acyclic(report, ctx, steps)

	ConditionValidator.validate_list(report, refs, ctx + ".solved_when", data.get("solved_when"))
	if ContentUtils.as_condition_list(data.get("solved_when")).is_empty():
		report.error(ctx, "'solved_when' is required and must not be empty")
	EffectValidator.validate_list(report, refs, ctx + ".on_solved", data.get("on_solved"))


## Depth-first cycle check over the `depends_on` graph.
static func _check_acyclic(report: ValidationReport, ctx: String, steps: Dictionary) -> void:
	var visiting: Dictionary = {}
	var visited: Dictionary = {}
	for step_id: String in steps.keys():
		if _visit(report, ctx, steps, step_id, visiting, visited):
			return


static func _visit(
	report: ValidationReport,
	ctx: String,
	steps: Dictionary,
	step_id: String,
	visiting: Dictionary,
	visited: Dictionary
) -> bool:
	if visited.has(step_id):
		return false
	if visiting.has(step_id):
		report.error(ctx, "dependency cycle detected at step '%s'" % step_id)
		return true
	visiting[step_id] = true
	var step: Variant = steps.get(step_id)
	if step is Dictionary:
		for dependency: Variant in ContentUtils.as_array((step as Dictionary).get("depends_on")):
			var dep_id: String = String(dependency)
			if steps.has(dep_id) and _visit(report, ctx, steps, dep_id, visiting, visited):
				return true
	visiting.erase(step_id)
	visited[step_id] = true
	return false
