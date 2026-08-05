class_name InteractionResult
extends RefCounted

## What the resolver decided for one intent (Section 11.4): which effect list to
## run, whether it is the blocked branch, and where the rule came from.

var effects: Array = []
var blocked: bool = false
## Debug/lint provenance: "state_set", "fallback_set", "item_use_on",
## "capability", "default", "exit", "item"…
var source: String = "default"
var pc_anim: String = ""
## Counter feeding numbered text variants (attempts before this interaction).
var variant_counter: int = 0
## Set when the rule is an exit transition, for cursor/feedback purposes.
var exit_id: String = ""


static func make(
	effects_list: Array, source_name: String, is_blocked: bool = false
) -> InteractionResult:
	var result := InteractionResult.new()
	result.effects = effects_list
	result.source = source_name
	result.blocked = is_blocked
	return result
