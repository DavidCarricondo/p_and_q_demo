class_name InteractionValidator
extends RefCounted

## Validates interaction rules and interaction sets (Section 11.3), shared by
## the object, actor, hotspot, exit and item validators.

const RULE_FIELDS: Array[String] = ["conditions", "effects", "blocked", "pc_anim"]
const BLOCKED_FIELDS: Array[String] = ["effects"]


## Validates a named-set map: `{ set_name -> { verb -> rule } }`.
static func validate_sets(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, sets: Dictionary
) -> void:
	for set_name: String in sets.keys():
		var raw_set: Variant = sets[set_name]
		if not (raw_set is Dictionary):
			report.error("%s.%s" % [ctx, set_name], "interaction set must be an object")
			continue
		validate_verb_map(report, refs, "%s.%s" % [ctx, set_name], raw_set)


## Validates a flat `{ verb -> rule }` map (hotspots, exits, single-set entities).
static func validate_verb_map(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, verb_map: Dictionary
) -> void:
	for verb: String in verb_map.keys():
		var verb_ctx: String = "%s.%s" % [ctx, verb]
		var raw_rule: Variant = verb_map[verb]
		if raw_rule == null:
			report.error(verb_ctx, "rule is null; remove the key instead")
			continue
		if verb == Verbs.USE_ITEM:
			_validate_use_item(report, refs, verb_ctx, raw_rule)
			continue
		if not Verbs.is_grid_verb(verb):
			report.error(
				verb_ctx,
				"'%s' is not a verb of Section 11.1 (or the 'use_item' pseudo-verb)" % verb
			)
			continue
		validate_rule(report, refs, verb_ctx, raw_rule)


## Validates one interaction rule.
static func validate_rule(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, value: Variant
) -> void:
	if not (value is Dictionary):
		report.error(ctx, "interaction rule must be an object")
		return
	var rule: Dictionary = value
	Schema.check_fields(report, ctx, rule, RULE_FIELDS)
	ConditionValidator.validate_list(report, refs, ctx + ".conditions", rule.get("conditions"))
	if not rule.has("effects"):
		report.error(ctx, "interaction rule requires an 'effects' list")
	EffectValidator.validate_list(report, refs, ctx + ".effects", rule.get("effects"))
	if rule.has("blocked"):
		var blocked: Variant = rule["blocked"]
		if not (blocked is Dictionary):
			report.error(ctx + ".blocked", "must be an object with an 'effects' list")
		else:
			Schema.check_fields(report, ctx + ".blocked", blocked, BLOCKED_FIELDS)
			EffectValidator.validate_list(
				report, refs, ctx + ".blocked.effects", (blocked as Dictionary).get("effects")
			)
	if rule.has("pc_anim") and not (rule["pc_anim"] is String):
		report.error(ctx, "'pc_anim' must be a string")


static func _validate_use_item(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, value: Variant
) -> void:
	if not (value is Dictionary):
		report.error(ctx, "'use_item' must map item IDs to rules")
		return
	for item_id: String in (value as Dictionary).keys():
		refs.add_id(ReferenceCollector.KIND_ITEM, item_id, ctx)
		validate_rule(report, refs, "%s.%s" % [ctx, item_id], (value as Dictionary)[item_id])
