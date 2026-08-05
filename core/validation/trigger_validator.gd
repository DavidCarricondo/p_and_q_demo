class_name TriggerValidator
extends RefCounted

## Validates triggers (Appendix B.9, Section 8.5).

const FIELDS: Array[String] = ["id", "on", "conditions", "effects", "fire_limit", "enabled"]
const ON_FIELDS: Array[String] = ["event", "match"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_TRIGGER)
	ctx = "%s [%s]" % [file_path, id]

	var on: Dictionary = Schema.require_dict(report, ctx, data, "on")
	Schema.check_fields(report, ctx + ".on", on, ON_FIELDS)
	var event: String = Schema.require_string(report, ctx + ".on", on, "event")
	Schema.check_enum(report, ctx + ".on", event, Events.ALL, "event")
	var match_fields: Dictionary = Schema.optional_dict(report, ctx + ".on", on, "match")
	_collect_match_refs(refs, ctx + ".on.match", event, match_fields)

	ConditionValidator.validate_list(report, refs, ctx + ".conditions", data.get("conditions"))
	if not data.has("effects"):
		report.error(ctx, "trigger requires an 'effects' list")
	EffectValidator.validate_list(report, refs, ctx + ".effects", data.get("effects"))

	if data.has("fire_limit"):
		var limit: Variant = data["fire_limit"]
		var is_unlimited: bool = limit is String and String(limit) == "unlimited"
		var is_count: bool = (limit is int or limit is float) and int(limit) >= 1
		if not (is_unlimited or is_count):
			report.error(ctx, "'fire_limit' must be a positive integer or \"unlimited\"")
	Schema.optional_bool(report, ctx, data, "enabled", true)


## Match fields carry IDs; recording them keeps typos from silently muting a
## trigger forever.
static func _collect_match_refs(
	refs: ReferenceCollector, ctx: String, event: String, match_fields: Dictionary
) -> void:
	for field: String in match_fields.keys():
		var value: Variant = match_fields[field]
		if not (value is String):
			continue
		var id: String = value
		match field:
			"room_id":
				refs.add_id(ReferenceCollector.KIND_ROOM, id, ctx)
			"entity_id", "target_id":
				refs.add_id(ReferenceCollector.KIND_ENTITY, id, ctx)
			"actor_id":
				refs.add_id(ReferenceCollector.KIND_ACTOR, id, ctx)
			"item_id", "item_a", "item_b", "result_item":
				refs.add_id(ReferenceCollector.KIND_ITEM, id, ctx)
			"dialogue_id":
				refs.add_id(ReferenceCollector.KIND_DIALOGUE, id, ctx)
			"quest_id":
				refs.add_id(ReferenceCollector.KIND_QUEST, id, ctx)
			"puzzle_id":
				refs.add_id(ReferenceCollector.KIND_PUZZLE, id, ctx)
			"sequence_id":
				refs.add_id(ReferenceCollector.KIND_SEQUENCE, id, ctx)
			_:
				if event == Events.REGION_ENTERED or event == Events.REGION_EXITED:
					continue
