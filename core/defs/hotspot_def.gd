class_name HotspotDef
extends RefCounted

## Scenery with interactions but no lifecycle (Section 10.2) — a window,
## graffiti, the moon. Hotspots share the entity interaction-rule schema but
## have no states, so their rules form a single flat verb map.

var id: String = ""
var display_name_key: String = ""
var polygon: PackedVector2Array = PackedVector2Array()
## Verb -> InteractionRule.
var interactions: Dictionary = {}
var walk_to: Vector2 = Vector2.ZERO
var has_walk_to: bool = false
var priority: int = 0
var default_verb: String = Verbs.LOOK
var room_id: String = ""  ## filled in by the room loader


static func from_dict(data: Dictionary, owner_room: String) -> HotspotDef:
	var hotspot := HotspotDef.new()
	hotspot.id = String(data.get("id", ""))
	hotspot.display_name_key = String(data.get("display_name_key", ""))
	hotspot.polygon = ContentUtils.as_polygon(data.get("polygon"))
	hotspot.interactions = InteractionSetBuilder.build_set(
		data.get("interactions", {}), "%s.%s" % [owner_room, hotspot.id]
	)
	var walk: Dictionary = ContentUtils.as_optional_vector2(data.get("walk_to"))
	hotspot.has_walk_to = walk["has"]
	hotspot.walk_to = walk["value"]
	hotspot.priority = int(data.get("priority", 0))
	hotspot.default_verb = String(data.get("default_verb", Verbs.LOOK))
	hotspot.room_id = owner_room
	return hotspot
