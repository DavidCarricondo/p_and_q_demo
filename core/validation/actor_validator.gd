class_name ActorValidator
extends RefCounted

## Validates player-character and NPC files (Appendix B.4, Sections 12.2, 15.1).

const FIELDS: Array[String] = [
	"id",
	"display_name_key",
	"initial_state",
	"states",
	"capabilities",
	"interactions",
	"default_verb",
	"priority",
	"walk_speed",
	"facings",
	"animations",
	"portrait",
	"text_color",
	"dialogues",
	"relationships",
	"inventory",
	"schedule",
]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	var is_npc: bool = id.begins_with(Statuses.PREFIX_NPC)
	Schema.check_id(
		report, ctx, id, Statuses.PREFIX_NPC if is_npc else Statuses.PREFIX_PC
	)
	ctx = "%s [%s]" % [file_path, id]

	EntityValidator.validate_common(report, refs, ctx, data, id)

	if Schema.optional_number(report, ctx, data, "walk_speed", -1.0) <= 0.0:
		report.error(ctx, "'walk_speed' must be a positive number")

	var facings: Array = Schema.require_array(report, ctx, data, "facings")
	if facings.is_empty():
		report.error(ctx, "'facings' must declare at least one direction")
	for facing: Variant in facings:
		Schema.check_enum(report, ctx, String(facing), Statuses.FACING_ALL, "facings")

	_validate_animations(report, ctx, data, facings)

	if data.has("text_color"):
		var color: String = String(data["text_color"])
		if not Color.html_is_valid(color):
			report.error(ctx, "'text_color' ('%s') is not a valid hex colour" % color)

	if is_npc:
		_validate_npc_fields(report, refs, ctx, data)
	elif data.has("dialogues"):
		report.error(ctx, "'dialogues' bindings are an NPC-only field")


static func _validate_animations(
	report: ValidationReport, ctx: String, data: Dictionary, facings: Array
) -> void:
	var animations: Dictionary = Schema.require_dict(report, ctx, data, "animations")
	var mirrored: bool = bool(animations.get("mirror_left_right", false))
	for facing: Variant in facings:
		var facing_name: String = String(facing)
		for slot: String in ["idle", "walk"]:
			var key: String = "%s_%s" % [slot, facing_name]
			if animations.has(key):
				continue
			var mirror_source: String = "%s_%s" % [slot, Statuses.FACING_LEFT]
			if mirrored and facing_name == Statuses.FACING_RIGHT and animations.has(mirror_source):
				continue
			report.error(ctx + ".animations", "missing required animation '%s'" % key)


static func _validate_npc_fields(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, data: Dictionary
) -> void:
	var dialogues: Array = Schema.require_array(report, ctx, data, "dialogues")
	if dialogues.is_empty():
		report.error(ctx, "'dialogues' must declare at least one binding")
	var index: int = 0
	for binding: Variant in dialogues:
		var binding_ctx: String = "%s.dialogues[%d]" % [ctx, index]
		if not (binding is Dictionary):
			report.error(binding_ctx, "dialogue binding must be an object")
			index += 1
			continue
		var binding_dict: Dictionary = binding
		Schema.check_fields(report, binding_ctx, binding_dict, ["conditions", "dialogue_id"])
		refs.add_id(
			ReferenceCollector.KIND_DIALOGUE,
			Schema.require_string(report, binding_ctx, binding_dict, "dialogue_id"),
			binding_ctx
		)
		ConditionValidator.validate_list(
			report, refs, binding_ctx + ".conditions", binding_dict.get("conditions")
		)
		var is_last: bool = index == dialogues.size() - 1
		var has_conditions: bool = (
			binding_dict.has("conditions")
			and not ContentUtils.as_condition_list(binding_dict["conditions"]).is_empty()
		)
		if is_last and has_conditions:
			report.error(
				binding_ctx,
				"the last dialogue binding must be unconditional (Section 15.2 lint)"
			)
		index += 1

	var relationships: Dictionary = Schema.optional_dict(report, ctx, data, "relationships")
	for target_id: String in relationships.keys():
		refs.add_id(ReferenceCollector.KIND_ENTITY, target_id, ctx + ".relationships")
		if not (relationships[target_id] is Array):
			report.error(ctx + ".relationships", "'%s' must map to an array of tags" % target_id)

	for item_id: Variant in Schema.optional_array(report, ctx, data, "inventory"):
		refs.add_id(ReferenceCollector.KIND_ITEM, String(item_id), ctx + ".inventory")

	if not Schema.optional_array(report, ctx, data, "schedule").is_empty():
		report.error(ctx, "'schedule' MUST be [] in the demo (Section 15.6)")
