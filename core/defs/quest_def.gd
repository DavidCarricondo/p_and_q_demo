class_name QuestDef
extends RefCounted

## A quest: named goal with ordered stages (Section 17.1). Declaration order is
## the canonical progression order; transitions are validated against it.

var id: String = ""
var name_key: String = ""
var description_key: String = ""
var stages: Array[QuestStageDef] = []
var allow_skips: bool = false


static func from_dict(data: Dictionary) -> QuestDef:
	var quest := QuestDef.new()
	quest.id = String(data.get("id", ""))
	quest.name_key = String(data.get("name_key", ""))
	quest.description_key = String(data.get("description_key", ""))
	quest.allow_skips = bool(data.get("allow_skips", false))
	for stage: Variant in ContentUtils.as_array(data.get("stages")):
		quest.stages.append(QuestStageDef.from_dict(stage))
	return quest


func get_stage(stage_id: String) -> QuestStageDef:
	for stage: QuestStageDef in stages:
		if stage.id == stage_id:
			return stage
	return null


## Position of `stage_id` in declaration order, or -1 when unknown.
func stage_index(stage_id: String) -> int:
	for i: int in stages.size():
		if stages[i].id == stage_id:
			return i
	return -1


func first_stage_id() -> String:
	return stages[0].id if not stages.is_empty() else ""
