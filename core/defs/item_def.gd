class_name ItemDef
extends RefCounted

## An inventory item (Section 13.1). Items are entities in their own right,
## linked to their world twin — when they have one — by the `portable`
## capability of that scene object (Section 6.6).

var id: String = ""
var display_name_key: String = ""
var icon: String = ""
var examine_key: String = ""
var droppable: bool = false
var world_object: String = ""
var use_alone: InteractionRule = null
## Target entity ID -> InteractionRule (item-side rules, resolver step 3c).
var use_on: Dictionary = {}
## Other item ID -> { result: String, effects: Array }.
var combine: Dictionary = {}


static func from_dict(data: Dictionary) -> ItemDef:
	var item := ItemDef.new()
	item.id = String(data.get("id", ""))
	item.display_name_key = String(data.get("display_name_key", ""))
	item.icon = String(data.get("icon", ""))
	item.examine_key = String(data.get("examine_key", ""))
	item.droppable = bool(data.get("droppable", false))
	item.world_object = ContentUtils.as_id(data.get("world_object"))

	if data.get("use_alone") is Dictionary:
		item.use_alone = InteractionRule.from_dict(data["use_alone"], "%s.use_alone" % item.id)

	var raw_use_on: Dictionary = ContentUtils.as_dict(data.get("use_on"))
	for target_id: String in raw_use_on.keys():
		item.use_on[target_id] = InteractionRule.from_dict(
			raw_use_on[target_id], "%s.use_on.%s" % [item.id, target_id]
		)

	var raw_combine: Dictionary = ContentUtils.as_dict(data.get("combine"))
	for other_id: String in raw_combine.keys():
		var entry: Dictionary = raw_combine[other_id]
		item.combine[other_id] = {
			"result": String(entry.get("result", "")),
			"effects": ContentUtils.as_array(entry.get("effects")),
		}
	return item
