class_name PuzzleStepDef
extends RefCounted

## One step of a puzzle (Section 16.1).
##
## `clue_refs` is required and non-empty: it names the localization keys that
## foreshadow this step, making "where's the clue?" a mechanical question
## (Pillar 3, Section 16.4). It drives no runtime behaviour.

var id: String = ""
var depends_on: Array[String] = []
var done_when: Array = []
var clue_refs: Array[String] = []
var on_done: Array = []


static func from_dict(step_id: String, data: Dictionary) -> PuzzleStepDef:
	var step := PuzzleStepDef.new()
	step.id = step_id
	for dep: Variant in ContentUtils.as_array(data.get("depends_on")):
		step.depends_on.append(String(dep))
	step.done_when = ContentUtils.as_condition_list(data.get("done_when"))
	for clue: Variant in ContentUtils.as_array(data.get("clue_refs")):
		step.clue_refs.append(String(clue))
	step.on_done = ContentUtils.as_array(data.get("on_done"))
	return step
