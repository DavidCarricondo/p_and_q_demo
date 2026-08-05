class_name ExitDef
extends RefCounted

## A hotspot with transition semantics (Section 10.2). Conditional exits run
## their blocked feedback instead of transitioning when their conditions fail.

var id: String = ""
var polygon: PackedVector2Array = PackedVector2Array()
var target_room: String = ""
var target_entry: String = ""
var cursor: String = Statuses.CURSOR_DEFAULT
var conditions: Array = []
var blocked_text_key: String = ""
var walk_to: Vector2 = Vector2.ZERO
var has_walk_to: bool = false


static func from_dict(data: Dictionary) -> ExitDef:
	var exit_def := ExitDef.new()
	exit_def.id = String(data.get("id", ""))
	exit_def.polygon = ContentUtils.as_polygon(data.get("polygon"))
	exit_def.target_room = String(data.get("target_room", ""))
	exit_def.target_entry = String(data.get("target_entry", ""))
	exit_def.cursor = String(data.get("cursor", Statuses.CURSOR_DEFAULT))
	exit_def.conditions = ContentUtils.as_condition_list(data.get("conditions"))
	exit_def.blocked_text_key = ContentUtils.as_id(data.get("blocked_text_key"))
	var walk: Dictionary = ContentUtils.as_optional_vector2(data.get("walk_to"))
	exit_def.has_walk_to = walk["has"]
	exit_def.walk_to = walk["value"]
	return exit_def
