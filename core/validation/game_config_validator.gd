class_name GameConfigValidator
extends RefCounted

## Validates `data/game.json` (Appendix B.1).

const FIELDS: Array[String] = [
	"starting_room",
	"starting_entry",
	"starting_inventory",
	"initial_flags",
	"initial_quest",
	"pinned_locale",
	"player_actor_id",
]
const QUEST_FIELDS: Array[String] = ["quest_id", "stage"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	refs.add_id(
		ReferenceCollector.KIND_ROOM,
		Schema.require_string(report, ctx, data, "starting_room"),
		ctx
	)
	Schema.require_string(report, ctx, data, "starting_entry")
	for item_id: Variant in Schema.optional_array(report, ctx, data, "starting_inventory"):
		refs.add_id(ReferenceCollector.KIND_ITEM, String(item_id), ctx)

	var flags: Dictionary = Schema.optional_dict(report, ctx, data, "initial_flags")
	for flag_name: String in flags.keys():
		refs.add_flag_write(flag_name, ctx + ".initial_flags")
		if not flag_name.contains("."):
			report.error(ctx, "flag '%s' must use the <domain>.<name> namespace (7.3)" % flag_name)

	if data.has("initial_quest"):
		var quest: Dictionary = Schema.optional_dict(report, ctx, data, "initial_quest")
		Schema.check_fields(report, ctx + ".initial_quest", quest, QUEST_FIELDS)
		var quest_id: String = Schema.require_string(
			report, ctx + ".initial_quest", quest, "quest_id"
		)
		refs.add_id(ReferenceCollector.KIND_QUEST, quest_id, ctx + ".initial_quest")
		refs.add_quest_stage(
			quest_id,
			Schema.require_string(report, ctx + ".initial_quest", quest, "stage"),
			ctx + ".initial_quest"
		)

	var locale: String = Schema.require_string(report, ctx, data, "pinned_locale")
	if locale != "es":
		report.error(ctx, "'pinned_locale' must be \"es\" for this project (Section 4.10)")

	refs.add_id(
		ReferenceCollector.KIND_ACTOR,
		Schema.optional_string(report, ctx, data, "player_actor_id", "pc_player"),
		ctx
	)
