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


## The effects as they are actually queued: the PC reaches for what it acts on,
## so a rule with real consequences gets the interact animation in front of it
## (11.5). A rule that only talks — a look line, a refusal — moves nobody, and
## `pc_anim` either names another animation or opts out with "none".
func queued_effects(player_actor_id: String) -> Array:
	if pc_anim == Statuses.PC_ANIM_NONE or player_actor_id.is_empty() or _is_pure_text():
		return effects
	var anim: String = pc_anim if not pc_anim.is_empty() else Statuses.ANIM_INTERACT
	# Blocking: the reach is what the consequences follow from, so the flyer
	# leaves the pile — and the line about it lands — after the hand has moved.
	var reach: Dictionary = {
		"op": Ops.PLAY_ANIM, "entity_id": player_actor_id, "anim": anim, "wait": true
	}
	return [reach] + effects


func _is_pure_text() -> bool:
	for effect: Variant in effects:
		var op_name: String = String((effect as Dictionary).get("op", ""))
		if op_name != Ops.SAY_LINE and op_name != Ops.SHOW_TEXT:
			return false
	return true
