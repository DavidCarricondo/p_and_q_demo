class_name QuestValidator
extends RefCounted

## Validates quests (Appendix B.7, Section 17.1).

const FIELDS: Array[String] = [
	"id", "name_key", "description_key", "stages", "allow_skips"
]
const STAGE_FIELDS: Array[String] = ["id", "summary_key", "on_enter", "terminal"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_QUEST)
	ctx = "%s [%s]" % [file_path, id]

	refs.add_key(Schema.require_string(report, ctx, data, "name_key"), ctx)
	if data.has("description_key"):
		refs.add_key(String(data["description_key"]), ctx)
	Schema.optional_bool(report, ctx, data, "allow_skips")

	var stages: Array = Schema.require_array(report, ctx, data, "stages")
	if stages.is_empty():
		report.error(ctx, "'stages' must declare at least one stage")
	var seen: Array[String] = []
	var terminal_count: int = 0
	for stage: Variant in stages:
		if not (stage is Dictionary):
			report.error(ctx + ".stages", "stage must be an object")
			continue
		var stage_dict: Dictionary = stage
		var stage_id: String = Schema.require_string(report, ctx + ".stages", stage_dict, "id")
		var stage_ctx: String = "%s.stages.%s" % [ctx, stage_id]
		Schema.check_fields(report, stage_ctx, stage_dict, STAGE_FIELDS)
		if seen.has(stage_id):
			report.error(stage_ctx, "duplicate stage id")
		seen.append(stage_id)
		refs.add_key(Schema.require_string(report, stage_ctx, stage_dict, "summary_key"), stage_ctx)
		EffectValidator.validate_list(
			report, refs, stage_ctx + ".on_enter", stage_dict.get("on_enter")
		)
		if Schema.optional_bool(report, stage_ctx, stage_dict, "terminal"):
			terminal_count += 1
	if terminal_count == 0:
		report.warn(ctx, "quest has no terminal stage, so it can never complete")
