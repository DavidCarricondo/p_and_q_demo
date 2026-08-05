class_name PlacementDef
extends RefCounted

## Initial placement of an entity in a room (Section 10.1).
##
## Placements are *initial only*: runtime truth for "what is in this room" is
## the `GameState` entity overlay, falling back to these values (10.2).

var entity_id: String = ""
var position: Vector2 = Vector2.ZERO
var facing: String = ""
var walk_to: Vector2 = Vector2.ZERO
var has_walk_to: bool = false


static func from_dict(data: Dictionary) -> PlacementDef:
	var placement := PlacementDef.new()
	placement.entity_id = String(data.get("entity_id", ""))
	placement.position = ContentUtils.as_vector2(data.get("position"))
	placement.facing = String(data.get("facing", ""))
	var walk: Dictionary = ContentUtils.as_optional_vector2(data.get("walk_to"))
	placement.has_walk_to = walk["has"]
	placement.walk_to = walk["value"]
	return placement
