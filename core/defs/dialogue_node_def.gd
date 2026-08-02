class_name DialogueNodeDef
extends RefCounted

## One node of a dialogue tree (Section 14.1): a spoken `line`, a player
## `choice` menu, or an invisible `branch` router.

var id: String = ""
var type: String = Statuses.NODE_LINE
var speaker: String = ""
var text_key: String = ""
var variants: String = ""
var auto: bool = false
var duration_sec: float = 0.0
var effects: Array = []
var next: String = ""
var next_dialogue: String = ""
## `choice` only: Array[DialogueOptionDef].
var options: Array[DialogueOptionDef] = []
## `branch` only: Array of { conditions: Array, next: String }.
var cases: Array = []


static func from_dict(node_id: String, data: Dictionary, dialogue_id: String) -> DialogueNodeDef:
	var node := DialogueNodeDef.new()
	node.id = node_id
	node.type = String(data.get("type", Statuses.NODE_LINE))
	node.speaker = String(data.get("speaker", ""))
	# Section 14.1/B.6: an omitted text_key defaults to "<dialogue_id>.<node_id>".
	node.text_key = String(data.get("text_key", "%s.%s" % [dialogue_id, node_id]))
	node.variants = String(data.get("variants", ""))
	node.auto = bool(data.get("auto", false))
	node.duration_sec = float(data.get("duration_sec", 0.0))
	node.effects = ContentUtils.as_array(data.get("effects"))
	node.next = String(data.get("next", ""))
	node.next_dialogue = ContentUtils.as_id(data.get("next_dialogue"))
	for option: Variant in ContentUtils.as_array(data.get("options")):
		node.options.append(DialogueOptionDef.from_dict(option, dialogue_id, node_id))
	for case_data: Variant in ContentUtils.as_array(data.get("cases")):
		var case_dict: Dictionary = case_data
		(
			node
			. cases
			. append(
				{
					"conditions": ContentUtils.as_condition_list(case_dict.get("conditions")),
					"next": String(case_dict.get("next", "")),
				}
			)
		)
	return node
