class_name QuestStageDef
extends RefCounted

## One stage of a quest (Section 17.1). `summary_key` is written in the player
## character's own words and is what «Mirar» on the PC reports (17.3).

var id: String = ""
var summary_key: String = ""
var on_enter: Array = []
var terminal: bool = false


static func from_dict(data: Dictionary) -> QuestStageDef:
	var stage := QuestStageDef.new()
	stage.id = String(data.get("id", ""))
	stage.summary_key = String(data.get("summary_key", ""))
	stage.on_enter = ContentUtils.as_array(data.get("on_enter"))
	stage.terminal = bool(data.get("terminal", false))
	return stage
