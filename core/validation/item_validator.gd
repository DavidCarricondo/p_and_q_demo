class_name ItemValidator
extends RefCounted

## Validates inventory items (Appendix B.5, Section 13.1).

const FIELDS: Array[String] = [
	"id",
	"display_name_key",
	"icon",
	"examine_key",
	"droppable",
	"world_object",
	"use_alone",
	"use_on",
	"combine",
]
const COMBINE_FIELDS: Array[String] = ["result", "effects"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_ITEM)
	ctx = "%s [%s]" % [file_path, id]

	refs.add_key(Schema.require_string(report, ctx, data, "display_name_key"), ctx)
	Schema.require_string(report, ctx, data, "icon")
	refs.add_key(Schema.require_string(report, ctx, data, "examine_key"), ctx, "any")
	var droppable: bool = Schema.optional_bool(report, ctx, data, "droppable")
	var world_object: String = ""
	if data.get("world_object") != null:
		world_object = String(data["world_object"])
		refs.add_id(ReferenceCollector.KIND_OBJECT, world_object, ctx)
	if droppable and world_object.is_empty():
		report.error(ctx, "'droppable' items need a 'world_object' twin to drop (13.2)")

	if data.has("use_alone"):
		InteractionValidator.validate_rule(report, refs, ctx + ".use_alone", data["use_alone"])

	var use_on: Dictionary = Schema.optional_dict(report, ctx, data, "use_on")
	for target_id: String in use_on.keys():
		refs.add_id(ReferenceCollector.KIND_ENTITY, target_id, ctx + ".use_on")
		InteractionValidator.validate_rule(
			report, refs, "%s.use_on.%s" % [ctx, target_id], use_on[target_id]
		)

	var combine: Dictionary = Schema.optional_dict(report, ctx, data, "combine")
	for other_id: String in combine.keys():
		var combine_ctx: String = "%s.combine.%s" % [ctx, other_id]
		refs.add_id(ReferenceCollector.KIND_ITEM, other_id, combine_ctx)
		var entry: Variant = combine[other_id]
		if not (entry is Dictionary):
			report.error(combine_ctx, "combine entry must be an object")
			continue
		var entry_dict: Dictionary = entry
		Schema.check_fields(report, combine_ctx, entry_dict, COMBINE_FIELDS)
		refs.add_id(
			ReferenceCollector.KIND_ITEM,
			Schema.require_string(report, combine_ctx, entry_dict, "result"),
			combine_ctx
		)
		EffectValidator.validate_list(
			report, refs, combine_ctx + ".effects", entry_dict.get("effects")
		)
		if other_id == id:
			report.error(combine_ctx, "an item cannot combine with itself")
