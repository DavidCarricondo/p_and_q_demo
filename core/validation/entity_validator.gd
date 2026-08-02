class_name EntityValidator
extends RefCounted

## Validates the shared entity anatomy (Appendix B.3) for scene objects, and is
## reused by the actor validator for the actor-specific extension (B.4).

const OBJECT_FIELDS: Array[String] = [
	"id",
	"display_name_key",
	"initial_state",
	"states",
	"capabilities",
	"interactions",
	"default_verb",
	"priority",
]
const STATE_FIELDS: Array[String] = [
	"sprite",
	"sprite_anim",
	"examine_key",
	"interaction_set",
	"default_verb",
	"on_enter_effects",
	"on_exit_effects",
	"nav_hole",
]
const CAPABILITIES: Array[String] = ["portable", "openable", "pushable", "container", "talkable"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, OBJECT_FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_OBJECT)
	validate_common(report, refs, "%s [%s]" % [file_path, id], data, id)


## Shared between objects and actors: names, states, capabilities, rules.
static func validate_common(
	report: ValidationReport,
	refs: ReferenceCollector,
	ctx: String,
	data: Dictionary,
	id: String
) -> void:
	refs.add_key(Schema.require_string(report, ctx, data, "display_name_key"), ctx)
	var initial_state: String = Schema.require_string(report, ctx, data, "initial_state")
	var states: Dictionary = Schema.require_dict(report, ctx, data, "states")
	if states.is_empty():
		report.error(ctx, "'states' must declare at least one state")
	elif not states.has(initial_state):
		report.error(ctx, "'initial_state' ('%s') is not declared in 'states'" % initial_state)

	var interaction_sets: Dictionary = Schema.optional_dict(report, ctx, data, "interactions")
	var has_look: bool = false
	for state_id: String in states.keys():
		var state_ctx: String = "%s.states.%s" % [ctx, state_id]
		var state: Variant = states[state_id]
		if not (state is Dictionary):
			report.error(state_ctx, "state must be an object")
			continue
		var state_dict: Dictionary = state
		Schema.check_fields(report, state_ctx, state_dict, STATE_FIELDS)
		var examine_key: String = Schema.optional_string(report, state_ctx, state_dict, "examine_key")
		if examine_key != "":
			has_look = true
			# Examine lines are read through the variant selector (11.3), so a
			# key present only in numbered form is correct here.
			refs.add_key(examine_key, state_ctx, Statuses.VARIANTS_SEQUENCE)
		var set_name: String = Schema.optional_string(
			report, state_ctx, state_dict, "interaction_set"
		)
		if set_name != "" and not interaction_sets.has(set_name):
			report.error(state_ctx, "interaction_set '%s' is not declared" % set_name)
		if state_dict.has("default_verb"):
			Schema.check_enum(
				report, state_ctx, String(state_dict["default_verb"]), Verbs.ALL, "default_verb"
			)
		if state_dict.has("nav_hole"):
			Schema.check_polygon(report, state_ctx, state_dict["nav_hole"], "nav_hole")
		EffectValidator.validate_list(
			report, refs, state_ctx + ".on_enter_effects", state_dict.get("on_enter_effects")
		)
		EffectValidator.validate_list(
			report, refs, state_ctx + ".on_exit_effects", state_dict.get("on_exit_effects")
		)

	InteractionValidator.validate_sets(report, refs, ctx + ".interactions", interaction_sets)
	for set_name: String in interaction_sets.keys():
		var verb_map: Variant = interaction_sets[set_name]
		if verb_map is Dictionary and (verb_map as Dictionary).has(Verbs.LOOK):
			has_look = true
	if not has_look:
		report.warn(ctx, "entity has no custom look line in any state (Pillar 2 coverage)")

	if data.has("default_verb"):
		Schema.check_enum(report, ctx, String(data["default_verb"]), Verbs.ALL, "default_verb")
	_validate_capabilities(report, refs, ctx, data, id)


static func _validate_capabilities(
	report: ValidationReport,
	refs: ReferenceCollector,
	ctx: String,
	data: Dictionary,
	id: String
) -> void:
	var capabilities: Dictionary = Schema.optional_dict(report, ctx, data, "capabilities")
	Schema.check_fields(report, ctx + ".capabilities", capabilities, CAPABILITIES)
	for capability: String in capabilities.keys():
		var block: Variant = capabilities[capability]
		var cap_ctx: String = "%s.capabilities.%s" % [ctx, capability]
		if not (block is Dictionary):
			report.error(cap_ctx, "capability block must be an object")
			continue
		var block_dict: Dictionary = block
		match capability:
			"portable":
				Schema.check_fields(report, cap_ctx, block_dict, ["grants_item_id"])
				refs.add_id(
					ReferenceCollector.KIND_ITEM,
					Schema.require_string(report, cap_ctx, block_dict, "grants_item_id"),
					cap_ctx
				)
			"openable":
				Schema.check_fields(report, cap_ctx, block_dict, ["starts_locked", "unlocked_by"])
				Schema.optional_bool(report, cap_ctx, block_dict, "starts_locked")
			"pushable":
				Schema.check_fields(report, cap_ctx, block_dict, [])
			"container":
				Schema.check_fields(report, cap_ctx, block_dict, ["items"])
				for item_id: Variant in Schema.optional_array(report, cap_ctx, block_dict, "items"):
					refs.add_id(ReferenceCollector.KIND_ITEM, String(item_id), cap_ctx)
			"talkable":
				Schema.check_fields(report, cap_ctx, block_dict, ["dialogue_id"])
				if block_dict.has("dialogue_id"):
					refs.add_id(
						ReferenceCollector.KIND_DIALOGUE, String(block_dict["dialogue_id"]), cap_ctx
					)
				elif not id.begins_with(Statuses.PREFIX_NPC):
					report.error(cap_ctx, "'talkable' on a non-NPC needs a 'dialogue_id'")
