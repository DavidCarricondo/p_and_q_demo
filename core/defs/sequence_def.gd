class_name SequenceDef
extends RefCounted

## A named, reusable effect list (Section 8.7) — the same machinery that will
## carry future cutscenes.
##
## The skip invariant is binding: skipping a sequence MUST leave `GameState`
## identical to playing it through; only presentation is fast-forwarded.

var id: String = ""
var locks_input: bool = true
var skippable: bool = true
var effects: Array = []


static func from_dict(data: Dictionary) -> SequenceDef:
	var sequence := SequenceDef.new()
	sequence.id = String(data.get("id", ""))
	sequence.locks_input = bool(data.get("locks_input", true))
	sequence.skippable = bool(data.get("skippable", true))
	sequence.effects = ContentUtils.as_array(data.get("effects"))
	return sequence
