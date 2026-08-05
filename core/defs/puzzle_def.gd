class_name PuzzleDef
extends RefCounted

## A puzzle: a named goal decomposed into steps forming a dependency graph
## (Section 16.1). The framework tracks progress; the steps themselves are
## completed by the same flags, states and items everything else uses.

var id: String = ""
## Step ID -> PuzzleStepDef.
var steps: Dictionary = {}
var solved_when: Array = []
var on_solved: Array = []


static func from_dict(data: Dictionary) -> PuzzleDef:
	var puzzle := PuzzleDef.new()
	puzzle.id = String(data.get("id", ""))
	puzzle.solved_when = ContentUtils.as_condition_list(data.get("solved_when"))
	puzzle.on_solved = ContentUtils.as_array(data.get("on_solved"))
	var raw_steps: Dictionary = ContentUtils.as_dict(data.get("steps"))
	for step_id: String in raw_steps.keys():
		puzzle.steps[step_id] = PuzzleStepDef.from_dict(step_id, raw_steps[step_id])
	return puzzle


func get_step(step_id: String) -> PuzzleStepDef:
	return steps.get(step_id, null)


## Steps with no prerequisites — active from puzzle start (16.2.1).
func root_step_ids() -> Array[String]:
	var roots: Array[String] = []
	for step_id: String in steps.keys():
		var step: PuzzleStepDef = steps[step_id]
		if step.depends_on.is_empty():
			roots.append(step_id)
	roots.sort()
	return roots
