class_name InteractionSetBuilder
extends RefCounted

## Turns authored `interactions` data into `{ set_name -> { verb -> rule } }`
## maps of `InteractionRule` objects (Section 11.3).
##
## The `use_item` pseudo-verb nests one level deeper: its value is a map of item
## ID to rule, so it is rebuilt into a rule whose `use_item` dictionary holds the
## per-item rules.


## Builds every interaction set of one entity, hotspot, exit or item.
static func build(raw_sets: Dictionary, owner_id: String) -> Dictionary:
	var sets: Dictionary = {}
	for set_name: String in raw_sets.keys():
		sets[set_name] = build_set(raw_sets[set_name], "%s.%s" % [owner_id, set_name])
	return sets


## Builds one `{ verb -> InteractionRule }` map.
static func build_set(raw_set: Variant, origin: String) -> Dictionary:
	var verbs: Dictionary = {}
	if not (raw_set is Dictionary):
		return verbs
	for verb: String in (raw_set as Dictionary).keys():
		var raw_rule: Variant = (raw_set as Dictionary)[verb]
		if raw_rule == null:
			continue
		if verb == Verbs.USE_ITEM:
			verbs[verb] = build_use_item_rule(raw_rule, origin)
		else:
			verbs[verb] = InteractionRule.from_dict(raw_rule, "%s.%s" % [origin, verb])
	return verbs


## Builds the `use_item` container rule from a `{ item_id -> rule }` map.
static func build_use_item_rule(raw: Variant, origin: String) -> InteractionRule:
	var container := InteractionRule.new()
	container.origin = "%s.use_item" % origin
	if raw is Dictionary:
		for item_id: String in (raw as Dictionary).keys():
			var nested: Variant = (raw as Dictionary)[item_id]
			if nested is Dictionary:
				container.use_item[item_id] = InteractionRule.from_dict(
					nested, "%s.use_item.%s" % [origin, item_id]
				)
	return container
