class_name DialogueDef
extends RefCounted

## A dialogue tree (Section 14.1): a flat map of nodes plus an entry point that
## may itself be conditional, so NPCs open differently as the story advances.

var id: String = ""
## Unconditional entry node ID; "" when `start_cases` is used instead.
var start_node: String = ""
## Ordered [{ conditions: Array, node: String }] — first passing case wins.
var start_cases: Array = []
## Node ID -> DialogueNodeDef.
var nodes: Dictionary = {}


static func from_dict(data: Dictionary) -> DialogueDef:
	var dialogue := DialogueDef.new()
	dialogue.id = String(data.get("id", ""))
	var start: Variant = data.get("start")
	if start is Array:
		for case_data: Variant in start as Array:
			var case_dict: Dictionary = case_data
			(
				dialogue
				. start_cases
				. append(
					{
						"conditions": ContentUtils.as_condition_list(case_dict.get("conditions")),
						"node": String(case_dict.get("node", "")),
					}
				)
			)
	else:
		dialogue.start_node = String(start)

	var raw_nodes: Dictionary = ContentUtils.as_dict(data.get("nodes"))
	for node_id: String in raw_nodes.keys():
		dialogue.nodes[node_id] = DialogueNodeDef.from_dict(
			node_id, raw_nodes[node_id], dialogue.id
		)
	return dialogue


func get_node(node_id: String) -> DialogueNodeDef:
	return nodes.get(node_id, null)


## Fully qualified visit-counter key for `node_id` (`GameState.dialogue`).
func node_counter_key(node_id: String) -> String:
	return "%s.%s" % [id, node_id]
