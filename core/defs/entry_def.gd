class_name EntryDef
extends RefCounted

## A named spawn point inside a room (Section 10.1). Arriving through an exit
## places the actor here before fade-in, so the player never sees a teleport.

var id: String = ""
var position: Vector2 = Vector2.ZERO
var facing: String = Statuses.FACING_RIGHT


static func from_dict(data: Dictionary) -> EntryDef:
	var entry := EntryDef.new()
	entry.id = String(data.get("id", ""))
	entry.position = ContentUtils.as_vector2(data.get("position"))
	entry.facing = String(data.get("facing", Statuses.FACING_RIGHT))
	return entry
