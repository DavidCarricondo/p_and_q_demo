class_name DialogueOptionDef
extends RefCounted

## One selectable option of a `choice` node (Section 14.1). Options failing
## their conditions — or already taken when `once` is set — are hidden, never
## greyed out (14.2.4).

var id: String = ""
var text_key: String = ""
var conditions: Array = []
var once: bool = false
var effects: Array = []
var next: String = ""
## Fully qualified counter key used by `GameState.dialogue.choices_taken`.
var counter_key: String = ""


static func from_dict(data: Dictionary, dialogue_id: String, node_id: String) -> DialogueOptionDef:
	var option := DialogueOptionDef.new()
	option.id = String(data.get("id", ""))
	option.text_key = String(
		data.get("text_key", "%s.%s.%s" % [dialogue_id, node_id, option.id])
	)
	option.conditions = ContentUtils.as_condition_list(data.get("conditions"))
	option.once = bool(data.get("once", false))
	option.effects = ContentUtils.as_array(data.get("effects"))
	option.next = String(data.get("next", ""))
	option.counter_key = "%s.%s.%s" % [dialogue_id, node_id, option.id]
	return option
